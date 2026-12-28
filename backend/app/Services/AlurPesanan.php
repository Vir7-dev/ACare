<?php

namespace App\Services;

use App\Models\Pembayaran;
use App\Models\Pendapatan;
use App\Models\Pesanan;
use App\Models\Teknisi;
use App\Support\Jarak;
use Illuminate\Support\Facades\DB;

/**
 * Perpindahan status pesanan yang melibatkan lebih dari satu pihak:
 * pembayaran lunas, pencarian dan tawaran teknisi, biaya tambahan, selesai.
 *
 * Batas waktu (bayar biaya awal 60 menit, tawaran 30 detik, persetujuan
 * biaya 5 menit, bayar biaya perbaikan 15 menit, pencarian 15 menit)
 * diperiksa lewat perbarui(): dipanggil setiap ada permintaan yang
 * menyangkut pesanan itu, dan tiap menit oleh perintah pesanan:proses.
 */
class AlurPesanan
{
    /** Teknisi dengan lokasi lebih lama dari ini dianggap tidak aktif. */
    public const LOKASI_KEDALUWARSA_MENIT = 30;

    /** Jarak terjauh teknisi yang ditawari pesanan. */
    public const RADIUS_KM = 20;

    // ---------- Pembayaran ----------

    /**
     * Dipanggil saat pembayaran lunas (webhook Xendit, pemeriksaan status,
     * atau simulasi). $idPermintaan adalah payment_request_id yang dibayar.
     */
    public function pembayaranBerhasil(Pembayaran $pembayaran, ?string $metode = null, ?string $idPermintaan = null): void
    {
        DB::transaction(function () use ($pembayaran, $metode, $idPermintaan) {
            // Baris dikunci supaya webhook dan pemeriksaan status yang datang
            // bersamaan tidak memproses tagihan yang sama dua kali.
            $pesanan = Pesanan::query()->lockForUpdate()->findOrFail($pembayaran->id_pesanan);
            $tagihan = Pembayaran::query()->lockForUpdate()->findOrFail($pembayaran->id_pembayaran);
            $tagihan->setRelation('pesanan', $pesanan);
            $statusLama = $tagihan->status_pembayaran;

            // Kedaluwarsa tetap diproses: pesanan batal tetapi VA telanjur dibayar.
            if (! in_array($statusLama, [Pembayaran::MENUNGGU, Pembayaran::KEDALUWARSA], true)) {
                $this->catatPembayaranGanda($tagihan, $metode, $idPermintaan);

                return;
            }

            $awal = $tagihan->jenis_pembayaran === Pembayaran::AWAL;
            // Dana ditahan untuk refund bila pesanan tidak lagi menunggunya:
            // sudah dibatalkan, atau batas bayar biaya perbaikan sudah lewat.
            $tertahan = $awal
                ? $pesanan->status_pesanan === Pesanan::DIBATALKAN
                : $statusLama !== Pembayaran::MENUNGGU || $pesanan->status_pesanan !== Pesanan::MENUNGGU_PEMBAYARAN;

            $tagihan->update([
                'status_pembayaran' => $tertahan ? Pembayaran::TERTAHAN : Pembayaran::BERHASIL,
                'waktu_pembayaran' => now(),
                'metode_pembayaran' => $metode ?? $tagihan->metode_pembayaran,
                // Pelanggan bisa membayar kode lama setelah ganti metode:
                // simpan permintaan yang benar-benar dibayar.
                'referensi_transaksi' => $idPermintaan ?? $tagihan->referensi_transaksi,
            ]);

            if ($tertahan) {
                $this->beritahuDanaTertahan($pesanan, 'Pembayaran Anda diterima setelah pesanan tidak lagi menunggunya.');
            } elseif (! $awal) {
                // Biaya perbaikan lunas: teknisi melanjutkan perbaikan.
                $pesanan->update(['status_pesanan' => Pesanan::DIKERJAKAN, 'dikerjakan_pada' => now()]);
            } elseif ($pesanan->status_pesanan === Pesanan::MENCARI_TEKNISI) {
                $pesanan->update(['pencarian_dimulai_pada' => now(), 'teknisi_menolak' => []]);
                $this->tawarkanBerikutnya($pesanan);
            } elseif ($pesanan->status_pesanan === Pesanan::TERJADWAL) {
                // Pesanan terjadwal: teknisi sudah ditentukan, tidak dicari.
                app(JadwalServis::class)->sudahDibayar($pesanan);
            }
        });
        $pembayaran->refresh();
    }

    /**
     * Tagihan sudah dibayar, lalu permintaan pembayaran lain untuk tagihan
     * yang sama ikut dibayar (misal QRIS lalu VA). Uangnya dicatat sebagai
     * dana tertahan supaya bisa direfund. Webhook yang diulang diabaikan.
     */
    private function catatPembayaranGanda(Pembayaran $tagihan, ?string $metode, ?string $idPermintaan): void
    {
        if ($idPermintaan === null
            || Pembayaran::query()->where('referensi_transaksi', $idPermintaan)->exists()) {
            return;
        }

        $tagihan->pesanan->pembayaran()->create([
            'jenis_pembayaran' => $tagihan->jenis_pembayaran,
            'metode_pembayaran' => $metode,
            'jumlah_bayar' => $tagihan->jumlah_bayar,
            'status_pembayaran' => Pembayaran::TERTAHAN,
            'referensi_transaksi' => $idPermintaan,
            'waktu_pembayaran' => now(),
        ]);
        $this->beritahuDanaTertahan($tagihan->pesanan, 'Tagihan yang sama terbayar dua kali.');
    }

    private function beritahuDanaTertahan(Pesanan $pesanan, string $sebab): void
    {
        $berakhir = in_array($pesanan->status_pesanan, [Pesanan::SELESAI, Pesanan::DIBATALKAN], true);
        app(Pemberitahu::class)->kirim(
            (int) $pesanan->id_pelanggan, 'dana_tertahan', 'Dana bisa direfund',
            $sebab.' Dana ditahan dan bisa diajukan refund dari Riwayat'
                .($berakhir ? '.' : ' setelah pesanan selesai.'),
            $pesanan,
        );
    }

    // ---------- Pencarian dan tawaran teknisi ----------

    /**
     * Periksa batas waktu pesanan ini lalu jalankan langkah berikutnya.
     * Aman dipanggil berulang kali.
     */
    public function perbarui(Pesanan $pesanan): Pesanan
    {
        if (in_array($pesanan->status_pesanan, Pesanan::STATUS_JADWAL, true)) {
            app(JadwalServis::class)->perbarui($pesanan);
        } elseif ($pesanan->status_pesanan === Pesanan::MENCARI_TEKNISI && $pesanan->pencarian_dimulai_pada) {
            $this->perbaruiPencarian($pesanan);
        } elseif ($pesanan->batasBayarAwalLewat()) {
            $this->batalkanBelumDibayar($pesanan);
        } elseif ($pesanan->batasPersetujuanLewat()) {
            $this->tanggapiBiaya($pesanan, false);
        } elseif ($pesanan->batasBayarBiayaLewat()) {
            $this->batalBayarBiaya($pesanan);
        } else {
            return $pesanan;
        }

        // Langkah di atas mengubah salinan yang dikunci: muat hasilnya.
        return $pesanan->refresh();
    }

    /** Biaya awal tidak dibayar sampai batas waktu: pesanan dan tagihannya hangus. */
    private function batalkanBelumDibayar(Pesanan $pesanan): void
    {
        DB::transaction(function () use ($pesanan) {
            $pesanan = Pesanan::query()->lockForUpdate()->find($pesanan->id_pesanan);
            if (! $pesanan?->batasBayarAwalLewat()) {
                return;
            }

            $pesanan->update([
                'status_pesanan' => Pesanan::DIBATALKAN,
                'dibatalkan_pada' => now(),
                'alasan_pembatalan' => Pesanan::ALASAN_BELUM_DIBAYAR,
            ]);
            $pesanan->pembayaran()->where('status_pembayaran', Pembayaran::MENUNGGU)
                ->update(['status_pembayaran' => Pembayaran::KEDALUWARSA]);
        });
    }

    private function perbaruiPencarian(Pesanan $pesanan): void
    {
        DB::transaction(function () use ($pesanan) {
            $pesanan = Pesanan::query()->lockForUpdate()->find($pesanan->id_pesanan) ?? $pesanan;
            if ($pesanan->status_pesanan !== Pesanan::MENCARI_TEKNISI) {
                return;
            }

            $ditawari = $pesanan->id_teknisi_ditawari;
            if ($ditawari && $pesanan->batas_tawaran?->isPast()) {
                // Tidak dijawab dalam batas waktu = dianggap menolak.
                $this->catatMenolak($pesanan, $ditawari);
                $ditawari = null;
            }

            if ($pesanan->pencarian_dimulai_pada->copy()->addMinutes(Pesanan::BATAS_PENCARIAN_MENIT)->isPast()) {
                $this->batalkanTanpaTeknisi($pesanan);

                return;
            }

            if (! $ditawari) {
                $this->tawarkanBerikutnya($pesanan);
            }
        });
    }

    /** Tawarkan ke teknisi terdekat yang tersedia dan belum menolak. */
    public function tawarkanBerikutnya(Pesanan $pesanan): ?Teknisi
    {
        $teknisi = $this->teknisiTerdekat($pesanan);

        $pesanan->update([
            'id_teknisi_ditawari' => $teknisi?->id_pengguna,
            'batas_tawaran' => $teknisi ? now()->addSeconds(Pesanan::BATAS_TAWARAN_DETIK) : null,
        ]);

        return $teknisi;
    }

    private function teknisiTerdekat(Pesanan $pesanan): ?Teknisi
    {
        $lokasi = $pesanan->lokasi;
        $menolak = $pesanan->teknisi_menolak ?? [];

        // Teknisi yang sedang mengerjakan atau sedang ditawari pesanan lain.
        $sibuk = Pesanan::query()->whereIn('status_pesanan', Pesanan::STATUS_DIKERJAKAN_TEKNISI)
            ->whereNotNull('id_teknisi')->pluck('id_teknisi');
        $sedangDitawari = Pesanan::query()->where('status_pesanan', Pesanan::MENCARI_TEKNISI)
            ->whereKeyNot($pesanan->id_pesanan)
            ->whereNotNull('id_teknisi_ditawari')->pluck('id_teknisi_ditawari');
        // Teknisi yang jadwalnya bertabrakan dengan perkiraan waktu pesanan ini.
        $berjadwal = app(JadwalServis::class)
            ->teknisiBerjadwal(Pesanan::rentangSekarang($pesanan->durasiKerjaMenit()));

        return Teknisi::query()
            ->where('status_verifikasi', 'terverifikasi')
            ->where('status_ketersediaan', 'tersedia')
            ->whereNotNull('latitude')
            ->where('lokasi_diperbarui_pada', '>=', now()->subMinutes(self::LOKASI_KEDALUWARSA_MENIT))
            ->whereNotIn('id_pengguna', [...$menolak, ...$sibuk, ...$sedangDitawari, ...$berjadwal])
            ->whereHas('pengguna', fn ($q) => $q->where('status_akun', 'aktif'))
            ->get()
            ->map(fn (Teknisi $t) => [$t, Jarak::km(
                (float) $lokasi->latitude, (float) $lokasi->longitude,
                (float) $t->latitude, (float) $t->longitude,
            )])
            ->filter(fn ($p) => $p[1] <= self::RADIUS_KM)
            ->sortBy(fn ($p) => $p[1])
            ->first()[0] ?? null;
    }

    public function terimaTawaran(Pesanan $pesanan, Teknisi $teknisi): bool
    {
        return DB::transaction(function () use ($pesanan, $teknisi) {
            $p = Pesanan::query()->lockForUpdate()->find($pesanan->id_pesanan);
            $masihBerlaku = $p
                && $p->status_pesanan === Pesanan::MENCARI_TEKNISI
                && (int) $p->id_teknisi_ditawari === (int) $teknisi->id_pengguna
                && $p->batas_tawaran?->isFuture();
            if (! $masihBerlaku) {
                return false;
            }

            $p->update([
                'id_teknisi' => $teknisi->id_pengguna,
                'id_teknisi_ditawari' => null,
                'batas_tawaran' => null,
                'status_pesanan' => Pesanan::MENUJU_LOKASI,
                'diterima_pada' => now(),
            ]);

            return true;
        });
    }

    public function tolakTawaran(Pesanan $pesanan, Teknisi $teknisi): void
    {
        DB::transaction(function () use ($pesanan, $teknisi) {
            $p = Pesanan::query()->lockForUpdate()->find($pesanan->id_pesanan);
            if ($p && (int) $p->id_teknisi_ditawari === (int) $teknisi->id_pengguna) {
                $this->catatMenolak($p, $teknisi->id_pengguna);
                $this->tawarkanBerikutnya($p);
            }
        });
    }

    private function catatMenolak(Pesanan $pesanan, int $idTeknisi): void
    {
        $pesanan->teknisi_menolak = array_values(array_unique([...($pesanan->teknisi_menolak ?? []), $idTeknisi]));
        $pesanan->id_teknisi_ditawari = null;
        $pesanan->batas_tawaran = null;
        $pesanan->save();
    }

    private function batalkanTanpaTeknisi(Pesanan $pesanan): void
    {
        $pesanan->update([
            'status_pesanan' => Pesanan::DIBATALKAN,
            'dibatalkan_pada' => now(),
            'alasan_pembatalan' => Pesanan::ALASAN_TANPA_TEKNISI,
            'id_teknisi_ditawari' => null,
            'batas_tawaran' => null,
        ]);
        $pesanan->pembayaran()->where('status_pembayaran', Pembayaran::BERHASIL)
            ->update(['status_pembayaran' => Pembayaran::TERTAHAN]);
    }

    // ---------- Biaya tambahan ----------

    /**
     * Teknisi mengajukan rincian biaya perbaikan setelah pengecekan.
     *
     * @param  array<int, array{nama: string, jenis: string, harga: int|float, jumlah?: int}>  $item
     */
    public function ajukanBiaya(Pesanan $pesanan, array $item, ?string $catatan): void
    {
        DB::transaction(function () use ($pesanan, $item, $catatan) {
            foreach ($item as $i) {
                $pesanan->detail()->create([
                    'jenis_item' => $i['jenis'],
                    'nama_item' => $i['nama'],
                    'jumlah' => $i['jumlah'] ?? 1,
                    'harga' => $i['harga'],
                ]);
            }
            $pesanan->catatan_biaya = $catatan;
            $pesanan->ajukanBiaya();
            $pesanan->save();
        });
    }

    /**
     * Pelanggan menyetujui atau menolak biaya (menolak juga terjadi otomatis
     * bila lewat 5 menit).
     *
     * Disetujui: biaya perbaikan langsung ditagih (transaksi kedua) dan
     * teknisi baru memperbaiki setelah lunas, paling lambat
     * Pesanan::BATAS_BAYAR_BIAYA_MENIT. Ditolak: teknisi melanjutkan
     * pekerjaan dengan biaya awal saja.
     *
     * Mengembalikan false bila rincian sudah ditanggapi (misal tombol
     * ditekan dua kali): tidak ada tagihan kedua.
     */
    public function tanggapiBiaya(Pesanan $pesanan, bool $setuju): bool
    {
        return DB::transaction(function () use ($pesanan, $setuju) {
            $pesanan = Pesanan::query()->lockForUpdate()->find($pesanan->id_pesanan);
            if ($pesanan?->status_pesanan !== Pesanan::MENUNGGU_PERSETUJUAN_BIAYA
                || $pesanan->status_biaya !== Pesanan::BIAYA_MENUNGGU) {
                return false;
            }

            $pesanan->status_biaya = $setuju ? Pesanan::BIAYA_DISETUJUI : Pesanan::BIAYA_DITOLAK;
            $pesanan->biaya_ditanggapi_pada = now();
            $pesanan->total_biaya = $pesanan->hitungTotalBiaya();
            $sisa = round($pesanan->total_biaya - $pesanan->totalDibayar(), 2);

            if ($setuju && $sisa > 0) {
                $pesanan->status_pesanan = Pesanan::MENUNGGU_PEMBAYARAN;
                $pesanan->menunggu_pembayaran_pada = now();
                $pesanan->save();
                $pesanan->pembayaran()->create([
                    'jenis_pembayaran' => Pembayaran::PELUNASAN,
                    'jumlah_bayar' => $sisa,
                    'status_pembayaran' => Pembayaran::MENUNGGU,
                ]);

                return true;
            }

            $pesanan->status_pesanan = Pesanan::DIKERJAKAN;
            $pesanan->dikerjakan_pada = now();
            $pesanan->save();

            return true;
        });
    }

    /**
     * Biaya perbaikan tidak dibayar: pelanggan membatalkannya atau batas
     * bayar lewat. Tagihan hangus, biaya dianggap ditolak, dan teknisi
     * melanjutkan pekerjaan dengan biaya awal saja.
     */
    public function batalBayarBiaya(Pesanan $pesanan): void
    {
        DB::transaction(function () use ($pesanan) {
            $pesanan = Pesanan::query()->lockForUpdate()->find($pesanan->id_pesanan) ?? $pesanan;
            if ($pesanan->status_pesanan !== Pesanan::MENUNGGU_PEMBAYARAN) {
                return;
            }

            $pesanan->pembayaran()
                ->where('jenis_pembayaran', Pembayaran::PELUNASAN)
                ->where('status_pembayaran', Pembayaran::MENUNGGU)
                ->get()
                ->each->update(['status_pembayaran' => Pembayaran::KEDALUWARSA]);

            $pesanan->status_biaya = Pesanan::BIAYA_DITOLAK;
            $pesanan->total_biaya = $pesanan->hitungTotalBiaya();
            $pesanan->status_pesanan = Pesanan::DIKERJAKAN;
            $pesanan->dikerjakan_pada = now();
            $pesanan->save();
        });
    }

    // ---------- Selesai ----------

    /**
     * Teknisi selesai bekerja. Semua biaya sudah dibayar sebelum perbaikan
     * (biaya awal saat memesan, biaya perbaikan saat disetujui), jadi
     * pesanan langsung selesai.
     */
    public function selesaiDikerjakan(Pesanan $pesanan, ?string $catatan): void
    {
        DB::transaction(function () use ($pesanan, $catatan) {
            $pesanan->update(['catatan_pengerjaan' => $catatan, 'total_biaya' => $pesanan->hitungTotalBiaya()]);
            $this->selesai($pesanan);
        });
    }

    /** Pesanan selesai; komisi platform dan pendapatan teknisi dicatat. */
    private function selesai(Pesanan $pesanan): void
    {
        $pesanan->update(['status_pesanan' => Pesanan::SELESAI, 'selesai_pada' => now()]);

        // Persentase saat pesanan dibuat, bukan persentase layanan sekarang.
        $persen = (float) $pesanan->persentase_platform;

        Pendapatan::query()->firstOrCreate(
            ['id_pesanan' => $pesanan->id_pesanan],
            [
                'id_teknisi' => $pesanan->id_teknisi,
                'persentase_platform' => $persen,
                ...Pendapatan::hitung($pesanan->totalDibayar(), $persen),
            ],
        );
    }
}
