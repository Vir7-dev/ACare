<?php

namespace Tests\Feature;

use App\Http\Controllers\Admin\LayananController;
use App\Models\Layanan;
use App\Models\Pembayaran;
use App\Models\Pengguna;
use App\Models\Pesanan;
use Database\Seeders\LayananSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/**
 * Semua halaman panel Admin terbuka tanpa galat dengan data pesanan nyata
 * (multi-unit, biaya perbaikan dibayar saat disetujui, batal + tertahan).
 */
class HalamanAdminTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(LayananSeeder::class);
        $this->masukSebagaiAdmin();

        $pelanggan = Pengguna::create([
            'nama' => 'Dina', 'email' => 'dina@contoh.id', 'no_telepon' => '081111111111',
            'kata_sandi' => 'rahasia123', 'role' => 'pelanggan',
        ]);
        $lokasi = $pelanggan->lokasi()->create([
            'label_alamat' => 'Rumah', 'alamat_lengkap' => 'Batam', 'latitude' => 1.1, 'longitude' => 104.0,
        ]);
        $teknisi = Pengguna::create([
            'nama' => 'Andi', 'email' => 'andi@contoh.id', 'no_telepon' => '082222222222',
            'kata_sandi' => 'rahasia123', 'role' => 'teknisi',
        ]);
        $teknisi->teknisi()->create([
            'jenis_kendaraan' => 'Honda Beat', 'plat_nomor' => 'BP 1 AA', 'nama_bank' => 'BNI',
            'no_rekening' => '1234567890', 'atas_nama' => 'Andi', 'status_verifikasi' => 'terverifikasi',
        ]);
        $layanan = Layanan::where('nama_layanan', 'Service AC')->firstOrFail();

        foreach ([Pesanan::SELESAI, Pesanan::MENUNGGU_PEMBAYARAN, Pesanan::DIBATALKAN] as $status) {
            $p = Pesanan::withoutEvents(fn () => Pesanan::create([
                'id_pelanggan' => $pelanggan->id_pengguna, 'id_lokasi' => $lokasi->id_lokasi,
                'id_teknisi' => $status === Pesanan::DIBATALKAN ? null : $teknisi->id_pengguna,
                'jadwal_service' => now(), 'jenis_ac' => 'split', 'pk' => 1,
                'unit_ac' => [['jenis_ac' => 'split', 'pk' => 1, 'merek' => 'Daikin'], ['jenis_ac' => 'window', 'pk' => 2, 'merek' => null]],
                'status_pesanan' => $status, 'total_biaya' => 235000, 'status_biaya' => Pesanan::BIAYA_DISETUJUI,
                'menunggu_pembayaran_pada' => $status === Pesanan::MENUNGGU_PEMBAYARAN ? now() : null,
            ]));
            $p->detail()->create(['id_layanan' => $layanan->id_layanan, 'jenis_item' => 'layanan', 'nama_item' => 'Service AC', 'jumlah' => 2, 'harga' => 50000]);
            $p->detail()->create(['jenis_item' => 'suku_cadang', 'nama_item' => 'Kapasitor', 'jumlah' => 1, 'harga' => 135000]);
            Pembayaran::withoutEvents(function () use ($p, $status) {
                $p->pembayaran()->create(['jenis_pembayaran' => Pembayaran::AWAL, 'jumlah_bayar' => 100000,
                    'status_pembayaran' => $status === Pesanan::DIBATALKAN ? Pembayaran::TERTAHAN : Pembayaran::BERHASIL]);
                if ($status !== Pesanan::DIBATALKAN) {
                    $p->pembayaran()->create(['jenis_pembayaran' => Pembayaran::PELUNASAN, 'jumlah_bayar' => 135000,
                        'status_pembayaran' => $status === Pesanan::SELESAI ? Pembayaran::BERHASIL : Pembayaran::MENUNGGU]);
                }
            });
        }
    }

    public function test_semua_halaman_admin_terbuka(): void
    {
        foreach (['admin.dashboard', 'admin.transaksi', 'admin.pengguna', 'admin.layanan',
            'admin.pengaduan', 'admin.ulasan', 'admin.pencairan'] as $rute) {
            $this->get(route($rute))->assertOk();
        }
    }

    public function test_admin_mengubah_potongan_platform_layanan(): void
    {
        $daftar = LayananController::daftarLayanan();
        $this->assertSame(10.0, $daftar[0]['persentase_platform']);
        $daftar[0]['persentase_platform'] = 12.5;
        // Tanpa isian: nilai lama dipertahankan.
        unset($daftar[1]['persentase_platform']);

        $this->postJson(route('admin.layanan.sinkron'), ['layanan' => $daftar])
            ->assertOk()->assertJsonPath('layanan.0.persentase_platform', 12.5);
        $this->assertSame(12.5, (float) Layanan::find($daftar[0]['id'])->persentase_platform);
        $this->assertSame(10.0, (float) Layanan::find($daftar[1]['id'])->persentase_platform);

        $daftar[0]['persentase_platform'] = 101;
        $this->postJson(route('admin.layanan.sinkron'), ['layanan' => $daftar])->assertStatus(422);
    }
}
