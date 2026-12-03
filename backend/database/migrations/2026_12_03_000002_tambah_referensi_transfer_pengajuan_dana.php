<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Nomor referensi transfer yang dicatat Admin saat dana sudah dikirim. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('pengajuan_dana', function (Blueprint $table) {
            $table->string('referensi_transfer', 60)->nullable()->after('alasan_penolakan');
        });
    }

    public function down(): void
    {
        Schema::table('pengajuan_dana', function (Blueprint $table) {
            $table->dropColumn('referensi_transfer');
        });
    }
};
