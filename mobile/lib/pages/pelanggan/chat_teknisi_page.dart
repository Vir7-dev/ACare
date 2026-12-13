import 'package:flutter/material.dart';

import '../../models/teknisi.dart';
import '../../widgets/ruang_chat.dart';

/// Chat pelanggan dengan teknisi yang menangani pesanannya.
class ChatTeknisiPage extends StatelessWidget {
  final Teknisi teknisi;
  final int idPesanan;

  const ChatTeknisiPage({
    super.key,
    required this.teknisi,
    required this.idPesanan,
  });

  @override
  Widget build(BuildContext context) {
    return RuangChat(
      idPesanan: idPesanan,
      judul: teknisi.nama,
      subjudul: 'Teknisi ACare',
      pesanCepat: const [
        'Rumah saya pagar hitam.',
        'Saya sudah di rumah.',
        'Berapa lama lagi, Pak?',
      ],
    );
  }
}
