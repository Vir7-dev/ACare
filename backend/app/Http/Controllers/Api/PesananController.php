<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\BuatPesananRequest;
use App\Http\Resources\PesananResource;
use App\Models\DetailPesanan;
use App\Models\FotoBuktiPengerjaan;
use App\Models\Pembayaran;
use App\Models\Pesanan;
use App\Services\AlurPesanan;
use App\Services\JadwalServis;
use App\Services\Pemberitahu;
use App\Services\Xendit;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Support\Facades\DB;

/**
 * Pesanan milik pelanggan: buat, lihat riwayat dan detail, batalkan.
 *
 * Pesanan baru langsung berstatus `mencari_teknisi` dengan pembayaran awal
 * `menunggu`. Tawaran ke teknisi baru dikirim setelah pembayaran awal
 * berhasil (tahap pembayaran Xendit).
 */
class PesananController extends Controller
{
    public const RELASI = ['detail.layanan', 'lokasi', 'pembayaran', 'teknisi.pengguna', 'fotoBukti', 'ratingUlasan', 'refund'];

    /** Batas foto kondisi AC per pesanan. */
    public const MAKS_FOTO_KONDISI = 3;

    public function __construct(private AlurPesanan $alur, private Xendit $xendit) {}

    public function index(Request $request): AnonymousResourceCollection
    {
        // Batas waktu pesanan aktif diperiksa dulu supaya status di daftar terbaru.
        Pesanan::query()->where('id_pelanggan', $request->user()->id_pengguna)
            ->where(fn ($q) => $q->aktif()->orWhere(fn ($q) => $q->akanDatang()))
            ->get()->each(fn (Pesanan $p) => $this->alur->perbarui($p));

        $request->validate(['status' => ['nullable', 'in:aktif,terjadwal,selesai,dibatalkan']]);

        $pesanan = Pesanan::query()
            ->where('id_pelanggan', $request->user()->id_pengguna)
            ->when($request->input('status'), fn (Builder $q, string $s) => match ($s) {
                'aktif' => $q->aktif(),
                // Jadwal yang belum dimulai, terdekat dulu.
                'terjadwal' => $q->akanDatang()->reorder()->orderBy('jadwal_service'),
                'selesai' => $q->where('status_pesanan', Pesanan::SELESAI),
                'dibatalkan' => $q->where('status_pesanan', Pesanan::DIBATALKAN),
            })
            ->with(self::RELASI)
            ->latest('dibuat_pada')
            ->latest('id_pesanan')
            ->paginate(20);

        return PesananResource::collection($pesanan);
    }

    public function show(Request $request, int $id): PesananResource
    {
        $pesanan = $this->milik($request, $id);
        // Cadangan webhook: tanyakan status tagihan yang sedang ditunggu ke Xendit.
        $pesanan->pembayaran()->where('status_pembayaran', Pembayaran::MENUNGGU)
            ->get()->each(fn (Pembayaran $p) => $this->xendit->periksa($p));
        $pesanan = $this->alur->perbarui($pesanan->refresh());

        return new PesananResource($pesanan->refresh()->load(self::RELASI));
    }

    /**
     * Pelanggan menyetujui atau menolak rincian biaya perbaikan dari teknisi.
     * Setelah disetujui (menunggu pembayaran), `setuju=false` membatalkan
     * tagihan biaya perbaikan: pekerjaan lanjut dengan biaya awal saja.
     */
    public function biaya(Request $request, int $id): JsonResponse|PesananResource
    {
        $request->validate(['setuju' => ['required', 'boolean']], ['required' => 'Pilih setuju atau tolak.']);
        $pesanan = $this->alur->perbarui($this->milik($request, $id));

        if ($pesanan->status_pesanan === Pesanan::MENUNGGU_PEMBAYARAN && ! $request->boolean('setuju')) {
            $this->alur->batalBayarBiaya($pesanan);

            return new PesananResource($pesanan->refresh()->load(self::RELASI));
        }

        if ($pesanan->status_pesanan !== Pesanan::MENUNGGU_PERSETUJUAN_BIAYA
            || $pesanan->status_biaya !== Pesanan::BIAYA_MENUNGGU) {
            return response()->json([
                'message' => $pesanan->status_biaya === Pesanan::BIAYA_DITOLAK
                    ? 'Waktu persetujuan sudah habis, pesanan dilanjutkan dengan biaya awal saja.'
                    : 'Tidak ada rincian biaya yang menunggu persetujuan.',
                'kode' => 'tidak_ada_persetujuan',
            ], 409);
        }

        if (! $this->alur->tanggapiBiaya($pesanan, $request->boolean('setuju'))) {
            return response()->json([
                'message' => 'Rincian biaya ini sudah ditanggapi.',
                'kode' => 'tidak_ada_persetujuan',
            ], 409);
        }

        return new PesananResource($pesanan->refresh()->load(self::RELASI));
    }

    public function store(BuatPesananRequest $request): JsonResponse
    {
        $pengguna = $request->user();

        $layanan = $request->layanan();

        // Jadwal ulang ke teknisi dari pesanan yang sudah selesai.
        if ($request->filled('id_pesanan_asal')) {
            $asal = Pesanan::query()->where('id_pelanggan', $pengguna->id_pengguna)
                ->whereKey($request->integer('id_pesanan_asal'))->first();
            if (! $asal) {
                return response()->json(['message' => 'Pesanan asal tidak ditemukan.', 'kode' => 'tidak_bisa_dijadwalkan'], 404);
            }
            $hasil = app(JadwalServis::class)->ajukan($pengguna, $asal, $layanan, [
                ...$request->validated(),
                'unit_ac' => $request->unitAc(),
                'detail_layanan' => $request->detailLayanan(),
            ]);
            if (is_array($hasil)) {
                [$status, $kode, $pesan] = $hasil;

                return response()->json(['message' => $pesan, 'kode' => $kode], $status);
            }

            return (new PesananResource($hasil->refresh()->load(self::RELASI)))->response()->setStatusCode(201);
        }

        // Pesanan lama yang tidak pernah dibayar tidak menghalangi pesanan baru.
        Pesanan::query()->where('id_pelanggan', $pengguna->id_pengguna)->aktif()
            ->get()->each(fn (Pesanan $p) => $this->alur->perbarui($p));

        if (Pesanan::query()->where('id_pelanggan', $pengguna->id_pengguna)->aktif()->exists()) {
            return response()->json([
                'message' => 'Masih ada pesanan yang sedang berjalan. Selesaikan atau batalkan dulu sebelum memesan lagi.',
                'kode' => 'masih_ada_pesanan_aktif',
            ], 409);
        }

        // Pesan sekarang tidak boleh bertabrakan dengan jadwal servis pelanggan.
        $unit = $request->unitAc();
        $rentang = Pesanan::rentangSekarang(JadwalServis::durasiKerja($layanan, count($unit)));
        if ($bentrok = app(JadwalServis::class)->bentrokPelanggan($pengguna->id_pengguna, $rentang)) {
            return response()->json([
                'message' => 'Anda punya jadwal servis '.JadwalServis::teksWaktu($bentrok->jadwal_service)
                    .' dengan '.($bentrok->teknisi?->pengguna?->nama ?? 'teknisi')
                    .'. Pesanan sekarang diperkirakan belum selesai sebelum jadwal itu. Batalkan jadwal atau pesan setelah servis selesai.',
                'kode' => 'bentrok_jadwal',
            ], 409);
        }

        $pesanan = DB::transaction(function () use ($request, $pengguna, $layanan, $unit) {
            $pesanan = Pesanan::create([
                'id_pelanggan' => $pengguna->id_pengguna,
                'id_lokasi' => $request->validated('id_lokasi'),
                'detail_lokasi' => $request->validated('detail_lokasi'),
                // Pesanan pertama selalu "pesan sekarang".
                'jadwal_service' => now(),
                // Unit pertama juga disimpan di kolom lama (Admin, data lama).
                'jenis_ac' => $unit[0]['jenis_ac'],
                'pk' => $unit[0]['pk'],
                'merek' => $unit[0]['merek'],
                'unit_ac' => $unit,
                'detail_layanan' => $request->detailLayanan() ?: null,
                'catatan_pelanggan' => $request->validated('catatan'),
                'persentase_platform' => $layanan->persentase_platform,
            ]);

            $pesanan->detail()->create([
                'id_layanan' => $layanan->id_layanan,
                'jenis_item' => DetailPesanan::JENIS_LAYANAN,
                'nama_item' => $layanan->nama_layanan,
                'jumlah' => count($unit),
                'harga' => $layanan->harga,
            ]);

            $pesanan->update(['total_biaya' => $pesanan->hitungTotalBiaya()]);

            $pesanan->pembayaran()->create([
                'jenis_pembayaran' => Pembayaran::AWAL,
                'jumlah_bayar' => $pesanan->total_biaya,
                'status_pembayaran' => Pembayaran::MENUNGGU,
            ]);

            return $pesanan;
        });

        return (new PesananResource($pesanan->load(self::RELASI)))->response()->setStatusCode(201);
    }

    /** Pelanggan hanya bisa membatalkan selama teknisi belum ditemukan. */
    public function batal(Request $request, int $id): JsonResponse|PesananResource
    {
        $request->validate(['alasan' => ['nullable', 'string', 'max:255']]);
        $pesanan = $this->milik($request, $id);

        $batal = DB::transaction(function () use ($request, $pesanan) {
            // Dikunci: pembayaran atau teknisi yang menerima bisa datang bersamaan.
            $pesanan = Pesanan::query()->lockForUpdate()->findOrFail($pesanan->id_pesanan);
            if (! $pesanan->bisaDibatalkan()) {
                return false;
            }

            $pesanan->update([
                'status_pesanan' => Pesanan::DIBATALKAN,
                'dibatalkan_pada' => now(),
                'alasan_pembatalan' => $request->input('alasan') ?: ($pesanan->terjadwal()
                    ? 'Jadwal dibatalkan oleh pelanggan'
                    : 'Dibatalkan oleh pelanggan saat mencari teknisi'),
            ]);

            // Belum dibayar: tagihan tidak berlaku lagi. Sudah dibayar: dana
            // tertahan sampai pelanggan mengajukan refund.
            foreach ($pesanan->pembayaran as $p) {
                if ($p->status_pembayaran === Pembayaran::MENUNGGU) {
                    $p->update(['status_pembayaran' => Pembayaran::KEDALUWARSA]);
                } elseif ($p->status_pembayaran === Pembayaran::BERHASIL) {
                    $p->update(['status_pembayaran' => Pembayaran::TERTAHAN]);
                }
            }

            return true;
        });

        if (! $batal) {
            return response()->json([
                'message' => 'Pesanan tidak bisa dibatalkan karena teknisi sudah ditemukan.',
                'kode' => 'tidak_bisa_dibatalkan',
            ], 422);
        }
        $pesanan->refresh();

        if ($pesanan->terjadwal() && $pesanan->id_teknisi) {
            app(Pemberitahu::class)->kirim(
                (int) $pesanan->id_teknisi, 'jadwal_batal', 'Jadwal dibatalkan pelanggan',
                'Jadwal '.JadwalServis::teksWaktu($pesanan->jadwal_service).' dibatalkan. Waktu ini kosong lagi.',
                $pesanan,
            );
        }

        return new PesananResource($pesanan->refresh()->load(self::RELASI));
    }

    /**
     * Foto kondisi AC dari pelanggan (opsional, maks. 3), diunggah setelah
     * pesanan dibuat dan sebelum pesanan selesai. Dilihat teknisi di tawaran
     * dan pekerjaannya.
     */
    public function fotoKondisi(Request $request, int $id): JsonResponse|PesananResource
    {
        $request->validate(
            ['foto' => ['required', 'file', 'mimes:jpg,jpeg,png', 'max:5120']],
            ['required' => 'Foto wajib diunggah.', 'mimes' => 'Foto harus berformat jpg atau png.',
                'max' => 'Ukuran foto maksimal 5 MB.'],
        );
        $pesanan = $this->milik($request, $id);

        if (in_array($pesanan->status_pesanan, [Pesanan::SELESAI, Pesanan::DIBATALKAN], true)) {
            return response()->json([
                'message' => 'Pesanan sudah berakhir, foto tidak bisa ditambahkan.',
                'kode' => 'pesanan_berakhir',
            ], 409);
        }
        if ($pesanan->fotoBukti()->where('tahap', 'kondisi')->count() >= self::MAKS_FOTO_KONDISI) {
            return response()->json([
                'message' => 'Maksimal '.self::MAKS_FOTO_KONDISI.' foto kondisi AC.',
                'kode' => 'foto_kondisi_penuh',
            ], 422);
        }

        $pesanan->fotoBukti()->create([
            'tahap' => 'kondisi',
            'path_foto' => $request->file('foto')
                ->store('bukti-pengerjaan/'.$pesanan->id_pesanan, FotoBuktiPengerjaan::DISK),
        ]);

        return new PesananResource($pesanan->refresh()->load(self::RELASI));
    }

    private function milik(Request $request, int $id): Pesanan
    {
        return Pesanan::query()
            ->where('id_pelanggan', $request->user()->id_pengguna)
            ->whereKey($id)
            ->firstOrFail();
    }
}
