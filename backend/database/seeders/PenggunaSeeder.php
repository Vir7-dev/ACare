<?php

namespace Database\Seeders;

use App\Models\Lokasi;
use App\Models\Pengguna;
use App\Models\Teknisi;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;
use RuntimeException;

/**
 * Akun contoh, satu per peran.
 *
 * Lokal: kata sandi semua akun "password". Server lain (demo): kata sandi
 * diambil dari DEMO_SANDI_ADMIN dan DEMO_SANDI_AKUN, atau dibuat acak dan
 * ditampilkan sekali. Kata sandi akun yang sudah ada tidak pernah diubah
 * di server, jadi seeder aman dijalankan ulang.
 */
class PenggunaSeeder extends Seeder
{
    public function run(): void
    {
        $this->akun('admin@acare.id', config('demo.sandi_admin'), [
            'nama' => 'Admin Operasional',
            'no_telepon' => '081200000001',
            'role' => Pengguna::ROLE_ADMIN,
        ]);

        $pelanggan = $this->akun('pelanggan@acare.id', config('demo.sandi_akun'), [
            'nama' => 'Pelanggan Contoh',
            'no_telepon' => '081200000002',
            'role' => Pengguna::ROLE_PELANGGAN,
        ]);

        Lokasi::firstOrCreate(
            ['id_pengguna' => $pelanggan->id_pengguna, 'label_alamat' => 'Rumah'],
            [
                'alamat_lengkap' => 'Batam Centre, Kota Batam, Kepulauan Riau',
                'latitude' => 1.1283000,
                'longitude' => 104.0530000,
            ],
        );

        $teknisi = $this->akun('teknisi@acare.id', config('demo.sandi_akun'), [
            'nama' => 'Rizky Pratama',
            'no_telepon' => '081200000003',
            'role' => Pengguna::ROLE_TEKNISI,
        ]);

        // Di server, data teknisi yang sudah ada juga tidak ditimpa.
        $simpan = app()->environment(['local', 'testing']) ? 'updateOrCreate' : 'firstOrCreate';
        Teknisi::$simpan(['id_pengguna' => $teknisi->id_pengguna], [
            'deskripsi' => 'Berpengalaman 5 tahun menangani AC rumah dan kantor.',
            'jenis_kendaraan' => 'Honda Beat',
            'plat_nomor' => 'BP 1234 AC',
            'nama_bank' => 'BNI',
            'no_rekening' => '1234567890',
            'atas_nama' => 'Rizky Pratama',
            'status_verifikasi' => 'terverifikasi',
            'status_ketersediaan' => 'tidak_tersedia',
        ]);
    }

    /** @param  array<string, string>  $data */
    private function akun(string $email, ?string $sandi, array $data): Pengguna
    {
        if (app()->environment(['local', 'testing'])) {
            return Pengguna::updateOrCreate(['email' => $email], [...$data, 'kata_sandi' => 'password']);
        }
        if ($ada = Pengguna::query()->where('email', $email)->first()) {
            return $ada;
        }

        $acak = blank($sandi);
        $sandi = $acak ? Str::password(16, symbols: false) : $sandi;
        if (mb_strlen($sandi) < 8) {
            throw new RuntimeException("Kata sandi untuk {$email} minimal 8 karakter.");
        }
        $pengguna = Pengguna::create([...$data, 'email' => $email, 'kata_sandi' => $sandi]);
        if ($acak) {
            $this->command?->warn("{$email} dibuat dengan kata sandi: {$sandi} (catat sekarang, tidak ditampilkan lagi)");
        }

        return $pengguna;
    }
}
