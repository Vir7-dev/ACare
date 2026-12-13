<?php

namespace Tests\Feature;

use App\Http\Controllers\Admin\UlasanController;
use App\Models\Pengguna;
use App\Models\Pesanan;
use App\Models\RatingUlasan;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

/** Moderasi Ulasan Admin (data dari tabel rating_ulasan). */
class UlasanAdminTest extends TestCase
{
    use RefreshDatabase;

    private RatingUlasan $bagus;

    private RatingUlasan $kasar;

    protected function setUp(): void
    {
        parent::setUp();
        // 03:00 UTC = 10:00 WIB.
        $this->travelTo(Carbon::parse('2026-11-26 03:00:00', 'UTC'));
        $this->masukSebagaiAdmin();

        $pelanggan = Pengguna::create([
            'nama' => 'Budi Santoso', 'email' => 'budi@contoh.id', 'no_telepon' => '081111111111',
            'kata_sandi' => 'rahasia123', 'role' => 'pelanggan',
        ]);
        $lokasi = $pelanggan->lokasi()->create([
            'label_alamat' => 'Rumah', 'alamat_lengkap' => 'Batam', 'latitude' => 1.1, 'longitude' => 104.0,
        ]);
        $teknisi = Pengguna::create([
            'nama' => 'Rizky Pratama', 'email' => 'rizky@contoh.id', 'no_telepon' => '082222222222',
            'kata_sandi' => 'rahasia123', 'role' => 'teknisi',
        ]);
        $teknisi->teknisi()->create([
            'jenis_kendaraan' => 'Honda Beat', 'plat_nomor' => 'BP 1 AA', 'nama_bank' => 'BNI',
            'no_rekening' => '1234567890', 'atas_nama' => 'Rizky Pratama', 'status_verifikasi' => 'terverifikasi',
        ]);

        $pesanan = function () use ($pelanggan, $lokasi, $teknisi): Pesanan {
            $p = Pesanan::withoutEvents(fn () => Pesanan::create([
                'id_pelanggan' => $pelanggan->id_pengguna, 'id_lokasi' => $lokasi->id_lokasi,
                'id_teknisi' => $teknisi->id_pengguna, 'jadwal_service' => now(),
                'jenis_ac' => 'split', 'pk' => 1, 'status_pesanan' => Pesanan::SELESAI,
            ]));
            $p->detail()->create(['nama_item' => 'Cuci AC', 'jumlah' => 1, 'harga' => 75000]);

            return $p;
        };

        $this->bagus = $pesanan()->ratingUlasan()->create([
            'rating' => 5, 'ulasan' => 'Pengerjaan rapi dan teknisinya ramah.', 'tag' => ['Tepat Waktu'],
        ]);
        $this->kasar = $pesanan()->ratingUlasan()->create([
            'rating' => 1, 'ulasan' => 'Ulasan berisi kata kasar.', 'ditampilkan' => false,
            'alasan_disembunyikan' => 'Kata kasar atau menghina',
        ]);
    }

    private function kode(RatingUlasan $r): string
    {
        return UlasanController::kode($r->id_rating);
    }

    public function test_harus_login_admin(): void
    {
        $this->flushSession();
        $this->get(route('admin.ulasan'))->assertRedirect(route('admin.login'));
    }

    public function test_halaman_moderasi_ulasan_dari_database(): void
    {
        $this->get(route('admin.ulasan'))
            ->assertOk()
            ->assertSee('Moderasi Ulasan')
            ->assertSee($this->kode($this->bagus))
            ->assertSee('Pengerjaan rapi dan teknisinya ramah.')
            ->assertSee('Disembunyikan')
            ->assertSee('data-lencana="pencairan"', false);

        $daftar = array_column(UlasanController::daftarUlasan(), null, 'id');
        $u = $daftar[$this->kode($this->bagus)];
        $this->assertSame('Budi Santoso', $u['pelanggan']);
        $this->assertSame('Rizky Pratama', $u['teknisi']);
        $this->assertSame('Cuci AC', $u['layanan']);
        $this->assertSame('10:00 WIB', $u['jam']);
        $this->assertSame(['Tepat Waktu'], $u['pilihan']);
        $this->assertSame((string) $this->bagus->id_pesanan, $u['order_id']);
        $this->assertSame('Kata kasar atau menghina', $daftar[$this->kode($this->kasar)]['alasan']);
        $this->assertSame(1, UlasanController::jumlahDisembunyikan());
    }

    public function test_status_awal_mengikuti_parameter_url(): void
    {
        $this->get(route('admin.ulasan', ['status' => 'Disembunyikan']))
            ->assertOk()
            ->assertSee('filterStatus: "Disembunyikan"', false);

        $this->get(route('admin.ulasan', ['status' => 'tidak-dikenal']))
            ->assertSee('filterStatus: "Semua"', false);
    }

    public function test_menyembunyikan_ulasan_tersimpan_beserta_alasan(): void
    {
        $this->postJson(route('admin.ulasan.status'), [
            'perubahan' => [
                ['id' => $this->kode($this->bagus), 'status' => 'Disembunyikan', 'alasan' => 'Spam atau promosi'],
            ],
        ])->assertOk()->assertJson(['ok' => true, 'disembunyikan' => 2]);

        $this->bagus->refresh();
        $this->assertFalse($this->bagus->ditampilkan);
        $this->assertSame('Spam atau promosi', $this->bagus->alasan_disembunyikan);
    }

    public function test_alasan_wajib_saat_menyembunyikan(): void
    {
        $this->postJson(route('admin.ulasan.status'), [
            'perubahan' => [['id' => $this->kode($this->bagus), 'status' => 'Disembunyikan', 'alasan' => '  ']],
        ])->assertStatus(422)->assertJson(['pesan' => 'Alasan menyembunyikan ulasan wajib diisi.']);

        $this->assertTrue($this->bagus->refresh()->ditampilkan);
    }

    public function test_ulasan_tidak_dikenal_ditolak_dan_status_tidak_valid_gagal(): void
    {
        $this->postJson(route('admin.ulasan.status'), [
            'perubahan' => [['id' => 'ULS-999999', 'status' => 'Tayang']],
        ])->assertNotFound();

        $this->postJson(route('admin.ulasan.status'), [
            'perubahan' => [['id' => $this->kode($this->bagus), 'status' => 'Dihapus']],
        ])->assertStatus(422);
    }

    public function test_tayangkan_kembali_menghapus_alasan(): void
    {
        $this->postJson(route('admin.ulasan.status'), [
            'perubahan' => [['id' => $this->kode($this->kasar), 'status' => 'Tayang', 'alasan' => 'sisa lama']],
        ])->assertOk()->assertJson(['disembunyikan' => 0]);

        $this->kasar->refresh();
        $this->assertTrue($this->kasar->ditampilkan);
        $this->assertNull($this->kasar->alasan_disembunyikan);
    }

    public function test_pencarian_global_memuat_ulasan(): void
    {
        $this->get(route('admin.ulasan'))
            ->assertSee($this->kode($this->bagus).' · Budi Santoso', false);
    }
}
