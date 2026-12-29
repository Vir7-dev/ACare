<?php

namespace Tests\Unit;

use App\Models\Pendapatan;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;

/** Bagi hasil antara platform dan teknisi. */
class BagiHasilPendapatanTest extends TestCase
{
    /** @return array<string, array{0: float, 1: float, 2: float, 3: float}> */
    public static function pembagian(): array
    {
        return [
            'komisi bawaan 10%' => [150000, 10, 15000, 135000],
            'komisi diubah Admin' => [200000, 12.5, 25000, 175000],
            'tanpa komisi' => [75000, 0, 0, 75000],
            'dibulatkan dua desimal' => [99999.99, 10, 10000, 89999.99],
        ];
    }

    #[DataProvider('pembagian')]
    public function test_membagi_pendapatan(float $total, float $persen, float $platform, float $teknisi): void
    {
        $hasil = Pendapatan::hitung($total, $persen);

        $this->assertEqualsWithDelta($platform, $hasil['pendapatan_platform'], 0.001);
        $this->assertEqualsWithDelta($teknisi, $hasil['pendapatan_teknisi'], 0.001);
    }

    public function test_jumlah_kedua_bagian_selalu_sama_dengan_total(): void
    {
        foreach ([1, 333.33, 75001, 123456.78] as $total) {
            $this->assertEqualsWithDelta($total, array_sum(Pendapatan::hitung($total, 7.5)), 0.001);
        }
    }
}
