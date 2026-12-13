import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

const _namaHari = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
const _namaHariPanjang = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];
const _namaBulan = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

/// Kalender satu bulan untuk memilih tanggal servis. Hanya tanggal di antara
/// [awal] dan [akhir] yang bisa diketuk; panah pindah bulan dibatasi rentang
/// itu. Kunci tiap tanggal: `tanggal-<urutan dari awal>`.
class KalenderJadwal extends StatefulWidget {
  final DateTime awal;
  final DateTime akhir;
  final DateTime? terpilih;
  final ValueChanged<DateTime> onPilih;

  const KalenderJadwal({
    super.key,
    required this.awal,
    required this.akhir,
    required this.terpilih,
    required this.onPilih,
  });

  @override
  State<KalenderJadwal> createState() => _KalenderJadwalState();
}

class _KalenderJadwalState extends State<KalenderJadwal> {
  late DateTime _bulan = DateTime(
    (widget.terpilih ?? widget.awal).year,
    (widget.terpilih ?? widget.awal).month,
  );

  bool get _bisaMundur =>
      _bulan.isAfter(DateTime(widget.awal.year, widget.awal.month));
  bool get _bisaMaju =>
      _bulan.isBefore(DateTime(widget.akhir.year, widget.akhir.month));

  void _geser(int arah) =>
      setState(() => _bulan = DateTime(_bulan.year, _bulan.month + arah));

  @override
  Widget build(BuildContext context) {
    final hariIni = DateUtils.dateOnly(DateTime.now());
    final jumlahHari = DateUtils.getDaysInMonth(_bulan.year, _bulan.month);
    // Senin = kolom pertama.
    final kosongAwal = _bulan.weekday - 1;

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.garis),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                key: const Key('bulan-sebelumnya'),
                tooltip: 'Bulan sebelumnya',
                onPressed: _bisaMundur ? () => _geser(-1) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  '${_namaBulan[_bulan.month - 1]} ${_bulan.year}',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                key: const Key('bulan-berikutnya'),
                tooltip: 'Bulan berikutnya',
                onPressed: _bisaMaju ? () => _geser(1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (final h in _namaHari)
                Expanded(
                  child: Text(
                    h,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.teksSamar,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.15,
            children: [
              for (var i = 0; i < kosongAwal; i++) const SizedBox.shrink(),
              for (var d = 1; d <= jumlahHari; d++)
                _sel(DateTime(_bulan.year, _bulan.month, d), hariIni),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sel(DateTime t, DateTime hariIni) {
    final bisa = !t.isBefore(widget.awal) && !t.isAfter(widget.akhir);
    final dipilih =
        widget.terpilih != null && DateUtils.isSameDay(widget.terpilih, t);
    final adalahHariIni = DateUtils.isSameDay(t, hariIni);
    final urutan = t.difference(widget.awal).inDays;

    final warnaTeks = dipilih
        ? Colors.white
        : bisa
        ? AppColors.teks
        : AppColors.teksNonaktif;

    final isi = Center(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: dipilih ? AppColors.biru : Colors.transparent,
          shape: BoxShape.circle,
          border: adalahHariIni && !dipilih
              ? Border.all(color: AppColors.garis)
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          '${t.day}',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            fontWeight: dipilih || bisa ? FontWeight.w600 : FontWeight.w400,
            color: warnaTeks,
          ),
        ),
      ),
    );

    if (!bisa) {
      return Semantics(label: '${t.day}, tidak tersedia', child: isi);
    }
    return Semantics(
      button: true,
      selected: dipilih,
      label: teksTanggalPanjang(t),
      child: InkResponse(
        key: Key('tanggal-$urutan'),
        onTap: () => widget.onPilih(t),
        radius: 22,
        child: isi,
      ),
    );
  }
}

/// Pilihan jam dikelompokkan Pagi / Siang / Sore / Malam, empat per baris
/// dengan lebar sama. Kunci tiap jam: `jam-<jam>`.
class PilihanJam extends StatelessWidget {
  final int jamBuka;
  final int jamTutup;
  final int? terpilih;
  final ValueChanged<int> onPilih;

  const PilihanJam({
    super.key,
    required this.jamBuka,
    required this.jamTutup,
    required this.terpilih,
    required this.onPilih,
  });

  static const _kelompok = [
    ('Pagi', Icons.wb_twilight, 0, 11),
    ('Siang', Icons.wb_sunny_outlined, 12, 14),
    ('Sore', Icons.wb_cloudy_outlined, 15, 17),
    ('Malam', Icons.nights_stay_outlined, 18, 23),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (nama, ikon, dari, sampai) in _kelompok)
          if (_jam(dari, sampai).isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 6, top: 2),
              child: Row(
                children: [
                  Icon(ikon, size: 15, color: AppColors.teksSamar),
                  const SizedBox(width: 6),
                  Text(
                    nama,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.teksSamar,
                    ),
                  ),
                ],
              ),
            ),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.1,
              children: [for (final j in _jam(dari, sampai)) _tombol(j)],
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  List<int> _jam(int dari, int sampai) => [
    for (var j = jamBuka; j <= jamTutup; j++)
      if (j >= dari && j <= sampai) j,
  ];

  Widget _tombol(int j) {
    final dipilih = terpilih == j;
    return Material(
      color: dipilih ? AppColors.biru : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: dipilih ? AppColors.biru : AppColors.garis),
      ),
      child: InkWell(
        key: Key('jam-$j'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => onPilih(j),
        child: Center(
          child: Text(
            '${j.toString().padLeft(2, '0')}.00',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: dipilih ? Colors.white : AppColors.teks,
            ),
          ),
        ),
      ),
    );
  }
}

/// Ringkasan jadwal terpilih, atau petunjuk bila belum lengkap.
class RingkasanJadwal extends StatelessWidget {
  final DateTime? tanggal;
  final int? jam;

  const RingkasanJadwal({super.key, this.tanggal, this.jam});

  @override
  Widget build(BuildContext context) {
    final t = tanggal;
    final j = jam;
    final lengkap = t != null && j != null;
    final teks = lengkap
        ? '${teksTanggalPanjang(t)} • ${j.toString().padLeft(2, '0')}.00 WIB'
        : t == null
        ? 'Pilih tanggal servis'
        : 'Pilih jam servis';
    return Container(
      key: const Key('ringkasan-jadwal'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: lengkap ? AppColors.biruMuda : AppColors.latar,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            lengkap ? Icons.event_available : Icons.event_outlined,
            size: 18,
            color: lengkap ? AppColors.biru : AppColors.teksSamar,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              teks,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                fontWeight: lengkap ? FontWeight.w700 : FontWeight.w500,
                color: lengkap ? AppColors.biruTua : AppColors.teksSamar,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Contoh: "Kamis, 10 Desember 2026".
String teksTanggalPanjang(DateTime t) =>
    '${_namaHariPanjang[t.weekday - 1]}, ${t.day} '
    '${_namaBulan[t.month - 1]} ${t.year}';
