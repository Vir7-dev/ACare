<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Daftar unit AC per pesanan (maks. 5), tiap unit punya jenis, PK, dan
 * merek sendiri: [{"jenis_ac":"split","pk":1,"merek":"Daikin"}, ...].
 * Kolom jenis_ac/pk/merek tetap diisi unit pertama (dipakai Admin & data
 * lama); pesanan lama tanpa unit_ac dibaca dari kolom itu.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('pesanan', function (Blueprint $table) {
            $table->json('unit_ac')->nullable()->after('merek');
        });
    }

    public function down(): void
    {
        Schema::table('pesanan', function (Blueprint $table) {
            $table->dropColumn('unit_ac');
        });
    }
};
