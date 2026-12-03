<?php

namespace App\Console\Commands;

use App\Mail\NotifikasiAcareMail;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Mail;

class KirimEmailTes extends Command
{
    protected $signature = 'mail:tes {email}';

    protected $description = 'Kirim email tes untuk memeriksa konfigurasi SMTP';

    public function handle()
    {
        Mail::to($this->argument('email'))
            ->send(new NotifikasiAcareMail('Tester', 'Konfigurasi SMTP ACare berhasil.'));

        $this->info('Email tes terkirim ke ' . $this->argument('email'));
    }
}