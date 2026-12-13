<?php

namespace Tests\Feature\Api;

use App\Models\Notifikasi;
use App\Models\Pembayaran;
use App\Models\Pengaduan;
use App\Models\PengajuanDana;
use App\Models\Pengguna;
use App\Models\Pesanan;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

/** Ulasan, refund, pengaduan, kotak notifikasi, dan proses Admin terkait. */
class UlasanRefundPengaduanApiTest extends TestCase
{
    use RefreshDatabase;

    private Pengguna $pelanggan;

    private Pengguna $teknisi;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('local');
        $this->pelanggan = Pengguna::create([
            'nama' => 'Dina', 'email' => 'dina@contoh.id', 'no_telepon' => '081111111111',
            'kata_sandi' => 'rahasia123', 'role' => 'pelanggan',
        ]);
        $this->pelanggan->lokasi()->create([
            'label_alamat' => 'Rumah', 'alamat_lengkap' => 'Batam', 'latitude' => 1.1, 'longitude' => 104.0,
        ]);
        $this->teknisi = Pengguna::create([
            'nama' => 'Andi', 'email' => 'andi@contoh.id', 'no_telepon' => '082222222222',
            'kata_sandi' => 'rahasia123', 'role' => 'teknisi',
        ]);
        $this->teknisi->teknisi()->create([
            'jenis_kendaraan' => 'Honda Beat', 'plat_nomor' => 'BP 1 AA', 'nama_bank' => 'BNI',
            'no_rekening' => '1234567890', 'atas_nama' => 'Andi', 'status_verifikasi' => 'terverifikasi',
        ]);
    }

    private function sebagai(Pengguna $p): static
    {
        $this->app['auth']->forgetGuards();

        return $this->actingAs($p, 'sanctum');
    }

    private function pesanan(string $status, string $statusBayar = Pembayaran::BERHASIL): Pesanan
    {
        $p = Pesanan::withoutEvents(fn () => Pesanan::create([
            'id_pelanggan' => $this->pelanggan->id_pengguna,
            'id_lokasi' => $this->pelanggan->lokasi()->value('id_lokasi'),
            'id_teknisi' => $status === Pesanan::DIBATALKAN ? null : $this->teknisi->id_pengguna,
            'jadwal_service' => now(), 'jenis_ac' => 'split', 'pk' => 1,
            'status_pesanan' => $status, 'total_biaya' => 100000,
            'alasan_pembatalan' => $status === Pesanan::DIBATALKAN ? Pesanan::ALASAN_TANPA_TEKNISI : null,
        ]));
        $p->detail()->create(['nama_item' => 'Service AC', 'jumlah' => 1, 'harga' => 100000]);
        Pembayaran::withoutEvents(fn () => $p->pembayaran()->create([
            'jenis_pembayaran' => Pembayaran::AWAL, 'jumlah_bayar' => 100000, 'status_pembayaran' => $statusBayar,
        ]));

        return $p;
    }

    // ---------- Ulasan ----------

    public function test_ulasan_untuk_pesanan_selesai_sekali_saja(): void
    {
        $p = $this->pesanan(Pesanan::SELESAI);

        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$p->id_pesanan}/ulasan", ['rating' => 6])
            ->assertStatus(422);
        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$p->id_pesanan}/ulasan", [
            'rating' => 5, 'ulasan' => '  Rapi dan cepat. ', 'tag' => ['Tepat Waktu', 'Tepat Waktu', 'Ramah'],
        ])->assertOk()
            ->assertJsonPath('data.ulasan.rating', 5)
            ->assertJsonPath('data.ulasan.ulasan', 'Rapi dan cepat.')
            ->assertJsonPath('data.ulasan.tag', ['Tepat Waktu', 'Ramah']);

        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$p->id_pesanan}/ulasan", ['rating' => 4])
            ->assertStatus(409)->assertJsonPath('kode', 'sudah_diulas');

        // Teknisi diberi tahu dan melihat rating di riwayatnya.
        $this->assertTrue(Notifikasi::query()->where('id_penerima', $this->teknisi->id_pengguna)
            ->where('tipe_notifikasi', 'ulasan_baru')->exists());
        $p->pendapatan()->create([
            'id_teknisi' => $this->teknisi->id_pengguna, 'persentase_platform' => 10,
            'pendapatan_platform' => 10000, 'pendapatan_teknisi' => 90000,
        ]);
        $this->sebagai($this->teknisi)->getJson('/api/teknisi/riwayat')->assertOk()
            ->assertJsonPath('data.0.rating', 5);

        // Disembunyikan Admin: rating tidak tampil ke teknisi.
        $p->ratingUlasan->update(['ditampilkan' => false]);
        $this->sebagai($this->teknisi)->getJson('/api/teknisi/riwayat')->assertJsonPath('data.0.rating', null);
    }

    public function test_rating_teknisi_rata_rata_ulasan_yang_ditampilkan(): void
    {
        $aktif = $this->pesanan(Pesanan::DIKERJAKAN);
        $this->sebagai($this->pelanggan)->getJson("/api/pesanan/{$aktif->id_pesanan}")
            ->assertJsonPath('data.teknisi.rating', null)
            ->assertJsonPath('data.teknisi.jumlah_ulasan', 0);

        $this->pesanan(Pesanan::SELESAI)->ratingUlasan()->create(['rating' => 5]);
        $this->pesanan(Pesanan::SELESAI)->ratingUlasan()->create(['rating' => 4]);
        // Disembunyikan Admin: tidak dihitung.
        $this->pesanan(Pesanan::SELESAI)->ratingUlasan()->create(['rating' => 1, 'ditampilkan' => false]);

        $this->sebagai($this->pelanggan)->getJson("/api/pesanan/{$aktif->id_pesanan}")
            ->assertJsonPath('data.teknisi.rating', 4.5)
            ->assertJsonPath('data.teknisi.jumlah_ulasan', 2);
    }

    public function test_ulasan_ditolak_bila_pesanan_belum_selesai_atau_milik_orang_lain(): void
    {
        $p = $this->pesanan(Pesanan::DIKERJAKAN);
        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$p->id_pesanan}/ulasan", ['rating' => 5])
            ->assertStatus(409)->assertJsonPath('kode', 'pesanan_belum_selesai');

        $selesai = $this->pesanan(Pesanan::SELESAI);
        $lain = Pengguna::create([
            'nama' => 'Lain', 'email' => 'lain@contoh.id', 'no_telepon' => '083333333333',
            'kata_sandi' => 'rahasia123', 'role' => 'pelanggan',
        ]);
        $this->sebagai($lain)->postJson("/api/pesanan/{$selesai->id_pesanan}/ulasan", ['rating' => 5])
            ->assertNotFound();
    }

    // ---------- Refund ----------

    public function test_refund_dana_tertahan_lalu_diproses_admin(): void
    {
        $p = $this->pesanan(Pesanan::DIBATALKAN, Pembayaran::TERTAHAN);
        $data = ['nama_bank' => 'DANA', 'no_rekening' => '081111111111', 'atas_nama' => 'Dina'];

        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$p->id_pesanan}/refund", [...$data, 'no_rekening' => '08-11'])
            ->assertStatus(422);
        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$p->id_pesanan}/refund", $data)
            ->assertOk()
            ->assertJsonPath('data.refund.status', 'menunggu')
            ->assertJsonPath('data.refund.nominal', 100000)
            ->assertJsonPath('data.refund.nama_bank', 'DANA');
        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$p->id_pesanan}/refund", $data)
            ->assertStatus(409)->assertJsonPath('kode', 'refund_sudah_diajukan');

        $refund = PengajuanDana::query()->where('jenis', 'refund')->firstOrFail();
        $this->assertSame(Pesanan::ALASAN_TANPA_TEKNISI, $refund->alasan);

        // Admin menyetujui lalu mentransfer dengan referensi.
        $this->app['auth']->forgetGuards();
        $this->masukSebagaiAdmin();
        $this->postJson(route('admin.pencairan.status'), [
            'perubahan' => [['id' => $refund->id_pengajuan, 'status' => 'Disetujui']],
        ])->assertOk();
        $this->postJson(route('admin.pencairan.status'), [
            'perubahan' => [['id' => $refund->id_pengajuan, 'status' => 'Selesai Ditransfer', 'referensi' => 'TF-DANA-77']],
        ])->assertOk()->assertJsonPath("catatan.{$refund->id_pengajuan}.referensi", 'TF-DANA-77');

        $this->assertSame('TF-DANA-77', $refund->refresh()->referensi_transfer);
        $this->assertSame(Pembayaran::DIKEMBALIKAN, $p->pembayaran()->value('status_pembayaran'));
        $judul = Notifikasi::query()->where('id_penerima', $this->pelanggan->id_pengguna)
            ->where('tipe_notifikasi', 'refund')->pluck('judul')->all();
        $this->assertSame(['Refund disetujui', 'Refund sudah ditransfer'], $judul);
        $this->get(route('admin.pencairan'))->assertOk()->assertSee('TF-DANA-77');

        $this->sebagai($this->pelanggan)->getJson("/api/pesanan/{$p->id_pesanan}")
            ->assertJsonPath('data.refund.status', 'selesai_ditransfer')
            ->assertJsonPath('data.refund.referensi_transfer', 'TF-DANA-77');
    }

    public function test_refund_ditolak_admin_bisa_diajukan_ulang(): void
    {
        $p = $this->pesanan(Pesanan::DIBATALKAN, Pembayaran::TERTAHAN);
        $data = ['nama_bank' => 'BCA', 'no_rekening' => '1234567', 'atas_nama' => 'Dina'];
        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$p->id_pesanan}/refund", $data)->assertOk();
        $refund = PengajuanDana::query()->firstOrFail();

        $this->app['auth']->forgetGuards();
        $this->masukSebagaiAdmin();
        $this->postJson(route('admin.pencairan.status'), [
            'perubahan' => [['id' => $refund->id_pengajuan, 'status' => 'Ditolak', 'alasan' => 'Nama tidak sesuai.']],
        ])->assertOk();

        $this->sebagai($this->pelanggan)->getJson("/api/pesanan/{$p->id_pesanan}")
            ->assertJsonPath('data.refund.status', 'ditolak')
            ->assertJsonPath('data.refund.alasan_penolakan', 'Nama tidak sesuai.');
        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$p->id_pesanan}/refund", $data)
            ->assertOk()->assertJsonPath('data.refund.status', 'menunggu');
    }

    public function test_refund_hanya_untuk_dana_tertahan(): void
    {
        $belumBayar = $this->pesanan(Pesanan::DIBATALKAN, Pembayaran::KEDALUWARSA);
        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$belumBayar->id_pesanan}/refund", [
            'nama_bank' => 'BCA', 'no_rekening' => '1234567', 'atas_nama' => 'Dina',
        ])->assertStatus(409)->assertJsonPath('kode', 'tidak_bisa_refund');
    }

    public function test_pencairan_teknisi_diberi_tahu_saat_diproses_admin(): void
    {
        $cair = PengajuanDana::create([
            'jenis' => 'pencairan', 'id_pemohon' => $this->teknisi->id_pengguna, 'nominal' => 150000,
            'nama_bank' => 'BNI', 'no_rekening' => '1234567890', 'atas_nama' => 'Andi',
        ]);
        $this->masukSebagaiAdmin();
        $this->postJson(route('admin.pencairan.status'), [
            'perubahan' => [['id' => $cair->id_pengajuan, 'status' => 'Ditolak', 'alasan' => 'Rekening salah.']],
        ])->assertOk();

        $n = Notifikasi::query()->where('id_penerima', $this->teknisi->id_pengguna)->firstOrFail();
        $this->assertSame('pencairan', $n->tipe_notifikasi);
        $this->assertSame('Pencairan ditolak', $n->judul);
        $this->assertSame('Alasan: Rekening salah.', $n->isi_notifikasi);
    }

    // ---------- Pengaduan ----------

    public function test_pengaduan_dengan_foto_bukti_lalu_tampil_di_riwayat_dan_admin(): void
    {
        $p = $this->pesanan(Pesanan::SELESAI);

        $this->sebagai($this->pelanggan)->post('/api/pengaduan', [
            'jenis_pengaduan' => 'Hasil Servis Kurang Dingin',
            'deskripsi' => 'AC masih kurang dingin setelah diservis.',
            'id_pesanan' => $p->id_pesanan,
            'bukti' => [UploadedFile::fake()->image('a.jpg'), UploadedFile::fake()->image('b.png')],
        ], ['Accept' => 'application/json'])->assertCreated()
            ->assertJsonPath('data.status', 'diajukan')
            ->assertJsonPath('data.jumlah_bukti', 2);

        $aduan = Pengaduan::query()->firstOrFail();
        foreach ($aduan->bukti as $path) {
            Storage::disk('local')->assertExists($path);
        }

        $this->sebagai($this->pelanggan)->getJson('/api/pengaduan')->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.label_status', 'Menunggu ditinjau');

        $this->app['auth']->forgetGuards();
        $this->masukSebagaiAdmin();
        $this->get(route('admin.pengaduan'))->assertOk()->assertSee('Hasil Servis Kurang Dingin');
    }

    public function test_pengaduan_validasi(): void
    {
        $this->sebagai($this->pelanggan)->postJson('/api/pengaduan', ['jenis_pengaduan' => 'Lainnya'])
            ->assertStatus(422)->assertJsonValidationErrors('deskripsi');

        // Pesanan orang lain tidak bisa dirujuk.
        $lain = Pengguna::create([
            'nama' => 'Lain', 'email' => 'lain@contoh.id', 'no_telepon' => '083333333333',
            'kata_sandi' => 'rahasia123', 'role' => 'pelanggan',
        ]);
        $p = $this->pesanan(Pesanan::SELESAI);
        $this->sebagai($lain)->postJson('/api/pengaduan', [
            'jenis_pengaduan' => 'Lainnya', 'deskripsi' => 'x', 'id_pesanan' => $p->id_pesanan,
        ])->assertStatus(422)->assertJsonValidationErrors('id_pesanan');

        $this->sebagai($this->pelanggan)->post('/api/pengaduan', [
            'jenis_pengaduan' => 'Lainnya', 'deskripsi' => 'x',
            'bukti' => array_fill(0, 4, UploadedFile::fake()->image('a.jpg')),
        ], ['Accept' => 'application/json'])->assertStatus(422);
    }

    // ---------- Notifikasi ----------

    public function test_kotak_notifikasi_dan_tandai_dibaca(): void
    {
        foreach (['Satu', 'Dua'] as $judul) {
            Notifikasi::create([
                'id_penerima' => $this->pelanggan->id_pengguna, 'judul' => $judul,
                'tipe_notifikasi' => 'pesanan', 'isi_notifikasi' => "Isi {$judul}",
            ]);
        }
        $milikLain = Notifikasi::create([
            'id_penerima' => $this->teknisi->id_pengguna, 'judul' => 'Rahasia',
            'tipe_notifikasi' => 'pesanan', 'isi_notifikasi' => '-',
        ]);

        $res = $this->sebagai($this->pelanggan)->getJson('/api/notifikasi')->assertOk()
            ->assertJsonPath('belum_dibaca', 2)
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.judul', 'Dua');

        $this->sebagai($this->pelanggan)->postJson('/api/notifikasi/'.$res->json('data.0.id').'/dibaca')->assertOk();
        $this->sebagai($this->pelanggan)->getJson('/api/notifikasi')->assertJsonPath('belum_dibaca', 1)
            ->assertJsonPath('data.0.dibaca', true);

        $this->sebagai($this->pelanggan)->postJson("/api/notifikasi/{$milikLain->id_notifikasi}/dibaca")->assertNotFound();

        $this->sebagai($this->pelanggan)->postJson('/api/notifikasi/dibaca-semua')->assertOk();
        $this->sebagai($this->pelanggan)->getJson('/api/notifikasi')->assertJsonPath('belum_dibaca', 0);
        $this->assertFalse($milikLain->refresh()->status_dibaca);
    }

    // ---------- Dashboard WIB ----------

    public function test_dashboard_mengelompokkan_pesanan_per_hari_wib(): void
    {
        // 26 Nov 18:00 UTC = 27 Nov 01:00 WIB.
        $this->travelTo(Carbon::parse('2026-11-27 03:00:00', 'UTC'));
        $p = $this->pesanan(Pesanan::SELESAI);
        $p->forceFill(['dibuat_pada' => Carbon::parse('2026-11-26 18:00:00', 'UTC')])->saveQuietly();

        $this->masukSebagaiAdmin();
        $data = $this->get(route('admin.dashboard'))->assertOk()->viewData('periode');
        $minggu = $data['7hari']['grafik'];
        $i = array_search('27 Nov', $minggu['labels'], true);
        $this->assertNotFalse($i);
        $this->assertSame(1, $minggu['selesai'][$i]);
        $this->assertSame(0, $minggu['selesai'][array_search('26 Nov', $minggu['labels'], true)]);
    }
}
