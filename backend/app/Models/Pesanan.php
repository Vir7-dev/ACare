<?php

namespace App\Models;

use App\Observers\PesananObserver;
use Illuminate\Database\Eloquent\Attributes\ObservedBy;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Support\Carbon;

#[ObservedBy(PesananObserver::class)]
class Pesanan extends Model
{
    public const MENCARI_TEKNISI = 'mencari_teknisi';

    public const MENUJU_LOKASI = 'menuju_lokasi';

    public const TIBA = 'tiba';

    public const PENGECEKAN_AWAL = 'pengecekan_awal';

    public const MENUNGGU_PERSETUJUAN_BIAYA = 'menunggu_persetujuan_biaya';

    public const DIKERJAKAN = 'dikerjakan';

    public const MENUNGGU_PEMBAYARAN = 'menunggu_pembayaran';

    public const SELESAI = 'selesai';

    public const DIBATALKAN = 'dibatalkan';

    /** Pesanan terjadwal: menunggu teknisi menerima atau menolak. */
    public const MENUNGGU_KONFIRMASI = 'menunggu_konfirmasi';

    /** Pesanan terjadwal: diterima teknisi, menunggu hari H. */
    public const TERJADWAL = 'terjadwal';

    /** Status pesanan terjadwal yang belum dimulai. */
    public const STATUS_JADWAL = [self::MENUNGGU_KONFIRMASI, self::TERJADWAL];

    public const JENIS_SEKARANG = 'sekarang';

    public const JENIS_TERJADWAL = 'terjadwal';

    /** Batas teknisi menjawab permintaan jadwal. */
    public const BATAS_KONFIRMASI_JAM = 2;

    /** Batas pelanggan membayar setelah teknisi menerima jadwal. */
    public const BATAS_BAYAR_JAM = 2;

    /** Cadangan waktu pengerjaan (biaya tambahan, molor). */
    public const CADANGAN_MENIT = 60;

    /** Waktu pencarian teknisi + perjalanan untuk pesanan sekarang. */
    public const PERJALANAN_MENIT = 60;

    // Hasil persetujuan biaya perbaikan (kolom status_biaya).
    public const BIAYA_MENUNGGU = 'menunggu';

    public const BIAYA_DISETUJUI = 'disetujui';

    public const BIAYA_DITOLAK = 'ditolak';

    /**
     * Batas waktu pelanggan menanggapi rincian biaya perbaikan. Bila lewat,
     * biaya dianggap ditolak dan pesanan selesai dengan biaya awal saja.
     * Harus sama dengan batasPersetujuanBiaya di aplikasi mobile.
     */
    public const BATAS_PERSETUJUAN_MENIT = 5;

    /**
     * Batas pelanggan membayar biaya perbaikan yang disetujui. Teknisi
     * menunggu di lokasi; bila lewat, biaya dianggap ditolak dan pekerjaan
     * dilanjutkan dengan biaya awal saja. Sama dengan aplikasi mobile.
     */
    public const BATAS_BAYAR_BIAYA_MENIT = 15;

    /** Lama satu tawaran menunggu jawaban teknisi (sama dengan aplikasi). */
    public const BATAS_TAWARAN_DETIK = 30;

    /** Bila tidak ada teknisi menerima selama ini, pesanan dibatalkan otomatis. */
    public const BATAS_PENCARIAN_MENIT = 15;

    public const ALASAN_TANPA_TEKNISI = 'Tidak ada teknisi yang menerima dalam batas waktu';

    /** Pesanan yang biaya awalnya tidak dibayar selama ini batal otomatis. */
    public const BATAS_BAYAR_AWAL_MENIT = 60;

    public const ALASAN_BELUM_DIBAYAR = 'Biaya awal tidak dibayar sampai batas waktu';

    /**
     * Status ketika pesanan sedang dikerjakan teknisi (teknisi sibuk).
     * Termasuk menunggu pembayaran biaya perbaikan: teknisi menunggu di
     * lokasi sebelum memperbaiki.
     */
    public const STATUS_DIKERJAKAN_TEKNISI = [
        self::MENUJU_LOKASI, self::TIBA, self::PENGECEKAN_AWAL,
        self::MENUNGGU_PERSETUJUAN_BIAYA, self::MENUNGGU_PEMBAYARAN, self::DIKERJAKAN,
    ];

    /**
     * Status yang ditampilkan ke pelanggan. Beberapa status database
     * digabung supaya garis waktu di aplikasi tetap ringkas.
     */
    public const LABEL_PELANGGAN = [
        self::MENCARI_TEKNISI => 'Mencari Teknisi',
        self::MENUJU_LOKASI => 'Teknisi Menuju Lokasi',
        self::TIBA => 'Teknisi Menuju Lokasi',
        self::PENGECEKAN_AWAL => 'Pengecekan',
        self::MENUNGGU_PERSETUJUAN_BIAYA => 'Pengecekan',
        self::DIKERJAKAN => 'Perbaikan',
        self::MENUNGGU_PEMBAYARAN => 'Menunggu Pembayaran',
        self::SELESAI => 'Selesai',
        self::DIBATALKAN => 'Dibatalkan',
        self::MENUNGGU_KONFIRMASI => 'Menunggu Konfirmasi Teknisi',
        self::TERJADWAL => 'Terjadwal',
    ];

    public const CREATED_AT = 'dibuat_pada';

    public const UPDATED_AT = 'diubah_pada';

    protected $table = 'pesanan';

    protected $primaryKey = 'id_pesanan';

    /** Nilai awal di model, sama dengan default kolom di database. */
    protected $attributes = [
        'status_pesanan' => self::MENCARI_TEKNISI,
        'total_biaya' => 0,
        'persentase_platform' => 10,
    ];

    protected $fillable = [
        'id_pelanggan', 'id_teknisi', 'id_teknisi_ditawari', 'jenis_pesanan', 'id_pesanan_asal',
        'batas_konfirmasi', 'batas_bayar', 'dikonfirmasi_pada', 'pengingat_h1_pada', 'pengingat_1jam_pada', 'pencarian_dimulai_pada', 'id_lokasi', 'detail_lokasi', 'jadwal_service', 'jenis_ac', 'pk',
        'merek', 'unit_ac', 'detail_layanan',
        'catatan_pelanggan', 'catatan_biaya', 'catatan_pengerjaan', 'status_pesanan', 'total_biaya', 'persentase_platform',
        'status_biaya', 'batas_tawaran', 'teknisi_menolak', 'batas_persetujuan_biaya',
        'biaya_ditanggapi_pada', 'alasan_pembatalan',
        'diterima_pada', 'tiba_pada', 'pengecekan_pada', 'dikerjakan_pada',
        'menunggu_pembayaran_pada', 'selesai_pada', 'dibatalkan_pada',
    ];

    protected function casts(): array
    {
        return [
            'jadwal_service' => 'datetime',
            // Isian khusus layanan: keluhan, jenis_freon, jenis_pekerjaan.
            'detail_layanan' => 'array',
            // Daftar unit AC: [{jenis_ac, pk, merek}, ...].
            'unit_ac' => 'array',
            'pk' => 'decimal:1',
            'total_biaya' => 'decimal:2',
            // Potongan platform, dikunci dari layanan saat pesanan dibuat.
            'persentase_platform' => 'decimal:2',
            'batas_tawaran' => 'datetime',
            'pencarian_dimulai_pada' => 'datetime',
            'teknisi_menolak' => 'array',
            'batas_persetujuan_biaya' => 'datetime',
            'biaya_ditanggapi_pada' => 'datetime',
            'diterima_pada' => 'datetime',
            'tiba_pada' => 'datetime',
            'pengecekan_pada' => 'datetime',
            'dikerjakan_pada' => 'datetime',
            'menunggu_pembayaran_pada' => 'datetime',
            'selesai_pada' => 'datetime',
            'dibatalkan_pada' => 'datetime',
            'batas_konfirmasi' => 'datetime',
            'batas_bayar' => 'datetime',
            'dikonfirmasi_pada' => 'datetime',
            'pengingat_h1_pada' => 'datetime',
            'pengingat_1jam_pada' => 'datetime',
        ];
    }

    /** Kode pesanan untuk ditampilkan, misal AC-000123. */
    public function getKodeAttribute(): string
    {
        return 'AC-'.str_pad((string) $this->id_pesanan, 6, '0', STR_PAD_LEFT);
    }

    public function getLabelStatusPelangganAttribute(): string
    {
        return self::LABEL_PELANGGAN[$this->status_pesanan] ?? $this->status_pesanan;
    }

    /**
     * Dipanggil saat teknisi mengirim rincian biaya: status menunggu
     * persetujuan dan batas waktunya mulai dihitung.
     */
    public function ajukanBiaya(): void
    {
        $this->status_pesanan = self::MENUNGGU_PERSETUJUAN_BIAYA;
        $this->status_biaya = self::BIAYA_MENUNGGU;
        $this->batas_persetujuan_biaya = now()->addMinutes(self::BATAS_PERSETUJUAN_MENIT);
    }

    /** Rincian biaya belum ditanggapi dan batas waktunya sudah lewat. */
    public function batasPersetujuanLewat(): bool
    {
        return $this->status_biaya === self::BIAYA_MENUNGGU
            && $this->batas_persetujuan_biaya !== null
            && $this->batas_persetujuan_biaya->isPast();
    }

    /**
     * Batas bayar biaya awal pesanan "sekarang" (null bila sudah dibayar).
     * Kode bayar yang masih berlaku ditunggu sampai habis.
     */
    public function batasBayarAwal(): ?Carbon
    {
        if ($this->status_pesanan !== self::MENCARI_TEKNISI || $this->pencarian_dimulai_pada || ! $this->dibuat_pada) {
            return null;
        }
        $batas = $this->dibuat_pada->copy()->addMinutes(self::BATAS_BAYAR_AWAL_MENIT);
        $kode = $this->pembayaran()->where('status_pembayaran', Pembayaran::MENUNGGU)->max('kedaluwarsa_pada');

        return $kode && Carbon::parse($kode)->gt($batas) ? Carbon::parse($kode) : $batas;
    }

    public function batasBayarAwalLewat(): bool
    {
        return $this->batasBayarAwal()?->isPast() ?? false;
    }

    /** Batas bayar biaya perbaikan (null bila tidak sedang menunggu pembayaran). */
    public function batasBayarBiaya(): ?Carbon
    {
        return $this->status_pesanan === self::MENUNGGU_PEMBAYARAN && $this->menunggu_pembayaran_pada
            ? $this->menunggu_pembayaran_pada->copy()->addMinutes(self::BATAS_BAYAR_BIAYA_MENIT)
            : null;
    }

    public function batasBayarBiayaLewat(): bool
    {
        return $this->batasBayarBiaya()?->isPast() ?? false;
    }

    /**
     * Pelanggan boleh membatalkan selama teknisi belum ditemukan, atau
     * pesanan terjadwal yang belum dimulai.
     */
    public function bisaDibatalkan(): bool
    {
        return in_array($this->status_pesanan, [self::MENCARI_TEKNISI, ...self::STATUS_JADWAL], true);
    }

    public function terjadwal(): bool
    {
        return $this->jenis_pesanan === self::JENIS_TERJADWAL;
    }

    /**
     * Daftar unit AC pesanan. Pesanan lama (tanpa unit_ac) dibentuk dari
     * kolom jenis_ac/pk/merek sebanyak jumlah unit layanan.
     *
     * @return list<array{jenis_ac: ?string, pk: ?float, merek: ?string}>
     */
    public function daftarUnit(): array
    {
        if (is_array($this->unit_ac) && $this->unit_ac !== []) {
            return array_values(array_map(fn (array $u) => [
                'jenis_ac' => $u['jenis_ac'] ?? null,
                'pk' => isset($u['pk']) ? (float) $u['pk'] : null,
                'merek' => $u['merek'] ?? null,
            ], $this->unit_ac));
        }

        $jumlah = (int) ($this->relationLoaded('detail')
            ? $this->detail->firstWhere('jenis_item', DetailPesanan::JENIS_LAYANAN)?->jumlah
            : $this->detail()->where('jenis_item', DetailPesanan::JENIS_LAYANAN)->value('jumlah'));

        return array_fill(0, max(1, $jumlah), [
            'jenis_ac' => $this->jenis_ac,
            'pk' => $this->pk === null ? null : (float) $this->pk,
            'merek' => $this->merek,
        ]);
    }

    /** Perkiraan lama pengerjaan: estimasi layanan × jumlah unit. */
    public function durasiKerjaMenit(): int
    {
        $baris = $this->relationLoaded('detail')
            ? $this->detail->where('jenis_item', DetailPesanan::JENIS_LAYANAN)
            : $this->detail()->where('jenis_item', DetailPesanan::JENIS_LAYANAN)->with('layanan')->get();

        return (int) $baris->sum(fn (DetailPesanan $d) => (int) ($d->layanan?->estimasi_durasi ?? 45) * max(1, (int) $d->jumlah));
    }

    /**
     * Rentang waktu yang dipakai pesanan ini untuk cek bentrok: jadwal +
     * durasi kerja + cadangan. Pesanan sekarang dimulai dari saat ini dan
     * ditambah waktu pencarian/perjalanan.
     *
     * @return array{0: Carbon, 1: Carbon}
     */
    public function rentangWaktu(): array
    {
        $mulai = $this->terjadwal() ? $this->jadwal_service->copy() : now();
        $tambah = $this->terjadwal() ? 0 : self::PERJALANAN_MENIT;

        return [$mulai, $mulai->copy()->addMinutes($tambah + $this->durasiKerjaMenit() + self::CADANGAN_MENIT)];
    }

    /** Rentang waktu untuk pesanan sekarang yang baru akan dibuat. */
    public static function rentangSekarang(int $durasiKerjaMenit): array
    {
        $mulai = now();

        return [$mulai, $mulai->copy()->addMinutes(self::PERJALANAN_MENIT + $durasiKerjaMenit + self::CADANGAN_MENIT)];
    }

    /**
     * Baris biaya yang benar-benar ditagih: layanan selalu, item biaya
     * teknisi hanya bila disetujui pelanggan. Item yang ditolak tetap
     * tersimpan sebagai riwayat.
     */
    public function detailDitagih(): HasMany
    {
        $query = $this->detail();
        if ($this->status_biaya !== self::BIAYA_DISETUJUI) {
            $query->where('jenis_item', DetailPesanan::JENIS_LAYANAN);
        }

        return $query;
    }

    public function hitungTotalBiaya(): float
    {
        return (float) $this->detailDitagih()->get()->sum->subtotal;
    }

    public function pelanggan(): BelongsTo
    {
        return $this->belongsTo(Pengguna::class, 'id_pelanggan', 'id_pengguna');
    }

    public function teknisi(): BelongsTo
    {
        return $this->belongsTo(Teknisi::class, 'id_teknisi', 'id_pengguna');
    }

    /** Alamat pesanan; tetap terbaca walau pelanggan sudah menghapusnya. */
    public function teknisiDitawari(): BelongsTo
    {
        return $this->belongsTo(Teknisi::class, 'id_teknisi_ditawari', 'id_pengguna');
    }

    /** Pembayaran awal sudah lunas: pesanan boleh ditawarkan ke teknisi. */
    public function sudahBayarAwal(): bool
    {
        return $this->pembayaran()
            ->where('jenis_pembayaran', Pembayaran::AWAL)
            ->where('status_pembayaran', Pembayaran::BERHASIL)
            ->exists();
    }

    /** Jumlah yang sudah dibayar pelanggan (semua pembayaran berhasil). */
    public function totalDibayar(): float
    {
        return (float) $this->pembayaran()
            ->where('status_pembayaran', Pembayaran::BERHASIL)
            ->sum('jumlah_bayar');
    }

    public function lokasi(): BelongsTo
    {
        return $this->belongsTo(Lokasi::class, 'id_lokasi', 'id_lokasi')->withTrashed();
    }

    /**
     * Pesanan yang sedang berjalan (belum selesai atau dibatalkan). Pesanan
     * terjadwal yang belum dimulai tidak termasuk; bentroknya dicek lewat
     * rentang waktu.
     */
    public function scopeAktif(Builder $query): Builder
    {
        return $query->whereNotIn('status_pesanan', [self::SELESAI, self::DIBATALKAN, ...self::STATUS_JADWAL]);
    }

    /** Pesanan terjadwal yang belum dimulai. */
    public function scopeAkanDatang(Builder $query): Builder
    {
        return $query->whereIn('status_pesanan', self::STATUS_JADWAL);
    }

    public function pesananAsal(): BelongsTo
    {
        return $this->belongsTo(self::class, 'id_pesanan_asal', 'id_pesanan');
    }

    public function detail(): HasMany
    {
        return $this->hasMany(DetailPesanan::class, 'id_pesanan', 'id_pesanan');
    }

    public function pembayaran(): HasMany
    {
        return $this->hasMany(Pembayaran::class, 'id_pesanan', 'id_pesanan');
    }

    public function fotoBukti(): HasMany
    {
        return $this->hasMany(FotoBuktiPengerjaan::class, 'id_pesanan', 'id_pesanan');
    }

    public function pesan(): HasMany
    {
        return $this->hasMany(Pesan::class, 'id_pesanan', 'id_pesanan');
    }

    public function ratingUlasan(): HasOne
    {
        return $this->hasOne(RatingUlasan::class, 'id_pesanan', 'id_pesanan');
    }

    /** Pengajuan refund pelanggan untuk pesanan ini (terbaru dulu). */
    public function refund(): HasMany
    {
        return $this->hasMany(PengajuanDana::class, 'id_pesanan', 'id_pesanan')
            ->where('jenis', PengajuanDana::REFUND)
            ->latest('id_pengajuan');
    }

    public function pendapatan(): HasOne
    {
        return $this->hasOne(Pendapatan::class, 'id_pesanan', 'id_pesanan');
    }
}
