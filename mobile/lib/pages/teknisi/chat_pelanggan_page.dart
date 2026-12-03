import 'package:flutter/material.dart';

import '../../widgets/ruang_chat.dart';

/// Chat teknisi dengan pelanggan pemilik pesanan yang sedang dikerjakan.
class ChatPelangganPage extends StatelessWidget {
  final String namaPelanggan;
  final int idPesanan;

  const ChatPelangganPage({
    super.key,
    required this.namaPelanggan,
    required this.idPesanan,
  });

  @override
  Widget build(BuildContext context) {
    return RuangChat(
      idPesanan: idPesanan,
      judul: namaPelanggan,
      subjudul: 'Pelanggan ACare',
      pesanCepat: const [
        'Saya sedang menuju lokasi.',
        'Saya sudah sampai di depan rumah.',
        'Mohon siapkan akses ke unit AC.',
      ],
    );
  }
}
