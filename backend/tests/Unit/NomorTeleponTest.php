<?php

namespace Tests\Unit;

use App\Support\NomorTelepon;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;

/** Penyeragaman nomor telepon ke format 08xxxxxxxxxx. */
class NomorTeleponTest extends TestCase
{
    /** @return array<string, array{0: string}> */
    public static function penulisan(): array
    {
        return [
            'format lokal' => ['081234567890'],
            'kode negara' => ['6281234567890'],
            'plus, spasi, dan strip' => ['+62 812-3456-7890'],
            'tanpa angka nol' => ['81234567890'],
        ];
    }

    #[DataProvider('penulisan')]
    public function test_semua_penulisan_menjadi_nomor_yang_sama(string $nomor): void
    {
        $this->assertSame('081234567890', NomorTelepon::normalkan($nomor));
    }

    public function test_nomor_kosong_tetap_null(): void
    {
        $this->assertNull(NomorTelepon::normalkan(null));
    }

    public function test_pola_menolak_nomor_terlalu_pendek_atau_panjang(): void
    {
        $this->assertMatchesRegularExpression(NomorTelepon::POLA, '081234567890');
        $this->assertDoesNotMatchRegularExpression(NomorTelepon::POLA, '0812345');
        $this->assertDoesNotMatchRegularExpression(NomorTelepon::POLA, '0812345678901234');
    }
}
