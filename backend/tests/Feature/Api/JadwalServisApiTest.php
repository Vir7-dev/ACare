<?php

namespace Tests\Feature\Api;

use App\Models\DetailPesanan;
use App\Models\Layanan;
use App\Models\Notifikasi;
use App\Models\Pembayaran;
use App\Models\Pengguna;
use App\Models\Pesanan;
use Database\Seeders\LayananSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

/** Pesanan terjadwal ke teknisi yang sama (tahap 9). */
class JadwalServisApiTest extends TestCase
{
    use RefreshDatabase;

    private Pengguna $pelanggan;

    private Pengguna $andi;

    private Pesanan $asal;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(LayananSeeder::class);
        // 02:00 UTC = 09:00 WIB, Kamis 3 Des 2026.
        $this->travelTo(Carbon::parse('2026-12-03 02:00:00', 'UTC'));

        $this->pelanggan = $this->pelangganBaru('dina', '081111111111');
        $this->andi = $this->teknisiBaru('andi', '082222222222');
        $this->asal = $this->pesananSelesai($this->pelanggan, $this->andi);
    }

    private function pelangganBaru(string $nama, string $hp): Pengguna
    {
        $p = Pengguna::create([
            'nama' => ucfirst($nama), 'email' => "{$nama}@contoh.id", 'no_telepon' => $hp,
            'kata_sandi' => 'rahasia123', 'role' => 'pelanggan',
        ]);
        $p->lokasi()->create([
            'label_alamat' => 'Rumah', 'alamat_lengkap' => 'Batam Centre', 'latitude' => 1.13, 'longitude' => 104.05,
        ]);

        return $p;
    }

    private function teknisiBaru(string $nama, string $hp): Pengguna
    {
        $t = Pengguna::create([
            'nama' => ucfirst($nama), 'email' => "{$nama}@contoh.id", 'no_telepon' => $hp,
            'kata_sandi' => 'rahasia123', 'role' => 'teknisi',
        ]);
        $t->teknisi()->create([
            'jenis_kendaraan' => 'Honda Beat', 'plat_nomor' => 'BP 1 AA', 'nama_bank' => 'BNI',
            'no_rekening' => '1234567890', 'atas_nama' => ucfirst($nama), 'status_verifikasi' => 'terverifikasi',
            'status_ketersediaan' => 'tersedia', 'latitude' => 1.131, 'longitude' => 104.051,
            'lokasi_diperbarui_pada' => now(),
        ]);

        return $t;
    }

    private function pesananSelesai(Pengguna $pelanggan, Pengguna $teknisi): Pesanan
    {
        $p = Pesanan::withoutEvents(fn () => Pesanan::create([
            'id_pelanggan' => $pelanggan->id_pengguna, 'id_teknisi' => $teknisi->id_pengguna,
            'id_lokasi' => $pelanggan->lokasi()->value('id_lokasi'), 'jadwal_service' => now()->subWeek(),
            'jenis_ac' => 'split', 'pk' => 1, 'status_pesanan' => Pesanan::SELESAI, 'total_biaya' => 75000,
        ]));
        $p->detail()->create([
            'id_layanan' => Layanan::where('nama_layanan', 'Cuci AC')->value('id_layanan'),
            'jenis_item' => DetailPesanan::JENIS_LAYANAN, 'nama_item' => 'Cuci AC', 'jumlah' => 1, 'harga' => 75000,
        ]);

        return $p;
    }

    private function sebagai(Pengguna $p): static
    {
        $this->app['auth']->forgetGuards();

        return $this->actingAs($p, 'sanctum');
    }

    /** Waktu WIB pada tanggal tertentu, dikirim dalam ISO (UTC). */
    private function wib(string $waktu): string
    {
        return Carbon::parse($waktu, 'Asia/Jakarta')->utc()->toIso8601String();
    }

    private function ajukan(string $jadwalWib, int $unit = 1, ?Pengguna $pelanggan = null, ?Pesanan $asal = null, string $layanan = 'Cuci AC'): TestResponse
    {
        $pelanggan ??= $this->pelanggan;
        $asal ??= $this->asal;

        return $this->sebagai($pelanggan)->postJson('/api/pesanan', [
            'id_pesanan_asal' => $asal->id_pesanan,
            'id_layanan' => Layanan::where('nama_layanan', $layanan)->value('id_layanan'),
            'jumlah_unit' => $unit, 'jenis_ac' => 'split', 'pk' => 1,
            'id_lokasi' => $pelanggan->lokasi()->value('id_lokasi'),
            'jadwal_service' => $this->wib($jadwalWib),
        ]);
    }

    private function pesanSekarang(Pengguna $pelanggan, int $unit = 1): TestResponse
    {
        return $this->sebagai($pelanggan)->postJson('/api/pesanan', [
            'id_layanan' => Layanan::where('nama_layanan', 'Cuci AC')->value('id_layanan'),
            'jumlah_unit' => $unit, 'jenis_ac' => 'split', 'pk' => 1,
            'id_lokasi' => $pelanggan->lokasi()->value('id_lokasi'),
            'jadwal_service' => now()->toIso8601String(),
        ]);
    }

    private function terima(int $id, ?Pengguna $teknisi = null): TestResponse
    {
        return $this->sebagai($teknisi ?? $this->andi)->postJson("/api/teknisi/jadwal/{$id}/terima");
    }

    private function bayar(int $id): void
    {
        $idBayar = Pesanan::find($id)->pembayaran()->value('id_pembayaran');
        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$id}/pembayaran/{$idBayar}/simulasi-lunas")->assertOk();
    }

    private function proses(): void
    {
        $this->artisan('pesanan:proses')->assertSuccessful();
    }

    /** @return list<string> */
    private function judulNotif(Pengguna $p, string $tipe): array
    {
        return Notifikasi::query()->where('id_penerima', $p->id_pengguna)->where('tipe_notifikasi', $tipe)
            ->orderBy('id_notifikasi')->pluck('judul')->all();
    }

    public function test_ajukan_terima_bayar_pengingat_lalu_mulai_perjalanan(): void
    {
        $res = $this->ajukan('2026-12-05 14:00')->assertCreated()
            ->assertJsonPath('data.status', 'menunggu_konfirmasi')
            ->assertJsonPath('data.label_status', 'Menunggu Konfirmasi Teknisi')
            ->assertJsonPath('data.jenis', 'terjadwal')
            ->assertJsonPath('data.jadwal.id_pesanan_asal', $this->asal->id_pesanan)
            ->assertJsonPath('data.teknisi.nama', 'Andi')
            ->assertJsonCount(0, 'data.pembayaran');
        $id = $res->json('data.id');
        $this->assertSame(['Permintaan jadwal baru'], $this->judulNotif($this->andi, 'jadwal_baru'));

        // Teknisi melihat permintaan; nomor pelanggan belum tampil.
        $this->sebagai($this->andi)->getJson('/api/teknisi/jadwal')->assertOk()
            ->assertJsonPath('data.0.id', $id)
            ->assertJsonPath('data.0.status', 'menunggu_konfirmasi')
            ->assertJsonPath('data.0.pelanggan.no_telepon', null)
            ->assertJsonPath('data.0.jadwal.sudah_dibayar', false);

        $this->terima($id)->assertOk()
            ->assertJsonPath('data.status', 'terjadwal')
            ->assertJsonPath('data.pelanggan.no_telepon', '081111111111');
        $p = Pesanan::find($id);
        $this->assertTrue($p->batas_bayar->equalTo(now()->addHours(2)));
        $this->assertSame(Pembayaran::MENUNGGU, $p->pembayaran()->value('status_pembayaran'));
        $this->assertSame(['Jadwal diterima teknisi'], $this->judulNotif($this->pelanggan, 'jadwal_diterima'));

        // Jadwal tampil di filter terjadwal, bukan aktif.
        $this->sebagai($this->pelanggan)->getJson('/api/pesanan?status=terjadwal')->assertJsonPath('data.0.id', $id);
        $this->sebagai($this->pelanggan)->getJson('/api/pesanan?status=aktif')->assertJsonCount(0, 'data');

        $this->bayar($id);
        $this->assertSame(Pesanan::TERJADWAL, $p->refresh()->status_pesanan);
        $this->assertNull($p->id_teknisi_ditawari);
        $this->assertSame(['Jadwal terkonfirmasi'], $this->judulNotif($this->andi, 'jadwal_dibayar'));

        // H-1 (5 Des 14.00 WIB = 07.00 UTC).
        $this->travelTo(Carbon::parse('2026-12-04 07:01:00', 'UTC'));
        $this->proses();
        $this->proses();
        $this->assertSame(['Servis AC besok'], $this->judulNotif($this->pelanggan, 'pengingat_jadwal'));
        $this->assertSame(['Servis AC besok'], $this->judulNotif($this->andi, 'pengingat_jadwal'));

        // 1 jam sebelum.
        $this->travelTo(Carbon::parse('2026-12-05 06:01:00', 'UTC'));
        $this->proses();
        $this->assertSame(['Servis AC besok', 'Servis AC 1 jam lagi'], $this->judulNotif($this->pelanggan, 'pengingat_jadwal'));

        // Hari H: mulai perjalanan, lalu alur seperti pesanan biasa.
        $this->sebagai($this->andi)->getJson('/api/teknisi/jadwal')->assertJsonPath('data.0.jadwal.bisa_mulai', true);
        $this->sebagai($this->andi)->postJson("/api/teknisi/jadwal/{$id}/mulai")->assertOk()
            ->assertJsonPath('data.status', 'menuju_lokasi');
        $this->assertSame(['Teknisi berangkat'], $this->judulNotif($this->pelanggan, 'teknisi_berangkat'));
        $this->sebagai($this->andi)->getJson('/api/teknisi/pekerjaan')->assertJsonPath('data.id', $id);
        $this->sebagai($this->andi)->postJson("/api/teknisi/pekerjaan/{$id}/tiba")->assertOk();
    }

    public function test_jadwal_memakai_persentase_potongan_saat_diajukan(): void
    {
        Layanan::where('nama_layanan', 'Cuci AC')->update(['persentase_platform' => 12.5]);
        $jadwal = now('Asia/Jakarta')->addDays(3)->setTime(10, 0)->format('Y-m-d H:i');
        $id = $this->ajukan($jadwal)->assertCreated()->json('data.id');
        Layanan::where('nama_layanan', 'Cuci AC')->update(['persentase_platform' => 20]);

        $this->assertSame(12.5, (float) Pesanan::find($id)->persentase_platform);
    }

    public function test_aturan_jadwal_dan_pesanan_asal(): void
    {
        $this->ajukan('2026-12-03 15:00')->assertStatus(422)->assertJsonPath('kode', 'jadwal_tidak_valid')
            ->assertJsonPath('message', 'Jadwal paling cepat besok.');
        // Lebih dari 30 hari: ditolak validasi.
        $this->ajukan('2027-01-03 10:00')->assertStatus(422)->assertJsonValidationErrors('jadwal_service');
        $this->ajukan('2026-12-05 07:30')->assertStatus(422)->assertJsonPath('message', 'Jam servis antara 08.00 dan 20.00 WIB.');
        $this->ajukan('2026-12-05 20:30')->assertStatus(422);
        $this->ajukan('2026-12-05 08:00')->assertCreated();
        $this->ajukan('2026-12-06 20:00')->assertCreated();

        // Pesanan asal harus selesai dan milik pelanggan.
        $berjalan = $this->pesananSelesai($this->pelanggan, $this->andi);
        $berjalan->update(['status_pesanan' => Pesanan::DIBATALKAN]);
        $this->ajukan('2026-12-07 10:00', asal: $berjalan)->assertStatus(409)->assertJsonPath('kode', 'tidak_bisa_dijadwalkan');
        $lain = $this->pelangganBaru('lain', '083333333333');
        $this->ajukan('2026-12-07 10:00', pelanggan: $lain)->assertNotFound();
    }

    public function test_teknisi_menolak_atau_tidak_menjawab_tidak_dialihkan(): void
    {
        $a = $this->ajukan('2026-12-05 10:00')->json('data.id');
        $this->sebagai($this->andi)->postJson("/api/teknisi/jadwal/{$a}/tolak", [])->assertStatus(422);
        $this->sebagai($this->andi)->postJson("/api/teknisi/jadwal/{$a}/tolak", ['alasan' => 'Ada acara keluarga'])
            ->assertOk()->assertJsonPath('data.status', 'dibatalkan');
        $this->assertSame('Ditolak teknisi: Ada acara keluarga', Pesanan::find($a)->alasan_pembatalan);
        $this->assertNull(Pesanan::find($a)->id_teknisi_ditawari);
        $this->assertSame(['Jadwal ditolak teknisi'], $this->judulNotif($this->pelanggan, 'jadwal_ditolak'));

        $b = $this->ajukan('2026-12-06 10:00')->json('data.id');
        $this->travel(121)->minutes();
        $this->proses();
        $this->assertSame(Pesanan::DIBATALKAN, Pesanan::find($b)->status_pesanan);
        $this->assertSame('Teknisi tidak menanggapi permintaan jadwal', Pesanan::find($b)->alasan_pembatalan);
        $this->terima($b)->assertStatus(409)->assertJsonPath('kode', 'jadwal_tidak_berlaku');
    }

    public function test_tidak_dibayar_dalam_batas_waktu_batal_otomatis(): void
    {
        $id = $this->ajukan('2026-12-05 10:00')->json('data.id');
        $this->terima($id)->assertOk();

        $this->travel(119)->minutes();
        $this->proses();
        $this->assertSame(Pesanan::TERJADWAL, Pesanan::find($id)->status_pesanan);

        $this->travel(2)->minutes();
        $this->proses();
        $p = Pesanan::find($id);
        $this->assertSame(Pesanan::DIBATALKAN, $p->status_pesanan);
        $this->assertSame(Pembayaran::KEDALUWARSA, $p->pembayaran()->value('status_pembayaran'));
        $this->assertSame(['Jadwal dibatalkan'], $this->judulNotif($this->pelanggan, 'jadwal_batal'));
        $this->assertSame(['Jadwal dibatalkan'], $this->judulNotif($this->andi, 'jadwal_batal'));
    }

    public function test_pengingat_h1_dilewati_bila_jadwal_kurang_dari_24_jam(): void
    {
        // Besok 08.00 WIB = 23 jam lagi.
        $id = $this->ajukan('2026-12-04 08:00')->json('data.id');
        $this->terima($id)->assertOk();
        $this->bayar($id);
        $this->assertNotNull(Pesanan::find($id)->pengingat_h1_pada);
        $this->proses();
        $this->assertSame([], $this->judulNotif($this->pelanggan, 'pengingat_jadwal'));

        $this->travelTo(Carbon::parse('2026-12-04 00:05:00', 'UTC')); // 07.05 WIB
        $this->proses();
        $this->proses();
        $this->assertSame(['Servis AC 1 jam lagi'], $this->judulNotif($this->pelanggan, 'pengingat_jadwal'));
    }

    public function test_pengingat_terlambat_tidak_dobel_dan_jadwal_tanpa_teknisi_dibatalkan(): void
    {
        $id = $this->ajukan('2026-12-05 14:00')->json('data.id');
        $this->terima($id)->assertOk();
        $this->bayar($id);

        // Penjadwal baru jalan 30 menit sebelum jadwal: hanya pengingat 1 jam.
        $this->travelTo(Carbon::parse('2026-12-05 06:30:00', 'UTC'));
        $this->proses();
        $this->assertSame(['Servis AC 1 jam lagi'], $this->judulNotif($this->pelanggan, 'pengingat_jadwal'));

        // Teknisi tidak memulai sampai lewat perkiraan selesai: batal, dana tertahan.
        $this->travelTo(Carbon::parse('2026-12-05 08:46:00', 'UTC')); // 14.00 + 45 mnt + 60 mnt
        $this->proses();
        $p = Pesanan::find($id);
        $this->assertSame(Pesanan::DIBATALKAN, $p->status_pesanan);
        $this->assertSame(Pembayaran::TERTAHAN, $p->pembayaran()->value('status_pembayaran'));
        $this->sebagai($this->andi)->postJson("/api/teknisi/jadwal/{$id}/mulai")->assertStatus(409);
    }

    public function test_bentrok_jadwal_pelanggan_teknisi_dan_pesan_sekarang(): void
    {
        // Cuci AC 5 unit besok 14.00: 225 mnt + 60 = sampai 18.45 WIB.
        $lima = $this->ajukan('2026-12-04 14:00', 5)->assertCreated()->json('data.id');
        $this->ajukan('2026-12-04 18:00')->assertStatus(409)->assertJsonPath('kode', 'bentrok_jadwal');
        $this->ajukan('2026-12-04 19:00')->assertCreated();

        // Teknisi tidak bisa menerima dua jadwal yang bertabrakan.
        $budi = $this->pelangganBaru('budi', '084444444444');
        $asalBudi = $this->pesananSelesai($budi, $this->andi);
        $punyaBudi = $this->ajukan('2026-12-04 15:00', pelanggan: $budi, asal: $asalBudi)->assertCreated()->json('data.id');
        $this->terima($lima)->assertOk();
        $this->terima($punyaBudi)->assertStatus(409)->assertJsonPath('kode', 'bentrok_jadwal');
        // Jadwal yang sudah diterima membuat ajuan baru di jam itu ditolak.
        $this->ajukan('2026-12-04 17:00', pelanggan: $budi, asal: $asalBudi)
            ->assertStatus(409)->assertJsonPath('kode', 'teknisi_tidak_tersedia');
        $this->bayar($lima);

        // Pesan sekarang jam 12.00 WIB (1 unit, selesai ±14.45): bentrok.
        $this->travelTo(Carbon::parse('2026-12-04 05:00:00', 'UTC'));
        $this->pesanSekarang($this->pelanggan)->assertStatus(409)->assertJsonPath('kode', 'bentrok_jadwal');
        // Jam 10.00 WIB (selesai ±12.45): boleh.
        $this->travelTo(Carbon::parse('2026-12-04 03:00:00', 'UTC'));
        $this->pesanSekarang($this->pelanggan)->assertCreated();

        // Teknisi berjadwal tidak ditawari pesanan dadakan yang bertabrakan.
        $this->travelTo(Carbon::parse('2026-12-04 05:30:00', 'UTC')); // 12.30 WIB
        $siti = $this->pelangganBaru('siti', '085555555555');
        $idSekarang = $this->pesanSekarang($siti)->assertCreated()->json('data.id');
        $idBayar = Pesanan::find($idSekarang)->pembayaran()->value('id_pembayaran');
        $this->sebagai($siti)->postJson("/api/pesanan/{$idSekarang}/pembayaran/{$idBayar}/simulasi-lunas")->assertOk();
        $this->assertNull(Pesanan::find($idSekarang)->id_teknisi_ditawari);
    }

    public function test_pelanggan_membatalkan_jadwal_yang_sudah_dibayar(): void
    {
        $id = $this->ajukan('2026-12-05 10:00')->json('data.id');
        $this->terima($id)->assertOk();
        $this->bayar($id);

        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$id}/batal")->assertOk()
            ->assertJsonPath('data.status', 'dibatalkan')
            ->assertJsonPath('data.alasan_pembatalan', 'Jadwal dibatalkan oleh pelanggan')
            ->assertJsonPath('data.pembayaran.0.status', 'tertahan');
        $this->assertSame(['Jadwal dibatalkan pelanggan'], $this->judulNotif($this->andi, 'jadwal_batal'));

        // Dana tertahan bisa diajukan refund.
        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$id}/refund", [
            'nama_bank' => 'DANA', 'no_rekening' => '081111111111', 'atas_nama' => 'Dina',
        ])->assertOk()->assertJsonPath('data.refund.status', 'menunggu');
    }

    public function test_chat_bisa_dipakai_setelah_jadwal_diterima(): void
    {
        $id = $this->ajukan('2026-12-05 10:00')->json('data.id');
        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$id}/pesan", ['isi' => 'Halo'])->assertStatus(409);
        $this->terima($id)->assertOk();
        $this->sebagai($this->pelanggan)->postJson("/api/pesanan/{$id}/pesan", ['isi' => 'Halo, Pak'])->assertCreated();
    }
}
