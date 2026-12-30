<?php

namespace Tests\Feature;

use App\Models\Lokasi;
use App\Models\Pengguna;
use App\Models\Pesanan;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/**
 * Feature test model utama: CRUD Pesanan langsung ke database.
 */
class PesananModelTest extends TestCase
{
    use RefreshDatabase;

    private Pengguna $pelanggan;

    private Lokasi $lokasi;

    protected function setUp(): void
    {
        parent::setUp();
        $this->pelanggan = Pengguna::create([
            'nama' => 'Nadya', 'email' => 'nadya@contoh.id', 'no_telepon' => '081234567890',
            'kata_sandi' => 'rahasia123', 'role' => Pengguna::ROLE_PELANGGAN,
        ]);
        $this->lokasi = $this->pelanggan->lokasi()->create([
            'label_alamat' => 'Rumah', 'alamat_lengkap' => 'Jl. Engku Putri No. 12, Batam',
            'latitude' => 1.1283, 'longitude' => 104.053,
        ]);
    }

    private function buatPesanan(array $data = []): Pesanan
    {
        return Pesanan::create([
            'id_pelanggan' => $this->pelanggan->id_pengguna,
            'id_lokasi' => $this->lokasi->id_lokasi,
            'jadwal_service' => now()->addHour(),
            'jenis_ac' => 'split',
            'merek' => 'Daikin',
            ...$data,
        ]);
    }

    public function test_dapat_membuat_pesanan_baru(): void
    {
        // Arrange & Act
        $pesanan = $this->buatPesanan(['catatan_pelanggan' => 'AC tidak dingin']);

        // Assert
        $this->assertNotNull($pesanan->id_pesanan);
        $this->assertDatabaseHas('pesanan', [
            'id_pesanan' => $pesanan->id_pesanan,
            'id_pelanggan' => $this->pelanggan->id_pengguna,
            'status_pesanan' => Pesanan::MENCARI_TEKNISI,
            'catatan_pelanggan' => 'AC tidak dingin',
        ]);
        $this->assertDatabaseCount('pesanan', 1);
    }

    public function test_dapat_mengambil_pesanan_berdasarkan_id(): void
    {
        $pesanan = $this->buatPesanan(['merek' => 'Panasonic']);

        $ditemukan = Pesanan::find($pesanan->id_pesanan);

        $this->assertNotNull($ditemukan);
        $this->assertEquals('Panasonic', $ditemukan->merek);
        $this->assertEquals('Rumah', $ditemukan->lokasi->label_alamat);
    }

    public function test_dapat_mengubah_status_pesanan(): void
    {
        $pesanan = $this->buatPesanan();

        $pesanan->update([
            'status_pesanan' => Pesanan::DIBATALKAN,
            'alasan_pembatalan' => 'Salah pilih jadwal',
        ]);

        $this->assertDatabaseHas('pesanan', [
            'id_pesanan' => $pesanan->id_pesanan,
            'status_pesanan' => Pesanan::DIBATALKAN,
            'alasan_pembatalan' => 'Salah pilih jadwal',
        ]);
    }

    public function test_dapat_menghapus_pesanan(): void
    {
        $pesanan = $this->buatPesanan();
        $id = $pesanan->id_pesanan;

        $pesanan->delete();

        $this->assertDatabaseMissing('pesanan', ['id_pesanan' => $id]);
        $this->assertDatabaseCount('pesanan', 0);
    }

    public function test_scope_aktif_hanya_pesanan_berjalan(): void
    {
        $this->buatPesanan();
        $this->buatPesanan(['status_pesanan' => Pesanan::SELESAI]);
        $this->buatPesanan(['status_pesanan' => Pesanan::DIBATALKAN]);

        $this->assertDatabaseCount('pesanan', 3);
        $this->assertCount(1, Pesanan::query()->aktif()->get());
    }
}
