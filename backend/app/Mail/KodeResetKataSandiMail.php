<?php

namespace App\Mail;

use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;

/** Email berisi kode 6 digit untuk mengatur ulang kata sandi. */
class KodeResetKataSandiMail extends Mailable
{
    public function __construct(
        public string $nama,
        public string $kode,
        public int $berlakuMenit = 15,
    ) {}

    public function envelope(): Envelope
    {
        return new Envelope(subject: 'Kode atur ulang kata sandi ACare');
    }

    public function content(): Content
    {
        return new Content(markdown: 'emails.kode-reset');
    }
}
