import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/layanan.dart';
import '../../services/teknisi_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/peta_lokasi.dart';
import 'pengerjaan_servis_page.dart';
import 'pesanan_teknisi_page.dart';
import '../../widgets/indikator_tombol.dart';
import '../../widgets/foto_server.dart';
import '../../widgets/tombol_notifikasi.dart';

/// Beranda teknisi: status ketersediaan, ringkasan hari ini, peta, dan
/// kartu tawaran pesanan masuk (UC-19, UC-20).
class BerandaTeknisiPage extends StatelessWidget {
  const BerandaTeknisiPage({super.key});

  TeknisiService get _layanan => TeknisiService.instance;

  Future<void> _ubahOnline(BuildContext context, bool nilai) async {
    final galat = await _layanan.aturOnline(nilai);
    if (galat == null || !context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(galat)));
  }

  void _bukaPekerjaan(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const PengerjaanServisPage()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.latar,
      body: Stack(
        children: [
          // Posisi GPS teknisi (didapat saat online / kirim lokasi).
          Positioned.fill(
            child: ValueListenableBuilder(
              valueListenable: _layanan.posisi,
              builder: (context, posisi, _) =>
                  PetaLokasi(posisiTeknisi: posisi),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: ValueListenableBuilder<bool>(
                          valueListenable: _layanan.online,
                          builder: (context, online, _) => _KartuStatus(
                            online: online,
                            onUbah: (v) => _ubahOnline(context, v),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const TombolNotifikasi(),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ValueListenableBuilder<DompetTeknisi?>(
                    valueListenable: _layanan.dompet,
                    builder: (context, _, _) =>
                        _KartuRingkasan(pendapatan: _layanan.pendapatanHariIni),
                  ),
                  ValueListenableBuilder<List<JadwalTeknisi>>(
                    valueListenable: _layanan.jadwal,
                    builder: (context, jadwal, _) => _BannerJadwal(jadwal),
                  ),
                  const Spacer(),
                  _BagianBawah(onBukaPekerjaan: () => _bukaPekerjaan(context)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pengingat jadwal: permintaan yang perlu dijawab atau jadwal yang sudah
/// bisa dimulai. Ketuk untuk membuka tab Pesanan > Terjadwal.
class _BannerJadwal extends StatelessWidget {
  final List<JadwalTeknisi> jadwal;

  const _BannerJadwal(this.jadwal);

  @override
  Widget build(BuildContext context) {
    final baru = jadwal.where((j) => j.menungguJawaban).length;
    final siap = jadwal.where((j) => j.bisaMulai).length;
    if (baru == 0 && siap == 0) return const SizedBox.shrink();
    final teks = [
      if (baru > 0) '$baru permintaan jadwal baru',
      if (siap > 0) '$siap jadwal siap dimulai',
    ].join(' • ');
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: AppColors.kuningMuda,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: const Key('banner-jadwal'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const PesananTeknisiPage(tabAwal: 1),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(Icons.event_note, color: AppColors.kuning),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    teks,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.kuning,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.kuning),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KartuStatus extends StatefulWidget {
  final bool online;
  final Future<void> Function(bool nilai) onUbah;

  const _KartuStatus({required this.online, required this.onUbah});

  @override
  State<_KartuStatus> createState() => _KartuStatusState();
}

class _KartuStatusState extends State<_KartuStatus> {
  /// Nilai yang sedang dikirim (mengambil lokasi + server); `null` = diam.
  bool? _menuju;

  Future<void> _ubah(bool nilai) async {
    if (_menuju != null) return;
    setState(() => _menuju = nilai);
    try {
      await widget.onUbah(nilai);
    } finally {
      if (mounted) setState(() => _menuju = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final online = widget.online;
    final menuju = _menuju;
    return _Kartu(
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: online ? AppColors.hijauMuda : AppColors.garisLembut,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.circle,
                  size: 9,
                  color: online ? AppColors.hijau : AppColors.teksSamar,
                ),
                const SizedBox(width: 6),
                Text(
                  online ? 'ONLINE' : 'OFFLINE',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: online ? AppColors.hijau : AppColors.teksSamar,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              children: [
                if (menuju != null) ...[
                  const IndikatorTombol(ukuran: 14, warna: AppColors.teksSamar),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    switch (menuju) {
                      true => 'Mengaktifkan...',
                      false => 'Menonaktifkan...',
                      null =>
                        online
                            ? 'Siap menerima pesanan'
                            : 'Tidak menerima pesanan',
                    },
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      color: AppColors.teksSamar,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: menuju ?? online,
            onChanged: menuju == null ? _ubah : null,
            activeThumbColor: Colors.white,
            activeTrackColor: AppColors.hijau,
          ),
        ],
      ),
    );
  }
}

class _KartuRingkasan extends StatelessWidget {
  final int pendapatan;

  const _KartuRingkasan({required this.pendapatan});

  @override
  Widget build(BuildContext context) {
    return _Kartu(
      child: Row(
        children: [
          const Icon(Icons.payments_outlined, color: AppColors.biruTua),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pendapatan Hari Ini',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: AppColors.teksSamar,
                  ),
                ),
                Text(
                  rupiah(pendapatan),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.biruTua,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu di bawah layar: pesanan berjalan, tawaran masuk, menunggu tawaran,
/// atau ajakan untuk online.
class _BagianBawah extends StatelessWidget {
  final VoidCallback onBukaPekerjaan;

  const _BagianBawah({required this.onBukaPekerjaan});

  @override
  Widget build(BuildContext context) {
    final layanan = TeknisiService.instance;
    return ValueListenableBuilder<PekerjaanTeknisi?>(
      valueListenable: layanan.pekerjaan,
      builder: (context, pekerjaan, _) {
        if (pekerjaan != null) {
          return _KartuPekerjaanBerjalan(
            pekerjaan: pekerjaan,
            onTap: onBukaPekerjaan,
          );
        }
        return ValueListenableBuilder<TawaranPesanan?>(
          valueListenable: layanan.tawaran,
          builder: (context, tawaran, _) {
            if (tawaran != null) {
              return KartuTawaran(
                key: ValueKey(tawaran.kode),
                tawaran: tawaran,
                batas: layanan.batasAktif,
                onTerima: () async {
                  final galat = await layanan.terimaTawaran();
                  if (!context.mounted) return;
                  if (galat != null) {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(content: Text(galat)));
                    return;
                  }
                  onBukaPekerjaan();
                },
                // Ditolak = langsung diteruskan server ke teknisi lain, jadi
                // tidak bisa dibatalkan.
                onTolak: (_) {
                  layanan.tolakTawaran();
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Tawaran ditolak dan diteruskan ke teknisi lain',
                        ),
                      ),
                    );
                },
                onLewat: () {
                  layanan.tolakTawaran();
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Waktu habis, tawaran diteruskan ke teknisi lain',
                        ),
                      ),
                    );
                },
              );
            }
            return ValueListenableBuilder<bool>(
              valueListenable: layanan.online,
              builder: (context, online, _) => _Kartu(
                child: Row(
                  children: [
                    Icon(
                      online
                          ? Icons.check_circle_outline
                          : Icons.power_settings_new,
                      color: online ? AppColors.hijau : AppColors.teksSamar,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        online
                            ? 'Anda sedang online. Pesanan baru akan muncul '
                                  'di sini.'
                            : 'Anda sedang offline. Aktifkan status untuk '
                                  'menerima pesanan.',
                        style: GoogleFonts.plusJakartaSans(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _KartuPekerjaanBerjalan extends StatelessWidget {
  final PekerjaanTeknisi pekerjaan;
  final VoidCallback onTap;

  const _KartuPekerjaanBerjalan({required this.pekerjaan, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = pekerjaan.pesanan;
    return _Kartu(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pesanan Berjalan • ${pekerjaan.tahap.label}',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.hijau,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${p.layanan} • ${p.namaPelanggan}',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            p.alamat,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              color: AppColors.teksSamar,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onTap,
              style: FilledButton.styleFrom(backgroundColor: AppColors.biru),
              child: const Text('Lanjutkan Pengerjaan'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu tawaran pesanan dengan hitung mundur. Bila waktu habis, [onLewat]
/// dipanggil dan tawaran diteruskan ke teknisi lain.
class KartuTawaran extends StatefulWidget {
  final TawaranPesanan tawaran;
  final Duration batas;
  final Future<void> Function() onTerima;

  /// Dipanggil dengan sisa waktu (detik) agar tawaran bisa dipulihkan.
  final ValueChanged<int> onTolak;
  final VoidCallback onLewat;

  const KartuTawaran({
    super.key,
    required this.tawaran,
    required this.batas,
    required this.onTerima,
    required this.onTolak,
    required this.onLewat,
  });

  @override
  State<KartuTawaran> createState() => _KartuTawaranState();
}

class _KartuTawaranState extends State<KartuTawaran> {
  late int _sisa = widget.batas.inSeconds;
  Timer? _timer;
  bool _menerima = false;

  Future<void> _terima() async {
    if (_menerima) return;
    setState(() => _menerima = true);
    try {
      await widget.onTerima();
    } finally {
      if (mounted) setState(() => _menerima = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_sisa <= 1) {
        t.cancel();
        widget.onLewat();
        return;
      }
      setState(() => _sisa--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tawaran;
    final kecil = GoogleFonts.plusJakartaSans(
      fontSize: 11,
      color: AppColors.teksSamar,
    );

    return _Kartu(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.notifications_active, color: AppColors.merah),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pesanan Masuk!',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.kuningMuda,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${_sisa}s',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.kuning,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.biruMuda,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t.layanan,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('Ongkos Awal', style: kecil),
                        Text(
                          rupiah(t.ongkosAwal),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.biruTua,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Text(t.unitAc, style: kecil),
                if (t.bisaBiayaTambahan) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Bisa tambah biaya perbaikan setelah pengecekan',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      color: AppColors.hijau,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.person_outline, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t.namaPelanggan,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.location_on_outlined, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${t.alamat}\n${t.jarakKm} km • ${t.menitTempuh} mnt',
                  style: GoogleFonts.plusJakartaSans(fontSize: 12),
                ),
              ),
            ],
          ),
          if (t.catatan.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.kuningMuda,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Catatan: "${t.catatan}"',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: AppColors.kuning,
                ),
              ),
            ),
          ],
          if (t.fotoKondisi.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Foto kondisi AC dari pelanggan', style: kecil),
            const SizedBox(height: 4),
            FotoKondisiAc(idPesanan: t.id, idFoto: t.fotoKondisi),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _menerima ? null : () => widget.onTolak(_sisa),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.merah,
                    side: const BorderSide(color: AppColors.merah),
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text('Tolak', maxLines: 1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: _menerima ? null : _terima,
                  icon: _menerima
                      ? const IndikatorTombol()
                      : const Icon(Icons.check, size: 18),
                  label: Text(_menerima ? 'Menerima...' : 'Terima Pesanan'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.biru,
                    minimumSize: const Size(0, 46),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Kartu extends StatelessWidget {
  final Widget child;

  const _Kartu({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}
