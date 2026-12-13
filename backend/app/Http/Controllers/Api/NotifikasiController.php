<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Notifikasi;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * Kotak notifikasi aplikasi. Isinya dicatat `Pemberitahu` setiap kali
 * notifikasi dikirim (FCM), jadi riwayat tetap ada walau push terlewat.
 */
class NotifikasiController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $saya = $request->user()->id_pengguna;
        $daftar = Notifikasi::query()->where('id_penerima', $saya)
            ->latest('id_notifikasi')->limit(100)->get();

        return response()->json([
            'data' => $daftar->map(fn (Notifikasi $n) => [
                'id' => $n->id_notifikasi,
                'judul' => $n->judul,
                'isi' => $n->isi_notifikasi,
                'tipe' => $n->tipe_notifikasi,
                'id_pesanan' => $n->id_pesanan,
                'dibaca' => $n->status_dibaca,
                'dibuat_pada' => $n->dibuat_pada?->toIso8601String(),
            ])->values(),
            'belum_dibaca' => Notifikasi::query()->where('id_penerima', $saya)->where('status_dibaca', false)->count(),
        ]);
    }

    public function baca(Request $request, int $id): JsonResponse
    {
        Notifikasi::query()->where('id_penerima', $request->user()->id_pengguna)
            ->whereKey($id)->firstOrFail()->update(['status_dibaca' => true]);

        return response()->json(['message' => 'Notifikasi ditandai dibaca.']);
    }

    public function bacaSemua(Request $request): JsonResponse
    {
        Notifikasi::query()->where('id_penerima', $request->user()->id_pengguna)
            ->where('status_dibaca', false)->update(['status_dibaca' => true]);

        return response()->json(['message' => 'Semua notifikasi ditandai dibaca.']);
    }
}
