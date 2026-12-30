<?php

namespace Tests\Feature;

use App\Models\Layanan;
use App\Models\Lokasi;
use App\Models\Pengguna;
use App\Models\Pesanan;
use Database\Seeders\LayananSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/**
 * Feature test controller tambahan: pesanan pelanggan (/api/pesanan).
 */
class PesananControllerTest extends TestCase
{
    use RefreshDatabase;

    private Pengguna $pelanggan;

    private Lokasi $lokasi;

    private string $token;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(LayananSeeder::class);
        $this->pelanggan = Pengguna::create([
            'nama' => 'Nadya', 'email' => 'nadya@contoh.id', 'no_telepon' => '081234567890',
            'kata_sandi' => 'rahasia123', 'role' => Pengguna::ROLE_PELANGGAN,
        ]);
        $this->lokasi = $this->pelanggan->lokasi()->create([
            'label_alamat' => 'Rumah', 'alamat_lengkap' => 'Jl. Engku Putri No. 12, Batam',
            'latitude' => 1.1283, 'longitude' => 104.053,
        ]);
        $this->token = $this->pelanggan->createToken('hp')->plainTextToken;
    }

    private function dataPesanan(array $ubah = []): array
    {
        return [
            'id_layanan' => Layanan::where('nama_layanan', 'Cuci AC')->value('id_layanan'),
            'jumlah_unit' => 2,
            'jenis_ac' => 'split',
            'pk' => 1,
            'merek' => 'Daikin',
            'id_lokasi' => $this->lokasi->id_lokasi,
            'jadwal_service' => now()->addHour()->toIso8601String(),
            'catatan' => 'Telepon dulu sebelum datang.',
            ...$ubah,
        ];
    }

    public function test_dapat_membuat_pesanan_dan_tagihan_awal(): void
    {
        $response = $this->withToken($this->token)->postJson('/api/pesanan', $this->dataPesanan());

        // Cuci AC Rp75.000 x 2 unit = Rp150.000
        $response->assertCreated()
            ->assertJson([
                'data' => [
                    'status' => 'mencari_teknisi',
                    'biaya' => ['total' => 150000],
                    'bisa_dibatalkan' => true,
                ],
            ]);
        $this->assertDatabaseHas('pembayaran', ['jenis_pembayaran' => 'awal', 'status_pembayaran' => 'menunggu']);
        $this->assertDatabaseCount('detail_pesanan', 1);
    }

    public function test_dapat_melihat_riwayat_dan_detail_pesanan(): void
    {
        $id = $this->withToken($this->token)->postJson('/api/pesanan', $this->dataPesanan())
            ->json('data.id');

        $this->withToken($this->token)->getJson('/api/pesanan')
            ->assertOk()
            ->assertJsonCount(1, 'data');

        $this->withToken($this->token)->getJson("/api/pesanan/{$id}")
            ->assertOk()
            ->assertJson(['data' => ['id' => $id, 'alamat' => ['label' => 'Rumah']]]);
    }

    public function test_dapat_membatalkan_pesanan_saat_mencari_teknisi(): void
    {
        $id = $this->withToken($this->token)->postJson('/api/pesanan', $this->dataPesanan())
            ->json('data.id');

        $this->withToken($this->token)->postJson("/api/pesanan/{$id}/batal", ['alasan' => 'Salah jadwal'])
            ->assertOk()
            ->assertJson(['data' => ['status' => 'dibatalkan']]);
        $this->assertDatabaseHas('pesanan', ['id_pesanan' => $id, 'status_pesanan' => Pesanan::DIBATALKAN]);
    }

    public function test_validasi_gagal_tanpa_layanan_dan_alamat(): void
    {
        $response = $this->withToken($this->token)->postJson('/api/pesanan', [
            'jumlah_unit' => 0,
        ]);

        $response->assertStatus(422)
            ->assertJsonValidationErrors(['id_layanan', 'id_lokasi']);
        $this->assertDatabaseCount('pesanan', 0);
    }

    public function test_return_404_untuk_pesanan_yang_tidak_ada(): void
    {
        $this->withToken($this->token)->getJson('/api/pesanan/999')
            ->assertNotFound();
    }

    public function test_return_401_tanpa_token(): void
    {
        $this->postJson('/api/pesanan', $this->dataPesanan())
            ->assertStatus(401);
        $this->assertDatabaseMissing('pesanan', ['id_pelanggan' => $this->pelanggan->id_pengguna]);
    }
}
