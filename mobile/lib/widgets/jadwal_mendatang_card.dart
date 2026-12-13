import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/metode_bayar.dart';
import '../pages/pelanggan/chat_teknisi_page.dart';
import '../pages/pelanggan/menunggu_pembayaran_page.dart';
import '../services/order_service.dart';
import '../theme/app_colors.dart';

const _hari = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
const _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', //
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// Waktu dalam WIB (UTC+7), apa pun zona waktu HP, misal
/// "Sab, 12 Des 2026 • 09.00 WIB".
String teksWaktuWib(DateTime t, {bool tanggal = true}) {
  final w = t.toUtc().add(const Duration(hours: 7));
  final jam =
      '${w.hour.toString().padLeft(2, '0')}.${w.minute.toString().padLeft(2, '0')} WIB';
  if (!tanggal) return jam;
  return '${_hari[w.weekday - 1]}, ${w.day} ${_bulan[w.month - 1]} ${w.year} • $jam';
}

/// Satu jadwal servis mendatang di beranda pelanggan: status, waktu,
/// teknisi, dan tindakan (bayar, batalkan, chat).
class JadwalMendatangCard extends StatefulWidget {
  const JadwalMendatangCard({super.key, required this.pesanan});

  final PesananPelanggan pesanan;

  @override
  State<JadwalMendatangCard> createState() => _JadwalMendatangCardState();
}

class _JadwalMendatangCardState extends State<JadwalMendatangCard> {
  bool _membatalkan = false;

  PesananPelanggan get p => widget.pesanan;

  Future<void> _bayar() async {
    final metode = await showModalBottomSheet<MetodeBayar>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Pilih metode pembayaran',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
            for (final m in MetodeBayar.values)
              ListTile(
                leading: Icon(m.ikon, color: AppColors.biru),
                title: Text(m.label),
                subtitle: Text(m.keterangan),
                onTap: () => Navigator.of(context).pop(m),
              ),
          ],
        ),
      ),
    );
    if (metode == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MenungguPembayaranPage(
          idPesanan: p.id!,
          idPembayaran: p.idPembayaranAwal!,
          metode: metode,
          nominal: p.biayaAwal,
          keterangan: 'Biaya awal ${p.layanan.nama} (jadwal)',
          pesanBerhasil:
              'Pembayaran diterima. Jadwal servis Anda sudah pasti, kami '
              'ingatkan H-1 dan 1 jam sebelumnya.',
        ),
      ),
    );
    try {
      await OrderService.instance.muatJadwal();
    } catch (_) {}
  }

  Future<void> _batalkan() async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Batalkan jadwal?'),
        content: Text(
          p.awalLunas
              ? 'Biaya awal yang sudah dibayar bisa diajukan refund dari '
                    'halaman Riwayat.'
              : 'Teknisi akan diberi tahu bahwa jadwal dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.merah),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );
    if (ya != true || !mounted) return;
    setState(() => _membatalkan = true);
    final galat = await OrderService.instance.batalkanPesanan(p.id!);
    if (!mounted) return;
    setState(() => _membatalkan = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(galat ?? 'Jadwal dibatalkan')));
  }

  @override
  Widget build(BuildContext context) {
    final menunggu = p.statusServer == 'menunggu_konfirmasi';
    final (warna, latar) = menunggu || p.perluBayarJadwal
        ? (AppColors.kuning, AppColors.kuningMuda)
        : (AppColors.hijau, AppColors.hijauMuda);
    final batas = menunggu ? p.batasKonfirmasi : p.batasBayar;
    final t = p.teknisi;

    return Container(
      key: Key('jadwal-${p.id}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.garisLembut),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  p.layanan.nama,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: latar,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  p.labelJadwal,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: warna,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _baris(Icons.event, teksWaktuWib(p.jadwal)),
          _baris(Icons.engineering_outlined, p.namaTeknisi ?? '-'),
          _baris(Icons.ac_unit, p.ringkasanUnit),
          if (batas != null && (menunggu || p.perluBayarJadwal))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                menunggu
                    ? 'Teknisi menjawab paling lambat ${teksWaktuWib(batas, tanggal: false)}'
                    : 'Bayar paling lambat ${teksWaktuWib(batas, tanggal: false)} '
                          'agar jadwal tidak batal',
                style: GoogleFonts.plusJakartaSans(fontSize: 11, color: warna),
              ),
            ),
          const SizedBox(height: 10),
          // Pola tombol sama dengan kartu Riwayat: satu baris, lebar sama,
          // sudut 12. Aksi berbahaya di kiri, aksi utama (Bayar) di kanan.
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('batal-jadwal'),
                  onPressed: _membatalkan ? null : _batalkan,
                  style: _gayaGaris(AppColors.merah),
                  child: Text(
                    _membatalkan ? 'Membatalkan...' : 'Batalkan',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (p.statusServer == 'terjadwal' && t != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: _gayaGaris(AppColors.teks),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            ChatTeknisiPage(teknisi: t, idPesanan: p.id!),
                      ),
                    ),
                    icon: const Icon(Icons.chat_bubble_outline, size: 18),
                    label: const Text('Chat'),
                  ),
                ),
              ],
              if (p.perluBayarJadwal) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('bayar-jadwal'),
                    onPressed: _bayar,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.biru,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      textStyle: _teksTombol,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.payments_outlined, size: 18),
                    label: const Text('Bayar'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  static final _teksTombol = GoogleFonts.plusJakartaSans(
    fontSize: 13,
    fontWeight: FontWeight.w600,
  );

  /// Tombol bergaris seperti di kartu Riwayat; [warna] untuk teks & ikon.
  ButtonStyle _gayaGaris(Color warna) => OutlinedButton.styleFrom(
    foregroundColor: warna,
    minimumSize: const Size(0, 44),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    side: BorderSide(
      color: warna == AppColors.merah ? AppColors.merahMuda : AppColors.garis,
      width: warna == AppColors.merah ? 1.5 : 1,
    ),
    textStyle: _teksTombol,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  );

  Widget _baris(IconData ikon, String teks) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      children: [
        Icon(ikon, size: 15, color: AppColors.teksSamar),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            teks,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              color: AppColors.teks,
            ),
          ),
        ),
      ],
    ),
  );
}
