<?php

namespace Tests\Unit;

use App\Services\JadwalServis;
use Illuminate\Support\Carbon;
use Tests\TestCase;

class JadwalServisTest extends TestCase
{
    protected function setUp(): void
    {
        parent::setUp();

        Carbon::setTestNow(Carbon::create(2026, 12, 10, 10, 0, 0, JadwalServis::ZONA));
    }

    protected function tearDown(): void
    {
        Carbon::setTestNow();

        parent::tearDown();
    }

    public function test_jadwal_normal(): void
    {
        $jadwalAwal = Carbon::create(2026, 12, 11, 8, 0, 0, JadwalServis::ZONA);
        $jadwalAkhir = Carbon::create(2027, 1, 9, 20, 0, 0, JadwalServis::ZONA);

        $this->assertNull(JadwalServis::cekAturanJadwal($jadwalAwal));
        $this->assertNull(JadwalServis::cekAturanJadwal($jadwalAkhir));
    }

    public function test_membuat_jadwal_terlalu_cepat(): void
    {
        $jadwalHariIni = Carbon::create(2026, 12, 10, 14, 0, 0, JadwalServis::ZONA);

        $hasil = JadwalServis::cekAturanJadwal($jadwalHariIni);

        $this->assertNotNull($hasil);
        $this->assertSame('Jadwal paling cepat besok.', $hasil);
    }

    public function test_membuat_jadwal_melebihi_30_hari(): void
    {
        $jadwalTerlaluJauh = Carbon::create(2027, 1, 10, 10, 0, 0, JadwalServis::ZONA);

        $hasil = JadwalServis::cekAturanJadwal($jadwalTerlaluJauh);

        $this->assertNotNull($hasil);
        $this->assertSame('Jadwal paling lambat 30 hari ke depan.', $hasil);
    }

    public function test_membuat_jadwal_di_luar_jam_operasional(): void
    {
        $sebelumBuka = Carbon::create(2026, 12, 11, 7, 59, 0, JadwalServis::ZONA);
        $setelahTutup = Carbon::create(2026, 12, 11, 20, 1, 0, JadwalServis::ZONA);

        $this->assertNotNull(JadwalServis::cekAturanJadwal($sebelumBuka));
        $this->assertNotNull(JadwalServis::cekAturanJadwal($setelahTutup));
    }

    public function test_membuat_jadwal_bertabrakan(): void
    {
        $rentangA = [
            Carbon::create(2026, 12, 11, 10, 0, 0, JadwalServis::ZONA),
            Carbon::create(2026, 12, 11, 12, 0, 0, JadwalServis::ZONA),
        ];
        $rentangB = [
            Carbon::create(2026, 12, 11, 11, 0, 0, JadwalServis::ZONA),
            Carbon::create(2026, 12, 11, 13, 0, 0, JadwalServis::ZONA),
        ];

        $this->assertTrue(JadwalServis::bertabrakan($rentangA, $rentangB));
    }

    public function test_jadwal_yang_jamnya_berdekatan(): void
    {
        $rentangA = [
            Carbon::create(2026, 12, 11, 10, 0, 0, JadwalServis::ZONA),
            Carbon::create(2026, 12, 11, 12, 0, 0, JadwalServis::ZONA),
        ];
        $rentangB = [
            Carbon::create(2026, 12, 11, 12, 0, 0, JadwalServis::ZONA),
            Carbon::create(2026, 12, 11, 14, 0, 0, JadwalServis::ZONA),
        ];
        $rentangC = [
            Carbon::create(2026, 12, 11, 15, 0, 0, JadwalServis::ZONA),
            Carbon::create(2026, 12, 11, 16, 0, 0, JadwalServis::ZONA),
        ];

        $this->assertFalse(JadwalServis::bertabrakan($rentangA, $rentangB));
        $this->assertFalse(JadwalServis::bertabrakan($rentangA, $rentangC));
    }
}
