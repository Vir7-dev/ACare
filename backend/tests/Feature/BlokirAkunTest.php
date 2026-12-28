<?php

namespace Tests\Feature;

use App\Jobs\KirimEmailNotifikasi;
use App\Mail\NotifikasiAcareMail;
use App\Models\Layanan;
use App\Models\Notifikasi;
use App\Models\Pembayaran;
use App\Models\Pengguna;
use App\Models\Pesanan;
use Database\Seeders\LayananSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Bus;
use Illuminate\Support\Facades\Mail;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

/** Blokir akun dan pemberitahuan hasil verifikasi dari panel Admin. */
class BlokirAkunTest extends TestCase
{
    use RefreshDatabase;

    private Pengguna $pelanggan;

    private Pengguna $teknisi;

    protected function setUp(): void
    {
        parent::setUp();
        Mail::fake();
        $this->seed(LayananSeeder::class);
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
            'jenis_kendaraan' => 'Honda Beat', 'plat_nomor' => 'BP 1 AA', 'nama_bank' => 'BNI', 'no_rekening' => '1234567890',
            'atas_nama' => 'Andi', 'status_verifikasi' => 'terverifikasi', 'status_ketersediaan' => 'tersedia',
        ]);
        $this->masukSebagaiAdmin();
    }

    private function pesanan(string $status, string $bayar): Pesanan
    {
        $p = Pesanan::create([
            'id_pelanggan' => $this->pelanggan->id_pengguna, 'id_teknisi' => $this->teknisi->id_pengguna,
            'id_lokasi' => $this->pelanggan->lokasi()->value('id_lokasi'), 'jadwal_service' => now()->addDays(3),
            'jenis_ac' => 'split', 'pk' => 1, 'status_pesanan' => $status, 'total_biaya' => 100000,
        ]);
        $p->detail()->create([
            'id_layanan' => Layanan::where('nama_layanan', 'Service AC')->value('id_layanan'),
            'jenis_item' => 'layanan', 'nama_item' => 'Service AC', 'jumlah' => 1, 'harga' => 100000,
        ]);
        $p->pembayaran()->create(['jenis_pembayaran' => 'awal', 'jumlah_bayar' => 100000, 'status_pembayaran' => $bayar]);

        return $p;
    }

    private function ubah(Pengguna $p, string $status, ?string $alasan = 'Melanggar ketentuan'): TestResponse
    {
        return $this->postJson(route('admin.pengguna.akun'), [
            'id' => $p->id_pengguna, 'status' => $status, 'alasan' => $alasan,
        ]);
    }

    private function verifikasi(string $status, ?string $alasan = null): TestResponse
    {
        return $this->postJson(route('admin.pengguna.status'), [
            'perubahan' => [['id' => $this->teknisi->id_pengguna, 'status' => $status, 'alasan' => $alasan]],
        ]);
    }

    private function emailKe(Pengguna $p, string $subjek, string $isi): void
    {
        Mail::assertSent(NotifikasiAcareMail::class, fn (NotifikasiAcareMail $m) => $m->hasTo($p->email)
            && $m->hasSubject($subjek) && str_contains($m->pesan, $isi));
    }

    public function test_blokir_mengeluarkan_pengguna_dan_mengirim_alasan(): void
    {
        $this->teknisi->createToken('hp');
        $this->teknisi->fcmToken()->create(['token' => 'token-hp']);

        $this->ubah($this->teknisi, 'diblokir')->assertOk();

        $t = $this->teknisi->refresh();
        $this->assertSame(['diblokir', 'Melanggar ketentuan'], [$t->status_akun, $t->alasan_blokir]);
        $this->assertNotNull($t->diblokir_pada);
        $this->assertSame('tidak_tersedia', $t->teknisi->status_ketersediaan);
        $this->assertSame([0, 0], [$t->tokens()->count(), $t->fcmToken()->count()]);
        $this->emailKe($t, 'Akun ACare Anda diblokir', 'Melanggar ketentuan');

        $masuk = fn () => $this->postJson('/api/masuk', [
            'email' => 'andi@contoh.id', 'kata_sandi' => 'rahasia123', 'peran' => 'teknisi',
        ]);
        $masuk()->assertForbidden()->assertJsonPath('kode', 'akun_diblokir')
            ->assertJsonPath('message', 'Akun Anda diblokir. Alasan: Melanggar ketentuan');
        $this->get(route('admin.pengguna'))->assertOk()->assertSee('"status_akun":"diblokir"', false);

        $this->ubah($t, 'aktif', null)->assertOk();
        $this->assertNull($t->refresh()->alasan_blokir);
        $this->emailKe($t, 'Akun ACare Anda aktif kembali', 'sudah dibuka');
        $masuk()->assertOk();
    }

    public function test_akun_dengan_pesanan_berjalan_tidak_bisa_diblokir(): void
    {
        $p = $this->pesanan(Pesanan::DIKERJAKAN, Pembayaran::BERHASIL);

        foreach ([$this->pelanggan, $this->teknisi] as $akun) {
            $this->assertStringContainsString($p->kode, $this->ubah($akun, 'diblokir')->assertStatus(422)->json('pesan'));
            $this->assertTrue($akun->refresh()->isAktif());
        }

        $p->update(['status_pesanan' => Pesanan::MENCARI_TEKNISI, 'id_teknisi' => null]);
        $this->ubah($this->pelanggan, 'diblokir')->assertStatus(422);
        // Belum dibayar: tidak menghalangi.
        $p->pembayaran()->update(['status_pembayaran' => Pembayaran::MENUNGGU]);
        $this->ubah($this->pelanggan, 'diblokir')->assertOk();
    }

    public function test_blokir_teknisi_membatalkan_jadwal_dan_menahan_dana(): void
    {
        $p = $this->pesanan(Pesanan::TERJADWAL, Pembayaran::BERHASIL);

        $this->ubah($this->teknisi, 'diblokir')->assertOk();

        $this->assertSame(Pesanan::DIBATALKAN, $p->refresh()->status_pesanan);
        $this->assertSame(Pembayaran::TERTAHAN, $p->pembayaran()->first()->status_pembayaran);
        $n = Notifikasi::where('id_penerima', $this->pelanggan->id_pengguna)->sole();
        $this->assertSame('jadwal_batal', $n->tipe_notifikasi);
        $this->assertStringContainsString('refund', $n->isi_notifikasi);
    }

    public function test_blokir_menolak_permintaan_tidak_sah(): void
    {
        $this->ubah($this->pelanggan, 'diblokir', '   ')->assertStatus(422)->assertJsonValidationErrors('alasan');
        $this->ubah($this->pelanggan, 'aktif', null)->assertStatus(422);
        // Akun Admin tidak bisa diblokir dari halaman ini.
        $this->ubah($this->masukSebagaiAdmin(), 'diblokir')->assertNotFound();

        $this->flushSession();
        $this->ubah($this->pelanggan, 'diblokir');
        $this->assertTrue($this->pelanggan->refresh()->isAktif());
        Mail::assertNothingSent();
    }

    public function test_hasil_verifikasi_diberitahukan_ke_teknisi(): void
    {
        $this->teknisi->teknisi->update(['status_verifikasi' => 'menunggu']);

        $this->verifikasi('ditolak', 'Foto KTP buram')->assertOk();
        $this->emailKe($this->teknisi, 'Pendaftaran teknisi ditolak', 'Foto KTP buram');

        $this->verifikasi('menunggu')->assertOk();
        $this->emailKe($this->teknisi, 'Pendaftaran teknisi ditinjau ulang', 'meninjau ulang');
        $this->assertSame(0, Notifikasi::count());

        $this->verifikasi('terverifikasi')->assertOk();
        $this->emailKe($this->teknisi, 'Akun teknisi Anda terverifikasi', 'disetujui');
        $this->assertSame('verifikasi', Notifikasi::where('id_penerima', $this->teknisi->id_pengguna)->sole()->tipe_notifikasi);

        // Status tidak berubah: tidak dikirim lagi.
        Bus::fake();
        $this->verifikasi('terverifikasi')->assertOk();
        Bus::assertNotDispatchedAfterResponse(KirimEmailNotifikasi::class);
    }

    public function test_email_gagal_tidak_menggagalkan_keputusan_admin(): void
    {
        Mail::shouldReceive('to')->andThrow(new \RuntimeException('SMTP mati'));

        $this->ubah($this->pelanggan, 'diblokir')->assertOk();
        $this->assertFalse($this->pelanggan->refresh()->isAktif());
    }
}
