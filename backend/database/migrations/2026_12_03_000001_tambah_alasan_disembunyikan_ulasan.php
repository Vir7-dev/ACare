<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Alasan Admin menyembunyikan ulasan (tampil di Moderasi Ulasan). */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('rating_ulasan', function (Blueprint $table) {
            $table->string('alasan_disembunyikan', 120)->nullable()->after('ditampilkan');
        });
    }

    public function down(): void
    {
        Schema::table('rating_ulasan', function (Blueprint $table) {
            $table->dropColumn('alasan_disembunyikan');
        });
    }
};
