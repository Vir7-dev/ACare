<?php

namespace App\Services;

use App\Models\Pembayaran;
use App\Models\Pengguna;
use App\Models\Pesanan;
use Illuminate\Support\Facades\DB;

/**
 * Admin memblokir atau membuka blokir akun pelanggan/teknisi.
 *
 * Akun dengan pesanan yang sedang berjalan tidak bisa diblokir, supaya
 * pihak lain tidak tertinggal di tengah pekerjaan. Jadwal yang belum
 * dimulai dibatalkan dan dana yang sudah dibayar ditahan untuk refund.
 */
class BlokirAkun
{
    public function __construct(
        private Pemberitahu $pemberitahu,
        private JadwalServis $jadwal,
    ) {}

    /** Pesan galat bila akun belum bisa diblokir; null bila berhasil. */
    public function blokir(Pengguna $pengguna, string $alasan): ?string
    {
        return DB::transaction(function () use ($pengguna, $alasan): ?string {
            $pengguna = Pengguna::query()->lockForUpdate()->findOrFail($pengguna->id_pengguna);
            if (! $pengguna->isAktif()) {
                return 'Akun ini sudah diblokir.';
            }
            if ($berjalan = $this->pesananBerjalan($pengguna)) {
                return "Akun belum bisa diblokir: pesanan {$berjalan->kode} masih berjalan. Tunggu sampai selesai atau dibatalkan.";
            }

            $pengguna->update([
                'status_akun' => 'diblokir', 'alasan_blokir' => $alasan, 'diblokir_pada' => now(),
            ]);
            $pengguna->teknisi?->update(['status_ketersediaan' => 'tidak_tersedia']);
            // Keluarkan dari semua perangkat dan hentikan notifikasi push.
            $pengguna->tokens()->delete();
            $pengguna->fcmToken()->delete();

            $this->batalkanJadwal($pengguna);
            $this->pemberitahu->email($pengguna->id_pengguna, 'Akun ACare Anda diblokir',
                "Admin memblokir akun ACare Anda, jadi Anda tidak bisa masuk ke aplikasi. Alasan: {$alasan}");

            return null;
        });
    }

    /** Pesan galat bila akun tidak sedang diblokir; null bila berhasil. */
    public function buka(Pengguna $pengguna): ?string
    {
        if ($pengguna->isAktif()) {
            return 'Akun ini tidak sedang diblokir.';
        }
        $pengguna->update(['status_akun' => 'aktif', 'alasan_blokir' => null, 'diblokir_pada' => null]);
        $this->pemberitahu->email($pengguna->id_pengguna, 'Akun ACare Anda aktif kembali',
            'Blokir akun ACare Anda sudah dibuka. Silakan masuk kembali ke aplikasi.');

        return null;
    }

    /**
     * Pesanan yang sedang ditangani teknisi, atau sudah dibayar dan sedang
     * dicarikan teknisi. Pesanan yang belum dibayar tidak menghalangi.
     */
    private function pesananBerjalan(Pengguna $pengguna): ?Pesanan
    {
        return $this->pesananMilik($pengguna)
            ->where(fn ($q) => $q
                ->whereIn('status_pesanan', Pesanan::STATUS_DIKERJAKAN_TEKNISI)
                ->orWhere(fn ($q) => $q
                    ->where('status_pesanan', Pesanan::MENCARI_TEKNISI)
                    ->whereHas('pembayaran', fn ($b) => $b->where('status_pembayaran', Pembayaran::BERHASIL))))
            ->first();
    }

    /** Pesanan akun ini, baik sebagai pelanggan maupun teknisi. */
    private function pesananMilik(Pengguna $pengguna)
    {
        return Pesanan::query()->where(fn ($q) => $q
            ->where('id_pelanggan', $pengguna->id_pengguna)
            ->orWhere('id_teknisi', $pengguna->id_pengguna));
    }

    /** Batalkan jadwal yang belum dimulai dan beri tahu pihak lainnya. */
    private function batalkanJadwal(Pengguna $pengguna): void
    {
        foreach ($this->pesananMilik($pengguna)->akanDatang()->lockForUpdate()->get() as $p) {
            $sudahBayar = $p->sudahBayarAwal();
            $olehTeknisi = (int) $p->id_teknisi === (int) $pengguna->id_pengguna;
            $this->jadwal->batalkan($p, $olehTeknisi ? 'Teknisi tidak lagi tersedia' : 'Akun pelanggan tidak aktif');

            $waktu = JadwalServis::teksWaktu($p->jadwal_service);
            $penerima = $olehTeknisi ? $p->id_pelanggan : $p->id_teknisi;
            if (! $penerima) {
                continue;
            }
            $this->pemberitahu->kirim((int) $penerima, 'jadwal_batal', 'Jadwal dibatalkan', $olehTeknisi
                ? "Teknisi untuk jadwal {$waktu} tidak lagi tersedia."
                    .($sudahBayar ? ' Dana Anda ditahan dan bisa diajukan refund.' : ' Silakan buat pesanan baru.')
                : "Jadwal {$waktu} dibatalkan. Waktu ini kosong lagi.", $p);
        }
    }
}
