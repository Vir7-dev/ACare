<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Mail\KodeResetKataSandiMail;
use App\Models\Pengguna;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Validation\ValidationException;
use Throwable;

/**
 * Lupa kata sandi lewat kode 6 digit di email.
 *
 * Kode disimpan sebagai hash di tabel bawaan Laravel `password_reset_tokens`
 * (email, token, created_at); satu kode per email, kode baru menggantikan
 * yang lama. Hitungan salah kode disimpan di cache.
 *
 * 1. POST /lupa-kata-sandi {email}: jawaban selalu sama walau email tidak
 *    terdaftar (tidak bisa dipakai menebak email orang lain). Satu
 *    permintaan per email tiap 60 detik.
 * 2. POST /lupa-kata-sandi/atur-ulang {email, kode, kata_sandi,
 *    kata_sandi_confirmation}: kode berlaku 15 menit, maks. 5 kali salah.
 *    Berhasil → semua token akun dicabut (semua perangkat keluar).
 */
class LupaKataSandiController extends Controller
{
    /** Lama kode berlaku. */
    public const BERLAKU_MENIT = 15;

    /** Salah kode sebanyak ini → kode hangus, harus minta kode baru. */
    public const MAKS_PERCOBAAN = 5;

    private const TABEL = 'password_reset_tokens';

    private const PESAN_KODE_SALAH = 'Kode verifikasi salah atau sudah kedaluwarsa.';

    public function minta(Request $request): JsonResponse
    {
        $data = $request->validate(
            ['email' => ['required', 'string', 'email', 'max:150']],
            ['email.required' => 'Email wajib diisi.', 'email.email' => 'Format email tidak valid.'],
        );
        $email = strtolower(trim($data['email']));

        $kunci = 'lupa-sandi:'.$email;
        if (RateLimiter::tooManyAttempts($kunci, 1)) {
            $detik = RateLimiter::availableIn($kunci);

            return response()->json([
                'message' => "Tunggu {$detik} detik sebelum meminta kode lagi.",
                'kode' => 'terlalu_banyak_percobaan',
            ], 429);
        }
        RateLimiter::hit($kunci, 60);

        $pengguna = Pengguna::query()->where('email', $email)->first();
        if ($pengguna && $pengguna->status_akun === 'aktif' && $pengguna->role !== Pengguna::ROLE_ADMIN) {
            $kode = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);
            DB::table(self::TABEL)->updateOrInsert(
                ['email' => $email],
                ['token' => Hash::make($kode), 'created_at' => now()],
            );
            Cache::forget(self::kunciPercobaan($email));

            try {
                Mail::to($pengguna->email)->send(new KodeResetKataSandiMail($pengguna->nama, $kode, self::BERLAKU_MENIT));
            } catch (Throwable $e) {
                // Jangan bocorkan apakah email terdaftar; catat untuk Admin.
                Log::error('Email kode reset gagal dikirim', [
                    'id_pengguna' => $pengguna->id_pengguna,
                    'galat' => $e->getMessage(),
                ]);

                return response()->json([
                    'message' => 'Email belum bisa dikirim. Coba lagi beberapa saat lagi.',
                    'kode' => 'email_gagal',
                ], 503);
            }
        }

        return response()->json([
            'message' => 'Bila email terdaftar, kode verifikasi sudah dikirim. Kode berlaku '.self::BERLAKU_MENIT.' menit.',
        ]);
    }

    public function aturUlang(Request $request): JsonResponse
    {
        $data = $request->validate([
            'email' => ['required', 'string', 'email', 'max:150'],
            'kode' => ['required', 'digits:6'],
            'kata_sandi' => ['required', 'string', 'min:8', 'max:100', 'confirmed'],
        ], [
            'email.required' => 'Email wajib diisi.',
            'email.email' => 'Format email tidak valid.',
            'kode.required' => 'Kode verifikasi wajib diisi.',
            'kode.digits' => 'Kode verifikasi terdiri dari 6 angka.',
            'kata_sandi.required' => 'Kata sandi baru wajib diisi.',
            'kata_sandi.min' => 'Kata sandi minimal 8 karakter.',
            'kata_sandi.max' => 'Kata sandi maksimal 100 karakter.',
            'kata_sandi.confirmed' => 'Konfirmasi kata sandi tidak sama.',
        ]);

        $email = strtolower(trim($data['email']));
        $pengguna = Pengguna::query()->where('email', $email)->first();
        $reset = DB::table(self::TABEL)->where('email', $email)->first();

        $kedaluwarsa = $reset === null
            || Carbon::parse($reset->created_at)->addMinutes(self::BERLAKU_MENIT)->isPast();
        if (! $pengguna || $kedaluwarsa) {
            $this->hapusKode($email);
            $this->tolakKode(self::PESAN_KODE_SALAH);
        }

        if (! Hash::check($data['kode'], $reset->token)) {
            $salah = Cache::increment(self::kunciPercobaan($email));
            if ($salah >= self::MAKS_PERCOBAAN) {
                $this->hapusKode($email);
                $this->tolakKode('Terlalu banyak percobaan. Minta kode baru.');
            }
            $this->tolakKode(self::PESAN_KODE_SALAH);
        }

        DB::transaction(function () use ($pengguna, $email, $data) {
            $pengguna->update(['kata_sandi' => $data['kata_sandi']]);
            $pengguna->tokens()->delete();
            $this->hapusKode($email);
        });

        return response()->json(['message' => 'Kata sandi berhasil diatur ulang. Silakan masuk.']);
    }

    private static function kunciPercobaan(string $email): string
    {
        return 'lupa-sandi-salah:'.$email;
    }

    private function hapusKode(string $email): void
    {
        DB::table(self::TABEL)->where('email', $email)->delete();
        Cache::forget(self::kunciPercobaan($email));
    }

    private function tolakKode(string $pesan): never
    {
        throw ValidationException::withMessages(['kode' => $pesan]);
    }
}
