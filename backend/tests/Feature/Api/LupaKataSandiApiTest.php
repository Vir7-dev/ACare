<?php

namespace Tests\Feature\Api;

use App\Mail\KodeResetKataSandiMail;
use App\Models\Pengguna;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\RateLimiter;
use Tests\TestCase;

class LupaKataSandiApiTest extends TestCase
{
    use RefreshDatabase;

    private Pengguna $pengguna;

    protected function setUp(): void
    {
        parent::setUp();
        Mail::fake();
        $this->pengguna = Pengguna::create([
            'nama' => 'Dina Safitri', 'email' => 'dina@contoh.id', 'no_telepon' => '081111111111',
            'kata_sandi' => 'rahasia123', 'role' => 'pelanggan',
        ]);
    }

    /** Minta kode lalu ambil kode asli dari email yang dikirim. */
    private function mintaKode(string $email = 'dina@contoh.id'): string
    {
        RateLimiter::clear('lupa-sandi:'.$email);
        $this->postJson('/api/lupa-kata-sandi', ['email' => $email])->assertOk();

        $kode = null;
        Mail::assertSent(KodeResetKataSandiMail::class, function (KodeResetKataSandiMail $m) use (&$kode) {
            $kode = $m->kode;

            return $m->hasTo('dina@contoh.id');
        });

        return $kode;
    }

    private function aturUlang(string $kode, array $ubah = [])
    {
        return $this->postJson('/api/lupa-kata-sandi/atur-ulang', [
            'email' => 'dina@contoh.id', 'kode' => $kode,
            'kata_sandi' => 'sandiBaru123', 'kata_sandi_confirmation' => 'sandiBaru123', ...$ubah,
        ]);
    }

    public function test_kode_dikirim_lewat_email_dan_disimpan_sebagai_hash(): void
    {
        $kode = $this->mintaKode(' DINA@contoh.id ');

        $this->assertMatchesRegularExpression('/^\d{6}$/', $kode);
        // Tabel bawaan Laravel: hanya hash kode yang disimpan.
        $reset = DB::table('password_reset_tokens')->where('email', 'dina@contoh.id')->first();
        $this->assertNotSame($kode, $reset->token);
        $this->assertTrue(Hash::check($kode, $reset->token));
        $this->assertLessThan(2, abs(Carbon::parse($reset->created_at)->diffInSeconds(now())));

        $html = (new KodeResetKataSandiMail('Dina', '123456'))->render();
        $this->assertStringContainsString('123456', $html);
    }

    public function test_jawaban_sama_walau_email_tidak_terdaftar(): void
    {
        $terdaftar = $this->postJson('/api/lupa-kata-sandi', ['email' => 'dina@contoh.id'])->assertOk()->json('message');
        $tidak = $this->postJson('/api/lupa-kata-sandi', ['email' => 'siapa@contoh.id'])->assertOk()->json('message');

        $this->assertSame($terdaftar, $tidak);
        Mail::assertSentCount(1);
    }

    public function test_akun_diblokir_tidak_dikirimi_kode(): void
    {
        $this->pengguna->update(['status_akun' => 'diblokir']);
        $this->postJson('/api/lupa-kata-sandi', ['email' => 'dina@contoh.id'])->assertOk();
        Mail::assertNothingSent();
    }

    public function test_minta_kode_dibatasi_sekali_per_menit(): void
    {
        $this->postJson('/api/lupa-kata-sandi', ['email' => 'dina@contoh.id'])->assertOk();
        $this->postJson('/api/lupa-kata-sandi', ['email' => 'dina@contoh.id'])
            ->assertStatus(429)->assertJsonPath('kode', 'terlalu_banyak_percobaan');
    }

    public function test_kode_benar_mengganti_kata_sandi_dan_mencabut_semua_token(): void
    {
        $this->pengguna->createToken('hp');
        $this->pengguna->createToken('tablet');
        $kode = $this->mintaKode();

        $this->aturUlang($kode)->assertOk();

        $this->assertTrue(Hash::check('sandiBaru123', $this->pengguna->refresh()->kata_sandi));
        $this->assertSame(0, $this->pengguna->tokens()->count());
        $this->assertSame(0, DB::table('password_reset_tokens')->count());
        // Kode tidak bisa dipakai dua kali.
        $this->aturUlang($kode)->assertStatus(422)->assertJsonValidationErrors(['kode']);

        $this->postJson('/api/masuk', ['email' => 'dina@contoh.id', 'kata_sandi' => 'sandiBaru123', 'peran' => 'pelanggan'])
            ->assertOk();
    }

    public function test_kode_kedaluwarsa_ditolak(): void
    {
        $kode = $this->mintaKode();
        $this->travel(16)->minutes();

        $this->aturUlang($kode)->assertStatus(422)
            ->assertJsonValidationErrors(['kode' => 'Kode verifikasi salah atau sudah kedaluwarsa.']);
        $this->assertTrue(Hash::check('rahasia123', $this->pengguna->refresh()->kata_sandi));
    }

    public function test_lima_kali_salah_kode_hangus(): void
    {
        $kode = $this->mintaKode();
        $salah = $kode === '000000' ? '111111' : '000000';

        for ($i = 1; $i <= 4; $i++) {
            $this->aturUlang($salah)->assertStatus(422)
                ->assertJsonValidationErrors(['kode' => 'Kode verifikasi salah atau sudah kedaluwarsa.']);
        }
        $this->aturUlang($salah)->assertStatus(422)
            ->assertJsonValidationErrors(['kode' => 'Terlalu banyak percobaan. Minta kode baru.']);

        // Kode yang benar pun sudah tidak berlaku.
        $this->aturUlang($kode)->assertStatus(422);
    }

    public function test_validasi_kata_sandi_baru(): void
    {
        $kode = $this->mintaKode();

        $this->aturUlang($kode, ['kata_sandi' => 'pendek', 'kata_sandi_confirmation' => 'pendek'])
            ->assertJsonValidationErrors(['kata_sandi' => 'Kata sandi minimal 8 karakter.']);
        $this->aturUlang($kode, ['kata_sandi_confirmation' => 'beda12345'])
            ->assertJsonValidationErrors(['kata_sandi' => 'Konfirmasi kata sandi tidak sama.']);
        $this->aturUlang('12ab', [])->assertJsonValidationErrors(['kode']);
    }
}
