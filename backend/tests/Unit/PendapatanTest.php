<?php

namespace Tests\Unit;

use App\Models\Pendapatan;
use PHPUnit\Framework\TestCase;

class PendapatanTest extends TestCase
{
    public function test_menghitung_bagi_hasil_10_persen(): void
    {
        $hasil = Pendapatan::hitung(100000, 10);

        $this->assertEquals(10000, $hasil['pendapatan_platform']);
        $this->assertEquals(90000, $hasil['pendapatan_teknisi']);
        $this->assertCount(2, $hasil);
    }

    public function test_menghitung_bagi_hasil_20_persen(): void
    {
        $hasil = Pendapatan::hitung(250000, 20);

        $this->assertEquals(50000, $hasil['pendapatan_platform']);
        $this->assertEquals(200000, $hasil['pendapatan_teknisi']);
    }

    public function test_menghitung_bagi_hasil_nol_persen(): void
    {
        $hasil = Pendapatan::hitung(100000, 0);

        $this->assertEquals(0, $hasil['pendapatan_platform']);
        $this->assertEquals(100000, $hasil['pendapatan_teknisi']);
    }
}