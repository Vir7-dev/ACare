import 'package:flutter/material.dart';

/// Indikator putar kecil pengganti ikon/label tombol selama permintaan ke
/// server diproses, supaya pengguna tahu tindakannya sedang berjalan.
/// Warnanya mengikuti warna ikon tombol (termasuk saat nonaktif).
class IndikatorTombol extends StatelessWidget {
  final double ukuran;
  final Color? warna;

  const IndikatorTombol({super.key, this.ukuran = 18, this.warna});

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: ukuran,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: warna ?? IconTheme.of(context).color,
      ),
    );
  }
}

/// Isi tombol tanpa ikon: teks biasa, atau indikator + [teksProses] saat
/// [memproses].
class LabelTombol extends StatelessWidget {
  final String teks;
  final String teksProses;
  final bool memproses;

  const LabelTombol({
    super.key,
    required this.teks,
    required this.teksProses,
    required this.memproses,
  });

  @override
  Widget build(BuildContext context) {
    if (!memproses) return Text(teks);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IndikatorTombol(
          ukuran: 16,
          warna: DefaultTextStyle.of(context).style.color,
        ),
        const SizedBox(width: 10),
        Flexible(child: Text(teksProses, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}
