<x-mail::message>
# Halo, {{ $nama }}

Kami menerima permintaan untuk mengatur ulang kata sandi akun ACare Anda. Masukkan kode berikut di aplikasi:

<x-mail::panel>
<div style="font-size: 28px; font-weight: bold; letter-spacing: 6px; text-align: center;">{{ $kode }}</div>
</x-mail::panel>

Kode berlaku {{ $berlakuMenit }} menit. Jangan berikan kode ini kepada siapa pun, termasuk pihak yang mengaku dari ACare.

Bila Anda tidak meminta atur ulang kata sandi, abaikan email ini; kata sandi Anda tidak berubah.

Terima kasih,<br>
{{ config('app.name') }}
</x-mail::message>
