<?php

namespace Tests\Feature;

use App\Http\Controllers\Admin\AuthController;
use App\Models\Pengguna;
use App\Models\Teknisi;
use App\Providers\AppServiceProvider;
use Database\Seeders\PenggunaSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Middleware\TrustProxies;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

/** Keamanan login panel Admin dan akun contoh. */
class MasukAdminTest extends TestCase
{
    use RefreshDatabase;

    private Pengguna $admin;

    protected function setUp(): void
    {
        parent::setUp();
        $this->admin = Pengguna::create([
            'nama' => 'Admin', 'email' => 'bos@contoh.id', 'no_telepon' => '081111111111',
            'kata_sandi' => 'rahasia123', 'role' => Pengguna::ROLE_ADMIN,
        ]);
    }

    private function masuk(string $sandi, string $email = 'bos@contoh.id', array $server = [])
    {
        return $this->withServerVariables($server)
            ->post(route('admin.login.submit'), ['email' => $email, 'password' => $sandi]);
    }

    public function test_percobaan_salah_dikunci_lalu_terbuka_lagi(): void
    {
        for ($i = 0; $i < AuthController::MAKS_PERCOBAAN; $i++) {
            $this->masuk('salah')->assertSessionHasErrors(['email' => 'Email atau kata sandi salah.']);
        }

        // Kata sandi benar pun ditolak selama terkunci, huruf besar tidak mengelabui.
        $this->masuk('rahasia123', 'BOS@contoh.id')
            ->assertSessionHasErrors(['email' => 'Terlalu banyak percobaan masuk. Coba lagi dalam 5 menit.']);
        $this->get(route('admin.dashboard'))->assertRedirect(route('admin.login'));

        $this->travel(AuthController::DETIK_KUNCI + 1)->seconds();
        $this->masuk('rahasia123')->assertRedirect(route('admin.dashboard'));
        $this->get(route('admin.dashboard'))->assertOk();
    }

    public function test_banyak_email_dari_satu_ip_ikut_dikunci(): void
    {
        for ($i = 0; $i < AuthController::MAKS_PERCOBAAN_IP; $i++) {
            $this->masuk('salah', "orang{$i}@contoh.id");
        }

        $this->masuk('rahasia123')->assertSessionHasErrors('email');
        $this->masuk('rahasia123', server: ['REMOTE_ADDR' => '10.9.8.7'])->assertRedirect(route('admin.dashboard'));
    }

    public function test_admin_yang_diblokir_atau_diturunkan_langsung_kehilangan_akses(): void
    {
        $this->masuk('rahasia123')->assertRedirect(route('admin.dashboard'));
        $this->get(route('admin.dashboard'))->assertOk();

        $this->admin->update(['status_akun' => 'diblokir']);
        $this->get(route('admin.dashboard'))->assertRedirect(route('admin.login'));
        $this->assertFalse(session()->has('admin_logged_in'));

        $this->admin->update(['status_akun' => 'aktif']);
        $this->masuk('rahasia123')->assertRedirect(route('admin.dashboard'));
        $this->admin->update(['role' => Pengguna::ROLE_PELANGGAN]);
        $this->postJson(route('admin.pencairan.status'), [])->assertUnauthorized();
    }

    public function test_ip_asli_dipakai_hanya_bila_proxy_dipercaya(): void
    {
        $ip = function () {
            $this->withHeaders(['X-Forwarded-For' => '203.0.113.9', 'X-Forwarded-Proto' => 'https'])->get('/admin/login');

            return [request()->ip(), request()->isSecure()];
        };
        $this->assertSame(['127.0.0.1', false], $ip());

        config(['app.proxy_tepercaya' => '*']);
        (new AppServiceProvider($this->app))->boot();
        try {
            $this->assertSame(['203.0.113.9', true], $ip());
        } finally {
            TrustProxies::flushState();
        }
    }

    public function test_seeder_di_server_tidak_memakai_kata_sandi_umum(): void
    {
        $this->app['env'] = 'production';
        config(['demo.sandi_admin' => 'sandi-khusus-admin', 'demo.sandi_akun' => null]);
        $seeder = ['--class' => PenggunaSeeder::class, '--force' => true];
        $this->artisan('db:seed', $seeder)
            ->expectsOutputToContain('teknisi@acare.id dibuat dengan kata sandi:')->assertSuccessful();

        $sandi = fn (string $email) => Pengguna::where('email', $email)->value('kata_sandi');
        $this->assertTrue(Hash::check('sandi-khusus-admin', $sandi('admin@acare.id')));
        $this->assertFalse(Hash::check('password', $sandi('teknisi@acare.id')));

        // Dijalankan ulang: kata sandi yang sudah ada tidak berubah.
        Teknisi::query()->update(['nama_bank' => 'BCA']);
        config(['demo.sandi_admin' => 'sandi-yang-lain']);
        $this->artisan('db:seed', $seeder)->assertSuccessful();
        $this->assertTrue(Hash::check('sandi-khusus-admin', $sandi('admin@acare.id')));
        $this->assertSame('BCA', Teknisi::query()->value('nama_bank'));
    }

    public function test_perintah_ganti_kata_sandi(): void
    {
        $this->admin->createToken('hp');
        $tanya = 'Kata sandi baru untuk Admin (admin), minimal 8 karakter';

        $this->artisan('akun:kata-sandi', ['email' => 'bos@contoh.id'])
            ->expectsQuestion($tanya, 'pendek')->assertFailed();
        $this->artisan('akun:kata-sandi', ['email' => 'bos@contoh.id'])
            ->expectsQuestion($tanya, 'sandibaru99')->expectsQuestion('Ulangi kata sandi baru', 'beda12345')->assertFailed();
        $this->artisan('akun:kata-sandi', ['email' => 'bos@contoh.id'])
            ->expectsQuestion($tanya, 'sandibaru99')->expectsQuestion('Ulangi kata sandi baru', 'sandibaru99')->assertSuccessful();

        $this->assertTrue(Hash::check('sandibaru99', $this->admin->refresh()->kata_sandi));
        $this->assertSame(0, $this->admin->tokens()->count());
        $this->artisan('akun:kata-sandi', ['email' => 'tidak@ada.id'])->assertFailed();
    }
}
