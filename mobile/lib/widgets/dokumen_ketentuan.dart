import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

/// Catatan di atas setiap dokumen ketentuan: ACare hanya demo.
const catatanDemo =
    'ACare adalah proyek demo publik, bukan layanan komersial. Pembayaran '
    'memakai mode uji dan tidak ada servis sungguhan. Jangan memasukkan data '
    'pribadi atau dokumen asli.';

/// Tampilkan dokumen ketentuan (Syarat & Ketentuan, Kebijakan Privasi) dalam
/// dialog yang bisa digulir. Bentuknya sama dengan dokumen di registrasi
/// teknisi.
Future<void> tampilkanDokumen(
  BuildContext context,
  String judul,
  List<String> isi,
) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(
        judul,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                catatanDemo,
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.teksSamar,
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(height: 12),
              for (final paragraf in isi)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    paragraf,
                    style: const TextStyle(fontSize: 13, height: 1.45),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Tutup'),
        ),
      ],
    ),
  );
}

/// Syarat dan Ketentuan pelanggan, sesuai aturan yang dijalankan aplikasi.
const syaratPelanggan = [
  '1. Akun. Pelanggan wajib memberikan nama, nomor telepon, dan email yang '
      'benar. Email dipakai untuk masuk dan tidak dapat diubah. Jaga '
      'kerahasiaan kata sandi Anda.',
  '2. Pemesanan dan biaya awal. Pesanan diproses setelah biaya awal layanan '
      'dibayar melalui QRIS, Virtual Account, atau e-wallet. Pembayaran tunai '
      'tidak tersedia. Pesanan yang belum dibayar dalam 60 menit batal '
      'otomatis.',
  '3. Biaya perbaikan. Bila teknisi menemukan perbaikan tambahan, rinciannya '
      'dikirim ke aplikasi. Biaya ini hanya ditagih bila Anda menekan Setuju '
      'dalam 5 menit dan dibayar paling lambat 15 menit. Bila ditolak atau '
      'tidak dibayar, pekerjaan dilanjutkan dengan biaya awal saja.',
  '4. Pembatalan. Pesanan dapat dibatalkan selama teknisi belum ditemukan. '
      'Jadwal servis dapat dibatalkan sebelum dimulai.',
  '5. Refund. Biaya yang sudah dibayar untuk pesanan yang batal, atau '
      'kelebihan bayar, dapat diajukan refund dari menu Riwayat. Refund diproses oleh Admin ke '
      'rekening bank atau e-wallet yang Anda isi.',
  '6. Jadwal servis. Jadwal dapat dipilih mulai besok sampai 30 hari ke '
      'depan pada pukul 08.00–20.00 WIB. Teknisi memiliki waktu 2 jam untuk '
      'menerima, lalu biaya awal dibayar dalam 2 jam agar jadwal tidak batal.',
  '7. Ulasan dan pengaduan. Ulasan harus jujur dan sopan; ulasan yang '
      'melanggar dapat disembunyikan Admin. Kendala dapat dilaporkan lewat '
      'Pusat Bantuan dan direspons paling lambat 24 jam.',
];

/// Kebijakan Privasi pelanggan.
const privasiPelanggan = [
  '1. Data yang dikumpulkan. Nama, nomor telepon, email, alamat layanan, '
      'lokasi saat memesan, data unit AC, foto kondisi AC, serta riwayat '
      'pesanan dan pembayaran.',
  '2. Penggunaan data. Data dipakai untuk memproses pesanan, mencarikan '
      'teknisi terdekat, menampilkan posisi teknisi, mengirim notifikasi, dan '
      'menangani refund serta pengaduan.',
  '3. Berbagi data. Nama, nomor telepon, alamat, dan foto kondisi AC hanya '
      'ditampilkan kepada teknisi yang menangani pesanan Anda.',
  '4. Perlindungan data. Data disimpan dengan aman dan hanya diakses oleh '
      'pihak yang berwenang sesuai kebutuhan layanan.',
  '5. Kontak. Pertanyaan terkait data pribadi dapat disampaikan lewat Pusat '
      'Bantuan di aplikasi.',
];
