import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';

import '../../models/teknisi.dart';
import '../../services/api_client.dart';
import '../../services/order_service.dart';
import '../../services/perangkat.dart';
import '../../theme/app_colors.dart';
import '../../widgets/teknisi_info_card.dart';
import 'chat_teknisi_page.dart';
import 'detail_pesanan_page.dart';

/// Halaman peta teknisi menuju lokasi.
///
/// Status diperiksa ke server; begitu teknisi mulai mengecek AC, halaman
/// ini diganti [DetailPesananPage].
class TrackingTeknisiPage extends StatefulWidget {
  /// Pesanan dari server yang sudah punya teknisi.
  final PesananPelanggan pesanan;

  const TrackingTeknisiPage({super.key, required this.pesanan});

  @override
  State<TrackingTeknisiPage> createState() => _TrackingTeknisiPageState();
}

class _TrackingTeknisiPageState extends State<TrackingTeknisiPage> {
  Timer? _timerPeriksa;
  late PesananPelanggan _p = widget.pesanan;

  @override
  void initState() {
    super.initState();
    _timerPeriksa = Timer.periodic(
      OrderService.selangPeriksa,
      (_) => _periksa(),
    );
  }

  @override
  void dispose() {
    _timerPeriksa?.cancel();
    super.dispose();
  }

  Future<void> _periksa() async {
    if (_p.id == null) return;
    try {
      final terbaru = await OrderService.instance.muatUlang(_p.id!);
      if (!mounted) return;
      setState(() => _p = terbaru);
      if (!terbaru.teknisiDiPerjalanan) _keDetailPesanan();
    } on ApiException {
      // Koneksi putus sesaat: coba lagi di putaran berikutnya.
    }
  }

  /// Ganti halaman tracking dengan detail pesanan di stack, supaya tombol
  /// back dari detail pesanan tidak kembali ke peta tracking.
  void _keDetailPesanan() {
    _timerPeriksa?.cancel();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => DetailPesananPage(pesanan: _p)),
    );
  }

  /// Perkiraan waktu tiba: dari rute jalan (OSRM) bila ada, bila tidak
  /// dari jarak lurus dengan kecepatan rata-rata motor di dalam kota.
  String get _estimasi {
    if (_p.statusServer == 'tiba') return 'Teknisi sudah tiba';
    final durasi = _p.durasiRuteDetik;
    final jarak = _p.jarakRuteMeter;
    if (durasi != null && jarak != null) {
      final menit = math.max(1, (durasi / 60).round());
      return '± $menit menit lagi (${(jarak / 1000).toStringAsFixed(1)} km)';
    }
    final a = _p.lokasiTeknisi;
    final b = _p.lokasiPelanggan;
    if (a == null || b == null) return 'Menunggu lokasi teknisi';
    final km = const Distance().as(LengthUnit.Meter, a, b) / 1000;
    final menit = math.max(1, (km / kecepatanKmPerJam * 60).round());
    return '± $menit menit lagi (${km.toStringAsFixed(1)} km)';
  }

  @override
  Widget build(BuildContext context) {
    final teknisi = _p.teknisi ?? Teknisi.belumAda;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // Header biru + estimasi tiba
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: AppColors.biru,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 16, 16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Kembali',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.arrow_back,
                            color: Colors.white,
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Teknisi Menuju Lokasi',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                'Sedang dalam perjalanan',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.hijauMuda,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.schedule,
                              color: AppColors.hijau,
                              size: 26,
                            ),
                            const SizedBox(width: 14),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Estimasi Tiba',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    color: Colors.black54,
                                  ),
                                ),
                                Text(
                                  _estimasi,
                                  key: const Key('estimasi-tiba'),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Peta OpenStreetMap
          Expanded(
            child: _PetaTeknisi(
              // Peta dibangun ulang saat posisi teknisi pertama kali
              // diketahui, supaya kamera memuat teknisi dan pelanggan.
              key: ValueKey(_p.lokasiTeknisi != null),
              teknisi: _p.lokasiTeknisi,
              pelanggan: _p.lokasiPelanggan,
              rute: _p.ruteTeknisi,
              sudahTiba: _p.statusServer == 'tiba',
            ),
          ),

          // Kartu teknisi
          SafeArea(
            top: false,
            child: Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.garis),
              ),
              child: TeknisiInfoCard(
                teknisi: teknisi,
                onPesan: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        ChatTeknisiPage(teknisi: teknisi, idPesanan: _p.id!),
                  ),
                ),
                onTelepon: () => teleponKe(context, teknisi.telepon),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kecepatan rata-rata teknisi (motor) di dalam kota untuk estimasi tiba.
const kecepatanKmPerJam = 25.0;

/// Peta OpenStreetMap: posisi teknisi (dari server, diperbarui tiap
/// pemeriksaan) dan alamat pelanggan.
class _PetaTeknisi extends StatelessWidget {
  final LatLng? teknisi;
  final LatLng? pelanggan;
  final bool sudahTiba;

  /// Titik rute jalan dari server; kosong = garis lurus putus-putus.
  final List<LatLng> rute;

  const _PetaTeknisi({
    super.key,
    required this.teknisi,
    required this.pelanggan,
    required this.sudahTiba,
    this.rute = const [],
  });

  /// Batam Centre, bila alamat pelanggan tidak punya titik.
  static const _cadangan = LatLng(1.1283, 104.0530);

  @override
  Widget build(BuildContext context) {
    final tujuan = pelanggan ?? _cadangan;
    final posisi = teknisi;
    final kamera = posisi == null
        ? MapOptions(initialCenter: tujuan, initialZoom: 15)
        : MapOptions(
            initialCameraFit: CameraFit.bounds(
              bounds: LatLngBounds.fromPoints([posisi, tujuan, ...rute]),
              padding: const EdgeInsets.fromLTRB(60, 100, 60, 60),
              maxZoom: 16,
            ),
          );
    return FlutterMap(
      options: MapOptions(
        initialCenter: kamera.initialCenter,
        initialZoom: kamera.initialZoom,
        initialCameraFit: kamera.initialCameraFit,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'id.acare.mobile',
        ),
        if (posisi != null && !sudahTiba)
          PolylineLayer(
            polylines: [
              if (rute.length >= 2)
                Polyline(points: rute, strokeWidth: 5, color: AppColors.biru)
              else
                Polyline(
                  points: [posisi, tujuan],
                  strokeWidth: 4,
                  color: AppColors.biru,
                  pattern: StrokePattern.dashed(segments: const [10, 8]),
                ),
            ],
          ),
        MarkerLayer(
          markers: [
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
            if (posisi != null)
              Marker(
                point: posisi,
                width: 190,
                height: 80,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: const [
                          BoxShadow(color: Color(0x22000000), blurRadius: 6),
                        ],
                      ),
                      child: Text(
                        sudahTiba
                            ? 'Teknisi sudah tiba'
                            : 'Teknisi sedang menuju lokasi',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const CircleAvatar(
                      radius: 14,
                      backgroundColor: AppColors.hijau,
                      child: Icon(
                        Icons.two_wheeler,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        RichAttributionWidget(
          attributions: [TextSourceAttribution('OpenStreetMap contributors')],
        ),
      ],
    );
  }
}
