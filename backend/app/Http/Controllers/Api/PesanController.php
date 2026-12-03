<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Pesan;
use App\Models\Pesanan;
use App\Services\Pemberitahu;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

/**
 * Chat pelanggan ↔ teknisi dalam satu pesanan. Hanya pelanggan pemilik dan
 * teknisi pesanan itu yang bisa membaca; pesan baru hanya bisa dikirim
 * selama pesanan berjalan (teknisi menuju lokasi sampai menunggu
 * pelunasan). Aplikasi memeriksa pesan baru secara berkala (`setelah`).
 */
class PesanController extends Controller
{
    /** Status pesanan yang masih bisa menerima pesan baru. */
    public const STATUS_BISA_CHAT = [
        Pesanan::TERJADWAL, Pesanan::MENUJU_LOKASI, Pesanan::TIBA, Pesanan::PENGECEKAN_AWAL,
        Pesanan::MENUNGGU_PERSETUJUAN_BIAYA, Pesanan::DIKERJAKAN,
        Pesanan::MENUNGGU_PEMBAYARAN,
    ];

    public function __construct(private Pemberitahu $pemberitahu) {}

    /**
     * Daftar pesan, terlama dulu. `setelah` = id pesan terakhir yang sudah
     * dimiliki aplikasi (hanya pesan yang lebih baru dikirim). Pesan dari
     * lawan bicara ditandai dibaca.
     */
    public function index(Request $request, int $id): JsonResponse
    {
        $request->validate(['setelah' => ['nullable', 'integer', 'min:0']]);
        $pesanan = $this->peserta($request, $id);
        $saya = (int) $request->user()->id_pengguna;

        $daftar = $pesanan->pesan()
            ->when($request->integer('setelah') > 0, fn ($q) => $q->where('id_pesan', '>', $request->integer('setelah')))
            ->orderBy('id_pesan')
            ->limit(200)
            ->get();

        $pesanan->pesan()->where('id_pengirim', '!=', $saya)->where('status_dibaca', false)
            ->update(['status_dibaca' => true]);

        return response()->json([
            'data' => $daftar->map(fn (Pesan $p) => $this->json($p, $saya))->values(),
            'bisa_kirim' => in_array($pesanan->status_pesanan, self::STATUS_BISA_CHAT, true),
        ]);
    }

    public function store(Request $request, int $id): JsonResponse
    {
        $data = $request->validate(
            ['isi' => ['required', 'string', 'max:1000']],
            ['required' => 'Pesan tidak boleh kosong.', 'max' => 'Pesan maksimal 1000 karakter.'],
        );
        $isi = trim($data['isi']);
        if ($isi === '') {
            return response()->json([
                'message' => 'Pesan tidak boleh kosong.',
                'errors' => ['isi' => ['Pesan tidak boleh kosong.']],
            ], 422);
        }

        $pesanan = $this->peserta($request, $id);
        if (! in_array($pesanan->status_pesanan, self::STATUS_BISA_CHAT, true)) {
            return response()->json([
                'message' => 'Chat hanya bisa dipakai selama pesanan berjalan.',
                'kode' => 'chat_ditutup',
            ], 409);
        }

        $pengirim = $request->user();
        $pesan = $pesanan->pesan()->create([
            'id_pengirim' => $pengirim->id_pengguna,
            'tipe_pesan' => 'teks',
            'isi' => $isi,
        ]);

        $penerima = (int) $pesanan->id_pelanggan === (int) $pengirim->id_pengguna
            ? (int) $pesanan->id_teknisi
            : (int) $pesanan->id_pelanggan;
        $this->pemberitahu->kirim(
            $penerima, 'pesan', 'Pesan dari '.$pengirim->nama, Str::limit($isi, 100), $pesanan,
        );

        return response()->json(['data' => $this->json($pesan, (int) $pengirim->id_pengguna)], 201);
    }

    /** Pesanan yang boleh diakses: pelanggan pemilik atau teknisinya. */
    private function peserta(Request $request, int $id): Pesanan
    {
        $saya = $request->user()->id_pengguna;

        return Pesanan::query()->whereKey($id)
            ->where(fn ($q) => $q->where('id_pelanggan', $saya)->orWhere('id_teknisi', $saya))
            ->firstOrFail();
    }

    /** @return array<string, mixed> */
    private function json(Pesan $p, int $saya): array
    {
        return [
            'id' => $p->id_pesan,
            'isi' => $p->isi,
            'dari_saya' => (int) $p->id_pengirim === $saya,
            'dibaca' => $p->status_dibaca,
            'dibuat_pada' => $p->dibuat_pada?->toIso8601String(),
        ];
    }
}
