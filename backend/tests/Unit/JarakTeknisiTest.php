<?php

namespace Tests\Unit;

use App\Services\AlurPesanan;
use App\Support\Jarak;
use PHPUnit\Framework\TestCase;

/** Jarak pelanggan ke teknisi dan perkiraan waktu tempuh. */
class JarakTeknisiTest extends TestCase
{
    /** Batam Centre. */
    private const LAT = 1.1283;

    private const LNG = 104.0530;

    public function test_titik_yang_sama_berjarak_nol(): void
    {
        $this->assertSame(0.0, Jarak::km(self::LAT, self::LNG, self::LAT, self::LNG));
    }

    public function test_satu_derajat_lintang_sekitar_111_km_dan_sama_dua_arah(): void
    {
        $this->assertEqualsWithDelta(111.19, Jarak::km(0, 104, 1, 104), 0.01);
        $this->assertEqualsWithDelta(Jarak::km(0, 104, 1, 105), Jarak::km(1, 105, 0, 104), 0.000001);
    }

    public function test_membedakan_teknisi_di_dalam_dan_di_luar_radius(): void
    {
        $dekat = Jarak::km(self::LAT, self::LNG, self::LAT + 0.17, self::LNG);
        $jauh = Jarak::km(self::LAT, self::LNG, self::LAT + 0.19, self::LNG);

        $this->assertLessThanOrEqual(AlurPesanan::RADIUS_KM, $dekat);
        $this->assertGreaterThan(AlurPesanan::RADIUS_KM, $jauh);
    }

    public function test_waktu_tempuh_dibulatkan_ke_atas_dan_minimal_satu_menit(): void
    {
        $this->assertSame(1, Jarak::menit(0));
        $this->assertSame(12, Jarak::menit(5));
        $this->assertSame(13, Jarak::menit(5.1));
    }
}
