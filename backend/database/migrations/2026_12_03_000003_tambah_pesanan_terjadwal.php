<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Pesanan terjadwal: setelah pesanan selesai, pelanggan bisa menjadwalkan
 * servis ke teknisi yang sama. Dua status baru:
 *   menunggu_konfirmasi = menunggu teknisi menerima/menolak
 *   terjadwal           = diterima teknisi (lalu dibayar), menunggu hari H
 */
return new class extends Migration
{
    private const STATUS_LAMA = [
        'mencari_teknisi', 'menuju_lokasi', 'tiba', 'pengecekan_awal',
        'menunggu_persetujuan_biaya', 'dikerjakan', 'menunggu_pembayaran',
        'selesai', 'dibatalkan',
    ];

    public function up(): void
    {
        Schema::table('pesanan', function (Blueprint $table) {
            $table->enum('status_pesanan', [...self::STATUS_LAMA, 'menunggu_konfirmasi', 'terjadwal'])
                ->default('mencari_teknisi')->change();
        });

        Schema::table('pesanan', function (Blueprint $table) {
            $table->enum('jenis_pesanan', ['sekarang', 'terjadwal'])->default('sekarang')->after('id_lokasi');
            // Pesanan selesai yang menjadi dasar jadwal ulang (teknisi yang sama).
            $table->foreignId('id_pesanan_asal')->nullable()->after('jenis_pesanan')
                ->constrained('pesanan', 'id_pesanan')->nullOnDelete();
            $table->dateTime('batas_konfirmasi')->nullable()->after('batas_persetujuan_biaya');
            $table->dateTime('batas_bayar')->nullable()->after('batas_konfirmasi');
            $table->dateTime('dikonfirmasi_pada')->nullable()->after('batas_bayar');
            $table->dateTime('pengingat_h1_pada')->nullable()->after('dikonfirmasi_pada');
            $table->dateTime('pengingat_1jam_pada')->nullable()->after('pengingat_h1_pada');
            $table->index(['jenis_pesanan', 'status_pesanan', 'jadwal_service']);
        });
    }

    public function down(): void
    {
        Schema::table('pesanan', function (Blueprint $table) {
            $table->dropIndex(['jenis_pesanan', 'status_pesanan', 'jadwal_service']);
            $table->dropConstrainedForeignId('id_pesanan_asal');
            $table->dropColumn([
                'jenis_pesanan', 'batas_konfirmasi', 'batas_bayar', 'dikonfirmasi_pada',
                'pengingat_h1_pada', 'pengingat_1jam_pada',
            ]);
        });

        Schema::table('pesanan', function (Blueprint $table) {
            $table->enum('status_pesanan', self::STATUS_LAMA)->default('mencari_teknisi')->change();
        });
    }
};
