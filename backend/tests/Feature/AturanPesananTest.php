<?php

namespace Tests\Feature;

use App\Models\Pesanan;
use Tests\TestCase;

class AturanPesananTest extends TestCase
{
    public function test_pesanan_mencari_teknisi_bisa_dibatalkan(): void
    {
        $pesanan = new Pesanan([
            'status_pesanan' => Pesanan::MENCARI_TEKNISI,
        ]);

        $this->assertTrue($pesanan->bisaDibatalkan());
    }

    public function test_pesanan_menunggu_konfirmasi_bisa_dibatalkan(): void
    {
        $pesanan = new Pesanan([
            'status_pesanan' => Pesanan::MENUNGGU_KONFIRMASI,
        ]);

        $this->assertTrue($pesanan->bisaDibatalkan());
    }

    public function test_pesanan_terjadwal_bisa_dibatalkan(): void
    {
        $pesanan = new Pesanan([
            'status_pesanan' => Pesanan::TERJADWAL,
        ]);

        $this->assertTrue($pesanan->bisaDibatalkan());
    }

    public function test_pesanan_menuju_lokasi_tidak_bisa_dibatalkan(): void
    {
        $pesanan = new Pesanan([
            'status_pesanan' => Pesanan::MENUJU_LOKASI,
        ]);

        $this->assertFalse($pesanan->bisaDibatalkan());
    }

    public function test_pesanan_selesai_tidak_bisa_dibatalkan(): void
    {
        $pesanan = new Pesanan([
            'status_pesanan' => Pesanan::SELESAI,
        ]);

        $this->assertFalse($pesanan->bisaDibatalkan());
    }
}