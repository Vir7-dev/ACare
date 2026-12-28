<?php

namespace App\Observers;

use App\Models\Pesanan;
use App\Services\Pemberitahu;

/**
 * Notifikasi untuk setiap perpindahan status pesanan, dari mana pun
 * asalnya (aplikasi, scheduler, webhook Xendit). Perubahan dibaca saat
 * model disimpan; pengirimannya ditunda sampai transaksi selesai
 * (Pemberitahu), jadi tidak ada notifikasi untuk perubahan yang batal.
 */
class PesananObserver
{
    public function __construct(private Pemberitahu $pemberitahu) {}

    public function updated(Pesanan $p): void
    {
        if ($p->wasChanged('id_teknisi_ditawari') && $p->id_teknisi_ditawari) {
            $this->pemberitahu->kirim(
                (int) $p->id_teknisi_ditawari, 'tawaran', 'Pesanan masuk!',
                $this->namaLayanan($p).' di '.($p->lokasi?->label_alamat ?: 'dekat Anda')
                    .'. Jawab dalam '.Pesanan::BATAS_TAWARAN_DETIK.' detik.',
                $p,
            );
        }

        if (! $p->wasChanged('status_pesanan')) {
            return;
        }

        $sebelum = $p->getOriginal('status_pesanan');
        $teknisi = $p->teknisi?->pengguna?->nama ?? 'Teknisi';

        match ($p->status_pesanan) {
            Pesanan::MENUJU_LOKASI => $p->terjadwal()
                ? $this->kePelanggan($p, 'teknisi_berangkat', 'Teknisi berangkat',
                    "{$teknisi} sedang menuju lokasi Anda sesuai jadwal.")
                : $this->kePelanggan($p, 'teknisi_ditemukan', 'Teknisi ditemukan',
                    "{$teknisi} sedang menuju lokasi Anda."),
            Pesanan::TIBA => $this->kePelanggan($p, 'teknisi_tiba', 'Teknisi sudah tiba',
                "{$teknisi} sudah sampai di lokasi."),
            Pesanan::MENUNGGU_PERSETUJUAN_BIAYA => $this->kePelanggan($p, 'persetujuan_biaya', 'Rincian biaya perlu persetujuan',
                'Tanggapi rincian biaya perbaikan dalam '.Pesanan::BATAS_PERSETUJUAN_MENIT.' menit.'),
            Pesanan::DIKERJAKAN => $this->dikerjakan($p, $sebelum),
            Pesanan::MENUNGGU_PEMBAYARAN => $this->menungguPembayaran($p),
            Pesanan::SELESAI => $this->selesai($p),
            Pesanan::DIBATALKAN => match ($p->alasan_pembatalan) {
                Pesanan::ALASAN_TANPA_TEKNISI => $this->kePelanggan($p, 'tanpa_teknisi', 'Belum ada teknisi tersedia',
                    'Pesanan dibatalkan otomatis. Dana Anda ditahan dan bisa diajukan refund.'),
                Pesanan::ALASAN_BELUM_DIBAYAR => $this->kePelanggan($p, 'belum_dibayar', 'Pesanan dibatalkan otomatis',
                    'Biaya awal belum dibayar sampai batas waktu. Silakan pesan lagi bila masih perlu.'),
                default => null,
            },
            default => null,
        };
    }

    /** Biaya disetujui: pelanggan diminta membayar, teknisi menunggu. */
    private function menungguPembayaran(Pesanan $p): void
    {
        $this->kePelanggan($p, 'pelunasan', 'Bayar biaya perbaikan',
            'Bayar dalam '.Pesanan::BATAS_BAYAR_BIAYA_MENIT.' menit agar teknisi bisa mulai memperbaiki.');
        $this->keTeknisi($p, 'biaya_ditanggapi', 'Biaya disetujui',
            'Pelanggan menyetujui rincian biaya. Tunggu pembayaran sebelum memperbaiki.');
    }

    private function dikerjakan(Pesanan $p, ?string $sebelum): void
    {
        if ($sebelum === Pesanan::MENUNGGU_PERSETUJUAN_BIAYA) {
            // Ditolak pelanggan atau tidak ditanggapi 5 menit.
            $this->keTeknisi($p, 'biaya_ditanggapi', 'Biaya tidak disetujui',
                'Lanjutkan pekerjaan dengan biaya awal saja.');
        } elseif ($sebelum === Pesanan::MENUNGGU_PEMBAYARAN) {
            if ($p->status_biaya === Pesanan::BIAYA_DISETUJUI) {
                $this->keTeknisi($p, 'pelunasan_diterima', 'Biaya perbaikan dibayar',
                    'Pelanggan sudah membayar. Lanjutkan perbaikan.');
                $this->kePelanggan($p, 'pembayaran_berhasil', 'Pembayaran diterima',
                    'Terima kasih! Teknisi mulai memperbaiki AC Anda.');
            } else {
                $this->keTeknisi($p, 'biaya_ditanggapi', 'Biaya perbaikan tidak dibayar',
                    'Lanjutkan pekerjaan dengan biaya awal saja.');
                $this->kePelanggan($p, 'pelunasan_batal', 'Biaya perbaikan dibatalkan',
                    'Teknisi melanjutkan pekerjaan dengan biaya awal saja.');
            }
        }
    }

    private function selesai(Pesanan $p): void
    {
        $this->kePelanggan($p, 'selesai', 'Pesanan selesai', 'Terima kasih! Beri ulasan untuk teknisi Anda.');
        $this->keTeknisi($p, 'pesanan_selesai', 'Pesanan selesai', 'Pendapatan pesanan '.$p->kode.' sudah masuk dompet.');
    }

    private function kePelanggan(Pesanan $p, string $tipe, string $judul, string $isi): void
    {
        $this->pemberitahu->kirim((int) $p->id_pelanggan, $tipe, $judul, $isi, $p);
    }

    private function keTeknisi(Pesanan $p, string $tipe, string $judul, string $isi): void
    {
        if ($p->id_teknisi) {
            $this->pemberitahu->kirim((int) $p->id_teknisi, $tipe, $judul, $isi, $p);
        }
    }

    private function namaLayanan(Pesanan $p): string
    {
        return $p->detail()->where('jenis_item', 'layanan')->value('nama_item') ?? 'Pesanan servis AC';
    }
}
