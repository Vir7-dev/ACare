import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../pelanggan/pengaduan_page.dart';

/// Satu pertanyaan umum.
class Faq {
  final String tanya;
  final String jawab;

  const Faq(this.tanya, this.jawab);
}

/// Pusat Bantuan: pertanyaan umum (sesuai peran) dan jalan ke pengaduan.
class PusatBantuanPage extends StatefulWidget {
  const PusatBantuanPage({super.key, this.teknisi = false});

  /// Tampilkan FAQ untuk teknisi; selain itu FAQ pelanggan.
  final bool teknisi;

  static const faqPelanggan = [
    Faq(
      'Bagaimana cara memesan servis AC?',
      'Pilih layanan di Beranda, isi data unit AC (maks. 5 unit, boleh '
          'berbeda jenis dan PK), pilih alamat, lalu bayar biaya awal. Setelah '
          'lunas, teknisi terdekat dicarikan otomatis.',
    ),
    Faq(
      'Apakah bisa memilih jadwal?',
      'Pesanan pertama langsung dicarikan teknisi. Setelah servis selesai, '
          'Anda bisa menjadwalkan servis berikutnya dengan teknisi yang sama '
          'lewat tombol "Jadwalkan" di Riwayat (besok s.d. 30 hari, jam '
          '08.00–20.00 WIB).',
    ),
    Faq(
      'Kenapa ada biaya tambahan?',
      'Biaya awal mencakup layanan yang dipilih. Bila teknisi menemukan '
          'kerusakan, rincian biaya perbaikan dikirim ke aplikasi. Biaya itu '
          'hanya ditagih bila Anda menekan Setuju dalam 5 menit; bila ditolak, '
          'pesanan selesai dengan biaya awal saja.',
    ),
    Faq(
      'Metode pembayaran apa saja yang tersedia?',
      'QRIS, Virtual Account (BNI, BRI, Mandiri), DANA, dan ShopeePay. '
          'Pembayaran tunai tidak tersedia.',
    ),
    Faq(
      'Bisakah saya membatalkan pesanan?',
      'Bisa, selama teknisi belum ditemukan atau jadwal belum dimulai. '
          'Biaya yang sudah dibayar ditahan dan bisa diajukan refund.',
    ),
    Faq(
      'Bagaimana cara mengajukan refund?',
      'Buka Riwayat, pilih pesanan yang dibatalkan, tekan "Ajukan Refund", '
          'lalu isi rekening bank atau e-wallet tujuan. Admin mentransfer '
          'secara manual dan statusnya tampil di Riwayat.',
    ),
    Faq(
      'Kenapa email tidak bisa diubah?',
      'Email dipakai untuk masuk ke akun. Bila perlu mengganti email, '
          'hubungi Admin melalui pengaduan kategori Sistem & Aplikasi.',
    ),
  ];

  static const faqTeknisi = [
    Faq(
      'Bagaimana cara menerima pesanan?',
      'Aktifkan status Online di Beranda dan izinkan akses lokasi. Tawaran '
          'pesanan muncul dengan hitung mundur 30 detik; bila tidak dijawab, '
          'tawaran diteruskan ke teknisi lain.',
    ),
    Faq(
      'Apa itu permintaan jadwal?',
      'Pelanggan yang pernah Anda layani bisa menjadwalkan servis lagi. '
          'Jawab di Pesanan > Terjadwal dalam 2 jam. Setelah pelanggan membayar, '
          '"Mulai Perjalanan" aktif sejak 2 jam sebelum jadwal.',
    ),
    Faq(
      'Kapan saya mengajukan biaya perbaikan?',
      'Setelah pengecekan awal. Isi rincian jasa atau suku cadang; '
          'pelanggan punya 5 menit untuk menyetujui. Bila ditolak, pekerjaan '
          'dilanjutkan dengan biaya awal.',
    ),
    Faq(
      'Bagaimana pendapatan dihitung?',
      'Pendapatan = total yang dibayar pelanggan dikurangi potongan '
          'platform (umumnya 10%, bisa diubah Admin untuk pesanan baru). '
          'Saldo masuk begitu pesanan selesai.',
    ),
    Faq(
      'Bagaimana cara mencairkan saldo?',
      'Buka Dompet, isi nominal (minimal Rp50.000), lalu ajukan. Admin '
          'mentransfer ke rekening di profil. Mengganti rekening meminta kata '
          'sandi.',
    ),
    Faq(
      'Kenapa nama tidak bisa diubah?',
      'Nama teknisi harus sama dengan dokumen verifikasi (KTP). Hubungi '
          'Admin melalui pengaduan bila ada kesalahan.',
    ),
  ];

  @override
  State<PusatBantuanPage> createState() => _PusatBantuanPageState();
}

class _PusatBantuanPageState extends State<PusatBantuanPage> {
  String _cari = '';

  @override
  Widget build(BuildContext context) {
    final semua = widget.teknisi
        ? PusatBantuanPage.faqTeknisi
        : PusatBantuanPage.faqPelanggan;
    final kata = _cari.trim().toLowerCase();
    final tampil = kata.isEmpty
        ? semua
        : semua
              .where(
                (f) =>
                    f.tanya.toLowerCase().contains(kata) ||
                    f.jawab.toLowerCase().contains(kata),
              )
              .toList();

    return Scaffold(
      backgroundColor: AppColors.latar,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Text(
          'Pusat Bantuan',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            key: const Key('cari-faq'),
            onChanged: (v) => setState(() => _cari = v),
            decoration: InputDecoration(
              hintText: 'Cari pertanyaan...',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.garis),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Pertanyaan Umum',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (tampil.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Tidak ada pertanyaan yang cocok.',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(color: AppColors.teksSamar),
              ),
            ),
          for (final f in tampil)
            Card(
              color: Colors.white,
              surfaceTintColor: Colors.white,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: ExpansionTile(
                shape: const Border(),
                title: Text(
                  f.tanya,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                expandedAlignment: Alignment.centerLeft,
                children: [
                  Text(
                    f.jawab,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      color: AppColors.teksSamar,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.biruMuda,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Masih butuh bantuan?',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.biruTua,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Kirim pengaduan tentang layanan atau aplikasi. Tim kami '
                  'menanggapi dalam waktu kurang dari 24 jam.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: AppColors.biruTua,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const Key('buka-pengaduan'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PengaduanPage()),
                  ),
                  icon: const Icon(Icons.support_agent, size: 18),
                  label: const Text('Ajukan Pengaduan'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
