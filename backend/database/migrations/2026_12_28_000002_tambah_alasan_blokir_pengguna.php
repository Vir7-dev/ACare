<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Alasan dan waktu Admin memblokir akun (status_akun = 'diblokir'). */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('pengguna', function (Blueprint $table) {
            $table->string('alasan_blokir', 500)->nullable()->after('status_akun');
            $table->dateTime('diblokir_pada')->nullable()->after('alasan_blokir');
        });
    }

    public function down(): void
    {
        Schema::table('pengguna', function (Blueprint $table) {
            $table->dropColumn(['alasan_blokir', 'diblokir_pada']);
        });
    }
};
