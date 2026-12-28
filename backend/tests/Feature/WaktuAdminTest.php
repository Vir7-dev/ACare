<?php

namespace Tests\Feature;

use App\Http\Controllers\Admin\PenggunaController;
use App\Models\Pengguna;
use App\Models\Pesanan;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

/** Panel Admin menampilkan WIB, database menyimpan UTC. */
class WaktuAdminTest extends TestCase
{
    use RefreshDatabase;

    public function test_tanggal_dan_jam_di_panel_admin_memakai_wib(): void
    {
        // 25 Nov 20:30 UTC = 26 Nov 03:30 WIB: tanggalnya pun berbeda.
        $this->travelTo(Carbon::parse('2026-11-25 20:30:00', 'UTC'));
        $pelanggan = Pengguna::create([
            'nama' => 'Dina', 'email' => 'dina@contoh.id', 'no_telepon' => '081111111111',
            'kata_sandi' => 'rahasia123', 'role' => 'pelanggan',
        ]);
        $lokasi = $pelanggan->lokasi()->create([
            'label_alamat' => 'Rumah', 'alamat_lengkap' => 'Batam', 'latitude' => 1.12, 'longitude' => 104.05,
        ]);
        Pesanan::create([
            'id_pelanggan' => $pelanggan->id_pengguna, 'id_lokasi' => $lokasi->id_lokasi,
            'jadwal_service' => now(), 'jenis_ac' => 'split', 'pk' => 1,
            'status_pesanan' => Pesanan::SELESAI, 'selesai_pada' => now(),
        ]);

        $u = PenggunaController::daftarPengguna()[0];
        $this->assertSame('26 Nov 2026 03:30', $u['tanggal_daftar']);
        $this->assertStringContainsString('"tgl":"26 Nov 2026"', (string) json_encode($u));

        $view = view('admin.partials.detail-transaksi');
        $view->render();
        $baris = $view->getData()['daftarTransaksi'][0];
        $this->assertSame(['26 Nov 2026', '03.30', '26 Nov 2026, 03.30'],
            [$baris['tanggal'], $baris['jam'], $baris['bukti']['waktu_selesai']]);
    }
}
