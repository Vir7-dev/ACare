import 'package:flutter/services.dart';

/// Kolom telepon dan angka (nomor HP, nomor rekening) hanya menerima digit,
/// jadi huruf dan simbol tidak bisa diketik atau ditempel.
List<TextInputFormatter>? hanyaAngka(TextInputType? jenis) =>
    jenis == TextInputType.phone || jenis == TextInputType.number
    ? [FilteringTextInputFormatter.digitsOnly]
    : null;
