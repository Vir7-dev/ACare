import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../theme/app_colors.dart';

/// Peta OpenStreetMap sederhana dengan penanda teknisi dan pelanggan
/// (keduanya opsional). Tanpa keduanya, peta berpusat di [pusatBawaan].
class PetaLokasi extends StatelessWidget {
  /// Posisi GPS teknisi; `null` = penanda teknisi tidak digambar.
  final LatLng? posisiTeknisi;
  final LatLng? posisiPelanggan;
  final double zoom;

  /// Dimatikan di test supaya tidak memuat ubin peta dari internet.
  static bool aktif = true;

  const PetaLokasi({
    super.key,
    this.posisiTeknisi,
    this.posisiPelanggan,
    this.zoom = 14,
  });

  /// Pusat peta bila belum ada posisi apa pun (Batam Centre).
  static const pusatBawaan = LatLng(1.1283, 104.0530);

  @override
  Widget build(BuildContext context) {
    if (!aktif) {
      return Container(
        color: AppColors.garisLembut,
        alignment: Alignment.center,
        child: const Icon(Icons.map_outlined, color: AppColors.teksSamar),
      );
    }
    final tujuan = posisiPelanggan;
    final teknisi = posisiTeknisi;
    final pusat = teknisi != null && tujuan != null
        ? LatLng(
            (teknisi.latitude + tujuan.latitude) / 2,
            (teknisi.longitude + tujuan.longitude) / 2,
          )
        : teknisi ?? tujuan ?? pusatBawaan;
    return FlutterMap(
      // Posisi berubah = peta dipusatkan ulang.
      key: ValueKey(pusat),
      options: MapOptions(
        initialCenter: pusat,
        initialZoom: zoom,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'id.acare.mobile',
        ),
        MarkerLayer(
          markers: [
            if (tujuan != null)
              Marker(
                point: tujuan,
                width: 40,
                height: 40,
                child: const Icon(
                  Icons.location_on,
                  size: 38,
                  color: AppColors.merah,
                ),
              ),
            if (teknisi != null)
              Marker(
                point: teknisi,
                width: 44,
                height: 44,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.biruTua,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: const Icon(
                    Icons.two_wheeler,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
          ],
        ),
        const Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: EdgeInsets.all(4),
            child: Text(
              '© OpenStreetMap',
              style: TextStyle(fontSize: 11, color: Colors.black54),
            ),
          ),
        ),
      ],
    );
  }
}
