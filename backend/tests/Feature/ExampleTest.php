<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class ExampleTest extends TestCase
{
    use RefreshDatabase;

    public function test_halaman_login_admin_bisa_dibuka(): void
    {
        $this->get(route('admin.login'))->assertOk();
    }

    public function test_beranda_admin_mengarahkan_ke_login_bila_belum_masuk(): void
    {
        $this->get('/')->assertRedirect(route('admin.login'));
    }

    public function test_beranda_admin_terbuka_setelah_masuk(): void
    {
        $this->masukSebagaiAdmin();

        $this->get('/')->assertOk();
    }
}
