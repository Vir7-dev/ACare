import 'package:flutter/material.dart';

import '../pages/umum/notifikasi_page.dart';
import '../services/notifikasi_service.dart';
import '../theme/app_colors.dart';

/// Satu-satunya pintu ke kotak notifikasi, di kanan atas Beranda pelanggan
/// dan teknisi. Titik merah muncul bila ada notifikasi belum dibaca.
class TombolNotifikasi extends StatelessWidget {
  const TombolNotifikasi({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.garisLembut),
          ),
          child: IconButton(
            key: const Key('tombol-notifikasi'),
            tooltip: 'Notifikasi',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const NotifikasiPage()),
            ),
            icon: const Icon(Icons.notifications_none, size: 20),
          ),
        ),
        Positioned(
          right: 9,
          top: 9,
          child: ValueListenableBuilder<List<Notifikasi>>(
            valueListenable: NotifikasiService.instance.daftar,
            builder: (context, _, _) {
              if (NotifikasiService.instance.belumDibaca == 0) {
                return const SizedBox.shrink();
              }
              return Container(
                key: const Key('titik-notifikasi'),
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.merah,
                  shape: BoxShape.circle,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
