import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/layanan.dart';
import '../../services/alamat_service.dart';
import '../../services/order_service.dart';
import '../../services/perangkat.dart';
import '../../services/sesi_pengguna.dart';
import '../../theme/app_colors.dart';
import 'kelola_alamat_page.dart';
import 'ringkasan_pembayaran_page.dart';
import '../../widgets/editor_unit_ac.dart';
import '../../widgets/validasi_form.dart';

/// Form detail pesanan: dipilih dari "Lihat Detail" atau kategori di beranda.
///
/// Alur: pilih layanan -> [BuatPesananPage] -> RingkasanPembayaranPage ->
/// MencariTeknisiPage -> Beranda.
class BuatPesananPage extends StatefulWidget {
  const BuatPesananPage({super.key, required this.layanan, this.alamatAwal});

  final Layanan layanan;

  /// Alamat dari lokasi beranda; kalau null dibaca dari [SesiPengguna].
  final String? alamatAwal;

  @override
  State<BuatPesananPage> createState() => _BuatPesananPageState();
}

class _BuatPesananPageState extends State<BuatPesananPage>
    with PantauForm<BuatPesananPage> {
  @override
  GlobalKey<FormState> get kunciForm => _formKey;

  static const List<String> _keluhan = [
    'Tidak dingin',
    'Bocor air',
    'Bunyi berisik',
    'Mati total',
    'Lainnya',
  ];

  static const List<String> _jenisFreon = ['R32', 'R410A', 'R22'];

  final _formKey = GlobalKey<FormState>();
  final _detailAlamat = TextEditingController();
  final _catatan = TextEditingController();

  late final Layanan _layanan = widget.layanan;

  /// Unit AC yang akan diservis (tiap unit boleh berbeda).
  final List<DrafUnitAc> _unit = [DrafUnitAc()];
  bool _galatUnit = false;
  JenisBongkarPasang _bongkarPasang = JenisBongkarPasang.pasangBaru;

  final Set<String> _keluhanDipilih = {};
  String? _freon;

  /// Foto kondisi AC dari galeri (pratinjau di form); diunggah setelah
  /// pesanan dibuat dan dilihat teknisi di tawaran.
  XFile? _fotoKondisi;
  Uint8List? _bytesFoto;

  String? _errorFreon;

  String _alamat = '';

  /// Id alamat tersimpan yang dipakai pesanan (wajib: teknisi butuh titik
  /// lokasi yang tepat).
  int? _idLokasi;

  /// Hanya Service AC (perbaikan) yang butuh checklist keluhan. Cek AC cukup
  /// catatan karena pelanggan awam belum tentu tahu masalahnya.
  bool get _perluKeluhan => _layanan.nama == 'Service AC';

  bool get _cekSaja => _layanan.nama == 'Cek AC';

  bool get _perluFreon => _layanan.nama == 'Isi Freon';

  bool get _perluBongkarPasang => _layanan.nama == 'Bongkar Pasang';

  @override
  void initState() {
    super.initState();
    _muatAlamat();
  }

  /// Pilih alamat dari daftar tersimpan (atau tambah baru di sana).
  Future<void> _pilihAlamat() async {
    final a = await Navigator.of(context).push<AlamatTersimpan>(
      MaterialPageRoute(
        builder: (_) => const KelolaAlamatPage(modePilih: true),
      ),
    );
    if (a != null && mounted) {
      setState(() {
        _alamat = a.alamatLengkap;
        _idLokasi = a.id;
      });
    }
  }

  /// Pakai alamat tersimpan yang sama dengan lokasi beranda; kalau tidak ada
  /// yang cocok, alamat tersimpan pertama. Belum punya alamat: diminta
  /// menambah saat lanjut.
  Future<void> _muatAlamat() async {
    final layananAlamat = AlamatService.instance;
    await layananAlamat.muat();
    final awal = (widget.alamatAwal ?? await SesiPengguna.lokasi() ?? '')
        .trim();
    if (!mounted) return;
    final daftar = layananAlamat.daftar.value;
    final dipilih =
        daftar.where((a) => a.alamatLengkap == awal).firstOrNull ??
        daftar.firstOrNull;
    setState(() {
      _idLokasi = dipilih?.id;
      _alamat = dipilih?.alamatLengkap ?? 'Pilih alamat tersimpan';
    });
  }

  @override
  void dispose() {
    _detailAlamat.dispose();
    for (final u in _unit) {
      u.dispose();
    }
    _catatan.dispose();
    super.dispose();
  }

  /// Pesanan pertama selalu "pesan sekarang"; jadwal dengan teknisi yang
  /// sama bisa diajukan setelah pesanan selesai (dari Riwayat).
  DateTime get _jadwal => DateTime.now();

  static const _batasFoto = 5 * 1024 * 1024;

  Future<void> _tambahFoto() async {
    final XFile? foto;
    try {
      foto = await Perangkat.ambilFoto();
    } catch (_) {
      _pesanValidasi('Galeri tidak bisa dibuka');
      return;
    }
    if (foto == null || !mounted) return;
    final bytes = await foto.readAsBytes();
    if (!mounted) return;
    if (bytes.length > _batasFoto) {
      _pesanValidasi('Ukuran foto maksimal 5MB');
      return;
    }
    setState(() {
      _fotoKondisi = foto;
      _bytesFoto = bytes;
    });
  }

  void _hapusFoto() => setState(() {
    _fotoKondisi = null;
    _bytesFoto = null;
  });

  /// Isian yang belum lengkap; tombol Lanjut aktif bila kosong.
  List<String> get _kurang => [
    ...EditorUnitAc.kurang(_unit),
    if (_perluFreon && _freon == null) 'jenis freon',
    if (_idLokasi == null) 'alamat',
    if (!formValid) 'detail alamat / patokan',
  ];

  void _lanjut() {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _galatUnit = _unit.any((u) => !u.lengkap);
      _errorFreon = _perluFreon && _freon == null
          ? 'Jenis freon wajib dipilih'
          : null;
    });
    if (_galatUnit || _errorFreon != null) {
      _pesanValidasi('Lengkapi data AC terlebih dahulu');
      return;
    }
    if (_idLokasi == null) {
      _pesanValidasi(
        'Pilih atau tambahkan alamat agar teknisi tahu titik lokasimu',
      );
      _pilihAlamat();
      return;
    }

    FocusScope.of(context).unfocus();

    final unit = [for (final u in _unit) u.keUnit()];
    final pesanan = PesananPelanggan(
      idLokasi: _idLokasi,
      layanan: _layanan,
      unit: unit,
      jumlahUnit: unit.length,
      jenisAc: unit.first.jenis,
      pk: unit.first.pk,
      merek: unit.first.merek,
      alamat: _alamat,
      detailAlamat: _detailAlamat.text.trim(),
      jadwal: _jadwal,
      catatan: _catatanPesanan(),
      detailLayanan: _detailLayanan(),
      metodeBayar: '',
      fotoKondisi: _fotoKondisi,
      biayaAwal: OrderService.hitungBiayaAwal(_layanan, unit.length),
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RingkasanPembayaranPage(pesanan: pesanan),
      ),
    );
  }

  /// Gabungan isian khusus layanan + catatan tambahan.
  /// Isian khusus layanan, disimpan terstruktur (bukan digabung ke catatan)
  /// agar teknisi bisa membacanya sebagai daftar dan Admin bisa merekap.
  Map<String, Object> _detailLayanan() => {
    if (_keluhanDipilih.isNotEmpty) 'keluhan': _keluhanDipilih.toList(),
    'jenis_freon': ?_freon,
    if (_perluBongkarPasang) 'jenis_pekerjaan': _bongkarPasang.name,
  };

  /// Catatan bebas dari pelanggan.
  String? _catatanPesanan() {
    final tambahan = _catatan.text.trim();
    return tambahan.isEmpty ? null : tambahan;
  }

  void _pesanValidasi(String pesan) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Detail Pesanan',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.garisLembut),
        ),
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        onChanged: periksaForm,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            _kartuLayanan(),
            const SizedBox(height: 20),
            _judul('Data AC'),
            EditorUnitAc(
              unit: _unit,
              tampilkanGalat: _galatUnit,
              onBerubah: () => setState(() {
                if (_unit.every((u) => u.lengkap)) _galatUnit = false;
              }),
            ),
            if (_perluKeluhan) ...[
              const SizedBox(height: 20),
              _judul('Keluhan'),
              _checklistKeluhan(),
            ],
            if (_perluFreon) ...[
              const SizedBox(height: 20),
              _judul('Jenis Freon'),
              _pilihanFreon(),
              if (_errorFreon != null) _teksError(_errorFreon!),
            ],
            if (_perluBongkarPasang) ...[
              const SizedBox(height: 20),
              _judul('Jenis Pekerjaan'),
              _pilihanBongkarPasang(),
            ],
            const SizedBox(height: 20),
            _judul('Lokasi'),
            InkWell(
              onTap: _pilihAlamat,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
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
                        _alamat.isEmpty ? 'Memuat lokasi...' : _alamat,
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
            ),
            const SizedBox(height: 10),
            _input(
              label: 'Detail alamat / patokan',
              hint: 'Contoh: Blok C No. 12, sebelah warung',
              icon: Icons.signpost_outlined,
              controller: _detailAlamat,
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Detail alamat wajib diisi'
                  : null,
            ),
            const SizedBox(height: 10),
            _judul('Jadwal Servis'),
            _infoPesanSekarang(),
            const SizedBox(height: 20),
            _judul('Catatan & Foto'),
            _input(
              label: _cekSaja
                  ? 'Ceritakan kondisi AC (opsional)'
                  : 'Catatan tambahan (opsional)',
              hint: _cekSaja
                  ? 'Contoh: AC terasa kurang dingin sejak minggu lalu'
                  : 'Contoh: AC di lantai 2, gunakan tangga sendiri',
              icon: Icons.notes_outlined,
              controller: _catatan,
              maxLines: 3,
              validator: (_) => null,
            ),
            _unggahFoto(),
          ],
        ),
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
                  key: const Key('isian-kurang'),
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
                onPressed: _kurang.isEmpty ? _lanjut : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.biru,
                  foregroundColor: Colors.white,
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('Lanjut'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kartuLayanan() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.garisLembut),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _layanan.warnaLatar,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_layanan.ikon, color: _layanan.warnaIkon),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _layanan.nama,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _layanan.deskripsi,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 8),
                // Wrap: durasi turun ke baris berikutnya bila layar sempit.
                Wrap(
                  spacing: 10,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Mulai ${rupiah(_layanan.harga)}',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: AppColors.biruTua,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.schedule,
                          size: 12,
                          color: AppColors.teksSamar,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '± ${_layanan.durasiMenit} menit',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            color: AppColors.teksSamar,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).maybePop(),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.biruTua,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(48, 48),
              textStyle: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('Ganti'),
          ),
        ],
      ),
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

  Widget _teksError(String teks) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Text(
      teks,
      style: const TextStyle(fontSize: 11, color: AppColors.merah),
    ),
  );

  Widget _pilihanFreon() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final f in _jenisFreon)
          _chipPilihan(
            label: f,
            dipilih: _freon == f,
            onTap: () => setState(() {
              _freon = f;
              _errorFreon = null;
            }),
          ),
      ],
    );
  }

  Widget _pilihanBongkarPasang() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final b in JenisBongkarPasang.values)
          _chipPilihan(
            label: b.label,
            dipilih: _bongkarPasang == b,
            onTap: () => setState(() => _bongkarPasang = b),
          ),
      ],
    );
  }

  Widget _chipPilihan({
    required String label,
    required bool dipilih,
    required VoidCallback onTap,
  }) {
    return InkWell(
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
  }

  Widget _checklistKeluhan() {
    return Column(
      children: [
        for (final k in _keluhan)
          CheckboxListTile(
            value: _keluhanDipilih.contains(k),
            onChanged: (v) => setState(() {
              if (v == true) {
                _keluhanDipilih.add(k);
              } else {
                _keluhanDipilih.remove(k);
              }
            }),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(k, style: GoogleFonts.plusJakartaSans(fontSize: 12)),
            activeColor: AppColors.biru,
          ),
      ],
    );
  }

  Widget _infoPesanSekarang() => Container(
    key: const Key('info-pesan-sekarang'),
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.biruMuda,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.flash_on, size: 18, color: AppColors.biruTua),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Pesan sekarang: teknisi terdekat dicarikan setelah pembayaran. '
            'Setelah servis selesai, kamu bisa menjadwalkan servis berikutnya '
            'dengan teknisi yang sama dari halaman Riwayat.',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11.5,
              color: AppColors.biruTua,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _unggahFoto() {
    final bytes = _bytesFoto;
    if (bytes != null) {
      return Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.biruGaris),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.memory(
                bytes,
                key: const Key('pratinjau-foto-kondisi'),
                width: 64,
                height: 64,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  width: 64,
                  height: 64,
                  color: AppColors.biruMuda,
                  child: const Icon(Icons.image_outlined),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _fotoKondisi!.name.isEmpty
                    ? 'Foto kondisi AC'
                    : _fotoKondisi!.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ),
            TextButton(onPressed: _tambahFoto, child: const Text('Ganti')),
            IconButton(
              tooltip: 'Hapus foto',
              onPressed: _hapusFoto,
              icon: const Icon(Icons.close, size: 20),
            ),
          ],
        ),
      );
    }
    return InkWell(
      onTap: _tambahFoto,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: double.infinity,
        height: 78,
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: Colors.black26),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.add_a_photo_outlined,
              size: 28,
              color: Colors.black38,
            ),
            const SizedBox(width: 12),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Unggah foto kondisi AC',
                  style: const TextStyle(fontSize: 11),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Format JPG, PNG | Maks. 5MB',
                  style: TextStyle(fontSize: 11, color: AppColors.teksSamar),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _input({
    required String label,
    required String hint,
    required IconData icon,
    required TextEditingController controller,
    required String? Function(String?) validator,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 5),
          TextFormField(
            controller: controller,
            validator: validator,
            maxLines: maxLines,
            style: const TextStyle(fontSize: 12),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(fontSize: 11, color: Colors.black38),
              prefixIcon: Icon(icon, color: AppColors.biru, size: 18),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.biruGaris),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.biru, width: 1.5),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.merah),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.merah),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
