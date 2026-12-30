<?php

namespace Tests\Feature;

use App\Models\Lokasi;
use App\Models\Pengguna;
use App\Models\Pesanan;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class PesananModelTest extends TestCase
{
    use RefreshDatabase;

    private Pengguna $pelanggan;

    private Lokasi $lokasi;

    protected function setUp(): void
    {
        parent::setUp();

        $this->pelanggan = Pengguna::create([
            'nama' => 'Dina',
            'email' => 'dina@contoh.id',
            'no_telepon' => '081111111111',
            'kata_sandi' => 'rahasia123',
            'role' => Pengguna::ROLE_PELANGGAN,
        ]);

        $this->lokasi = $this->pelanggan->lokasi()->create([
            'label_alamat' => 'Rumah',
            'alamat_lengkap' => 'Jl. Engku Putri No. 12',
            'latitude' => 1.1283,
            'longitude' => 104.053,
        ]);
    }

    private function dataPesanan(array $data = []): array
    {
        return [
            'id_pelanggan' => $this->pelanggan->id_pengguna,
            'id_lokasi' => $this->lokasi->id_lokasi,
            'jadwal_service' => now()->addHour(),
            'jenis_ac' => 'split',
            'pk' => 1.5,
            'merek' => 'Daikin',
            'detail_lokasi' => 'Ruangan utama',
            ...$data,
        ];
    }

    public function test_dapat_membuat_pesanan(): void
    {
        $pesanan = Pesanan::create($this->dataPesanan());

        $this->assertNotNull($pesanan);
        $this->assertDatabaseHas('pesanan', [
            'id_pesanan' => $pesanan->id_pesanan,
            'id_pelanggan' => $this->pelanggan->id_pengguna,
            'id_lokasi' => $this->lokasi->id_lokasi,
            'status_pesanan' => Pesanan::MENCARI_TEKNISI,
        ]);
    }

    public function test_dapat_mengambil_pesanan_berdasarkan_id(): void
    {
        $pesanan = Pesanan::create($this->dataPesanan());

        $hasil = Pesanan::find($pesanan->id_pesanan);

        $this->assertNotNull($hasil);
        $this->assertEquals($pesanan->id_pesanan, $hasil->id_pesanan);
        $this->assertEquals($this->lokasi->id_lokasi, $hasil->id_lokasi);
    }

    public function test_dapat_mengubah_status_pesanan(): void
    {
        $pesanan = Pesanan::create($this->dataPesanan());

        $pesanan->update([
            'status_pesanan' => Pesanan::DIBATALKAN,
        ]);

        $this->assertDatabaseHas('pesanan', [
            'id_pesanan' => $pesanan->id_pesanan,
            'status_pesanan' => Pesanan::DIBATALKAN,
        ]);
    }

    public function test_dapat_menghapus_pesanan(): void
    {
        $pesanan = Pesanan::create($this->dataPesanan());

        $pesanan->delete();

        $this->assertDatabaseMissing('pesanan', [
            'id_pesanan' => $pesanan->id_pesanan,
        ]);
        $this->assertDatabaseCount('pesanan', 0);
    }
}