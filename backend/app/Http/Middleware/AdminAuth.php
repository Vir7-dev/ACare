<?php

namespace App\Http\Middleware;

use App\Models\Pengguna;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class AdminAuth
{
    public function handle(Request $request, Closure $next): Response
    {
        // Diperiksa ke database setiap permintaan: admin yang diblokir atau
        // diganti perannya langsung kehilangan akses, tanpa menunggu sesi habis.
        $admin = $request->session()->get('admin_logged_in')
            ? Pengguna::query()->find($request->session()->get('admin_id'))
            : null;

        if (! $admin || $admin->role !== Pengguna::ROLE_ADMIN || ! $admin->isAktif()) {
            if ($request->session()->has('admin_logged_in')) {
                $request->session()->invalidate();
                $request->session()->regenerateToken();
            }
            if ($request->expectsJson()) {
                return response()->json(['pesan' => 'Sesi berakhir. Silakan login kembali.'], 401);
            }

            return redirect()->route('admin.login');
        }

        return $next($request);
    }
}
