import 'package:flutter/material.dart';

/// Tombol kembali di pojok kiri atas untuk halaman tanpa AppBar (Masuk,
/// Daftar, Registrasi). Hanya tampil bila ada halaman sebelumnya atau
/// [onKembali] diisi, supaya pengguna selalu punya jalan kembali
/// (penting juga di web, tanpa tombol back perangkat).
class DenganTombolKembali extends StatelessWidget {
  final Widget child;
  final String tooltip;

  /// Aksi kembali khusus (misal mundur satu tahap); bawaan: tutup halaman.
  final VoidCallback? onKembali;

  const DenganTombolKembali({
    super.key,
    required this.child,
    this.tooltip = 'Kembali',
    this.onKembali,
  });

  @override
  Widget build(BuildContext context) {
    final tampil = onKembali != null || Navigator.canPop(context);
    return Stack(
      children: [
        Positioned.fill(child: child),
        if (tampil)
          Positioned(
            top: 0,
            left: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: IconButton(
                  tooltip: tooltip,
                  onPressed: onKembali ?? () => Navigator.maybePop(context),
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
