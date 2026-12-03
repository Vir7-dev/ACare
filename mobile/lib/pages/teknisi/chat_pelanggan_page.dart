import 'package:flutter/material.dart';

import '../../widgets/ruang_chat.dart';

/// Chat teknisi dengan pelanggan pemilik pesanan yang sedang dikerjakan.
class ChatPelangganPage extends StatelessWidget {
  final String namaPelanggan;

  const ChatPelangganPage({super.key, required this.namaPelanggan});

  @override
  Widget build(BuildContext context) {
    return RuangChat(
      judul: namaPelanggan,
      subjudul: 'Pelanggan ACare',
      balasan: 'Baik, Pak. Terima kasih, saya tunggu ya.',
      pesanCepat: const [
        'Saya sedang menuju lokasi.',
        'Saya sudah sampai di depan rumah.',
        'Mohon siapkan akses ke unit AC.',
      ],
      pesanAwal: [
        const PesanChat(
          'Selamat siang, saya teknisi ACare yang menerima pesanan servis AC '
          'Bapak/Ibu. Saya segera menuju lokasi.',
          dariSaya: true,
          jam: '12.20',
        ),
        PesanChat(
          'Siang, Pak. Baik, saya $namaPelanggan. Rumahnya pagar hitam ya, '
          'AC yang bermasalah di kamar utama.',
          dariSaya: false,
          jam: '12.21',
        ),
      ],
    );
  }
}
