import 'package:flutter/material.dart';

import '../../models/teknisi.dart';
import '../../widgets/ruang_chat.dart';

/// Chat pelanggan dengan teknisi yang menangani pesanannya.
class ChatTeknisiPage extends StatelessWidget {
  final Teknisi teknisi;

  const ChatTeknisiPage({super.key, required this.teknisi});

  @override
  Widget build(BuildContext context) {
    return RuangChat(
      judul: teknisi.nama,
      subjudul: 'Teknisi ACare • Online',
      balasan:
          'Baik, terima kasih atas informasinya. Saya catat dan segera saya '
          'tindak lanjuti ya. Kalau ada yang perlu ditanyakan, silakan '
          'disampaikan.',
      pesanAwal: [
        PesanChat(
          'Selamat siang, Bapak/Ibu. Saya ${teknisi.nama}, teknisi ACare yang '
          'akan menangani servis AC di rumah Anda.',
          dariSaya: false,
          jam: '12.20',
        ),
        const PesanChat(
          'Selamat siang, Pak. Baik, terima kasih sudah menghubungi saya.',
          dariSaya: true,
          jam: '12.21',
        ),
        const PesanChat(
          'Saya sedang menuju ke lokasi dan perkiraan tiba sekitar 15 menit '
          'lagi. Mohon pastikan akses ke unit AC sudah bisa dibuka ya, Pak.',
          dariSaya: false,
          jam: '12.22',
        ),
        const PesanChat(
          'Baik, Pak. Unit AC sudah siap diperiksa. Saya tunggu '
          'kedatangannya, hati-hati di jalan.',
          dariSaya: true,
          jam: '12.23',
        ),
      ],
    );
  }
}
