<?php

namespace Tests\Feature;

use App\Http\Controllers\Admin\PencairanController;
use App\Models\Pendapatan;
use App\Models\PengajuanDana;
use App\Models\Pengguna;
use App\Models\Pesanan;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

/** Halaman Pencairan & Refund Admin (data dari tabel pengajuan_dana). */
class PencairanRefundAdminTest extends TestCase
{
    use RefreshDatabase;

    private Pengguna $teknisi;

    private PengajuanDana $pencairan;

    private PengajuanDana $refund;

    private PengajuanDana $selesai;

    private PengajuanDana $ditolak;

    protected function setUp(): void
    {
        parent::setUp();
        // 03:00 UTC = 10:00 WIB.
        $this->travelTo(Carbon::parse('2026-11-26 03:00:00', 'UTC'));

        $pelanggan = Pengguna::create([
            'nama' => 'Dina Lestari', 'email' => 'dina@contoh.id', 'no_telepon' => '081111111111',
            'kata_sandi' => 'rahasia123', 'role' => 'pelanggan',
        ]);
        $lokasi = $pelanggan->lokasi()->create([
            'label_alamat' => 'Rumah', 'alamat_lengkap' => 'Jl. Engku Putri, Batam',
            'latitude' => 1.12, 'longitude' => 104.05,
        ]);
        $pesanan = Pesanan::create([
            'id_pelanggan' => $pelanggan->id_pengguna, 'id_lokasi' => $lokasi->id_lokasi,
            'jadwal_service' => now(), 'jenis_ac' => 'split', 'pk' => 1,
            'status_pesanan' => Pesanan::DIBATALKAN,
        ]);

        $this->teknisi = Pengguna::create([
            'nama' => 'Rizky Pratama', 'email' => 'rizky@contoh.id', 'no_telepon' => '082222222222',
            'kata_sandi' => 'rahasia123', 'role' => 'teknisi',
        ]);
        $this->teknisi->teknisi()->create([
            'jenis_kendaraan' => 'Honda Beat', 'plat_nomor' => 'BP 1 AA', 'nama_bank' => 'BNI',
            'no_rekening' => '1234567890', 'atas_nama' => 'Rizky Pratama', 'status_verifikasi' => 'terverifikasi',
        ]);

        $rekening = ['nama_bank' => 'BNI', 'no_rekening' => '1234567890', 'atas_nama' => 'Rizky Pratama'];
        $this->pencairan = PengajuanDana::create([
            'jenis' => 'pencairan', 'id_pemohon' => $this->teknisi->id_pengguna, 'nominal' => 150000, ...$rekening,
        ]);
        $this->refund = PengajuanDana::create([
            'jenis' => 'refund', 'id_pemohon' => $pelanggan->id_pengguna, 'id_pesanan' => $pesanan->id_pesanan,
            'nominal' => 100000, 'nama_bank' => 'DANA', 'no_rekening' => '081111111111', 'atas_nama' => 'Dina Lestari',
            'alasan' => 'Tidak ada teknisi',
        ]);
        $this->selesai = PengajuanDana::create([
            'jenis' => 'pencairan', 'id_pemohon' => $this->teknisi->id_pengguna, 'nominal' => 50000,
            'status' => 'selesai_ditransfer', 'diproses_pada' => now()->subDay(), ...$rekening,
        ]);
        $this->ditolak = PengajuanDana::create([
            'jenis' => 'pencairan', 'id_pemohon' => $this->teknisi->id_pengguna, 'nominal' => 60000,
            'status' => 'ditolak', 'alasan_penolakan' => 'Rekening salah', ...$rekening,
        ]);
    }

    /** @param  array<string, mixed>  $ubah */
    private function kirim(array $ubah, bool $pulihkan = false): TestResponse
    {
        return $this->postJson(route('admin.pencairan.status'), [
            'pulihkan' => $pulihkan,
            'perubahan' => [$ubah],
        ]);
    }

    public function test_harus_login_admin(): void
    {
        $this->get(route('admin.pencairan'))->assertRedirect(route('admin.login'));
        $this->kirim(['id' => $this->pencairan->id_pengajuan, 'status' => 'Disetujui'])->assertUnauthorized();
        $this->assertSame('menunggu', $this->pencairan->refresh()->status);
    }

    public function test_halaman_tampil_dengan_lencana_pengajuan_menunggu(): void
    {
        $this->masukSebagaiAdmin();

        $this->get(route('admin.pencairan'))
            ->assertOk()
            ->assertSee('Pencairan &amp; Refund', false)
            ->assertSee('Rizky Pratama')
            ->assertSee('Dina Lestari')
            ->assertSee('title="pengajuan menunggu keputusan">2</span>', false);
    }

    public function test_beranda_menampilkan_banner_pengajuan_menunggu(): void
    {
        $this->masukSebagaiAdmin();

        $this->get(route('admin.dashboard'))
            ->assertOk()
            ->assertSee('2 pencairan &amp; refund menunggu', false);
    }

    public function test_daftar_memakai_data_database_dan_jam_wib(): void
    {
        $daftar = array_column(PencairanController::daftarPengajuan(), null, 'id');

        $p = $daftar[(string) $this->pencairan->id_pengajuan];
        $this->assertSame('Pencairan', $p['jenis']);
        $this->assertSame('Teknisi', $p['peran']);
        $this->assertSame(150000.0, $p['nominal']);
        $this->assertSame('Menunggu', $p['status']);
        $this->assertSame('1234567890', $p['tujuan']['nomor']);
        $this->assertSame('10:00 WIB', $p['jam']);

        $r = $daftar[(string) $this->refund->id_pengajuan];
        $this->assertSame('Refund', $r['jenis']);
        $this->assertSame('Pelanggan', $r['peran']);
        $this->assertSame('Tidak ada teknisi', $r['alasan_pengajuan']);
        $this->assertSame('Rekening salah', $daftar[(string) $this->ditolak->id_pengajuan]['alasan']);
        $this->assertSame(2, PencairanController::jumlahMenunggu());
    }

    public function test_setujui_lalu_tandai_selesai_ditransfer_butuh_referensi(): void
    {
        $admin = $this->masukSebagaiAdmin();
        $id = $this->pencairan->id_pengajuan;

        $this->kirim(['id' => $id, 'status' => 'Disetujui'])
            ->assertOk()->assertJson(['ok' => true, 'menunggu' => 1]);
        $this->assertSame('disetujui', $this->pencairan->refresh()->status);
        $this->assertSame($admin->id_pengguna, $this->pencairan->id_admin);

        $this->kirim(['id' => $id, 'status' => 'Selesai Ditransfer', 'referensi' => ' '])
            ->assertStatus(422)->assertJson(['pesan' => 'Referensi transfer wajib diisi.']);

        $this->kirim(['id' => $id, 'status' => 'Selesai Ditransfer', 'referensi' => 'TF-BNI-0021'])
            ->assertOk()
            ->assertJsonPath("catatan.{$id}.status", 'Selesai Ditransfer')
            ->assertJsonPath("catatan.{$id}.referensi", 'TF-BNI-0021')
            ->assertJsonPath("catatan.{$id}.waktu_transfer", '26 Nov 2026, 10:00 WIB');
        $this->assertSame('selesai_ditransfer', $this->pencairan->refresh()->status);
        $this->assertNotNull($this->pencairan->diproses_pada);
    }

    public function test_tidak_bisa_melompat_dari_menunggu_ke_selesai_ditransfer(): void
    {
        $this->masukSebagaiAdmin();
        $id = $this->pencairan->id_pengajuan;

        $this->kirim(['id' => $id, 'status' => 'Selesai Ditransfer', 'referensi' => 'TF-1'])
            ->assertStatus(422)
            ->assertJson(['pesan' => "Pengajuan {$id} tidak bisa diubah dari Menunggu ke Selesai Ditransfer."]);
    }

    public function test_pengajuan_yang_sudah_selesai_tidak_bisa_diubah(): void
    {
        $this->masukSebagaiAdmin();

        $this->kirim(['id' => $this->selesai->id_pengajuan, 'status' => 'Ditolak', 'alasan' => 'Salah'])
            ->assertStatus(422);
        $this->kirim(['id' => $this->ditolak->id_pengajuan, 'status' => 'Disetujui'])
            ->assertStatus(422);
        $this->assertSame('selesai_ditransfer', $this->selesai->refresh()->status);
    }

    public function test_penolakan_wajib_alasan_dan_saldo_teknisi_kembali(): void
    {
        $this->masukSebagaiAdmin();
        $id = $this->pencairan->id_pengajuan;
        $saldoAwal = $this->teknisi->teknisi->saldo();

        $this->kirim(['id' => $id, 'status' => 'Ditolak', 'alasan' => ''])
            ->assertStatus(422)->assertJson(['pesan' => 'Alasan penolakan wajib diisi.']);

        $this->kirim(['id' => $id, 'status' => 'Ditolak', 'alasan' => 'Rekening tidak valid.'])
            ->assertOk()
            ->assertJson(['menunggu' => 1])
            ->assertJsonPath("catatan.{$id}.alasan", 'Rekening tidak valid.');

        $this->assertSame('ditolak', $this->pencairan->refresh()->status);
        $this->assertSame('Rekening tidak valid.', $this->pencairan->alasan_penolakan);
        // Pencairan yang ditolak tidak lagi memotong saldo teknisi.
        $this->assertEqualsWithDelta($saldoAwal + 150000, $this->teknisi->teknisi->saldo(), 0.001);
    }

    public function test_pengajuan_tidak_dikenal_dan_status_tidak_valid_ditolak(): void
    {
        $this->masukSebagaiAdmin();

        $this->kirim(['id' => 999999, 'status' => 'Disetujui'])->assertNotFound();
        $this->kirim(['id' => $this->pencairan->id_pengajuan, 'status' => 'Dibayar'])->assertStatus(422);
    }

    public function test_pulihkan_mengembalikan_status_sebelumnya(): void
    {
        $this->masukSebagaiAdmin();
        $id = $this->pencairan->id_pengajuan;
        $this->beriPendapatan(200000);
        $this->kirim(['id' => $id, 'status' => 'Ditolak', 'alasan' => 'Keliru'])->assertOk();

        $this->kirim(['id' => $id, 'status' => 'Menunggu'], pulihkan: true)
            ->assertOk()
            ->assertJson(['menunggu' => 2])
            ->assertJsonPath("catatan.{$id}.status", 'Menunggu');

        $this->pencairan->refresh();
        $this->assertSame('menunggu', $this->pencairan->status);
        $this->assertNull($this->pencairan->alasan_penolakan);
        $this->assertNull($this->pencairan->diproses_pada);
    }

    public function test_yang_sudah_ditransfer_tidak_bisa_dipulihkan(): void
    {
        $this->masukSebagaiAdmin();
        $id = $this->pencairan->id_pengajuan;
        $this->kirim(['id' => $id, 'status' => 'Disetujui'])->assertOk();
        $this->kirim(['id' => $id, 'status' => 'Selesai Ditransfer', 'referensi' => 'TF-9'])->assertOk();

        foreach (['Menunggu', 'Disetujui', 'Ditolak'] as $status) {
            $this->kirim(['id' => $id, 'status' => $status, 'alasan' => 'x'], pulihkan: true)
                ->assertStatus(422)
                ->assertJson(['pesan' => "Pengajuan {$id} sudah selesai ditransfer dan tidak bisa diubah lagi."]);
        }
        $this->assertSame('TF-9', $this->pencairan->refresh()->referensi_transfer);
    }

    public function test_penolakan_tidak_bisa_dipulihkan_bila_dana_sudah_diajukan_lagi(): void
    {
        $this->masukSebagaiAdmin();
        // Saldo 150.000 terpakai penuh oleh pengajuan ini (50.000 sudah dicairkan).
        $this->beriPendapatan(200000);
        $id = $this->pencairan->id_pengajuan;
        $this->kirim(['id' => $id, 'status' => 'Ditolak', 'alasan' => 'Keliru'])->assertOk();
        PengajuanDana::create([
            'jenis' => 'pencairan', 'id_pemohon' => $this->teknisi->id_pengguna, 'nominal' => 150000,
            'nama_bank' => 'BNI', 'no_rekening' => '1234567890', 'atas_nama' => 'Rizky Pratama',
        ]);

        $this->kirim(['id' => $id, 'status' => 'Menunggu'], pulihkan: true)->assertStatus(422);
        $this->assertSame('ditolak', $this->pencairan->refresh()->status);
    }

    public function test_satu_pengajuan_gagal_membatalkan_semua_perubahan(): void
    {
        $this->masukSebagaiAdmin();

        $this->postJson(route('admin.pencairan.status'), ['perubahan' => [
            ['id' => $this->pencairan->id_pengajuan, 'status' => 'Disetujui'],
            ['id' => $this->selesai->id_pengajuan, 'status' => 'Disetujui'],
        ]])->assertStatus(422);
        $this->assertSame('menunggu', $this->pencairan->refresh()->status);
    }

    private function beriPendapatan(int $jumlah): void
    {
        $pesanan = Pesanan::query()->firstOrFail();
        $pesanan->update(['id_teknisi' => $this->teknisi->id_pengguna]);
        Pendapatan::create([
            'id_pesanan' => $pesanan->id_pesanan, 'id_teknisi' => $this->teknisi->id_pengguna,
            'persentase_platform' => 0, ...Pendapatan::hitung($jumlah, 0),
        ]);
    }
}
