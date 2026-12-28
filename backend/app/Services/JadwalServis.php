<?php

namespace App\Services;

use App\Models\DetailPesanan;
use App\Models\Layanan;
use App\Models\Pembayaran;
use App\Models\Pengguna;
use App\Models\Pesanan;
use App\Models\Teknisi;
use Illuminate\Support\Carbon;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

/**
 * Pesanan terjadwal ke teknisi yang sama (dari pesanan yang sudah selesai).
 *
 * Alur: pelanggan mengajukan jadwal → teknisi menerima/menolak dalam 2 jam
 * → pelanggan membayar biaya awal dalam 2 jam (tidak dibayar = batal
 * otomatis) → pengingat H-1 dan 1 jam sebelum → pada hari H teknisi
 * menekan "Mulai Perjalanan" dan alur berlanjut seperti pesanan biasa.
 * Ditolak/tidak dijawab = batal, tidak dialihkan ke teknisi lain.
 *
 * Bentrok dihitung dari rentang waktu tiap pesanan
 * (estimasi layanan × unit + cadangan, lihat Pesanan::rentangWaktu).
 */
class JadwalServis
{
    public const ZONA = 'Asia/Jakarta';

    /** Jam operasional (WIB): jadwal mulai paling awal/akhir. */
    public const JAM_BUKA = 8;

    public const JAM_TUTUP = 20;

    public const MAKS_HARI = 30;

    /** Teknisi boleh mulai perjalanan sejak sekian menit sebelum jadwal. */
    public const MULAI_SEBELUM_MENIT = 120;

    private const BULAN = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

    public function __construct(private Pemberitahu $pemberitahu) {}

    /** "Jumat, 5 Des 2026 14.00 WIB" → cukup "5 Des 2026 14.00 WIB". */
    public static function teksWaktu(Carbon $waktu): string
    {
        $w = $waktu->copy()->timezone(self::ZONA);

        return $w->day.' '.self::BULAN[$w->month - 1].' '.$w->year.' '.$w->format('H.i').' WIB';
    }

    /** Pesan galat bila jadwal di luar aturan; null bila boleh. */
    public static function cekAturanJadwal(Carbon $jadwal): ?string
    {
        $w = $jadwal->copy()->timezone(self::ZONA);
        $besok = now(self::ZONA)->addDay()->startOfDay();
        if ($w->lt($besok)) {
            return 'Jadwal paling cepat besok.';
        }
        if ($w->gt(now(self::ZONA)->addDays(self::MAKS_HARI)->endOfDay())) {
            return 'Jadwal paling lambat '.self::MAKS_HARI.' hari ke depan.';
        }
        $menit = $w->hour * 60 + $w->minute;
        if ($menit < self::JAM_BUKA * 60 || $menit > self::JAM_TUTUP * 60) {
            return 'Jam servis antara 08.00 dan 20.00 WIB.';
        }

        return null;
    }

    /** Dua rentang waktu bertabrakan. */
    public static function bertabrakan(array $a, array $b): bool
    {
        return $a[0]->lt($b[1]) && $b[0]->lt($a[1]);
    }

    /**
     * Pesanan pelanggan yang bertabrakan dengan rentang ini: jadwal yang
     * belum dimulai dan pesanan yang sedang berjalan.
     */
    public function bentrokPelanggan(int $idPelanggan, array $rentang, ?int $kecuali = null): ?Pesanan
    {
        return $this->cariBentrok(
            Pesanan::query()->where('id_pelanggan', $idPelanggan)
                ->where(fn ($q) => $q->akanDatang()->orWhere(fn ($q) => $q->aktif())),
            $rentang, $kecuali,
        );
    }

    /** Jadwal teknisi (sudah diterima) yang bertabrakan dengan rentang ini. */
    public function bentrokTeknisi(int $idTeknisi, array $rentang, ?int $kecuali = null): ?Pesanan
    {
        return $this->cariBentrok(
            Pesanan::query()->where('id_teknisi', $idTeknisi)->where('status_pesanan', Pesanan::TERJADWAL),
            $rentang, $kecuali,
        );
    }

    /** Id teknisi yang punya jadwal bertabrakan dengan rentang ini. */
    public function teknisiBerjadwal(array $rentang): Collection
    {
        return Pesanan::query()->where('status_pesanan', Pesanan::TERJADWAL)
            ->whereBetween('jadwal_service', [$rentang[0]->copy()->subDay(), $rentang[1]])
            ->with('detail.layanan')->get()
            ->filter(fn (Pesanan $p) => self::bertabrakan($p->rentangWaktu(), $rentang))
            ->pluck('id_teknisi')->unique()->values();
    }

    private function cariBentrok($query, array $rentang, ?int $kecuali): ?Pesanan
    {
        return $query->when($kecuali, fn ($q) => $q->whereKeyNot($kecuali))
            ->with(['detail.layanan', 'teknisi.pengguna'])->get()
            ->first(fn (Pesanan $p) => self::bertabrakan($p->rentangWaktu(), $rentang));
    }

    /** Durasi kerja pesanan baru: estimasi layanan × unit. */
    public static function durasiKerja(Layanan $layanan, int $unit): int
    {
        return (int) ($layanan->estimasi_durasi ?: 45) * max(1, $unit);
    }

    // ---------- Pelanggan ----------

    /**
     * Ajukan jadwal ke teknisi dari pesanan asal.
     *
     * @param  array<string, mixed>  $data  isian pesanan yang sudah divalidasi
     * @return Pesanan|array{0: int, 1: string, 2: string} pesanan baru atau [status, kode, pesan]
     */
    public function ajukan(Pengguna $pelanggan, Pesanan $asal, Layanan $layanan, array $data): Pesanan|array
    {
        if ($asal->status_pesanan !== Pesanan::SELESAI || ! $asal->id_teknisi) {
            return [409, 'tidak_bisa_dijadwalkan', 'Jadwal ulang hanya dari pesanan selesai yang punya teknisi.'];
        }
        $teknisi = Teknisi::query()->with('pengguna')->find($asal->id_teknisi);
        if (! $teknisi || $teknisi->status_verifikasi !== 'terverifikasi' || $teknisi->pengguna?->status_akun !== 'aktif') {
            return [409, 'teknisi_tidak_tersedia', 'Teknisi ini sedang tidak bisa menerima jadwal.'];
        }

        $jadwal = Carbon::parse($data['jadwal_service'])->utc();
        if ($galat = self::cekAturanJadwal($jadwal)) {
            return [422, 'jadwal_tidak_valid', $galat];
        }

        $daftarUnit = $data['unit_ac'];
        $unit = count($daftarUnit);
        $rentang = [$jadwal, $jadwal->copy()->addMinutes(self::durasiKerja($layanan, $unit) + Pesanan::CADANGAN_MENIT)];
        if ($bentrok = $this->bentrokPelanggan($pelanggan->id_pengguna, $rentang)) {
            return [409, 'bentrok_jadwal', 'Waktu ini bertabrakan dengan pesanan Anda '.$bentrok->kode
                .($bentrok->terjadwal() ? ' pada '.self::teksWaktu($bentrok->jadwal_service) : ' yang sedang berjalan').'.'];
        }
        if ($this->bentrokTeknisi($teknisi->id_pengguna, $rentang)) {
            return [409, 'teknisi_tidak_tersedia', $teknisi->pengguna->nama.' sudah punya jadwal di waktu itu. Pilih jam lain.'];
        }

        $pesanan = DB::transaction(function () use ($pelanggan, $asal, $layanan, $data, $jadwal, $unit, $daftarUnit) {
            $pesanan = Pesanan::create([
                'id_pelanggan' => $pelanggan->id_pengguna,
                'id_teknisi' => $asal->id_teknisi,
                'jenis_pesanan' => Pesanan::JENIS_TERJADWAL,
                'id_pesanan_asal' => $asal->id_pesanan,
                'status_pesanan' => Pesanan::MENUNGGU_KONFIRMASI,
                'id_lokasi' => $data['id_lokasi'],
                'detail_lokasi' => $data['detail_lokasi'] ?? null,
                'jadwal_service' => $jadwal,
                'jenis_ac' => $daftarUnit[0]['jenis_ac'],
                'pk' => $daftarUnit[0]['pk'],
                'merek' => $daftarUnit[0]['merek'],
                'unit_ac' => $daftarUnit,
                'detail_layanan' => $data['detail_layanan'] ?: null,
                'catatan_pelanggan' => $data['catatan'] ?? null,
                'persentase_platform' => $layanan->persentase_platform,
                'batas_konfirmasi' => now()->addHours(Pesanan::BATAS_KONFIRMASI_JAM),
            ]);
            $pesanan->detail()->create([
                'id_layanan' => $layanan->id_layanan,
                'jenis_item' => DetailPesanan::JENIS_LAYANAN,
                'nama_item' => $layanan->nama_layanan,
                'jumlah' => $unit,
                'harga' => $layanan->harga,
            ]);
            $pesanan->update(['total_biaya' => $pesanan->hitungTotalBiaya()]);

            return $pesanan;
        });

        $this->pemberitahu->kirim(
            (int) $pesanan->id_teknisi, 'jadwal_baru', 'Permintaan jadwal baru',
            $pelanggan->nama.' ingin '.$layanan->nama_layanan.' pada '.self::teksWaktu($jadwal)
                .'. Jawab dalam '.Pesanan::BATAS_KONFIRMASI_JAM.' jam.',
            $pesanan,
        );

        return $pesanan;
    }

    // ---------- Teknisi ----------

    /** @return array{0: int, 1: string, 2: string}|null galat [status, kode, pesan] */
    public function terima(Pesanan $pesanan, Teknisi $teknisi): ?array
    {
        return DB::transaction(function () use ($pesanan, $teknisi) {
            $pesanan = Pesanan::query()->lockForUpdate()->findOrFail($pesanan->id_pesanan);
            if ($pesanan->status_pesanan !== Pesanan::MENUNGGU_KONFIRMASI || $pesanan->batas_konfirmasi?->isPast()) {
                return [409, 'jadwal_tidak_berlaku', 'Permintaan jadwal ini sudah tidak berlaku.'];
            }
            if ($this->bentrokTeknisi($teknisi->id_pengguna, $pesanan->rentangWaktu(), $pesanan->id_pesanan)) {
                return [409, 'bentrok_jadwal', 'Anda sudah punya jadwal lain di waktu itu.'];
            }

            // Bayar dalam 2 jam, dan paling lambat 1 jam sebelum jadwal.
            $batasBayar = now()->addHours(Pesanan::BATAS_BAYAR_JAM)
                ->min($pesanan->jadwal_service->copy()->subHour());
            $pesanan->update([
                'status_pesanan' => Pesanan::TERJADWAL,
                'dikonfirmasi_pada' => now(),
                'batas_bayar' => $batasBayar,
            ]);
            $pesanan->pembayaran()->create([
                'jenis_pembayaran' => Pembayaran::AWAL,
                'jumlah_bayar' => $pesanan->total_biaya,
                'status_pembayaran' => Pembayaran::MENUNGGU,
            ]);

            $this->pemberitahu->kirim(
                (int) $pesanan->id_pelanggan, 'jadwal_diterima', 'Jadwal diterima teknisi',
                ($teknisi->pengguna?->nama ?? 'Teknisi').' menerima jadwal '.self::teksWaktu($pesanan->jadwal_service)
                    .'. Bayar sebelum '.self::teksWaktu($batasBayar).' agar jadwal tidak batal.',
                $pesanan,
            );

            return null;
        });
    }

    /** @return array{0: int, 1: string, 2: string}|null */
    public function tolak(Pesanan $pesanan, Teknisi $teknisi, string $alasan): ?array
    {
        if ($pesanan->status_pesanan !== Pesanan::MENUNGGU_KONFIRMASI) {
            return [409, 'jadwal_tidak_berlaku', 'Permintaan jadwal ini sudah tidak berlaku.'];
        }
        $this->batalkan($pesanan, 'Ditolak teknisi: '.$alasan);
        $this->pemberitahu->kirim(
            (int) $pesanan->id_pelanggan, 'jadwal_ditolak', 'Jadwal ditolak teknisi',
            ($teknisi->pengguna?->nama ?? 'Teknisi').' tidak bisa pada '.self::teksWaktu($pesanan->jadwal_service)
                .'. Alasan: '.$alasan.'. Silakan pilih jadwal lain.',
            $pesanan,
        );

        return null;
    }

    /** Teknisi bisa memulai perjalanan pesanan terjadwal ini sekarang. */
    public function bisaMulai(Pesanan $pesanan): bool
    {
        return $pesanan->status_pesanan === Pesanan::TERJADWAL
            && $pesanan->sudahBayarAwal()
            && now()->gte($pesanan->jadwal_service->copy()->subMinutes(self::MULAI_SEBELUM_MENIT))
            && now()->lt($pesanan->rentangWaktu()[1]);
    }

    /** @return array{0: int, 1: string, 2: string}|null */
    public function mulai(Pesanan $pesanan, Teknisi $teknisi): ?array
    {
        if (! $this->bisaMulai($pesanan)) {
            return [409, 'belum_bisa_dimulai', 'Perjalanan bisa dimulai mulai '.self::MULAI_SEBELUM_MENIT / 60
                .' jam sebelum jadwal, setelah pelanggan membayar.'];
        }
        $sibuk = Pesanan::query()->where('id_teknisi', $teknisi->id_pengguna)
            ->whereIn('status_pesanan', Pesanan::STATUS_DIKERJAKAN_TEKNISI)->exists();
        if ($sibuk) {
            return [409, 'masih_ada_pekerjaan', 'Selesaikan pesanan yang sedang berjalan terlebih dahulu.'];
        }
        $pesanan->update(['status_pesanan' => Pesanan::MENUJU_LOKASI, 'diterima_pada' => now()]);

        return null;
    }

    // ---------- Batas waktu & pengingat ----------

    /** Dipanggil saat biaya awal pesanan terjadwal lunas. */
    public function sudahDibayar(Pesanan $pesanan): void
    {
        // Jadwal sudah kurang dari 24 jam lagi: pengingat H-1 dilewati.
        if ($pesanan->jadwal_service->copy()->subDay()->lte(now())) {
            $pesanan->update(['pengingat_h1_pada' => now()]);
        }
        $this->pemberitahu->kirim(
            (int) $pesanan->id_teknisi, 'jadwal_dibayar', 'Jadwal terkonfirmasi',
            'Pelanggan sudah membayar. Jadwal '.self::teksWaktu($pesanan->jadwal_service).' pasti berjalan.',
            $pesanan,
        );
    }

    /** Periksa batas waktu dan pengingat pesanan terjadwal. Aman diulang. */
    public function perbarui(Pesanan $pesanan): void
    {
        if (! in_array($pesanan->status_pesanan, Pesanan::STATUS_JADWAL, true)) {
            return;
        }

        DB::transaction(function () use ($pesanan) {
            $p = Pesanan::query()->lockForUpdate()->find($pesanan->id_pesanan);
            if (! $p || ! in_array($p->status_pesanan, Pesanan::STATUS_JADWAL, true)) {
                return;
            }

            if ($p->status_pesanan === Pesanan::MENUNGGU_KONFIRMASI) {
                if ($p->batas_konfirmasi?->isPast()) {
                    $this->batalkan($p, 'Teknisi tidak menanggapi permintaan jadwal');
                    $this->pemberitahu->kirim((int) $p->id_pelanggan, 'jadwal_kedaluwarsa', 'Jadwal tidak dikonfirmasi',
                        'Teknisi belum menjawab permintaan jadwal '.self::teksWaktu($p->jadwal_service).'. Silakan ajukan jadwal lain.', $p);
                }

                return;
            }

            $dibayar = $p->sudahBayarAwal();
            if (! $dibayar) {
                if ($p->batas_bayar?->isPast()) {
                    $this->batalkan($p, 'Pembayaran tidak diselesaikan sebelum batas waktu');
                    $this->pemberitahu->kirim((int) $p->id_pelanggan, 'jadwal_batal', 'Jadwal dibatalkan',
                        'Pembayaran untuk jadwal '.self::teksWaktu($p->jadwal_service).' tidak diselesaikan tepat waktu.', $p);
                    $this->pemberitahu->kirim((int) $p->id_teknisi, 'jadwal_batal', 'Jadwal dibatalkan',
                        'Pelanggan tidak membayar jadwal '.self::teksWaktu($p->jadwal_service).'. Waktu ini kosong lagi.', $p);
                }

                return;
            }

            // Sudah lewat dari perkiraan selesai tanpa dimulai teknisi.
            if (now()->gte($p->rentangWaktu()[1])) {
                $this->batalkan($p, 'Teknisi tidak memulai pekerjaan sesuai jadwal');
                $this->pemberitahu->kirim((int) $p->id_pelanggan, 'jadwal_batal', 'Jadwal dibatalkan',
                    'Teknisi tidak datang sesuai jadwal. Dana Anda ditahan dan bisa diajukan refund.', $p);

                return;
            }

            $jadwal = $p->jadwal_service;
            if (! $p->pengingat_h1_pada && now()->gte($jadwal->copy()->subDay())) {
                // Sudah masuk 1 jam terakhir: cukup pengingat 1 jam (tidak dobel).
                if (now()->lt($jadwal->copy()->subHour())) {
                    $this->ingatkan($p, 'besok', 'Servis AC besok');
                }
                $p->update(['pengingat_h1_pada' => now()]);
            }
            if (! $p->pengingat_1jam_pada && now()->gte($jadwal->copy()->subHour())) {
                if (now()->lt($jadwal)) {
                    $this->ingatkan($p, '1 jam lagi', 'Servis AC 1 jam lagi');
                }
                $p->update(['pengingat_1jam_pada' => now()]);
            }
        });
    }

    private function ingatkan(Pesanan $p, string $kapan, string $judul): void
    {
        $waktu = self::teksWaktu($p->jadwal_service);
        $this->pemberitahu->kirim((int) $p->id_pelanggan, 'pengingat_jadwal', $judul,
            "Teknisi dijadwalkan datang {$kapan} ({$waktu}).", $p);
        $this->pemberitahu->kirim((int) $p->id_teknisi, 'pengingat_jadwal', $judul,
            "Jadwal servis {$kapan} ({$waktu}). Tekan Mulai Perjalanan saat berangkat.", $p);
    }

    /** Batalkan: tagihan belum dibayar kedaluwarsa, yang sudah dibayar tertahan (refund). */
    public function batalkan(Pesanan $pesanan, string $alasan): void
    {
        $pesanan->update([
            'status_pesanan' => Pesanan::DIBATALKAN,
            'dibatalkan_pada' => now(),
            'alasan_pembatalan' => $alasan,
        ]);
        foreach ($pesanan->pembayaran()->get() as $b) {
            if ($b->status_pembayaran === Pembayaran::MENUNGGU) {
                $b->update(['status_pembayaran' => Pembayaran::KEDALUWARSA]);
            } elseif ($b->status_pembayaran === Pembayaran::BERHASIL) {
                $b->update(['status_pembayaran' => Pembayaran::TERTAHAN]);
            }
        }
    }
}
