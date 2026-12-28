<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Pengguna;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Str;

class AuthController extends Controller
{
    /** Percobaan salah per email dan alamat IP sebelum dikunci sementara. */
    public const MAKS_PERCOBAAN = 5;

    /** Percobaan salah per alamat IP, untuk email apa pun. */
    public const MAKS_PERCOBAAN_IP = 20;

    /** Lama kunci (detik). */
    public const DETIK_KUNCI = 300;

    public function showLogin()
    {
        if (session('admin_logged_in')) {
            return redirect()->route('admin.dashboard');
        }

        return view('admin.auth.login');
    }

    public function login(Request $request)
    {
        $credentials = $request->validate([
            'email' => ['required', 'string'],
            'password' => ['required', 'string'],
        ], [
            'email.required' => 'Email wajib diisi.',
            'password.required' => 'Kata sandi wajib diisi.',
        ]);

        $loginInput = trim($credentials['email']);

        $kunci = 'admin-masuk:'.Str::lower($loginInput).'|'.$request->ip();
        $kunciIp = 'admin-masuk-ip:'.$request->ip();
        $terkunci = array_filter([
            RateLimiter::tooManyAttempts($kunci, self::MAKS_PERCOBAAN) ? $kunci : null,
            RateLimiter::tooManyAttempts($kunciIp, self::MAKS_PERCOBAAN_IP) ? $kunciIp : null,
        ]);
        if ($terkunci) {
            $menit = max(1, (int) ceil(max(array_map(RateLimiter::availableIn(...), $terkunci)) / 60));

            return back()->withErrors([
                'email' => "Terlalu banyak percobaan masuk. Coba lagi dalam {$menit} menit.",
            ])->withInput($request->only('email'));
        }

        // Cari pengguna berdasarkan email
        $pengguna = Pengguna::query()
            ->where('email', $loginInput)
            ->first();

        if (! $pengguna || ! Hash::check($credentials['password'], $pengguna->kata_sandi)) {
            RateLimiter::hit($kunci, self::DETIK_KUNCI);
            RateLimiter::hit($kunciIp, self::DETIK_KUNCI);

            return back()->withErrors([
                'email' => 'Email atau kata sandi salah.',
            ])->withInput($request->only('email'));
        }

        // Pastikan akun memiliki peran admin
        if ($pengguna->role !== Pengguna::ROLE_ADMIN) {
            return back()->withErrors([
                'email' => 'Akun ini tidak memiliki akses ke Portal Admin.',
            ])->withInput($request->only('email'));
        }

        // Pastikan status akun aktif
        if (! $pengguna->isAktif()) {
            return back()->withErrors([
                'email' => 'Akun admin tidak aktif. Hubungi administrator sistem.',
            ])->withInput($request->only('email'));
        }

        RateLimiter::clear($kunci);
        $request->session()->regenerate();

        session([
            'admin_logged_in' => true,
            'admin_id' => $pengguna->id_pengguna,
            'admin_name' => $pengguna->nama,
            'admin_email' => $pengguna->email,
            'admin_role' => $pengguna->role,
            'login_time' => now()->timezone('Asia/Jakarta')->format('d M Y, H:i'),
        ]);

        return redirect()
            ->route('admin.dashboard')
            ->with('success', 'Selamat datang kembali di ACare Admin Portal!');
    }

    public function logout(Request $request)
    {
        $request->session()->forget([
            'admin_logged_in',
            'admin_id',
            'admin_name',
            'admin_email',
            'admin_role',
            'login_time',
        ]);

        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return redirect()
            ->route('admin.login')
            ->with('info', 'Anda telah berhasil keluar dari Portal Admin ACare.');
    }
}
