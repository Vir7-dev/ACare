<?php

namespace Tests;

use App\Models\Pengguna;
use Illuminate\Foundation\Testing\TestCase as BaseTestCase;

abstract class TestCase extends BaseTestCase
{
    /**
     * Masuk ke panel Admin (session yang sama dengan AuthController Admin).
     * Butuh database uji (RefreshDatabase).
     */
    protected function masukSebagaiAdmin(): Pengguna
    {
        $admin = Pengguna::query()->firstOrCreate(
            ['email' => 'admin-uji@acare.id'],
            [
                'nama' => 'Admin Uji', 'no_telepon' => '089999999999',
                'kata_sandi' => 'rahasia123', 'role' => Pengguna::ROLE_ADMIN,
            ],
        );
        $this->withSession([
            'admin_logged_in' => true,
            'admin_id' => $admin->id_pengguna,
            'admin_name' => $admin->nama,
            'admin_email' => $admin->email,
            'admin_role' => $admin->role,
            'login_time' => now()->format('d M Y, H:i'),
        ]);

        return $admin;
    }
}
