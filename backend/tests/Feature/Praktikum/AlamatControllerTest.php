<?php

namespace Tests\Feature\Praktikum;

use App\Models\Lokasi;
use App\Models\Pengguna;
use App\Models\Pesanan;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AlamatControllerTest extends TestCase
{
    use RefreshDatabase;

    private Pengguna $pelanggan;

    private string $token;

    protected function setUp(): void
    {
        parent::setUp();

        $this->pelanggan = Pengguna::create([
            'nama' => 'Nadya',
            'email' => 'nadya@contoh.id',
            'no_telepon' => '081234567890',
            'kata_sandi' => 'rahasia123',
            'role' => Pengguna::ROLE_PELANGGAN,
        ]);
        $this->token = $this->pelanggan->createToken('hp')->plainTextToken;
    }

    private function alamat(array $data = []): Lokasi
    {
        return $this->pelanggan->lokasi()->create([
            'label_alamat' => 'Rumah',
            'alamat_lengkap' => 'Jl. Engku Putri No. 12, Batam',
            'latitude' => 1.1283,
            'longitude' => 104.053,
            ...$data,
        ]);
    }

    private function dataAlamat(array $data = []): array
    {
        return [
            'label' => 'Rumah Orang Tua',
            'alamat_lengkap' => 'Perumahan Batu Aji Blok C No. 12',
            'latitude' => 1.0436,
            'longitude' => 103.9806,
            ...$data,
        ];
    }

    public function test_dapat_mengambil_semua_alamat(): void
    {
        $this->alamat();
        $this->alamat(['label_alamat' => 'Kantor']);
        $this->alamat(['label_alamat' => 'Kos']);

        $response = $this->withToken($this->token)->getJson('/api/alamat');

        $response->assertStatus(200)
            ->assertJsonCount(3, 'data')
            ->assertJson(['data' => [['label' => 'Rumah'], ['label' => 'Kantor'], ['label' => 'Kos']]]);
    }

    public function test_dapat_menambah_alamat_baru(): void
    {
        $response = $this->withToken($this->token)->postJson('/api/alamat', $this->dataAlamat());

        $response->assertCreated()
            ->assertJson(['data' => ['label' => 'Rumah Orang Tua']]);
        $this->assertDatabaseHas('lokasi', [
            'id_pengguna' => $this->pelanggan->id_pengguna,
            'label_alamat' => 'Rumah Orang Tua',
        ]);
    }

    public function test_dapat_mengubah_alamat(): void
    {
        $lokasi = $this->alamat();

        $response = $this->withToken($this->token)->putJson(
            "/api/alamat/{$lokasi->id_lokasi}",
            $this->dataAlamat(['label' => 'Rumah Baru']),
        );

        $response->assertStatus(200)
            ->assertJson(['data' => ['id' => $lokasi->id_lokasi, 'label' => 'Rumah Baru']]);
        $this->assertDatabaseHas('lokasi', [
            'id_lokasi' => $lokasi->id_lokasi,
            'label_alamat' => 'Rumah Baru',
        ]);
    }

    public function test_dapat_menghapus_alamat(): void
    {
        $lokasi = $this->alamat();

        $response = $this->withToken($this->token)->deleteJson("/api/alamat/{$lokasi->id_lokasi}");

        $response->assertStatus(200)
            ->assertJson(['message' => 'Alamat dihapus.']);
        // Soft delete: baris masih ada, hanya kolom dihapus_pada yang terisi.
        $this->assertSoftDeleted('lokasi', ['id_lokasi' => $lokasi->id_lokasi], deletedAtColumn: 'dihapus_pada');
    }

    public function test_alamat_yang_dipakai_pesanan_aktif_tidak_bisa_dihapus(): void
    {
        $lokasi = $this->alamat();
        Pesanan::create([
            'id_pelanggan' => $this->pelanggan->id_pengguna,
            'id_lokasi' => $lokasi->id_lokasi,
            'jadwal_service' => now()->addHour(),
            'jenis_ac' => 'split',
            'pk' => 1.5,
            'status_pesanan' => Pesanan::MENCARI_TEKNISI,
        ]);

        $response = $this->withToken($this->token)->deleteJson("/api/alamat/{$lokasi->id_lokasi}");

        $response->assertStatus(422)
            ->assertJson(['kode' => 'alamat_dipakai']);
        $this->assertNotSoftDeleted('lokasi', ['id_lokasi' => $lokasi->id_lokasi], deletedAtColumn: 'dihapus_pada');
    }

    public function test_validasi_gagal_jika_data_tidak_lengkap(): void
    {
        $response = $this->withToken($this->token)->postJson('/api/alamat', [
            'label' => '',
            'latitude' => 200,
        ]);

        $response->assertStatus(422)
            ->assertJsonValidationErrors(['label', 'alamat_lengkap', 'latitude', 'longitude']);
        $this->assertDatabaseCount('lokasi', 0);
    }

    public function test_return_404_jika_alamat_tidak_ditemukan(): void
    {
        $response = $this->withToken($this->token)->putJson('/api/alamat/999', $this->dataAlamat());

        $response->assertNotFound();
    }

    public function test_return_404_jika_alamat_milik_pelanggan_lain(): void
    {
        $lain = Pengguna::create([
            'nama' => 'Dina',
            'email' => 'dina@contoh.id',
            'no_telepon' => '082222222222',
            'kata_sandi' => 'rahasia123',
            'role' => Pengguna::ROLE_PELANGGAN,
        ]);
        $milikLain = $lain->lokasi()->create([
            'label_alamat' => 'Kantor Dina',
            'alamat_lengkap' => 'Jl. Ahmad Yani, Batam',
            'latitude' => 1.12,
            'longitude' => 104.04,
        ]);

        $response = $this->withToken($this->token)->deleteJson("/api/alamat/{$milikLain->id_lokasi}");

        $response->assertNotFound();
        $this->assertNotSoftDeleted('lokasi', ['id_lokasi' => $milikLain->id_lokasi], deletedAtColumn: 'dihapus_pada');
    }

    public function test_return_401_tanpa_token(): void
    {
        $response = $this->getJson('/api/alamat');

        $response->assertUnauthorized();
    }
}
