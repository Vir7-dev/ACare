import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/layanan.dart';
import '../../services/alamat_service.dart';
import '../../services/layanan_service.dart';
import '../../services/notifikasi_service.dart';
import '../../services/order_service.dart';
import '../../services/perangkat.dart';
import '../../services/sesi_pengguna.dart';
import '../../widgets/keadaan_kosong.dart';
import '../../theme/app_colors.dart';
import '../../widgets/pesanan_berlangsung_card.dart';
import '../../widgets/jadwal_mendatang_card.dart';
import '../../widgets/servis_terakhir_card.dart';
import 'buat_pesanan_page.dart';
import 'chat_teknisi_page.dart';
import 'detail_layanan_page.dart';
import 'detail_pesanan_page.dart';
import 'jadwalkan_servis_page.dart';
import 'kelola_alamat_page.dart';
import '../umum/notifikasi_page.dart';
import 'tracking_teknisi_page.dart';

class BerandaPage extends StatefulWidget {
  const BerandaPage({super.key});

  @override
  State<BerandaPage> createState() => _BerandaPageState();
}

class _BerandaPageState extends State<BerandaPage> {
  static const _lokasiSaatIni = '__lokasi_saat_ini__';
  static const _kelolaAlamat = '__kelola_alamat__';

  String? _lokasi;
  String? _nama;
  bool _mencariLokasi = false;

  @override
  void initState() {
    super.initState();
    _muatSesi();
    // Katalog & harga terbaru dan alamat tersimpan dari server.
    LayananService.instance.katalog.addListener(_segarkan);
    LayananService.instance.muat();
    AlamatService.instance.muat();
    OrderService.instance.muatAktif();
  }

  @override
  void dispose() {
    LayananService.instance.katalog.removeListener(_segarkan);
    super.dispose();
  }

  void _segarkan() {
    if (mounted) setState(() {});
  }

  Future<void> _muatSesi() async {
    final lokasi = await SesiPengguna.lokasi();
    final nama = await SesiPengguna.nama();
    if (!mounted) return;
    setState(() {
      _lokasi = lokasi;
      _nama = nama;
    });
  }

  Future<void> _simpanLokasi(String lokasi) async {
    setState(() => _lokasi = lokasi);
    await SesiPengguna.simpanLokasi(lokasi);
  }

  Future<void> _pakaiLokasiSaatIni() async {
    setState(() => _mencariLokasi = true);
    try {
      final lokasi = await Perangkat.lokasiSaatIni();
      if (!mounted) return;
      await _simpanLokasi(lokasi);
    } on LokasiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.pesan)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal mendapatkan lokasi saat ini')),
      );
    } finally {
      if (mounted) setState(() => _mencariLokasi = false);
    }
  }

  Future<void> _pilihLokasi() async {
    final dipilih = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Pilih Lokasi',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.my_location, color: AppColors.biruTua),
              title: const Text('Gunakan lokasi saya saat ini'),
              onTap: () => Navigator.of(context).pop(_lokasiSaatIni),
            ),
            const Divider(height: 1),
            for (final a in AlamatService.instance.daftar.value)
              ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: Text(a.label),
                subtitle: Text(
                  a.alamatLengkap,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: a.alamatLengkap == _lokasi
                    ? const Icon(Icons.check, color: AppColors.biruTua)
                    : null,
                onTap: () => Navigator.of(context).pop(a.alamatLengkap),
              ),
            ListTile(
              leading: const Icon(
                Icons.edit_location_alt_outlined,
                color: AppColors.biruTua,
              ),
              title: const Text('Kelola alamat tersimpan'),
              onTap: () => Navigator.of(context).pop(_kelolaAlamat),
            ),
          ],
        ),
      ),
    );
    if (dipilih == null || !mounted) return;
    if (dipilih == _lokasiSaatIni) {
      await _pakaiLokasiSaatIni();
    } else if (dipilih == _kelolaAlamat) {
      final a = await Navigator.of(context).push<AlamatTersimpan>(
        MaterialPageRoute(
          builder: (_) => const KelolaAlamatPage(modePilih: true),
        ),
      );
      if (a != null) await _simpanLokasi(a.alamatLengkap);
    } else {
      await _simpanLokasi(dipilih);
    }
  }

  void _bukaNotifikasi() => _buka(context, const NotifikasiPage());

  void _buka(BuildContext context, Widget halaman) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => halaman));
  }

  void _cariTeknisi(BuildContext context, Layanan layanan) {
    // Alur pesanan: form detail -> ringkasan/biaya -> cari teknisi.
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BuatPesananPage(layanan: layanan, alamatAwal: _lokasi),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.latar,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            // Lokasi + notifikasi
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: OutlinedButton.icon(
                    onPressed: _pilihLokasi,
                    iconAlignment: IconAlignment.start,
                    icon: const Icon(Icons.location_on_outlined, size: 16),
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            _mencariLokasi
                                ? 'Mencari lokasi...'
                                : (_lokasi ?? 'Pilih Lokasi'),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.keyboard_arrow_down, size: 16),
                      ],
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.black87,
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.garisLembut),
                      shape: const StadiumBorder(),
                      textStyle: GoogleFonts.plusJakartaSans(fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Stack(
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
                        tooltip: 'Notifikasi',
                        onPressed: _bukaNotifikasi,
                        icon: const Icon(Icons.notifications_none, size: 20),
                      ),
                    ),
                    // Titik merah hanya bila ada notifikasi belum dibaca.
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
                ),
              ],
            ),
            const SizedBox(height: 28),
            Text(
              _nama == null || _nama!.trim().isEmpty
                  ? 'Selamat Datang!'
                  : 'Selamat Datang, ${_nama!.split(' ').first}!',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Dinginnya Pas, Servisnya Puas',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 20),

            // Servis terakhir yang selesai: jadwalkan lagi ke teknisi yang
            // sama. Belum pernah servis: kartu disembunyikan.
            ValueListenableBuilder<PesananPelanggan?>(
              valueListenable: OrderService.instance.servisTerakhir,
              builder: (context, terakhir, _) {
                if (terakhir == null || terakhir.id == null) {
                  return const SizedBox.shrink();
                }
                final selesai = terakhir.waktu['selesai'] ?? terakhir.jadwal;
                final bulan = DateTime.now().difference(selesai).inDays ~/ 30;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: ServisTerakhirCard(
                    layanan: terakhir.layanan.nama,
                    tanggal: teksWaktuWib(selesai).split(' • ').first,
                    pesan: bulan >= 3
                        ? 'Sudah $bulan bulan sejak servis terakhir. '
                              'Waktunya servis lagi!'
                        : 'Jadwalkan servis berikutnya dengan '
                              '${terakhir.namaTeknisi ?? 'teknisi yang sama'}.',
                    onJadwalkanUlang: () => _buka(
                      context,
                      JadwalkanServisPage(asal: terakhir.sebagaiRiwayat),
                    ),
                  ),
                );
              },
            ),

            // Kategori layanan
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.garisLembut),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Kategori Layanan',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const DetailLayananPage(),
                          ),
                        ),
                        child: Row(
                          children: [
                            Text(
                              'Lihat Detail',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                color: AppColors.biruTua,
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right,
                              size: 16,
                              color: AppColors.biruTua,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, c) {
                      const jarak = 10.0;
                      final lebar = (c.maxWidth - jarak * 2) / 3;
                      return Wrap(
                        spacing: jarak,
                        runSpacing: jarak,
                        children: [
                          for (final l in daftarLayanan)
                            SizedBox(
                              width: lebar,
                              child: _KategoriItem(
                                layanan: l,
                                onTap: () => _cariTeknisi(context, l),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Sedang berlangsung
            Row(
              children: [
                const Icon(Icons.circle, size: 8, color: AppColors.hijau),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sedang Berlangsung',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                // Label status hanya tampil bila ada pesanan aktif.
                ValueListenableBuilder<PesananPelanggan?>(
                  valueListenable: OrderService.instance.pesananAktif,
                  builder: (context, aktif, _) {
                    if (aktif?.teknisi == null) return const SizedBox.shrink();
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.hijauMuda,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        aktif!.status.label,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: AppColors.hijau,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            ValueListenableBuilder<PesananPelanggan?>(
              valueListenable: OrderService.instance.pesananAktif,
              builder: (context, aktif, _) {
                final t = aktif?.teknisi;
                if (aktif == null || t == null) {
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.garisLembut),
                    ),
                    child: const KeadaanKosong(
                      ringkas: true,
                      judul: 'Belum ada pesanan berjalan',
                      keterangan:
                          'Pilih layanan di atas, teknisi kami siap datang '
                          'ke rumahmu.',
                    ),
                  );
                }
                final menit = aktif.estimasiTiba?.inMinutes ?? 12;
                return PesananBerlangsungCard(
                  namaTeknisi: t.nama,
                  rating: t.rating,
                  jumlahUlasan: t.jumlahUlasan,
                  kendaraan: '${t.kendaraan} • ${t.plat}',
                  estimasi: '$menit Menit lagi',
                  // Masih di perjalanan: peta; sudah tiba: detail pesanan.
                  onTap: () => _buka(
                    context,
                    aktif.teknisiDiPerjalanan
                        ? TrackingTeknisiPage(pesanan: aktif)
                        : DetailPesananPage(pesanan: aktif),
                  ),
                  onChat: () => _buka(
                    context,
                    ChatTeknisiPage(teknisi: t, idPesanan: aktif.id!),
                  ),
                  onLacakPeta: () =>
                      _buka(context, TrackingTeknisiPage(pesanan: aktif)),
                );
              },
            ),
            // Jadwal servis mendatang (menunggu konfirmasi / terjadwal).
            ValueListenableBuilder<List<PesananPelanggan>>(
              valueListenable: OrderService.instance.jadwal,
              builder: (context, jadwal, _) {
                if (jadwal.isEmpty) return const SizedBox.shrink();
                final urut = [...jadwal]
                  ..sort((a, b) => a.jadwal.compareTo(b.jadwal));
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        const Icon(
                          Icons.event_note,
                          size: 16,
                          color: AppColors.biru,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Jadwal Mendatang',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    for (final j in urut)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: JadwalMendatangCard(pesanan: j),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _KategoriItem extends StatelessWidget {
  final Layanan layanan;
  final VoidCallback onTap;

  const _KategoriItem({required this.layanan, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: layanan.warnaLatar, width: 1.5),
        ),
        child: Column(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: layanan.warnaLatar,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(layanan.ikon, color: layanan.warnaIkon),
            ),
            const SizedBox(height: 8),
            Text(
              layanan.nama,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
