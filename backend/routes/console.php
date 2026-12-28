<?php

use App\Models\Pesanan;
use App\Services\AlurPesanan;
use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

/*
| Batas waktu pesanan (bayar biaya awal 60 menit, tawaran 30 detik,
| persetujuan biaya 5 menit, pencarian 15 menit) juga diperiksa setiap ada permintaan API. Perintah ini
| cadangan untuk pesanan yang tidak sedang dibuka siapa pun.
*/
Artisan::command('pesanan:proses', function (AlurPesanan $alur) {
    $jumlah = 0;
    Pesanan::query()
        ->where(fn ($q) => $q
            // Mencari teknisi, termasuk yang biaya awalnya belum dibayar.
            ->whereIn('status_pesanan', [Pesanan::MENCARI_TEKNISI, Pesanan::MENUNGGU_PERSETUJUAN_BIAYA, Pesanan::MENUNGGU_PEMBAYARAN])
            // Pesanan terjadwal: batas konfirmasi/bayar, pengingat H-1 dan 1 jam.
            ->orWhereIn('status_pesanan', Pesanan::STATUS_JADWAL))
        // eachById: status yang berubah di tengah jalan tidak membuat baris terlewat.
        ->eachById(function (Pesanan $p) use ($alur, &$jumlah) {
            $alur->perbarui($p);
            $jumlah++;
        });
    $this->info("Diperiksa: {$jumlah} pesanan.");
})->purpose('Proses batas waktu tawaran, persetujuan dan pembayaran biaya, pencarian teknisi, dan jadwal');

Schedule::command('pesanan:proses')->everyMinute()->withoutOverlapping();
