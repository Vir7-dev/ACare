<?php

use Illuminate\Contracts\Encryption\DecryptException;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Mitigation F-05: no_rekening disimpan terenkripsi (AES-256, kunci APP_KEY).
 * Kolom dilebarkan ke TEXT karena hasil enkripsi jauh lebih panjang dari 30
 * karakter, lalu data lama yang masih plaintext ikut dienkripsi.
 */
return new class extends Migration
{
    /** Tabel => primary key. */
    private const TABEL = [
        'teknisi' => 'id_pengguna',
        'pengajuan_dana' => 'id_pengajuan',
    ];

    public function up(): void
    {
        foreach (self::TABEL as $tabel => $kunci) {
            Schema::table($tabel, function (Blueprint $table) {
                $table->text('no_rekening')->change();
            });

            $this->ubahSemua($tabel, $kunci, fn (string $nilai) => $this->sudahTerenkripsi($nilai)
                ? $nilai
                : Crypt::encryptString($nilai));
        }
    }

    public function down(): void
    {
        foreach (self::TABEL as $tabel => $kunci) {
            $this->ubahSemua($tabel, $kunci, fn (string $nilai) => $this->sudahTerenkripsi($nilai)
                ? Crypt::decryptString($nilai)
                : $nilai);

            Schema::table($tabel, function (Blueprint $table) {
                $table->string('no_rekening', 30)->change();
            });
        }
    }

    private function ubahSemua(string $tabel, string $kunci, callable $ubah): void
    {
        DB::transaction(function () use ($tabel, $kunci, $ubah) {
            foreach (DB::table($tabel)->get([$kunci, 'no_rekening']) as $baris) {
                $data = ['no_rekening' => $ubah($baris->no_rekening)];
                if ($tabel === 'pengajuan_dana') {
                    // Cegah ON UPDATE CURRENT_TIMESTAMP mengubah waktu pengajuan.
                    $data['diubah_pada'] = DB::raw('diubah_pada');
                }
                DB::table($tabel)->where($kunci, $baris->{$kunci})->update($data);
            }
        });
    }

    /** Aman bila migration diulang: data yang sudah terenkripsi dilewati. */
    private function sudahTerenkripsi(string $nilai): bool
    {
        try {
            Crypt::decryptString($nilai);

            return true;
        } catch (DecryptException) {
            return false;
        }
    }
};