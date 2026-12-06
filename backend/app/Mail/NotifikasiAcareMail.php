<?php

namespace App\Mail;

use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;

class NotifikasiAcareMail extends Mailable
{
    public function __construct(
        public string $nama,
        public string $pesan,
    ) {}

    public function envelope(): Envelope
    {
        return new Envelope(subject: 'Notifikasi ACare');
    }

    public function content(): Content
    {
        return new Content(markdown: 'emails.notifikasi');
    }
}
