<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Hasil pemeriksaan tiap dokumen teknisi oleh Admin (sebelumnya hanya di
 * session Admin, hilang saat keluar). menunggu | valid | tidak_valid.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('dokumen_verifikasi', function (Blueprint $table) {
            $table->string('status', 20)->default('menunggu')->after('path_file');
            $table->timestamp('diperiksa_pada')->nullable()->after('status');
        });

        // Teknisi yang sudah terverifikasi: dokumennya dianggap valid.
        DB::table('dokumen_verifikasi')
            ->whereIn('id_teknisi', DB::table('teknisi')->where('status_verifikasi', 'terverifikasi')->select('id_pengguna'))
            ->update(['status' => 'valid']);
    }

    public function down(): void
    {
        Schema::table('dokumen_verifikasi', function (Blueprint $table) {
            $table->dropColumn(['status', 'diperiksa_pada']);
        });
    }
};
