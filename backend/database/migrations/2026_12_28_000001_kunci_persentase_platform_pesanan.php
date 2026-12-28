<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Persentase potongan platform dikunci saat pesanan dibuat, supaya
 * perubahan oleh Admin hanya berlaku untuk pesanan baru.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('pesanan', function (Blueprint $table) {
            $table->decimal('persentase_platform', 5, 2)->default(10)->after('total_biaya');
        });

        // Pesanan lama: pakai persentase yang sudah tercatat di pendapatan;
        // bila belum selesai, persentase layanannya saat ini.
        DB::statement("UPDATE pesanan SET persentase_platform = COALESCE(
            (SELECT p.persentase_platform FROM pendapatan p
                WHERE p.id_pesanan = pesanan.id_pesanan LIMIT 1),
            (SELECT l.persentase_platform FROM detail_pesanan d
                JOIN layanan l ON l.id_layanan = d.id_layanan
                WHERE d.id_pesanan = pesanan.id_pesanan AND d.jenis_item = 'layanan' LIMIT 1),
            10)");
    }

    public function down(): void
    {
        Schema::table('pesanan', function (Blueprint $table) {
            $table->dropColumn('persentase_platform');
        });
    }
};
