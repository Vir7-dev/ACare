import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/layanan.dart';
import '../../models/pesanan.dart';
import '../../services/alamat_service.dart';
import '../../services/api_client.dart';
import '../../services/layanan_service.dart';
import '../../services/order_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/indikator_tombol.dart';
import 'kelola_alamat_page.dart';

/// Nama hari & bulan singkat untuk pilihan tanggal (tanpa data locale).
const _hari = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
const _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', //
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// Jadwalkan servis berikutnya dengan teknisi yang sama dari pesanan
/// [asal] yang sudah selesai. Data AC & alamat diisi dari pesanan itu.
///
/// Aturan (dijaga server juga): paling cepat besok, paling lambat 30 hari,
/// jam 08.00-20.00 WIB. Teknisi punya 2 jam untuk menerima; setelah
/// diterima, pelanggan membayar biaya awal dalam 2 jam.
class JadwalkanServisPage extends StatefulWidget {
  const JadwalkanServisPage({super.key, required this.asal});

  final Pesanan asal;

  @override
  State<JadwalkanServisPage> createState() => _JadwalkanServisPageState();
}

class _JadwalkanServisPageState extends State<JadwalkanServisPage> {
  static const _jenisFreon = ['R32', 'R410A', 'R22'];
  static const _maksHari = 30;
  static const _jamBuka = 8;
  static const _jamTutup = 20;

  final _merek = TextEditingController();
  final _catatan = TextEditingController();

  late Layanan? _layanan = daftarLayanan
      .where((l) => l.nama == widget.asal.namaLayanan)
      .firstOrNull;
  late int _jumlahUnit = widget.asal.jumlahUnit.clamp(1, 5);
  late JenisAc _jenisAc =
      JenisAc.values.where((j) => j.name == widget.asal.jenisAc).firstOrNull ??
      JenisAc.split;
  late double _pk = widget.asal.pk;
  String? _freon;
  JenisBongkarPasang _bongkarPasang = JenisBongkarPasang.pasangBaru;

  AlamatTersimpan? _alamat;
  bool _memuatAlamat = true;

  DateTime? _tanggal;
  int? _jam;
  bool _mengirim = false;

  bool get _perluFreon => _layanan?.nama == 'Isi Freon';
  bool get _perluBongkarPasang => _layanan?.nama == 'Bongkar Pasang';

  @override
  void initState() {
    super.initState();
    _merek.text = widget.asal.merek ?? '';
    _muat();
  }

  @override
  void dispose() {
    _merek.dispose();
    _catatan.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    try {
      await Future.wait([
        AlamatService.instance.muat(),
        LayananService.instance.muat(),
      ]);
    } catch (_) {
      // Tetap pakai data yang ada; tombol kirim menunggu alamat dipilih.
    }
    if (!mounted) return;
    final daftar = AlamatService.instance.daftar.value;
    setState(() {
      _memuatAlamat = false;
      _alamat =
          daftar.where((a) => a.id == widget.asal.idLokasi).firstOrNull ??
          daftar.firstOrNull;
      _layanan =
          daftarLayanan
              .where(
                (l) => l.nama == (_layanan?.nama ?? widget.asal.namaLayanan),
              )
              .firstOrNull ??
          _layanan;
    });
  }

  Future<void> _pilihAlamat() async {
    final a = await Navigator.of(context).push<AlamatTersimpan>(
      MaterialPageRoute(
        builder: (_) => const KelolaAlamatPage(modePilih: true),
      ),
    );
    if (a != null && mounted) setState(() => _alamat = a);
  }

  /// Tanggal yang bisa dipilih: besok s.d. 30 hari ke depan.
  List<DateTime> get _pilihanTanggal {
    final hariIni = DateUtils.dateOnly(DateTime.now());
    return [
      for (var i = 1; i <= _maksHari; i++) hariIni.add(Duration(days: i)),
    ];
  }

  /// Waktu terpilih dalam WIB (UTC+7), apa pun zona waktu HP.
  DateTime? get _waktu {
    final t = _tanggal;
    final j = _jam;
    if (t == null || j == null) return null;
    return DateTime.utc(t.year, t.month, t.day, j - 7);
  }

  List<String> get _kurang => [
    if (_layanan == null) 'layanan',
    if (_perluFreon && _freon == null) 'jenis freon',
    if (_alamat == null) 'alamat',
    if (_tanggal == null) 'tanggal',
    if (_jam == null) 'jam',
  ];

  Future<void> _kirim() async {
    final waktu = _waktu;
    if (waktu == null || _alamat == null || _layanan == null) return;
    FocusScope.of(context).unfocus();
    setState(() => _mengirim = true);
    try {
      await OrderService.instance.ajukanJadwal(
        idPesananAsal: widget.asal.id!,
        layanan: _layanan!,
        jumlahUnit: _jumlahUnit,
        jenisAc: _jenisAc.name,
        pk: _pk,
        merek: _merek.text,
        idLokasi: _alamat!.id,
        waktu: waktu,
        catatan: _catatan.text,
        detailLayanan: {
          if (_perluFreon && _freon != null) 'jenis_freon': _freon!,
          if (_perluBongkarPasang) 'jenis_pekerjaan': _bongkarPasang.name,
        },
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _mengirim = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.pesan)));
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Jadwal dikirim ke ${widget.asal.namaTeknisi}. '
          'Kamu akan diberi tahu saat teknisi menjawab.',
        ),
      ),
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final layanan = daftarLayanan.isEmpty ? [?_layanan] : daftarLayanan;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Jadwalkan Servis',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.garisLembut),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _kartuTeknisi(),
          const SizedBox(height: 20),
          _judul('Layanan'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final l in layanan)
                _chip(
                  label: l.nama,
                  dipilih: _layanan?.nama == l.nama,
                  onTap: () => setState(() => _layanan = l),
                ),
            ],
          ),
          if (_perluFreon) ...[
            const SizedBox(height: 16),
            _judul('Jenis Freon'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in _jenisFreon)
                  _chip(
                    label: f,
                    dipilih: _freon == f,
                    onTap: () => setState(() => _freon = f),
                  ),
              ],
            ),
          ],
          if (_perluBongkarPasang) ...[
            const SizedBox(height: 16),
            _judul('Jenis Pekerjaan'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final b in JenisBongkarPasang.values)
                  _chip(
                    label: b.label,
                    dipilih: _bongkarPasang == b,
                    onTap: () => setState(() => _bongkarPasang = b),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          _judul('Data AC'),
          _stepperUnit(),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final j in JenisAc.values)
                _chip(
                  label: j.label,
                  dipilih: _jenisAc == j,
                  onTap: () => setState(() => _jenisAc = j),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final pk in const [0.5, 1.0, 1.5, 2.0])
                _chip(
                  label: '${pk == pk.roundToDouble() ? pk.toInt() : pk} PK',
                  dipilih: _pk == pk,
                  onTap: () => setState(() => _pk = pk),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _isian(_merek, 'Merek AC (opsional)', Icons.business_outlined),
          const SizedBox(height: 20),
          _judul('Lokasi'),
          _kartuAlamat(),
          const SizedBox(height: 20),
          _judul('Tanggal'),
          _pilihTanggal(),
          const SizedBox(height: 16),
          _judul('Jam (WIB)'),
          _pilihJam(),
          const SizedBox(height: 20),
          _isian(
            _catatan,
            'Catatan untuk teknisi (opsional)',
            Icons.notes_outlined,
            maxLines: 3,
          ),
          const SizedBox(height: 12),
          _infoAturan(),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_kurang.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'Lengkapi: ${_kurang.join(', ')}',
                  key: const Key('jadwal-kurang'),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: AppColors.teksSamar,
                  ),
                ),
              ),
            SizedBox(
              height: 46,
              width: double.infinity,
              child: ElevatedButton(
                key: const Key('kirim-jadwal'),
                onPressed: _kurang.isEmpty && !_mengirim ? _kirim : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.biru,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: LabelTombol(
                  teks: 'Kirim Permintaan Jadwal',
                  teksProses: 'Mengirim...',
                  memproses: _mengirim,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kartuTeknisi() => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.biruMuda,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const CircleAvatar(
          backgroundColor: Colors.white,
          child: Icon(Icons.engineering, color: AppColors.biru),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.asal.namaTeknisi,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Teknisi pesanan ${widget.asal.kode}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: AppColors.teksSamar,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _kartuAlamat() => InkWell(
    onTap: _pilihAlamat,
    borderRadius: BorderRadius.circular(10),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.biruMuda,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.biruGaris),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.location_on_outlined,
            size: 18,
            color: AppColors.biru,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _memuatAlamat
                  ? 'Memuat alamat...'
                  : _alamat?.alamatLengkap ?? 'Pilih alamat tersimpan',
              style: const TextStyle(fontSize: 12),
            ),
          ),
          const Text(
            'Ubah',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.biru,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _pilihTanggal() => SizedBox(
    height: 64,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: _pilihanTanggal.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, i) {
        final t = _pilihanTanggal[i];
        final dipilih = _tanggal == t;
        return InkWell(
          key: Key('tanggal-$i'),
          onTap: () => setState(() => _tanggal = t),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 56,
            decoration: BoxDecoration(
              color: dipilih ? AppColors.biru : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: dipilih ? AppColors.biru : AppColors.garis,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _hari[t.weekday - 1],
                  style: TextStyle(
                    fontSize: 10,
                    color: dipilih ? Colors.white : AppColors.teksSamar,
                  ),
                ),
                Text(
                  '${t.day}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: dipilih ? Colors.white : AppColors.teks,
                  ),
                ),
                Text(
                  _bulan[t.month - 1],
                  style: TextStyle(
                    fontSize: 10,
                    color: dipilih ? Colors.white : AppColors.teksSamar,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _pilihJam() => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (var j = _jamBuka; j <= _jamTutup; j++)
        _chip(
          kunci: Key('jam-$j'),
          label: '${j.toString().padLeft(2, '0')}.00',
          dipilih: _jam == j,
          onTap: () => setState(() => _jam = j),
        ),
    ],
  );

  Widget _infoAturan() => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.kuningMuda,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppColors.kuningGaris),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, size: 18, color: AppColors.kuning),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Teknisi punya waktu 2 jam untuk menerima jadwal. Setelah '
            'diterima, bayar biaya awal dalam 2 jam agar jadwal tidak batal. '
            'Kamu akan diingatkan H-1 dan 1 jam sebelum servis.',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11.5,
              color: AppColors.kuning,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _stepperUnit() => Row(
    children: [
      Text('Jumlah unit', style: GoogleFonts.plusJakartaSans(fontSize: 12)),
      const Spacer(),
      IconButton(
        tooltip: 'Kurangi unit',
        onPressed: _jumlahUnit > 1 ? () => setState(() => _jumlahUnit--) : null,
        icon: const Icon(Icons.remove_circle_outline),
        color: AppColors.biru,
      ),
      SizedBox(
        width: 32,
        child: Text(
          '$_jumlahUnit',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      IconButton(
        tooltip: 'Tambah unit',
        onPressed: _jumlahUnit < 5 ? () => setState(() => _jumlahUnit++) : null,
        icon: const Icon(Icons.add_circle_outline),
        color: AppColors.biru,
      ),
    ],
  );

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

  Widget _chip({
    Key? kunci,
    required String label,
    required bool dipilih,
    required VoidCallback onTap,
  }) => InkWell(
    key: kunci,
    onTap: onTap,
    borderRadius: BorderRadius.circular(20),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: dipilih ? AppColors.biruMuda : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: dipilih ? AppColors.biru : AppColors.garis,
          width: 1.5,
        ),
      ),
      child: Text(
        label,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          color: dipilih ? AppColors.biru : Colors.black87,
          fontWeight: dipilih ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
    ),
  );

  Widget _isian(
    TextEditingController c,
    String label,
    IconData ikon, {
    int maxLines = 1,
  }) => TextField(
    controller: c,
    maxLines: maxLines,
    maxLength: maxLines > 1 ? 500 : 50,
    style: const TextStyle(fontSize: 12),
    decoration: InputDecoration(
      labelText: label,
      counterText: '',
      prefixIcon: Icon(ikon, color: AppColors.biru, size: 18),
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}
