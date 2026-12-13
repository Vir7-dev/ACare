<?php

namespace App\Services;

use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Rute jalan dari posisi teknisi ke alamat pelanggan lewat OSRM
 * (Open Source Routing Machine). Bawaan memakai server demo publik
 * `router.project-osrm.org` (tanpa kunci API, untuk pengembangan;
 * dibatasi ±1 permintaan/detik), bisa diganti server OSRM sendiri lewat
 * `RUTE_OSRM_URL`.
 *
 * Hasil disimpan sementara per pasangan titik (dibulatkan ±11 m) supaya
 * pemeriksaan berkala aplikasi tidak memanggil OSRM berulang. Bila OSRM
 * gagal, hasilnya `null` dan aplikasi memakai garis lurus.
 */
class Rute
{
    /** Lama hasil rute disimpan (detik). */
    public const SIMPAN_DETIK = 120;

    /**
     * Rute dari titik asal ke tujuan; `titik` = [lat, lng] sepanjang jalan.
     *
     * @return array{jarak_meter: int, durasi_detik: int, titik: list<array{0: float, 1: float}>}|null
     */
    public function hitung(float $latAsal, float $lngAsal, float $latTujuan, float $lngTujuan): ?array
    {
        if (! config('services.rute.aktif')) {
            return null;
        }

        $kunci = 'rute:'.implode(',', array_map(
            fn (float $v) => number_format($v, 4, '.', ''),
            [$latAsal, $lngAsal, $latTujuan, $lngTujuan],
        ));

        // Hasil gagal juga disimpan sebentar, supaya OSRM yang sedang
        // bermasalah tidak dipanggil tiap 3 detik.
        $hasil = Cache::remember($kunci, self::SIMPAN_DETIK, fn () => $this->minta(
            $latAsal, $lngAsal, $latTujuan, $lngTujuan,
        ) ?? false);

        return $hasil ?: null;
    }

    /** @return array{jarak_meter: int, durasi_detik: int, titik: list<array{0: float, 1: float}>}|null */
    private function minta(float $latAsal, float $lngAsal, float $latTujuan, float $lngTujuan): ?array
    {
        $url = rtrim((string) config('services.rute.osrm_url'), '/')
            ."/route/v1/driving/{$lngAsal},{$latAsal};{$lngTujuan},{$latTujuan}";

        try {
            $res = Http::timeout(4)
                ->withHeaders(['User-Agent' => 'ACare/1.0'])
                ->get($url, ['overview' => 'simplified', 'geometries' => 'geojson']);
        } catch (Throwable $e) {
            Log::warning('Rute OSRM gagal dihubungi: '.$e->getMessage());

            return null;
        }

        $rute = $res->json('routes.0');
        if (! $res->ok() || $res->json('code') !== 'Ok' || ! is_array($rute)) {
            Log::warning('Rute OSRM tidak ditemukan', ['status' => $res->status(), 'code' => $res->json('code')]);

            return null;
        }

        // GeoJSON memakai urutan [lng, lat]; aplikasi memakai [lat, lng].
        $titik = array_map(
            fn (array $k) => [round((float) $k[1], 6), round((float) $k[0], 6)],
            $rute['geometry']['coordinates'] ?? [],
        );

        return [
            'jarak_meter' => (int) round((float) ($rute['distance'] ?? 0)),
            'durasi_detik' => (int) round((float) ($rute['duration'] ?? 0)),
            'titik' => array_values($titik),
        ];
    }
}
