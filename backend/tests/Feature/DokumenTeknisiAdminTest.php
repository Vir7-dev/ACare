<?php

namespace Tests\Feature;

use App\Models\DokumenVerifikasi;
use App\Models\Pengguna;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

/** Pratinjau dan hasil pemeriksaan dokumen teknisi di panel Admin. */
class DokumenTeknisiAdminTest extends TestCase
{
    use RefreshDatabase;

    private Pengguna $teknisi;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake(DokumenVerifikasi::DISK);

        $this->teknisi = Pengguna::create([
            'nama' => 'Budi Teknisi', 'email' => 'budi@contoh.id', 'no_telepon' => '082222222222',
            'kata_sandi' => 'rahasia123', 'role' => 'teknisi',
        ]);
        $this->teknisi->teknisi()->create([
            'jenis_kendaraan' => 'Honda Beat', 'plat_nomor' => 'BP 1 AA', 'nama_bank' => 'BNI',
            'no_rekening' => '1234567890', 'atas_nama' => 'Budi', 'status_verifikasi' => 'menunggu',
        ]);
        foreach (DokumenVerifikasi::JENIS_WAJIB as $jenis) {
            $path = UploadedFile::fake()->image("{$jenis}.jpg")
                ->store('dokumen-teknisi/'.$this->teknisi->id_pengguna, DokumenVerifikasi::DISK);
            DokumenVerifikasi::create([
                'id_teknisi' => $this->teknisi->id_pengguna, 'jenis_dokumen' => $jenis, 'path_file' => $path,
            ]);
        }
    }

    private function dokumen(string $jenis = 'ktp'): DokumenVerifikasi
    {
        return DokumenVerifikasi::where('jenis_dokumen', $jenis)->firstOrFail();
    }

    public function test_admin_melihat_berkas_asli_dokumen(): void
    {
        $d = $this->dokumen();

        // Tanpa login Admin: dialihkan ke halaman masuk.
        $this->get(route('admin.pengguna.dokumen.lihat', $d->id_dokumen))->assertRedirect();

        $this->masukSebagaiAdmin();
        $res = $this->get(route('admin.pengguna.dokumen.lihat', $d->id_dokumen))->assertOk();
        $this->assertStringStartsWith('image/', $res->headers->get('Content-Type'));
        $this->assertStringContainsString('no-store', $res->headers->get('Cache-Control'));

        // Daftar pengguna (data JSON di halaman) memuat URL pratinjau, bukan
        // path disk privat.
        $this->get(route('admin.pengguna'))->assertOk()
            ->assertSee('admin\/pengguna\/dokumen\/'.$d->id_dokumen, false)
            ->assertDontSee('dokumen-teknisi', false);
    }

    public function test_berkas_hilang_atau_dokumen_tidak_ada_404(): void
    {
        $this->masukSebagaiAdmin();
        $d = $this->dokumen();
        Storage::disk(DokumenVerifikasi::DISK)->delete($d->path_file);

        $this->get(route('admin.pengguna.dokumen.lihat', $d->id_dokumen))->assertNotFound();
        $this->get(route('admin.pengguna.dokumen.lihat', 99999))->assertNotFound();
    }

    public function test_status_dokumen_tersimpan_di_database_walau_admin_keluar(): void
    {
        $this->masukSebagaiAdmin();
        $d = $this->dokumen();

        $this->postJson(route('admin.pengguna.dokumen'), [
            'id' => $this->teknisi->id_pengguna, 'dokumen_id' => $d->id_dokumen, 'status' => 'tidak_valid',
        ])->assertOk();

        $this->assertSame('tidak_valid', $d->refresh()->status);
        $this->assertNotNull($d->diperiksa_pada);

        // Session baru (Admin keluar lalu masuk lagi): status tetap ada.
        $this->flushSession();
        $this->masukSebagaiAdmin();
        $this->get(route('admin.pengguna'))->assertOk()->assertSee('tidak_valid', false);

        // Dikembalikan ke menunggu (Batalkan).
        $this->postJson(route('admin.pengguna.dokumen'), [
            'id' => $this->teknisi->id_pengguna, 'dokumen_id' => $d->id_dokumen, 'status' => 'menunggu',
        ])->assertOk();
        $this->assertNull($d->refresh()->diperiksa_pada);
    }

    public function test_verifikasi_massal_butuh_semua_dokumen_valid(): void
    {
        $this->masukSebagaiAdmin();
        $ubah = fn () => $this->postJson(route('admin.pengguna.status'), [
            'perubahan' => [['id' => $this->teknisi->id_pengguna, 'status' => 'terverifikasi']],
            'massal' => true,
        ]);

        $ubah()->assertStatus(422);

        DokumenVerifikasi::query()->update(['status' => DokumenVerifikasi::VALID]);
        $ubah()->assertOk();
        $this->assertSame('terverifikasi', $this->teknisi->teknisi->refresh()->status_verifikasi);
    }
}
