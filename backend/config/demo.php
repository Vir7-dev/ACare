<?php

return [

    /*
    | Mode demo: pelanggan bisa menekan "Simulasikan Pembayaran" sehingga
    | alur pesanan bisa dicoba tanpa uang sungguhan. Selalu mati bila kunci
    | Xendit yang dipakai adalah kunci Live (lihat App\Support\ModeDemo).
    */
    'aktif' => (bool) env('MODE_DEMO', in_array(env('APP_ENV'), ['local', 'testing'], true)),

    /*
    | Kata sandi awal akun contoh (php artisan db:seed) di server selain
    | local. Bila kosong, dibuatkan acak dan ditampilkan sekali di terminal.
    | Repo ini publik: jangan pernah menulis kata sandi asli di sini.
    */
    'sandi_admin' => env('DEMO_SANDI_ADMIN'),
    'sandi_akun' => env('DEMO_SANDI_AKUN'),

];
