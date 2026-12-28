<?php

namespace Tests\Feature\Api;

use App\Models\Layanan;
use App\Models\Notifikasi;
use App\Models\Pembayaran;
use App\Models\Pendapatan;
use App\Models\Pengguna;
use App\Models\Pesanan;
use App\Services\AlurPesanan;
use Database\Seeders\LayananSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Storage;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

class AlurTeknisiApiTest extends TestCase
{
    use RefreshDatabase;

    private Pengguna $pelanggan;

    /** Lokasi pelanggan: Batam Centre. */
    private const LAT = 1.1283;

    private const LNG = 104.0530;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(LayananSeeder::class);
        $this->freezeSecond();
        Storage::fake('local');
        $this->pelanggan = $this->akun('pelanggan', 'dina');
        $this->pelanggan->lokasi()->create([
            'label_alamat' => 'Rumah', 'alamat_lengkap' => 'Jl. Engku Putri No. 12',
            'latitude' => self::LAT, 'longitude' => self::LNG,
        ]);
    }

    private function akun(string $role, string $nama): Pengguna
    {
        static $no = 10;
        $no++;

        return Pengguna::create([
            'nama' => ucfirst($nama), 'email' => "$nama@contoh.id", 'no_telepon' => '0812000000'.$no,
            'kata_sandi' => 'rahasia123', 'role' => $role,
        ]);
    }

    /** Teknisi terverifikasi, online, di titik tertentu. */
    private function teknisi(string $nama, float $lat, float $lng, array $ubah = []): Pengguna
    {
        $p = $this->akun('teknisi', $nama);
        $p->teknisi()->create([
            'jenis_kendaraan' => 'Honda Beat', 'plat_nomor' => 'BP 1 AA', 'nama_bank' => 'BNI',
            'no_rekening' => '123456', 'atas_nama' => $nama, 'status_verifikasi' => 'terverifikasi',
            'status_ketersediaan' => 'tersedia', 'latitude' => $lat, 'longitude' => $lng,
            'lokasi_diperbarui_pada' => now(), ...$ubah,
        ]);

        return $p;
    }

    /** Kirim permintaan sebagai pengguna tertentu (guard dibersihkan tiap kali). */
    private function sebagai(Pengguna $p): static
    {
        $this->app['auth']->forgetGuards();

        return $this->actingAs($p, 'sanctum');
    }

    /** Pelanggan memesan lalu membayar biaya awal (simulasi). */
    private function pesanDanBayar(string $layanan = 'Service AC'): int
    {
        $res = $this->sebagai($this->pelanggan)->postJson('/api/pesanan', [
            'id_layanan' => Layanan::where('nama_layanan', $layanan)->value('id_layanan'),
            'jumlah_unit' => 1, 'jenis_ac' => 'split', 'pk' => 1,
            'id_lokasi' => $this->pelanggan->lokasi()->value('id_lokasi'),
            'jadwal_service' => now()->toIso8601String(),
        ])->assertCreated();
        $id = $res->json('data.id');

        $this->sebagai($this->pelanggan)
            ->postJson("/api/pesanan/{$id}/pembayaran/{$res->json('data.pembayaran.0.id')}/simulasi-lunas")
            ->assertOk()->assertJsonPath('data.pembayaran.0.status', 'berhasil');

        return $id;
    }

    private function tawaranUntuk(Pengguna $t): TestResponse
    {
        return $this->sebagai($t)->getJson('/api/teknisi/tawaran');
    }

    private function sampaiPengecekan(Pengguna $t, int $id): void
    {
        $this->sebagai($t)->postJson("/api/teknisi/tawaran/{$id}/terima")->assertOk();
        $this->sebagai($t)->postJson("/api/teknisi/pekerjaan/{$id}/tiba")->assertOk()->assertJsonPath('data.status', 'tiba');
        $this->sebagai($t)->postJson("/api/teknisi/pekerjaan/{$id}/pengecekan")->assertOk()
            ->assertJsonPath('data.status', 'pengecekan_awal');
    }

    private function selesaikan(Pengguna $t, int $id): TestResponse
    {
        return $this->sebagai($t)->post("/api/teknisi/pekerjaan/{$id}/selesai", [
            'foto_sebelum' => UploadedFile::fake()->image('a.jpg'),
            'foto_sesudah' => UploadedFile::fake()->image('b.jpg'),
            'catatan' => 'Kapasitor diganti, AC dingin kembali.',
        ], ['Accept' => 'application/json']);
    }

    // ---------- Tawaran ----------

    public function test_pesanan_belum_dibayar_tidak_ditawarkan(): void
    {
        $t = $this->teknisi('andi', 1.13, 104.05);
        $this->sebagai($this->pelanggan)->postJson('/api/pesanan', [
            'id_layanan' => 1, 'jumlah_unit' => 1, 'jenis_ac' => 'split', 'pk' => 1,
            'id_lokasi' => $this->pelanggan->lokasi()->value('id_lokasi'),
            'jadwal_service' => now()->toIso8601String(),
        ])->assertCreated();

        $this->tawaranUntuk($t)->assertOk()->assertJsonPath('data', null);
    }

    public function test_ditawarkan_ke_teknisi_terdekat_yang_memenuhi_syarat(): void
    {
        $jauh = $this->teknisi('budi', 1.16, 104.08);           // ~4,6 km
        $dekat = $this->teknisi('andi', 1.135, 104.045);        // ~1,2 km
        $offline = $this->teknisi('cici', 1.1284, 104.0531, ['status_ketersediaan' => 'tidak_tersedia']);
        $lama = $this->teknisi('dedi', 1.1285, 104.0532, ['lokasi_diperbarui_pada' => now()->subHour()]);
        $belum = $this->teknisi('eko', 1.1286, 104.0533, ['status_verifikasi' => 'menunggu']);
        $id = $this->pesanDanBayar();

        $this->tawaranUntuk($dekat)->assertOk()
            ->assertJsonPath('data.id', $id)
            ->assertJsonPath('data.layanan', 'Service AC')
            ->assertJsonPath('data.bisa_biaya_tambahan', true)
            ->assertJsonPath('data.biaya_awal', 100000)
            ->assertJsonPath('data.pelanggan.nama', 'Dina')
            ->assertJsonPath('data.pelanggan.no_telepon', null)
            ->assertJsonPath('data.tawaran.sisa_detik', 30);
        $this->assertEqualsWithDelta(1.2, $this->tawaranUntuk($dekat)->json('data.jarak_km'), 0.3);

        foreach ([$jauh, $offline, $lama] as $t) {
            $this->tawaranUntuk($t)->assertJsonPath('data', null);
        }
        $this->sebagai($belum)->getJson('/api/teknisi/tawaran')->assertForbidden();
    }

    public function test_ditolak_atau_lewat_batas_pindah_ke_teknisi_berikutnya(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $b = $this->teknisi('budi', 1.16, 104.08);
        $id = $this->pesanDanBayar();

        $this->sebagai($a)->postJson("/api/teknisi/tawaran/{$id}/tolak")->assertOk();
        $this->tawaranUntuk($b)->assertJsonPath('data.id', $id);

        // Budi tidak menjawab 30 detik: pesanan kembali dicari, Andi sudah menolak.
        $this->travel(31)->seconds();
        $this->tawaranUntuk($b)->assertJsonPath('data', null);
        $this->tawaranUntuk($a)->assertJsonPath('data', null);
        $this->assertEqualsCanonicalizing(
            [$a->id_pengguna, $b->id_pengguna],
            Pesanan::find($id)->teknisi_menolak,
        );
    }

    public function test_terima_tawaran_teknisi_tampil_ke_pelanggan(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $id = $this->pesanDanBayar();

        $this->sebagai($a)->postJson("/api/teknisi/tawaran/{$id}/terima")->assertOk()
            ->assertJsonPath('data.status', 'menuju_lokasi')
            ->assertJsonPath('data.pelanggan.no_telepon', $this->pelanggan->no_telepon);

        $this->sebagai($this->pelanggan)->getJson("/api/pesanan/{$id}")->assertOk()
            ->assertJsonPath('data.status', 'menuju_lokasi')
            ->assertJsonPath('data.label_status', 'Teknisi Menuju Lokasi')
            ->assertJsonPath('data.teknisi.nama', 'Andi')
            ->assertJsonPath('data.teknisi.plat_nomor', 'BP 1 AA')
            ->assertJsonPath('data.teknisi.lokasi.latitude', 1.135)
            ->assertJsonPath('data.bisa_dibatalkan', false);
    }

    public function test_pelanggan_melacak_posisi_teknisi_sampai_mulai_pengecekan(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $id = $this->pesanDanBayar();
        $this->sebagai($a)->postJson("/api/teknisi/tawaran/{$id}/terima")->assertOk();

        // Teknisi bergerak: pelanggan melihat posisi terbaru.
        $this->sebagai($a)->putJson('/api/teknisi/lokasi', ['latitude' => 1.13, 'longitude' => 104.05])->assertOk();
        $this->sebagai($this->pelanggan)->getJson("/api/pesanan/{$id}")
            ->assertJsonPath('data.teknisi.lokasi.latitude', 1.13)
            ->assertJsonPath('data.teknisi.lokasi.longitude', 104.05);

        // Tiba: posisi masih dibagikan.
        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$id}/tiba")->assertOk();
        $this->sebagai($this->pelanggan)->getJson("/api/pesanan/{$id}")
            ->assertJsonPath('data.teknisi.lokasi.latitude', 1.13);

        // Mulai pengecekan: posisi tidak dibagikan lagi.
        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$id}/pengecekan")->assertOk();
        $this->sebagai($this->pelanggan)->getJson("/api/pesanan/{$id}")
            ->assertJsonPath('data.teknisi.lokasi', null);
    }

    public function test_foto_kondisi_ac_dilihat_teknisi_yang_ditawari(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $lain = $this->teknisi('budi', 1.5, 104.5, ['status_ketersediaan' => 'tidak_tersedia']);

        $res = $this->sebagai($this->pelanggan)->postJson('/api/pesanan', [
            'id_layanan' => Layanan::where('nama_layanan', 'Service AC')->value('id_layanan'),
            'jumlah_unit' => 1, 'jenis_ac' => 'split', 'pk' => 1,
            'id_lokasi' => $this->pelanggan->lokasi()->value('id_lokasi'),
            'jadwal_service' => now()->toIso8601String(),
        ])->assertCreated();
        $id = $res->json('data.id');

        // Pelanggan mengunggah foto kondisi AC sebelum membayar.
        $this->sebagai($this->pelanggan)->post("/api/pesanan/{$id}/foto-kondisi", [
            'foto' => UploadedFile::fake()->image('ac.jpg'),
        ], ['Accept' => 'application/json'])->assertOk()
            ->assertJsonCount(1, 'data.foto_kondisi');
        $this->sebagai($this->pelanggan)->post("/api/pesanan/{$id}/foto-kondisi", [
            'foto' => UploadedFile::fake()->create('catatan.pdf', 10, 'application/pdf'),
        ], ['Accept' => 'application/json'])->assertStatus(422);

        $this->sebagai($this->pelanggan)
            ->postJson("/api/pesanan/{$id}/pembayaran/{$res->json('data.pembayaran.0.id')}/simulasi-lunas")
            ->assertOk();

        // Teknisi yang ditawari melihat foto di tawaran dan bisa membukanya.
        $tawaran = $this->tawaranUntuk($a)->assertJsonPath('data.id', $id)
            ->assertJsonPath('data.foto.0.tahap', 'kondisi');
        $idFoto = $tawaran->json('data.foto.0.id');
        $this->sebagai($a)->get("/api/pesanan/{$id}/foto/{$idFoto}")->assertOk();
        // Teknisi lain tidak bisa.
        $this->sebagai($lain)->get("/api/pesanan/{$id}/foto/{$idFoto}")->assertNotFound();

        // Maksimal 3 foto kondisi.
        foreach ([2, 3] as $n) {
            $this->sebagai($this->pelanggan)->post("/api/pesanan/{$id}/foto-kondisi", [
                'foto' => UploadedFile::fake()->image("ac{$n}.png"),
            ], ['Accept' => 'application/json'])->assertOk()->assertJsonCount($n, 'data.foto_kondisi');
        }
        $this->sebagai($this->pelanggan)->post("/api/pesanan/{$id}/foto-kondisi", [
            'foto' => UploadedFile::fake()->image('ac4.png'),
        ], ['Accept' => 'application/json'])->assertStatus(422)
            ->assertJsonPath('kode', 'foto_kondisi_penuh');

        // Setelah diterima, foto tetap bisa dibuka teknisi pesanan ini.
        $this->sebagai($a)->postJson("/api/teknisi/tawaran/{$id}/terima")->assertOk()
            ->assertJsonCount(3, 'data.foto');
        $this->sebagai($a)->get("/api/pesanan/{$id}/foto/{$idFoto}")->assertOk();
    }

    public function test_foto_kondisi_ditolak_setelah_pesanan_berakhir(): void
    {
        $res = $this->sebagai($this->pelanggan)->postJson('/api/pesanan', [
            'id_layanan' => Layanan::where('nama_layanan', 'Cuci AC')->value('id_layanan'),
            'jumlah_unit' => 1, 'jenis_ac' => 'split', 'pk' => 1,
            'id_lokasi' => $this->pelanggan->lokasi()->value('id_lokasi'),
            'jadwal_service' => now()->toIso8601String(),
        ])->assertCreated();
        $id = $res->json('data.id');
        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$id}/batal")->assertOk();

        $this->sebagai($this->pelanggan)->post("/api/pesanan/{$id}/foto-kondisi", [
            'foto' => UploadedFile::fake()->image('ac.jpg'),
        ], ['Accept' => 'application/json'])->assertStatus(409)
            ->assertJsonPath('kode', 'pesanan_berakhir');
    }

    public function test_chat_pelanggan_dan_teknisi_selama_pesanan_berjalan(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $id = $this->pesanDanBayar();

        // Belum ada teknisi: chat belum bisa dipakai.
        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$id}/pesan", ['isi' => 'Halo'])
            ->assertStatus(409)->assertJsonPath('kode', 'chat_ditutup');

        $this->sebagai($a)->postJson("/api/teknisi/tawaran/{$id}/terima")->assertOk();

        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$id}/pesan", ['isi' => '  Pagar hitam ya, Pak  '])
            ->assertCreated()
            ->assertJsonPath('data.isi', 'Pagar hitam ya, Pak')
            ->assertJsonPath('data.dari_saya', true);
        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$id}/pesan", ['isi' => '   '])
            ->assertStatus(422);

        // Teknisi menerima notifikasi pesan baru.
        $notif = Notifikasi::query()->where('id_penerima', $a->id_pengguna)
            ->where('tipe_notifikasi', 'pesan')->first();
        $this->assertNotNull($notif);
        $this->assertSame('Pesan dari Dina', $notif->judul);

        // Teknisi membaca (pesan pelanggan ditandai dibaca) lalu membalas.
        $daftar = $this->sebagai($a)->getJson("/api/pesanan/{$id}/pesan")->assertOk()
            ->assertJsonPath('bisa_kirim', true)
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.dari_saya', false);
        $idPertama = $daftar->json('data.0.id');
        $this->sebagai($a)->postJson("/api/pesanan/{$id}/pesan", ['isi' => 'Siap, 10 menit lagi'])
            ->assertCreated();

        // Pelanggan hanya mengambil pesan yang lebih baru.
        $this->sebagai($this->pelanggan)->getJson("/api/pesanan/{$id}/pesan?setelah={$idPertama}")
            ->assertOk()->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.isi', 'Siap, 10 menit lagi')
            ->assertJsonPath('data.0.dari_saya', false);
        $this->sebagai($this->pelanggan)->getJson("/api/pesanan/{$id}/pesan")
            ->assertJsonPath('data.0.dibaca', true);

        // Pengguna lain tidak bisa membaca maupun mengirim.
        $lain = $this->teknisi('budi', 1.2, 104.1);
        $this->sebagai($lain)->getJson("/api/pesanan/{$id}/pesan")->assertNotFound();
        $this->sebagai($lain)->postJson("/api/pesanan/{$id}/pesan", ['isi' => 'x'])->assertNotFound();
    }

    public function test_chat_ditutup_setelah_pesanan_selesai_tapi_riwayat_tetap_bisa_dibaca(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $id = $this->pesanDanBayar('Cuci AC');
        $this->sampaiPengecekan($a, $id);
        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$id}/pesan", ['isi' => 'Terima kasih'])
            ->assertCreated();
        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$id}/tanpa-biaya")->assertOk();
        $this->selesaikan($a, $id)->assertOk();
        $this->assertSame(Pesanan::SELESAI, Pesanan::find($id)->status_pesanan);

        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$id}/pesan", ['isi' => 'Halo lagi'])
            ->assertStatus(409);
        $this->sebagai($this->pelanggan)->getJson("/api/pesanan/{$id}/pesan")->assertOk()
            ->assertJsonPath('bisa_kirim', false)
            ->assertJsonCount(1, 'data');
    }

    public function test_rute_jalan_dari_osrm_ditampilkan_dan_disimpan_sementara(): void
    {
        config(['services.rute.aktif' => true, 'services.rute.osrm_url' => 'https://osrm.contoh']);
        Http::fake([
            'osrm.contoh/route/v1/driving/*' => Http::response([
                'code' => 'Ok',
                'routes' => [[
                    'distance' => 2345.6,
                    'duration' => 412.3,
                    'geometry' => ['type' => 'LineString', 'coordinates' => [
                        [104.045, 1.135], [104.048, 1.131], [104.053, 1.1283],
                    ]],
                ]],
            ]),
        ]);
        $a = $this->teknisi('andi', 1.135, 104.045);
        $id = $this->pesanDanBayar();
        $this->sebagai($a)->postJson("/api/teknisi/tawaran/{$id}/terima")->assertOk();

        $this->sebagai($this->pelanggan)->getJson("/api/pesanan/{$id}")->assertOk()
            ->assertJsonPath('data.teknisi.lokasi.rute.jarak_meter', 2346)
            ->assertJsonPath('data.teknisi.lokasi.rute.durasi_detik', 412)
            // GeoJSON [lng, lat] dibalik menjadi [lat, lng].
            ->assertJsonPath('data.teknisi.lokasi.rute.titik.0', [1.135, 104.045])
            ->assertJsonCount(3, 'data.teknisi.lokasi.rute.titik');

        // Pemeriksaan berikutnya dengan posisi sama tidak memanggil OSRM lagi.
        $this->sebagai($this->pelanggan)->getJson("/api/pesanan/{$id}")->assertOk();
        Http::assertSentCount(1);
        Http::assertSent(fn ($r) => str_contains($r->url(), '/route/v1/driving/104.045,1.135;')
            && $r->header('User-Agent') === ['ACare/1.0']);

        // Teknisi tiba: rute tidak dihitung lagi.
        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$id}/tiba")->assertOk();
        $this->sebagai($this->pelanggan)->getJson("/api/pesanan/{$id}")
            ->assertJsonPath('data.teknisi.lokasi.rute', null);
    }

    public function test_rute_kosong_bila_osrm_gagal(): void
    {
        config(['services.rute.aktif' => true, 'services.rute.osrm_url' => 'https://osrm.contoh']);
        Http::fake(['osrm.contoh/*' => Http::response(['code' => 'NoRoute'], 400)]);
        $a = $this->teknisi('andi', 1.135, 104.045);
        $id = $this->pesanDanBayar();
        $this->sebagai($a)->postJson("/api/teknisi/tawaran/{$id}/terima")->assertOk();

        $this->sebagai($this->pelanggan)->getJson("/api/pesanan/{$id}")->assertOk()
            ->assertJsonPath('data.teknisi.lokasi.latitude', 1.135)
            ->assertJsonPath('data.teknisi.lokasi.rute', null);
    }

    public function test_tawaran_kedaluwarsa_tidak_bisa_diterima(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $id = $this->pesanDanBayar();
        $this->travel(31)->seconds();

        $this->sebagai($a)->postJson("/api/teknisi/tawaran/{$id}/terima")
            ->assertStatus(409)->assertJsonPath('kode', 'tawaran_tidak_berlaku');
    }

    public function test_teknisi_yang_sedang_bekerja_tidak_ditawari(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $id = $this->pesanDanBayar();
        $this->sebagai($a)->postJson("/api/teknisi/tawaran/{$id}/terima")->assertOk();

        $lain = $this->akun('pelanggan', 'eka');
        $lain->lokasi()->create(['label_alamat' => 'R', 'alamat_lengkap' => 'X', 'latitude' => self::LAT, 'longitude' => self::LNG]);
        $this->pelanggan = $lain;
        $this->pesanDanBayar();

        $this->tawaranUntuk($a)->assertJsonPath('data', null);
        $this->sebagai($a)->putJson('/api/teknisi/status', ['online' => false])
            ->assertStatus(409)->assertJsonPath('kode', 'masih_ada_pekerjaan');
    }

    public function test_tanpa_teknisi_selama_15_menit_pesanan_batal_dana_tertahan(): void
    {
        $id = $this->pesanDanBayar();
        $this->travel(16)->minutes();

        $this->artisan('pesanan:proses')->assertSuccessful();

        $this->sebagai($this->pelanggan)->getJson("/api/pesanan/{$id}")
            ->assertJsonPath('data.status', 'dibatalkan')
            ->assertJsonPath('data.alasan_pembatalan', 'Tidak ada teknisi yang menerima dalam batas waktu')
            ->assertJsonPath('data.pembayaran.0.status', 'tertahan');
    }

    // ---------- Pekerjaan ----------

    public function test_alur_lengkap_biaya_perbaikan_dibayar_saat_disetujui(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $id = $this->pesanDanBayar();
        $this->sampaiPengecekan($a, $id);

        $this->sebagai($a)->post("/api/teknisi/pekerjaan/{$id}/foto-pemeriksaan",
            ['foto' => UploadedFile::fake()->image('cek.jpg')], ['Accept' => 'application/json'])
            ->assertOk()->assertJsonPath('data.foto.0.tahap', 'pemeriksaan');

        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$id}/biaya", [
            'item' => [
                ['nama' => 'Ganti kapasitor', 'jenis' => 'suku_cadang', 'harga' => 85000],
                ['nama' => 'Jasa penggantian', 'jenis' => 'jasa', 'harga' => 50000],
            ],
            'catatan' => 'Kapasitor lemah.',
        ])->assertOk()->assertJsonPath('data.status', 'menunggu_persetujuan_biaya');

        $this->sebagai($this->pelanggan)->getJson("/api/pesanan/{$id}")
            ->assertJsonPath('data.label_status', 'Pengecekan')
            ->assertJsonPath('data.biaya.status_biaya', 'menunggu')
            ->assertJsonPath('data.biaya.rincian.1.ditagih', false)
            ->assertJsonPath('data.biaya.catatan_teknisi', 'Kapasitor lemah.');

        // Disetujui: biaya perbaikan langsung ditagih (transaksi kedua),
        // teknisi menunggu pembayaran sebelum memperbaiki.
        $res = $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$id}/biaya", ['setuju' => true])
            ->assertOk()
            ->assertJsonPath('data.status', 'menunggu_pembayaran')
            ->assertJsonPath('data.biaya.total', 235000)
            ->assertJsonPath('data.biaya.rincian.1.ditagih', true)
            ->assertJsonPath('data.biaya.batas_bayar', now()->addMinutes(15)->toIso8601String())
            ->assertJsonPath('data.pembayaran.1.jenis', 'pelunasan')
            ->assertJsonPath('data.pembayaran.1.jumlah', 135000)
            ->assertJsonPath('data.pembayaran.1.status', 'menunggu');

        // Teknisi masih sibuk di lokasi dan belum bisa menyelesaikan.
        $this->sebagai($a)->getJson('/api/teknisi/pekerjaan')
            ->assertJsonPath('data.status', 'menunggu_pembayaran');
        $this->selesaikan($a, $id)->assertStatus(409);

        $this->sebagai($this->pelanggan)
            ->postJson("/api/pesanan/{$id}/pembayaran/{$res->json('data.pembayaran.1.id')}/simulasi-lunas")
            ->assertOk()->assertJsonPath('data.status', 'dikerjakan');

        // Semua sudah dibayar: selesai langsung, tanpa tagihan baru.
        $this->selesaikan($a, $id)->assertOk()->assertJsonPath('data.status', 'selesai');
        $this->assertSame(2, Pembayaran::where('id_pesanan', $id)->count());

        $p = Pendapatan::where('id_pesanan', $id)->first();
        $this->assertSame(23500.0, (float) $p->pendapatan_platform);
        $this->assertSame(211500.0, (float) $p->pendapatan_teknisi);
        $this->assertCount(3, Pesanan::find($id)->fotoBukti);
    }

    public function test_persentase_potongan_dikunci_saat_pesanan_dibuat(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $lama = $this->pesanDanBayar();

        // Admin mengubah persentase saat pesanan lama masih berjalan.
        Layanan::where('nama_layanan', 'Service AC')->update(['persentase_platform' => 12.5]);

        $this->sampaiPengecekan($a, $lama);
        $this->sebagai($a)->getJson('/api/teknisi/pekerjaan')
            ->assertJsonPath('data.persentase_platform', fn ($v) => (float) $v === 10.0);
        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$lama}/tanpa-biaya")->assertOk();
        $this->selesaikan($a, $lama)->assertOk();

        $p = Pendapatan::where('id_pesanan', $lama)->first();
        $this->assertSame(10.0, (float) $p->persentase_platform);
        $this->assertSame(90000.0, (float) $p->pendapatan_teknisi);

        // Pesanan baru memakai persentase baru.
        $baru = $this->pesanDanBayar();
        $this->sampaiPengecekan($a, $baru);
        $this->sebagai($a)->getJson('/api/teknisi/pekerjaan')
            ->assertJsonPath('data.persentase_platform', 12.5);
        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$baru}/tanpa-biaya")->assertOk();
        $this->selesaikan($a, $baru)->assertOk();
        $this->assertSame(87500.0, (float) Pendapatan::where('id_pesanan', $baru)->value('pendapatan_teknisi'));
    }

    public function test_migrasi_mengisi_persentase_pesanan_lama(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $selesai = $this->pesanDanBayar();
        $this->sampaiPengecekan($a, $selesai);
        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$selesai}/tanpa-biaya")->assertOk();
        $this->selesaikan($a, $selesai)->assertOk();
        $berjalan = $this->pesanDanBayar();
        Layanan::where('nama_layanan', 'Service AC')->update(['persentase_platform' => 15]);

        $migrasi = require database_path('migrations/2026_12_28_000001_kunci_persentase_platform_pesanan.php');
        $migrasi->down();
        $migrasi->up();

        // Selesai: dari pendapatan. Masih berjalan: dari layanan saat migrasi.
        $this->assertSame(10.0, (float) Pesanan::find($selesai)->persentase_platform);
        $this->assertSame(15.0, (float) Pesanan::find($berjalan)->persentase_platform);
    }

    public function test_setuju_dua_kali_hanya_membuat_satu_tagihan(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $id = $this->pesanDanBayar('Cek AC');
        $this->sampaiPengecekan($a, $id);
        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$id}/biaya", [
            'item' => [['nama' => 'Isi freon', 'jenis' => 'jasa', 'harga' => 150000]],
        ])->assertOk();

        // Dua permintaan membaca status yang sama sebelum salah satunya selesai.
        $alur = app(AlurPesanan::class);
        [$satu, $dua] = [Pesanan::findOrFail($id), Pesanan::findOrFail($id)];
        $this->assertTrue($alur->tanggapiBiaya($satu, true));
        $this->assertFalse($alur->tanggapiBiaya($dua, true));
        $this->assertFalse($alur->tanggapiBiaya($dua, false));

        $this->assertSame(1, Pembayaran::where('id_pesanan', $id)->where('jenis_pembayaran', 'pelunasan')->count());
        $this->assertSame('menunggu_pembayaran', Pesanan::findOrFail($id)->status_pesanan);
    }

    public function test_biaya_tidak_ditanggapi_5_menit_dianggap_ditolak(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $id = $this->pesanDanBayar('Cek AC');
        $this->sampaiPengecekan($a, $id);
        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$id}/biaya", [
            'item' => [['nama' => 'Isi freon', 'jenis' => 'jasa', 'harga' => 150000]],
        ])->assertOk();

        $this->travel(6)->minutes();

        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$id}/biaya", ['setuju' => true])
            ->assertStatus(409)->assertJsonPath('kode', 'tidak_ada_persetujuan');
        $this->sebagai($a)->getJson('/api/teknisi/pekerjaan')
            ->assertJsonPath('data.status', 'dikerjakan')
            ->assertJsonPath('data.biaya.status_biaya', 'ditolak')
            ->assertJsonPath('data.biaya.total', 50000);

        // Tanpa biaya tambahan: selesai langsung, tanpa pelunasan.
        $this->selesaikan($a, $id)->assertOk()->assertJsonPath('data.status', 'selesai');
        $this->assertSame(45000.0, (float) Pendapatan::where('id_pesanan', $id)->value('pendapatan_teknisi'));
        $this->assertSame(1, Pembayaran::where('id_pesanan', $id)->count());
    }

    public function test_biaya_perbaikan_tidak_dibayar_15_menit_lanjut_biaya_awal(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $id = $this->pesanDanBayar('Cek AC');
        $this->sampaiPengecekan($a, $id);
        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$id}/biaya", [
            'item' => [['nama' => 'Isi freon', 'jenis' => 'jasa', 'harga' => 150000]],
        ])->assertOk();
        $idBayar = $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$id}/biaya", ['setuju' => true])
            ->assertJsonPath('data.status', 'menunggu_pembayaran')->json('data.pembayaran.1.id');

        $this->travel(16)->minutes();
        $this->artisan('pesanan:proses')->assertSuccessful();

        $this->assertSame('dikerjakan', Pesanan::find($id)->status_pesanan);
        $this->sebagai($a)->getJson('/api/teknisi/pekerjaan')
            ->assertJsonPath('data.biaya.status_biaya', 'ditolak')
            ->assertJsonPath('data.biaya.total', 50000);
        $this->assertSame('kedaluwarsa', Pembayaran::find($idBayar)->status_pembayaran);
        $this->sebagai($this->pelanggan)
            ->postJson("/api/pesanan/{$id}/pembayaran/{$idBayar}/bayar", ['metode' => 'QRIS'])
            ->assertStatus(409)->assertJsonPath('kode', 'bukan_tagihan_aktif');

        // Dibayar terlambat (VA lama): dana ditahan, pesanan tetap lanjut.
        app(AlurPesanan::class)->pembayaranBerhasil(Pembayaran::find($idBayar), 'BNI_VIRTUAL_ACCOUNT');
        $this->assertSame('tertahan', Pembayaran::find($idBayar)->status_pembayaran);
        $this->assertSame('dikerjakan', Pesanan::find($id)->status_pesanan);

        $this->selesaikan($a, $id)->assertOk()->assertJsonPath('data.status', 'selesai');
        $this->assertSame(45000.0, (float) Pendapatan::where('id_pesanan', $id)->value('pendapatan_teknisi'));
    }

    public function test_pelanggan_batal_bayar_biaya_perbaikan_lanjut_biaya_awal(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $id = $this->pesanDanBayar('Cek AC');
        $this->sampaiPengecekan($a, $id);
        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$id}/biaya", [
            'item' => [['nama' => 'Isi freon', 'jenis' => 'jasa', 'harga' => 150000]],
        ])->assertOk();
        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$id}/biaya", ['setuju' => true])->assertOk();

        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$id}/biaya", ['setuju' => false])
            ->assertOk()
            ->assertJsonPath('data.status', 'dikerjakan')
            ->assertJsonPath('data.biaya.status_biaya', 'ditolak')
            ->assertJsonPath('data.biaya.total', 50000)
            ->assertJsonPath('data.pembayaran.1.status', 'kedaluwarsa');
    }

    public function test_layanan_tanpa_biaya_tambahan_langsung_dikerjakan(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $id = $this->pesanDanBayar('Cuci AC');
        $this->sampaiPengecekan($a, $id);

        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$id}/biaya", [
            'item' => [['nama' => 'X', 'jenis' => 'jasa', 'harga' => 10000]],
        ])->assertUnprocessable()->assertJsonPath('kode', 'tanpa_biaya_tambahan');

        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$id}/tanpa-biaya")
            ->assertOk()->assertJsonPath('data.status', 'dikerjakan');
        $this->selesaikan($a, $id)->assertOk()->assertJsonPath('data.status', 'selesai');
    }

    public function test_langkah_harus_berurutan_dan_bukti_wajib(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $id = $this->pesanDanBayar();
        $this->sebagai($a)->postJson("/api/teknisi/tawaran/{$id}/terima")->assertOk();

        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$id}/pengecekan")->assertStatus(409)
            ->assertJson(['message' => 'Langkah ini tidak sesuai dengan status pesanan saat ini.']);
        // Bukti lengkap pun ditolak bila pekerjaan belum sampai tahap dikerjakan.
        $this->selesaikan($a, $id)->assertStatus(409);
        $this->assertCount(0, Pesanan::find($id)->fotoBukti);

        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$id}/tiba")->assertOk();
        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$id}/pengecekan")->assertOk();
        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$id}/tanpa-biaya")->assertOk();
        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$id}/selesai", [])
            ->assertUnprocessable()
            ->assertJsonValidationErrors([
                'foto_sebelum' => 'Foto sebelum wajib diisi.',
                'catatan' => 'Catatan pengerjaan wajib diisi.',
            ]);
    }

    public function test_foto_bukti_hanya_untuk_pelanggan_dan_teknisinya(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045);
        $id = $this->pesanDanBayar('Cuci AC');
        $this->sampaiPengecekan($a, $id);
        $this->sebagai($a)->postJson("/api/teknisi/pekerjaan/{$id}/tanpa-biaya")->assertOk();
        $idFoto = $this->selesaikan($a, $id)->json('data.foto.0.id');

        $this->sebagai($this->pelanggan)->get("/api/pesanan/{$id}/foto/{$idFoto}")->assertOk();
        $this->sebagai($a)->get("/api/pesanan/{$id}/foto/{$idFoto}")->assertOk();
        $this->sebagai($this->akun('pelanggan', 'asing'))->getJson("/api/pesanan/{$id}/foto/{$idFoto}")->assertNotFound();
    }

    public function test_online_wajib_kirim_lokasi(): void
    {
        $a = $this->teknisi('andi', 1.135, 104.045, ['status_ketersediaan' => 'tidak_tersedia']);

        $this->sebagai($a)->putJson('/api/teknisi/status', ['online' => true])
            ->assertUnprocessable()->assertJsonValidationErrors(['latitude']);
        $this->sebagai($a)->putJson('/api/teknisi/status', ['online' => true, 'latitude' => 1.14, 'longitude' => 104.04])
            ->assertOk()->assertJsonPath('data.online', true)->assertJsonPath('data.latitude', 1.14);
    }

    public function test_pelanggan_tidak_bisa_memakai_rute_teknisi(): void
    {
        $this->sebagai($this->pelanggan)->getJson('/api/teknisi/tawaran')
            ->assertForbidden()->assertJsonPath('kode', 'peran_tidak_sesuai');
    }
}
