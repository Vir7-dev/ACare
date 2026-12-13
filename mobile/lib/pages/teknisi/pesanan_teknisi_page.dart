import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../models/layanan.dart';
import '../../services/teknisi_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/jadwal_mendatang_card.dart' show teksWaktuWib;
import 'chat_pelanggan_page.dart';
import 'pengerjaan_servis_page.dart';

/// Tab pesanan teknisi: pesanan aktif, jadwal mendatang (permintaan dari
/// pelanggan lama), dan riwayat layanan (UC-24).
class PesananTeknisiPage extends StatelessWidget {
  const PesananTeknisiPage({super.key, this.tabAwal = 0});

  /// 0 = Aktif, 1 = Terjadwal, 2 = Riwayat.
  final int tabAwal;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: tabAwal,
      child: Scaffold(
        backgroundColor: AppColors.latar,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          title: Text(
            'Pesanan',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Aktif'),
              Tab(text: 'Terjadwal'),
              Tab(text: 'Riwayat'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_TabAktif(), _TabJadwal(), _TabRiwayat()],
        ),
      ),
    );
  }
}

class _TabAktif extends StatelessWidget {
  const _TabAktif();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PekerjaanTeknisi?>(
      valueListenable: TeknisiService.instance.pekerjaan,
      builder: (context, kerja, _) {
        if (kerja == null) {
          return Center(
            child: Text(
              'Belum ada pesanan aktif.\nAktifkan status Online di Beranda.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: AppColors.teksSamar,
              ),
            ),
          );
        }
        final p = kerja.pesanan;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: Colors.white,
              surfaceTintColor: Colors.white,
              child: ListTile(
                contentPadding: const EdgeInsets.all(14),
                title: Text(
                  '#${p.kode} • ${p.layanan}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '${p.namaPelanggan}\n${p.alamat}\nTahap: ${kerja.tahap.label}',
                  style: GoogleFonts.plusJakartaSans(fontSize: 12),
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const PengerjaanServisPage(),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Jadwal dari pelanggan lama: permintaan baru (terima/tolak) dan jadwal
/// yang sudah diterima (menunggu bayar / hari H).
class _TabJadwal extends StatefulWidget {
  const _TabJadwal();

  @override
  State<_TabJadwal> createState() => _TabJadwalState();
}

class _TabJadwalState extends State<_TabJadwal> {
  final _layanan = TeknisiService.instance;

  /// Id jadwal yang sedang diproses (tombolnya dinonaktifkan).
  int? _diproses;

  @override
  void initState() {
    super.initState();
    _layanan.muatJadwal();
  }

  void _pesan(String teks) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));

  Future<void> _jalankan(
    int id,
    Future<String?> Function() aksi,
    String ok,
  ) async {
    setState(() => _diproses = id);
    final galat = await aksi();
    if (!mounted) return;
    setState(() => _diproses = null);
    _pesan(galat ?? ok);
  }

  Future<void> _tolak(JadwalTeknisi j) async {
    final alasan = await showDialog<String>(
      context: context,
      builder: (_) => const _DialogAlasanTolak(),
    );
    if (alasan == null || !mounted) return;
    await _jalankan(
      j.pesanan.id,
      () => _layanan.tolakJadwal(j.pesanan.id, alasan),
      'Jadwal ditolak, pelanggan sudah diberi tahu',
    );
  }

  Future<void> _mulai(JadwalTeknisi j) async {
    setState(() => _diproses = j.pesanan.id);
    final galat = await _layanan.mulaiJadwal(j.pesanan.id);
    if (!mounted) return;
    setState(() => _diproses = null);
    if (galat != null) {
      _pesan(galat);
      return;
    }
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const PengerjaanServisPage()));
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<JadwalTeknisi>>(
      valueListenable: _layanan.jadwal,
      builder: (context, semua, _) {
        final permintaan = semua.where((j) => j.menungguJawaban).toList();
        final diterima = semua.where((j) => !j.menungguJawaban).toList();
        return RefreshIndicator(
          onRefresh: _layanan.muatJadwal,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (semua.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 60),
                  child: Text(
                    'Belum ada jadwal.\nPelanggan yang pernah Anda layani bisa '
                    'menjadwalkan servis lagi dengan Anda.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: AppColors.teksSamar,
                    ),
                  ),
                ),
              if (permintaan.isNotEmpty) ...[
                _judul('Permintaan Baru (${permintaan.length})'),
                for (final j in permintaan) _kartu(j),
                const SizedBox(height: 12),
              ],
              if (diterima.isNotEmpty) ...[
                _judul('Jadwal Mendatang'),
                for (final j in diterima) _kartu(j),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _judul(String teks) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      teks,
      style: GoogleFonts.plusJakartaSans(
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _kartu(JadwalTeknisi j) {
    final p = j.pesanan;
    final sibuk = _diproses == p.id;
    final kecil = GoogleFonts.plusJakartaSans(
      fontSize: 12,
      color: AppColors.teksSamar,
    );
    final (label, warna, latar) = j.menungguJawaban
        ? ('Menunggu jawaban Anda', AppColors.kuning, AppColors.kuningMuda)
        : j.sudahDibayar
        ? ('Sudah dibayar', AppColors.hijau, AppColors.hijauMuda)
        : ('Menunggu pembayaran', AppColors.kuning, AppColors.kuningMuda);
    final selesai = j.perkiraanSelesai;

    return Container(
      key: Key('jadwal-teknisi-${p.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '#${p.kode} • ${p.layanan}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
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
                  label,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: warna,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            teksWaktuWib(j.waktu) +
                (selesai == null
                    ? ''
                    : ' – ${teksWaktuWib(selesai, tanggal: false)}'),
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.biruTua,
            ),
          ),
          const SizedBox(height: 4),
          Text('${p.namaPelanggan} • ${p.unitAc}', style: kecil),
          Text(p.alamat, style: kecil),
          if (p.catatan.isNotEmpty) Text(p.catatan, style: kecil),
          if (j.menungguJawaban && j.batasKonfirmasi != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Jawab sebelum ${teksWaktuWib(j.batasKonfirmasi!, tanggal: false)}, '
                'lewat dari itu jadwal batal otomatis.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: AppColors.kuning,
                ),
              ),
            ),
          const SizedBox(height: 10),
          if (j.menungguJawaban)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: Key('tolak-jadwal-${p.id}'),
                    onPressed: sibuk ? null : () => _tolak(j),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.merah,
                    ),
                    child: const Text('Tolak'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    key: Key('terima-jadwal-${p.id}'),
                    onPressed: sibuk
                        ? null
                        : () => _jalankan(
                            p.id,
                            () => _layanan.terimaJadwal(p.id),
                            'Jadwal diterima, menunggu pembayaran pelanggan',
                          ),
                    child: Text(sibuk ? 'Memproses...' : 'Terima'),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ChatPelangganPage(
                          namaPelanggan: p.namaPelanggan,
                          idPesanan: p.id,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.chat_bubble_outline, size: 18),
                    label: const Text('Chat'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    key: Key('mulai-jadwal-${p.id}'),
                    onPressed: j.bisaMulai && !sibuk ? () => _mulai(j) : null,
                    child: Text(
                      j.bisaMulai
                          ? 'Mulai Perjalanan'
                          : j.sudahDibayar
                          ? 'Bisa mulai 2 jam sebelum'
                          : 'Belum dibayar',
                      textAlign: TextAlign.center,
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

/// Dialog alasan menolak jadwal (wajib, dikirim ke pelanggan).
class _DialogAlasanTolak extends StatefulWidget {
  const _DialogAlasanTolak();

  @override
  State<_DialogAlasanTolak> createState() => _DialogAlasanTolakState();
}

class _DialogAlasanTolakState extends State<_DialogAlasanTolak> {
  final _isian = TextEditingController();

  @override
  void dispose() {
    _isian.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final valid = _isian.text.trim().isNotEmpty;
    return AlertDialog(
      title: const Text('Tolak jadwal?'),
      content: TextField(
        key: const Key('alasan-tolak-jadwal'),
        controller: _isian,
        maxLength: 200,
        maxLines: 2,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          labelText: 'Alasan (dikirim ke pelanggan)',
          hintText: 'Contoh: Sudah ada jadwal lain di hari itu',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        TextButton(
          key: const Key('kirim-tolak-jadwal'),
          onPressed: valid
              ? () => Navigator.of(context).pop(_isian.text.trim())
              : null,
          style: TextButton.styleFrom(foregroundColor: AppColors.merah),
          child: const Text('Tolak Jadwal'),
        ),
      ],
    );
  }
}

enum _FilterRiwayat { semua, sudahDinilai, belumDinilai }

class _TabRiwayat extends StatefulWidget {
  const _TabRiwayat();

  @override
  State<_TabRiwayat> createState() => _TabRiwayatState();
}

class _TabRiwayatState extends State<_TabRiwayat> {
  _FilterRiwayat _filter = _FilterRiwayat.semua;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<RiwayatLayanan>>(
      valueListenable: TeknisiService.instance.riwayat,
      builder: (context, semua, _) {
        final dinilai = semua.where((r) => r.rating != null).toList();
        final rataRating = dinilai.isEmpty
            ? '-'
            : (dinilai.fold(0, (a, r) => a + r.rating!) / dinilai.length)
                  .toStringAsFixed(1);
        final total = semua.fold(0, (a, r) => a + r.diterima);
        final tampil = switch (_filter) {
          _FilterRiwayat.semua => semua,
          _FilterRiwayat.sudahDinilai => dinilai,
          _FilterRiwayat.belumDinilai =>
            semua.where((r) => r.rating == null).toList(),
        };

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                _Ringkasan('Pesanan Selesai', '${semua.length}'),
                const SizedBox(width: 8),
                _Ringkasan('Rating', rataRating),
                const SizedBox(width: 8),
                _Ringkasan('Pendapatan', rupiah(total)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final f in _FilterRiwayat.values) ...[
                  if (f != _FilterRiwayat.values.first)
                    const SizedBox(width: 8),
                  Expanded(
                    child: _PilihanFilter(
                      label: switch (f) {
                        _FilterRiwayat.semua => 'Semua',
                        _FilterRiwayat.sudahDinilai => 'Sudah dinilai',
                        _FilterRiwayat.belumDinilai => 'Belum dinilai',
                      },
                      dipilih: _filter == f,
                      onTap: () => setState(() => _filter = f),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            if (tampil.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 40),
                child: Center(
                  child: Text(
                    'Belum ada riwayat layanan',
                    style: GoogleFonts.plusJakartaSans(
                      color: AppColors.teksSamar,
                    ),
                  ),
                ),
              ),
            for (final r in tampil) _KartuRiwayat(riwayat: r),
          ],
        );
      },
    );
  }
}

class _Ringkasan extends StatelessWidget {
  final String label;
  final String nilai;

  const _Ringkasan(this.label, this.nilai);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              nilai,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.biruTua,
              ),
            ),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                color: AppColors.teksSamar,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KartuRiwayat extends StatelessWidget {
  final RiwayatLayanan riwayat;

  const _KartuRiwayat({required this.riwayat});

  @override
  Widget build(BuildContext context) {
    final r = riwayat;
    final kecil = GoogleFonts.plusJakartaSans(
      fontSize: 11,
      color: AppColors.teksSamar,
    );
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '#${r.kode} • ${r.layanan}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text('${r.namaPelanggan} • ${r.wilayah}', style: kecil),
                Text(
                  DateFormat(
                    'd MMM yyyy, HH:mm',
                    'id_ID',
                  ).format(r.selesaiPada),
                  style: kecil,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                rupiah(r.diterima),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.hijau,
                ),
              ),
              Text(
                r.rating == null ? 'Belum dinilai' : '★ ${r.rating}',
                style: kecil,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Filter riwayat berbentuk pil dengan lebar sama dalam satu baris.
class _PilihanFilter extends StatelessWidget {
  final String label;
  final bool dipilih;
  final VoidCallback onTap;

  const _PilihanFilter({
    required this.label,
    required this.dipilih,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: dipilih ? AppColors.biru : Colors.white,
      shape: StadiumBorder(
        side: BorderSide(color: dipilih ? AppColors.biru : AppColors.garis),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: dipilih ? Colors.white : Colors.black87,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
