import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

/// Buka gambar layar penuh: bisa diperbesar (cubit/scroll) dan digeser.
/// Dipakai untuk semua foto unggahan (kondisi AC, bukti kerja, dokumen,
/// bukti pengaduan) supaya pengguna bisa memeriksa sebelum mengirim.
Future<void> lihatGambar(
  BuildContext context,
  Uint8List data, {
  String judul = 'Pratinjau foto',
}) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black87,
      barrierDismissible: true,
      pageBuilder: (_, _, _) => _HalamanPratinjau(data: data, judul: judul),
      transitionsBuilder: (_, anim, _, child) =>
          FadeTransition(opacity: anim, child: child),
    ),
  );
}

class _HalamanPratinjau extends StatelessWidget {
  final Uint8List data;
  final String judul;

  const _HalamanPratinjau({required this.data, required this.judul});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('pratinjau-gambar'),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          judul,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        actions: [
          IconButton(
            key: const Key('tutup-pratinjau'),
            tooltip: 'Tutup',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: Center(
                  child: Image.memory(
                    data,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.broken_image_outlined,
                      size: 48,
                      color: Colors.white70,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Cubit atau gulir untuk memperbesar',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: Colors.white70,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gambar kecil yang bisa diketuk untuk dilihat penuh, dengan ikon kaca
/// pembesar di pojok sebagai penanda (signifier) bahwa gambar bisa dibuka.
class GambarKecil extends StatelessWidget {
  final Uint8List data;
  final double lebar;
  final double tinggi;
  final String judul;
  final double sudut;

  const GambarKecil({
    super.key,
    required this.data,
    this.lebar = 64,
    this.tinggi = 64,
    this.judul = 'Pratinjau foto',
    this.sudut = 8,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Lihat $judul',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(sudut),
        child: SizedBox(
          width: lebar,
          height: tinggi,
          child: Material(
            color: AppColors.biruMuda,
            child: InkWell(
              onTap: () => lihatGambar(context, data, judul: judul),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(
                    data,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.image_outlined,
                      color: AppColors.biruTua,
                    ),
                  ),
                  Positioned(
                    right: 3,
                    bottom: 3,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.zoom_in,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
