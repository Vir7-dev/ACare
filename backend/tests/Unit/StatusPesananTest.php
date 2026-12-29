<?php

namespace Tests\Unit;

use App\Models\Pesanan;
use Illuminate\Support\Carbon;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

/** Aturan status pesanan di model, tanpa menyentuh database. */
class StatusPesananTest extends TestCase
{
    protected function tearDown(): void
    {
        Carbon::setTestNow();
        parent::tearDown();
    }

    /** @return array<string, array{0: string, 1: bool}> */
    public static function aturanPembatalan(): array
    {
        return [
            'mencari teknisi' => [Pesanan::MENCARI_TEKNISI, true],
            'menunggu konfirmasi jadwal' => [Pesanan::MENUNGGU_KONFIRMASI, true],
            'terjadwal' => [Pesanan::TERJADWAL, true],
            'menuju lokasi' => [Pesanan::MENUJU_LOKASI, false],
            'tiba' => [Pesanan::TIBA, false],
            'pengecekan awal' => [Pesanan::PENGECEKAN_AWAL, false],
            'menunggu persetujuan biaya' => [Pesanan::MENUNGGU_PERSETUJUAN_BIAYA, false],
            'menunggu pembayaran' => [Pesanan::MENUNGGU_PEMBAYARAN, false],
            'dikerjakan' => [Pesanan::DIKERJAKAN, false],
            'selesai' => [Pesanan::SELESAI, false],
            'dibatalkan' => [Pesanan::DIBATALKAN, false],
        ];
    }

    #[DataProvider('aturanPembatalan')]
    public function test_pembatalan_hanya_sebelum_teknisi_bekerja(string $status, bool $boleh): void
    {
        $this->assertSame($boleh, (new Pesanan(['status_pesanan' => $status]))->bisaDibatalkan());
    }

    public function test_status_internal_diringkas_menjadi_label_pelanggan(): void
    {
        $label = fn (string $status) => (new Pesanan(['status_pesanan' => $status]))->label_status_pelanggan;

        $this->assertCount(11, Pesanan::LABEL_PELANGGAN);
        $this->assertSame('Teknisi Menuju Lokasi', $label(Pesanan::TIBA));
        $this->assertSame('Pengecekan', $label(Pesanan::MENUNGGU_PERSETUJUAN_BIAYA));
        $this->assertSame('Perbaikan', $label(Pesanan::DIKERJAKAN));
    }

    public function test_kode_pesanan_selalu_enam_digit(): void
    {
        $pesanan = new Pesanan;
        $pesanan->id_pesanan = 123;

        $this->assertSame('AC-000123', $pesanan->kode);
    }

    public function test_batas_persetujuan_biaya_lima_menit(): void
    {
        Carbon::setTestNow('2026-12-01 10:00:00');
        $pesanan = new Pesanan;
        $pesanan->ajukanBiaya();

        $this->assertSame(Pesanan::MENUNGGU_PERSETUJUAN_BIAYA, $pesanan->status_pesanan);
        $this->assertSame(Pesanan::BIAYA_MENUNGGU, $pesanan->status_biaya);

        Carbon::setTestNow('2026-12-01 10:04:59');
        $this->assertFalse($pesanan->batasPersetujuanLewat());

        Carbon::setTestNow('2026-12-01 10:05:01');
        $this->assertTrue($pesanan->batasPersetujuanLewat());
    }

    public function test_batas_bayar_biaya_perbaikan_lima_belas_menit(): void
    {
        Carbon::setTestNow('2026-12-01 10:00:00');
        $pesanan = new Pesanan;
        $pesanan->status_pesanan = Pesanan::MENUNGGU_PEMBAYARAN;
        $pesanan->menunggu_pembayaran_pada = now();

        Carbon::setTestNow('2026-12-01 10:14:59');
        $this->assertFalse($pesanan->batasBayarBiayaLewat());

        Carbon::setTestNow('2026-12-01 10:15:01');
        $this->assertTrue($pesanan->batasBayarBiayaLewat());

        $pesanan->status_pesanan = Pesanan::DIKERJAKAN;
        $this->assertNull($pesanan->batasBayarBiaya());
    }
}
