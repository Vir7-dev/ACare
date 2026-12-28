<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\PesananResource;
use App\Models\Pembayaran;
use App\Models\PengajuanDana;
use App\Models\Pesanan;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * Pengajuan refund pelanggan untuk pesanan yang sudah berakhir dan punya
 * dana tertahan: pesanan batal, tagihan terbayar dua kali, atau biaya
 * perbaikan yang dibayar setelah batas waktunya.
 * Diproses manual oleh Admin (halaman Pencairan & Refund); setelah
 * "Selesai Ditransfer" pembayaran berubah menjadi `dikembalikan`.
 */
class RefundController extends Controller
{
    public function store(Request $request, int $id): JsonResponse|PesananResource
    {
        $data = $request->validate([
            'nama_bank' => ['required', 'string', 'max:50'],
            'no_rekening' => ['required', 'regex:/^[0-9]{5,30}$/'],
            'atas_nama' => ['required', 'string', 'max:100'],
            'alasan' => ['nullable', 'string', 'max:500'],
        ], [
            'nama_bank.required' => 'Pilih bank atau e-wallet tujuan.',
            'no_rekening.required' => 'Nomor rekening/e-wallet wajib diisi.',
            'no_rekening.regex' => 'Nomor rekening/e-wallet hanya angka, 5 sampai 30 digit.',
            'atas_nama.required' => 'Nama pemilik rekening wajib diisi.',
        ]);

        return DB::transaction(function () use ($request, $id, $data) {
            $pesanan = Pesanan::query()->where('id_pelanggan', $request->user()->id_pengguna)
                ->whereKey($id)->lockForUpdate()->firstOrFail();

            $tertahan = $pesanan->pembayaran()->where('status_pembayaran', Pembayaran::TERTAHAN)->sum('jumlah_bayar');
            if (! in_array($pesanan->status_pesanan, [Pesanan::DIBATALKAN, Pesanan::SELESAI], true) || $tertahan <= 0) {
                return response()->json([
                    'message' => 'Refund hanya untuk pesanan yang sudah berakhir dan dananya tertahan.',
                    'kode' => 'tidak_bisa_refund',
                ], 409);
            }
            // Refund yang sudah ditransfer tidak menghalangi: dana yang masih
            // tertahan setelahnya berasal dari pembayaran yang datang belakangan.
            if ($pesanan->refund()->whereNotIn('status', ['ditolak', 'selesai_ditransfer'])->exists()) {
                return response()->json([
                    'message' => 'Refund untuk pesanan ini sudah diajukan.',
                    'kode' => 'refund_sudah_diajukan',
                ], 409);
            }

            PengajuanDana::create([
                'jenis' => PengajuanDana::REFUND,
                'id_pemohon' => $pesanan->id_pelanggan,
                'id_pesanan' => $pesanan->id_pesanan,
                'nominal' => $tertahan,
                'nama_bank' => trim($data['nama_bank']),
                'no_rekening' => $data['no_rekening'],
                'atas_nama' => trim($data['atas_nama']),
                'alasan' => trim((string) ($data['alasan'] ?? ''))
                    ?: ($pesanan->alasan_pembatalan ?? 'Kelebihan pembayaran'),
            ]);

            return new PesananResource($pesanan->refresh()->load(PesananController::RELASI));
        });
    }
}
