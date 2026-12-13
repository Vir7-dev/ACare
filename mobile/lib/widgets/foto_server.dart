import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../theme/app_colors.dart';
import 'pratinjau_gambar.dart';

/// Foto dari disk privat server (butuh token), misal foto kondisi AC.
/// Diketuk untuk dilihat penuh.
class FotoServer extends StatefulWidget {
  /// Path API, misal `/pesanan/12/foto/3`.
  final String path;
  final double ukuran;

  /// Judul di layar pratinjau.
  final String judul;

  const FotoServer({
    super.key,
    required this.path,
    this.ukuran = 72,
    this.judul = 'Foto kondisi AC',
  });

  @override
  State<FotoServer> createState() => _FotoServerState();
}

class _FotoServerState extends State<FotoServer> {
  late final Future<Uint8List> _bytes = ApiClient.unduh(widget.path);

  void _lihat(Uint8List bytes) =>
      lihatGambar(context, bytes, judul: widget.judul);

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox.square(
        dimension: widget.ukuran,
        child: FutureBuilder<Uint8List>(
          future: _bytes,
          builder: (context, snap) {
            final bytes = snap.data;
            if (bytes != null) {
              return InkWell(
                onTap: () => _lihat(bytes),
                child: Image.memory(
                  bytes,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _kotak(Icons.broken_image),
                ),
              );
            }
            if (snap.hasError) return _kotak(Icons.broken_image);
            return _kotak(null);
          },
        ),
      ),
    );
  }

  Widget _kotak(IconData? ikon) => Container(
    color: AppColors.biruMuda,
    alignment: Alignment.center,
    child: ikon == null
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(ikon, color: AppColors.teksSamar),
  );
}

/// Baris foto kondisi AC dari pelanggan untuk teknisi.
class FotoKondisiAc extends StatelessWidget {
  final int idPesanan;
  final List<int> idFoto;

  const FotoKondisiAc({
    super.key,
    required this.idPesanan,
    required this.idFoto,
  });

  @override
  Widget build(BuildContext context) {
    if (idFoto.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final id in idFoto)
          FotoServer(
            key: ValueKey('foto-kondisi-$id'),
            path: '/pesanan/$idPesanan/foto/$id',
          ),
      ],
    );
  }
}
