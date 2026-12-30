<?php

namespace Tests\Unit;

use App\Support\Jarak;
use PHPUnit\Framework\TestCase;

class JarakTest extends TestCase
{
    public function test_menghitung_jarak_dua_titik_yang_sama(): void
    {
        $hasil = Jarak::km(0, 0, 0, 0);

        $this->assertEquals(0, $hasil);
    }

    public function test_menghitung_jarak_dua_titik_berbeda(): void
    {
        $hasil = Jarak::km(0, 0, 0, 1);

        $this->assertEquals(111.19, round($hasil, 2));
    }

    public function test_menghitung_waktu_tempuh_25_km(): void
    {
        $hasil = Jarak::menit(25);

        $this->assertEquals(60, $hasil);
    }

    public function test_waktu_tempuh_minimal_satu_menit(): void
    {
        $hasil = Jarak::menit(0);

        $this->assertEquals(1, $hasil);
    }

    public function test_waktu_tempuh_dibulatkan_ke_atas(): void
    {
        $hasil = Jarak::menit(1);

        $this->assertEquals(3, $hasil);
    }
}