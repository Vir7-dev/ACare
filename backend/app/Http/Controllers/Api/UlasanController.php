<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\PesananResource;
use App\Models\Pesanan;
use App\Services\Pemberitahu;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** Rating dan ulasan pelanggan untuk pesanan yang sudah selesai (satu kali). */
class UlasanController extends Controller
{
    public function __construct(private Pemberitahu $pemberitahu) {}

    public function store(Request $request, int $id): JsonResponse|PesananResource
    {
        $data = $request->validate([
            'rating' => ['required', 'integer', 'between:1,5'],
            'ulasan' => ['nullable', 'string', 'max:500'],
            'tag' => ['nullable', 'array', 'max:6'],
            'tag.*' => ['string', 'max:50'],
        ], [
            'rating.required' => 'Pilih rating 1 sampai 5.',
            'rating.between' => 'Rating harus 1 sampai 5.',
            'ulasan.max' => 'Ulasan maksimal 500 karakter.',
        ]);

        $pesanan = Pesanan::query()->where('id_pelanggan', $request->user()->id_pengguna)
            ->whereKey($id)->firstOrFail();

        if ($pesanan->status_pesanan !== Pesanan::SELESAI) {
            return response()->json([
                'message' => 'Ulasan bisa diberikan setelah pesanan selesai.',
                'kode' => 'pesanan_belum_selesai',
            ], 409);
        }
        if ($pesanan->ratingUlasan()->exists()) {
            return response()->json([
                'message' => 'Kamu sudah memberi ulasan untuk pesanan ini.',
                'kode' => 'sudah_diulas',
            ], 409);
        }

        $ulasan = trim((string) ($data['ulasan'] ?? ''));
        $pesanan->ratingUlasan()->create([
            'rating' => $data['rating'],
            'ulasan' => $ulasan === '' ? null : $ulasan,
            'tag' => array_values(array_unique(array_filter(array_map('trim', $data['tag'] ?? [])))),
        ]);

        if ($pesanan->id_teknisi) {
            $this->pemberitahu->kirim(
                (int) $pesanan->id_teknisi, 'ulasan_baru', 'Ulasan baru '.str_repeat('★', (int) $data['rating']),
                $ulasan !== '' ? '"'.mb_strimwidth($ulasan, 0, 100, '…').'"' : 'Pelanggan memberi rating untuk pesanan '.$pesanan->kode.'.',
                $pesanan,
            );
        }

        return new PesananResource($pesanan->refresh()->load(PesananController::RELASI));
    }
}
