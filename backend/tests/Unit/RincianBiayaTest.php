<?php

namespace Tests\Unit;

use App\Models\DetailPesanan;
use App\Models\Layanan;
use App\Models\Pesanan;
use Illuminate\Database\Eloquent\Collection;
use Tests\TestCase;

/** Perhitungan baris biaya, daftar unit AC, dan lama kerja, tanpa database. */
class RincianBiayaTest extends TestCase
{
    public function test_subtotal_adalah_jumlah_kali_harga(): void
    {
        $this->assertSame(150000.0, (new DetailPesanan(['jumlah' => 2, 'harga' => 75000]))->subtotal);
        $this->assertSame(0.0, (new DetailPesanan(['jumlah' => 3, 'harga' => 0]))->subtotal);
    }

    public function test_membedakan_layanan_dan_item_dari_teknisi(): void
    {
        $this->assertFalse((new DetailPesanan)->dariTeknisi());
        $this->assertTrue((new DetailPesanan(['jenis_item' => DetailPesanan::JENIS_JASA]))->dariTeknisi());
        $this->assertTrue((new DetailPesanan(['jenis_item' => DetailPesanan::JENIS_SUKU_CADANG]))->dariTeknisi());
    }

    public function test_daftar_unit_memakai_data_tiap_unit_ac(): void
    {
        $pesanan = new Pesanan;
        $pesanan->unit_ac = [['jenis_ac' => 'Split', 'pk' => '1.5', 'merek' => 'Daikin'], ['jenis_ac' => 'Cassette']];

        $this->assertSame([
            ['jenis_ac' => 'Split', 'pk' => 1.5, 'merek' => 'Daikin'],
            ['jenis_ac' => 'Cassette', 'pk' => null, 'merek' => null],
        ], $pesanan->daftarUnit());
    }

    public function test_pesanan_lama_tanpa_daftar_unit_mengikuti_jumlah_layanan(): void
    {
        $pesanan = $this->pesananDengan([$this->layanan(jumlah: 3, durasi: 45)]);

        $this->assertCount(3, $pesanan->daftarUnit());
    }

    public function test_lama_kerja_hanya_menghitung_layanan(): void
    {
        $pesanan = $this->pesananDengan([
            $this->layanan(jumlah: 2, durasi: 60),
            new DetailPesanan(['jenis_item' => DetailPesanan::JENIS_JASA, 'jumlah' => 1, 'harga' => 50000]),
        ]);

        $this->assertSame(120, $pesanan->durasiKerjaMenit());
    }

    /** @param  list<DetailPesanan>  $detail */
    private function pesananDengan(array $detail): Pesanan
    {
        return (new Pesanan)->setRelation('detail', new Collection($detail));
    }

    private function layanan(int $jumlah, int $durasi): DetailPesanan
    {
        $layanan = (new Layanan)->forceFill(['estimasi_durasi' => $durasi]);

        return (new DetailPesanan(['jumlah' => $jumlah, 'harga' => 75000]))->setRelation('layanan', $layanan);
    }
}
