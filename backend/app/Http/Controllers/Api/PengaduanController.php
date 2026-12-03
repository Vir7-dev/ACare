<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Pengaduan;
use App\Models\Pesanan;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** Pengaduan dari aplikasi (pelanggan/teknisi), ditangani Admin. */
class PengaduanController extends Controller
{
    public const MAKS_BUKTI = 3;

    public const LABEL_STATUS = [
        'diajukan' => 'Menunggu ditinjau',
        'diproses' => 'Sedang diproses',
        'selesai' => 'Selesai',
    ];

    /** Riwayat pengaduan milik pengguna ini, terbaru dulu. */
    public function index(Request $request): JsonResponse
    {
        $daftar = Pengaduan::query()->where('id_pelapor', $request->user()->id_pengguna)
            ->latest('id_pengaduan')->limit(50)->get();

        return response()->json(['data' => $daftar->map(fn (Pengaduan $p) => $this->json($p))->values()]);
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'jenis_pengaduan' => ['required', 'string', 'max:50'],
            'deskripsi' => ['required', 'string', 'max:1000'],
            'id_pesanan' => ['nullable', 'integer'],
            'bukti' => ['nullable', 'array', 'max:'.self::MAKS_BUKTI],
            'bukti.*' => ['file', 'mimes:jpg,jpeg,png', 'max:5120'],
        ], [
            'jenis_pengaduan.required' => 'Pilih jenis masalah.',
            'deskripsi.required' => 'Ceritakan kronologi kendala.',
            'deskripsi.max' => 'Kronologi maksimal 1000 karakter.',
            'bukti.max' => 'Maksimal '.self::MAKS_BUKTI.' foto bukti.',
            'bukti.*.mimes' => 'Foto bukti harus jpg atau png.',
            'bukti.*.max' => 'Ukuran foto bukti maksimal 5 MB.',
        ]);
        $saya = $request->user()->id_pengguna;

        $idPesanan = $data['id_pesanan'] ?? null;
        if ($idPesanan !== null) {
            // Hanya pesanan milik pelapor (sebagai pelanggan atau teknisinya).
            $milik = Pesanan::query()->whereKey($idPesanan)
                ->where(fn ($q) => $q->where('id_pelanggan', $saya)->orWhere('id_teknisi', $saya))
                ->exists();
            if (! $milik) {
                return response()->json([
                    'message' => 'Pesanan tidak ditemukan.',
                    'errors' => ['id_pesanan' => ['Pesanan tidak ditemukan.']],
                ], 422);
            }
        }

        $deskripsi = trim($data['deskripsi']);
        if ($deskripsi === '') {
            return response()->json([
                'message' => 'Ceritakan kronologi kendala.',
                'errors' => ['deskripsi' => ['Ceritakan kronologi kendala.']],
            ], 422);
        }

        $bukti = [];
        foreach ($request->file('bukti', []) as $foto) {
            $bukti[] = $foto->store('pengaduan/'.$saya, 'local');
        }

        $pengaduan = Pengaduan::create([
            'id_pelapor' => $saya,
            'id_pesanan' => $idPesanan,
            'jenis_pengaduan' => trim($data['jenis_pengaduan']),
            'deskripsi' => $deskripsi,
            'bukti' => $bukti ?: null,
        ]);

        return response()->json(['data' => $this->json($pengaduan->refresh())], 201);
    }

    /** @return array<string, mixed> */
    private function json(Pengaduan $p): array
    {
        return [
            'id' => $p->id_pengaduan,
            'kode' => 'ADU-'.str_pad((string) $p->id_pengaduan, 6, '0', STR_PAD_LEFT),
            'id_pesanan' => $p->id_pesanan,
            'jenis' => $p->jenis_pengaduan,
            'deskripsi' => $p->deskripsi,
            'jumlah_bukti' => count($p->bukti ?? []),
            'status' => $p->status_pengaduan,
            'label_status' => self::LABEL_STATUS[$p->status_pengaduan] ?? $p->status_pengaduan,
            'tanggapan_admin' => $p->tanggapan_admin,
            'dibuat_pada' => $p->dibuat_pada?->toIso8601String(),
        ];
    }
}
