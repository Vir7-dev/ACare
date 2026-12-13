import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/sesi_pengguna.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ilustrasi_teknisi.dart';
import '../role_select_page.dart';

/// Satu layar pengenalan.
class _Langkah {
  final String gambar;
  final String judul;
  final String isi;
  final List<String> poin;

  const _Langkah(this.gambar, this.judul, this.isi, this.poin);
}

/// Panduan awal 3 layar, tampil sekali saat aplikasi pertama dibuka
/// (sebelum memilih peran). Bisa dilewati.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  static const langkah = [
    _Langkah(
      'assets/images/splash_1.png',
      'Pesan servis AC dengan mudah',
      'Pilih layanan, isi data AC dan alamat, lalu bayar biaya awal.',
      [
        'Cuci, Service, Isi Freon, Bongkar Pasang, dan Cek AC',
        'Teknisi terverifikasi terdekat dicarikan otomatis',
      ],
    ),
    _Langkah(
      'assets/images/splash_2.png',
      'Pantau teknisi secara langsung',
      'Lihat posisi teknisi di peta dan berkomunikasi lewat chat.',
      [
        'Estimasi waktu tiba mengikuti rute jalan',
        'Biaya perbaikan hanya ditagih bila kamu setujui',
      ],
    ),
    _Langkah(
      'assets/images/mencari_teknisi.png',
      'Bayar aman, servis berikutnya terjadwal',
      'Pembayaran digital lewat QRIS, Virtual Account, atau e-wallet.',
      [
        'Riwayat, ulasan, dan refund tercatat di aplikasi',
        'Jadwalkan servis berikutnya dengan teknisi yang sama',
      ],
    ),
  ];

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _halaman = PageController();
  int _indeks = 0;

  bool get _terakhir => _indeks == OnboardingPage.langkah.length - 1;

  @override
  void dispose() {
    _halaman.dispose();
    super.dispose();
  }

  Future<void> _selesai() async {
    await SesiPengguna.selesaiOnboarding();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const RoleSelectPage()),
    );
  }

  void _lanjut() {
    if (_terakhir) {
      _selesai();
      return;
    }
    _halaman.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                child: TextButton(
                  key: const Key('lewati-onboarding'),
                  onPressed: _terakhir ? null : _selesai,
                  child: Text(_terakhir ? '' : 'Lewati'),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _halaman,
                itemCount: OnboardingPage.langkah.length,
                onPageChanged: (i) => setState(() => _indeks = i),
                itemBuilder: (_, i) => _isi(OnboardingPage.langkah[i]),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < OnboardingPage.langkah.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _indeks ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _indeks ? AppColors.biru : AppColors.garis,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  key: const Key('lanjut-onboarding'),
                  onPressed: _lanjut,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.biru,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: Text(_terakhir ? 'Mulai' : 'Lanjut'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _isi(_Langkah l) => ListView(
    padding: const EdgeInsets.symmetric(horizontal: 28),
    children: [
      const SizedBox(height: 8),
      IlustrasiTeknisi(asset: l.gambar, tinggi: 220),
      const SizedBox(height: 28),
      Text(
        l.judul,
        textAlign: TextAlign.center,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 21,
          fontWeight: FontWeight.w800,
          color: AppColors.teks,
        ),
      ),
      const SizedBox(height: 10),
      Text(
        l.isi,
        textAlign: TextAlign.center,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 13.5,
          color: AppColors.teksSamar,
          height: 1.45,
        ),
      ),
      const SizedBox(height: 18),
      for (final p in l.poin)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.check_circle, size: 18, color: AppColors.hijau),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  p,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    color: AppColors.teks,
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}
