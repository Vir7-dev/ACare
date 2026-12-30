<?php

namespace Tests\Feature\Praktikum;

use App\Models\Layanan;
use App\Models\Lokasi;
use App\Models\Pengguna;
use App\Models\Pesanan;
use Database\Seeders\LayananSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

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
            'nama' => 'Pelanggan Uji',
            'email' => 'pelanggan@contoh.id',
            'no_telepon' => '081111111111',
            'kata_sandi' => 'rahasia123',
            'role' => Pengguna::ROLE_PELANGGAN,
        ]);
        $this->lokasi = $this->pelanggan->lokasi()->create([
            'label_alamat' => 'Rumah',
            'alamat_lengkap' => 'Jl. Engku Putri No. 12, Batam',
            'latitude' => 1.1283,
            'longitude' => 104.053,
        ]);
        $this->token = $this->pelanggan->createToken('hp')->plainTextToken;
    }

    /** Pesanan langsung lewat model, untuk status yang tidak bisa dibuat dari API. */
    private function pesanan(string $status): Pesanan
    {
        return Pesanan::create([
            'id_pelanggan' => $this->pelanggan->id_pengguna,
            'id_lokasi' => $this->lokasi->id_lokasi,
            'jadwal_service' => now(),
            'jenis_ac' => 'split',
            'pk' => 1,
            'status_pesanan' => $status,
        ]);
    }

    private function dataPesanan(): array
    {
        return [
            'id_layanan' => Layanan::where('nama_layanan', 'Cuci AC')->value('id_layanan'),
            'jumlah_unit' => 1,
            'jenis_ac' => 'split',
            'pk' => 1,
            'merek' => 'Daikin',
            'id_lokasi' => $this->lokasi->id_lokasi,
            'jadwal_service' => now()->addHour()->toIso8601String(),
        ];
    }

    public function test_dapat_mengambil_semua_pesanan(): void
    {
        $this->pesanan(Pesanan::SELESAI);
        $this->pesanan(Pesanan::SELESAI);
        $this->pesanan(Pesanan::DIBATALKAN);

        $this->withToken($this->token)->getJson('/api/pesanan')
            ->assertOk()
            ->assertJsonCount(3, 'data');
    }

    public function test_dapat_mengambil_detail_pesanan(): void
    {
        $pesanan = $this->pesanan(Pesanan::SELESAI);

        $this->withToken($this->token)->getJson("/api/pesanan/{$pesanan->id_pesanan}")
            ->assertOk()
            ->assertJson(['data' => ['id' => $pesanan->id_pesanan, 'status' => Pesanan::SELESAI]]);
    }

    public function test_dapat_membuat_pesanan(): void
    {
        $this->withToken($this->token)->postJson('/api/pesanan', $this->dataPesanan())
            ->assertCreated()
            ->assertJsonPath('data.status', Pesanan::MENCARI_TEKNISI);

        $this->assertDatabaseHas('pesanan', [
            'id_pelanggan' => $this->pelanggan->id_pengguna,
            'status_pesanan' => Pesanan::MENCARI_TEKNISI,
        ]);
    }

    public function test_validasi_gagal_jika_data_kosong(): void
    {
        $this->withToken($this->token)->postJson('/api/pesanan', [])
            ->assertStatus(422)
            ->assertJsonValidationErrors(['id_layanan', 'id_lokasi']);

        $this->assertDatabaseCount('pesanan', 0);
    }

    public function test_pesanan_kedua_ditolak_saat_masih_ada_pesanan_aktif(): void
    {
        $this->withToken($this->token)->postJson('/api/pesanan', $this->dataPesanan())->assertCreated();

        $this->withToken($this->token)->postJson('/api/pesanan', $this->dataPesanan())
            ->assertStatus(409)
            ->assertJson(['kode' => 'masih_ada_pesanan_aktif']);

        $this->assertDatabaseCount('pesanan', 1);
    }

    public function test_dapat_membatalkan_pesanan_yang_mencari_teknisi(): void
    {
        $pesanan = $this->pesanan(Pesanan::MENCARI_TEKNISI);

        $this->withToken($this->token)->postJson("/api/pesanan/{$pesanan->id_pesanan}/batal")
            ->assertOk()
            ->assertJsonPath('data.status', Pesanan::DIBATALKAN);

        // Barisnya tetap ada: pesanan dibatalkan, bukan dihapus.
        $this->assertDatabaseHas('pesanan', [
            'id_pesanan' => $pesanan->id_pesanan,
            'status_pesanan' => Pesanan::DIBATALKAN,
        ]);
    }

    public function test_pesanan_yang_dikerjakan_tidak_bisa_dibatalkan(): void
    {
        $pesanan = $this->pesanan(Pesanan::DIKERJAKAN);

        $this->withToken($this->token)->postJson("/api/pesanan/{$pesanan->id_pesanan}/batal")
            ->assertStatus(422)
            ->assertJson(['kode' => 'tidak_bisa_dibatalkan']);

        $this->assertSame(Pesanan::DIKERJAKAN, $pesanan->refresh()->status_pesanan);
    }

    public function test_return_404_jika_pesanan_tidak_ditemukan(): void
    {
        $this->withToken($this->token)->getJson('/api/pesanan/999')
            ->assertNotFound();
    }

    public function test_return_404_jika_pesanan_milik_akun_lain(): void
    {
        $pesanan = $this->pesanan(Pesanan::SELESAI);
        $lain = Pengguna::create([
            'nama' => 'Pelanggan Lain',
            'email' => 'lain@contoh.id',
            'no_telepon' => '082222222222',
            'kata_sandi' => 'rahasia123',
            'role' => Pengguna::ROLE_PELANGGAN,
        ]);

        // Pemiliknya bisa membuka, akun lain tidak.
        $this->withToken($this->token)->getJson("/api/pesanan/{$pesanan->id_pesanan}")->assertOk();
        $this->app['auth']->forgetGuards();
        $this->withToken($lain->createToken('hp')->plainTextToken)
            ->getJson("/api/pesanan/{$pesanan->id_pesanan}")
            ->assertNotFound();
    }

    public function test_return_401_tanpa_token(): void
    {
        $this->getJson('/api/pesanan')->assertUnauthorized();
    }
}
