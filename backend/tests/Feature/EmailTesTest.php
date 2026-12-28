<?php

namespace Tests\Feature;

use App\Mail\NotifikasiAcareMail;
use Illuminate\Support\Facades\Mail;
use Tests\TestCase;

class EmailTesTest extends TestCase
{
    public function test_mail_tes_mengirim_email_notifikasi(): void
    {
        Mail::fake();

        $this->artisan('mail:tes', ['email' => 'tes@example.com'])
            ->expectsOutputToContain('Email tes terkirim ke tes@example.com')
            ->assertSuccessful();

        Mail::assertSent(NotifikasiAcareMail::class, fn (NotifikasiAcareMail $m) => $m->hasTo('tes@example.com')
            && $m->nama === 'Tester');
    }

    public function test_mail_tes_menolak_alamat_tidak_valid(): void
    {
        Mail::fake();

        $this->artisan('mail:tes', ['email' => 'bukan-email'])
            ->expectsOutputToContain('Alamat email tidak valid')
            ->assertFailed();

        Mail::assertNothingSent();
    }

    public function test_email_lewat_brevo_dikirim_dengan_https(): void
    {
        config(['services.brevo.key' => 'kunci-tiruan', 'mail.default' => 'brevo']);

        $this->assertSame('brevo+api://api.brevo.com', (string) Mail::mailer('brevo')->getSymfonyTransport());
    }

    public function test_isi_email_memuat_nama_dan_pesan(): void
    {
        $html = (new NotifikasiAcareMail('Dina', 'Kode verifikasi Anda 123456.'))->render();

        $this->assertStringContainsString('Halo, Dina', $html);
        $this->assertStringContainsString('Kode verifikasi Anda 123456.', $html);
    }
}
