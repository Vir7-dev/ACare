<?php

namespace App\Jobs;

use App\Mail\NotifikasiAcareMail;
use App\Models\Pengguna;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Throwable;

/**
 * Kirim satu email pemberitahuan. Dijalankan setelah respons dikirim
 * (dispatchAfterResponse), jadi Admin tidak menunggu server SMTP dan tidak
 * butuh queue worker. Email yang gagal hanya dicatat di log.
 */
class KirimEmailNotifikasi
{
    use Dispatchable;

    public function __construct(
        public int $idPengguna,
        public string $subjek,
        public string $pesan,
    ) {}

    public function handle(): void
    {
        $pengguna = Pengguna::find($this->idPengguna);
        if (! $pengguna?->email) {
            return;
        }

        try {
            Mail::to($pengguna->email)->send(new NotifikasiAcareMail($pengguna->nama, $this->pesan, $this->subjek));
        } catch (Throwable $e) {
            Log::error('Email pemberitahuan gagal dikirim', [
                'id_pengguna' => $this->idPengguna,
                'subjek' => $this->subjek,
                'galat' => $e->getMessage(),
            ]);
        }
    }
}
