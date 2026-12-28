<?php

namespace App\Console\Commands;

use App\Mail\NotifikasiAcareMail;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\Validator;
use Throwable;

/**
 * Kirim satu email tes untuk memeriksa konfigurasi email (.env MAIL_*).
 * Lokal tanpa server SMTP: jalankan dengan MAIL_MAILER=log, email ditulis
 * ke storage/logs/laravel.log.
 */
class KirimEmailTes extends Command
{
    protected $signature = 'mail:tes {email : Alamat tujuan email tes}';

    protected $description = 'Kirim email tes untuk memeriksa konfigurasi SMTP';

    public function handle(): int
    {
        $email = (string) $this->argument('email');

        if (Validator::make(['email' => $email], ['email' => ['required', 'email']])->fails()) {
            $this->error("Alamat email tidak valid: {$email}");

            return self::FAILURE;
        }

        try {
            Mail::to($email)->send(new NotifikasiAcareMail('Tester', 'Konfigurasi SMTP ACare berhasil.'));
        } catch (Throwable $e) {
            $this->error('Email gagal dikirim (mailer: '.config('mail.default').'): '.$e->getMessage());
            $this->line(config('mail.default') === 'brevo'
                ? 'Periksa BREVO_API_KEY dan MAIL_FROM_ADDRESS (harus pengirim yang sudah diverifikasi di Brevo).'
                : 'Periksa MAIL_HOST, MAIL_PORT, MAIL_USERNAME, dan MAIL_PASSWORD di .env.');

            return self::FAILURE;
        }

        $this->info("Email tes terkirim ke {$email} (mailer: ".config('mail.default').').');

        return self::SUCCESS;
    }
}
