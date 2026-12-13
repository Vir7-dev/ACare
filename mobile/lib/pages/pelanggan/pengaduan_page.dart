import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../models/pesanan.dart';
import '../../services/perangkat.dart';
import '../../theme/app_colors.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../services/order_service.dart';
import '../../widgets/pratinjau_gambar.dart';
import '../../widgets/indikator_tombol.dart';

class PengaduanPage extends StatefulWidget {
  final Pesanan? pesanan;

  const PengaduanPage({super.key, this.pesanan});

  @override
  State<PengaduanPage> createState() => _PengaduanPageState();
}

class _PengaduanPageState extends State<PengaduanPage> {
  static const _maks = 500;
  static const _jenis = [
    'Teknisi Datang Terlambat',
    'Hasil Servis Kurang Dingin',
    'Selisih Tagihan Biaya',
    'Sikap Kurang Sopan',
    'Lainnya',
  ];

  static const _jenisSistem = [
    'Gagal Bayar',
    'Aplikasi Galat / Tertutup Sendiri',
    'Notifikasi Tidak Muncul',
    'Lainnya',
  ];

  List<String> get _daftarJenis => _layananTeknisi ? _jenis : _jenisSistem;

  bool _layananTeknisi = true;

  /// Pesanan yang dilaporkan (opsional).
  late Pesanan? _pesanan = widget.pesanan;
  bool _mengirim = false;
  String? _jenisDipilih;
  final _kronologi = TextEditingController();
  static const _maksBukti = 3;
  static const _maksUkuranByte = 5 * 1024 * 1024;
  final List<_Bukti> _bukti = [];

  @override
  void dispose() {
    _kronologi.dispose();
    super.dispose();
  }

  void _ubahPesanan() async {
    // Riwayat pesanan pelanggan dari server (teknisi: tanpa daftar).
    List<Pesanan> daftar = const [];
    if (AuthService.akun.value?.role == UserRole.pelanggan.nilai) {
      try {
        daftar = await OrderService.instance.muatRiwayat();
      } on ApiException {
        daftar = const [];
      }
    }
    if (!mounted) return;
    final dipilih = await showModalBottomSheet<Pesanan>(
      context: context,
      showDragHandle: true,
      builder: (_) => ListView(
        shrinkWrap: true,
        children: [
          if (daftar.isEmpty)
            const ListTile(title: Text('Belum ada riwayat pesanan')),
          for (final p in daftar)
            ListTile(
              title: Text('${p.kode} • ${p.namaLayanan}'),
              subtitle: Text('Teknisi: ${p.namaTeknisi}'),
              onTap: () => Navigator.of(context).pop(p),
            ),
        ],
      ),
    );
    if (dipilih != null) setState(() => _pesanan = dipilih);
  }

  Future<void> _tambahBukti() async {
    if (_bukti.length >= _maksBukti) return;
    try {
      final foto = await Perangkat.ambilFoto();
      if (foto == null) return;
      final data = await foto.readAsBytes();
      if (!mounted) return;
      if (data.length > _maksUkuranByte) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ukuran foto maksimal 5MB')),
        );
        return;
      }
      setState(() {
        final nama = foto.name.isEmpty ? 'foto_bukti' : foto.name;
        _bukti.add(_Bukti(nama, data));
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Gagal memilih foto')));
    }
  }

  Future<void> _kirim() async {
    if (_jenisDipilih == null || _kronologi.text.trim().isEmpty || _mengirim) {
      return;
    }
    setState(() => _mengirim = true);
    try {
      await ApiClient.multipart(
        '/pengaduan',
        kolom: {
          'jenis_pengaduan': _jenisDipilih!,
          'deskripsi': _kronologi.text.trim(),
          if (_layananTeknisi && _pesanan?.id != null)
            'id_pesanan': '${_pesanan!.id}',
        },
        berkas: {
          for (var i = 0; i < _bukti.length; i++)
            'bukti[$i]': XFile.fromData(_bukti[i].data, name: _bukti[i].nama),
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Laporan terkirim, kami respon < 24 jam')),
      );
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _mengirim = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.pesan)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final judul = GoogleFonts.plusJakartaSans(
      fontSize: 12,
      fontWeight: FontWeight.w700,
    );

    return Scaffold(
      backgroundColor: AppColors.latar,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Pusat Bantuan & Pengaduan',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Icon(Icons.help_outline),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Kategori Masalah', style: judul),
              Text(
                'Pilih jalur aduan',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: AppColors.teksSamar,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _KategoriAduan(
                    ikon: Icons.engineering_outlined,
                    judul: 'Layanan Teknisi',
                    keterangan: 'Pengerjaan bocor, teknisi terlambat, tagihan',
                    dipilih: _layananTeknisi,
                    onTap: () => setState(() {
                      _layananTeknisi = true;
                      _jenisDipilih = null;
                    }),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _KategoriAduan(
                    ikon: Icons.smartphone_outlined,
                    judul: 'Sistem & Aplikasi',
                    keterangan:
                        'Gagal bayar, notifikasi, aplikasi tertutup sendiri',
                    dipilih: !_layananTeknisi,
                    onTap: () => setState(() {
                      _layananTeknisi = false;
                      _jenisDipilih = null;
                    }),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          if (_layananTeknisi) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.circle, size: 6, color: AppColors.biruTua),
                    const SizedBox(width: 6),
                    Text(
                      'TERKAIT PESANAN',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                InkWell(
                  onTap: _ubahPesanan,
                  child: Row(
                    children: [
                      Text(
                        'Ubah Pesanan ',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: AppColors.biruTua,
                        ),
                      ),
                      const Icon(
                        Icons.swap_horiz,
                        size: 14,
                        color: AppColors.biruTua,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_pesanan != null)
              _KartuPesananTerkait(pesanan: _pesanan!)
            else
              Text(
                'Belum memilih pesanan (opsional). Ketuk "Ubah Pesanan" '
                'untuk memilih.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: AppColors.teksSamar,
                ),
              ),
            const SizedBox(height: 18),
          ],

          Text('Jenis Masalah Utama', style: judul),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final j in _daftarJenis)
                _ChipJenis(
                  label: j,
                  dipilih: _jenisDipilih == j,
                  onTap: () => setState(() => _jenisDipilih = j),
                ),
            ],
          ),
          const SizedBox(height: 18),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Jelaskan Kronologi Kendala', style: judul),
              Text(
                '${_kronologi.text.length}/$_maks',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: AppColors.teksSamar,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _kronologi,
            maxLines: 5,
            maxLength: _maks,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 12),
            decoration: InputDecoration(
              hintText: 'Ceritakan apa yang terjadi...',
              hintStyle: const TextStyle(fontSize: 12),
              counterText: '',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: AppColors.garis),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: AppColors.garis),
              ),
            ),
          ),
          const SizedBox(height: 18),

          Text.rich(
            TextSpan(
              style: judul,
              children: [
                const TextSpan(text: 'Unggah Bukti Pendukung '),
                TextSpan(
                  text: '(Opsional)',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: AppColors.teksSamar,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: _SlotBukti(
                    berkas: i < _bukti.length ? _bukti[i] : null,
                    kosong: i > _bukti.length,
                    onTambah: _tambahBukti,
                    onHapus: () => setState(() => _bukti.removeAt(i)),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 18),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.biruMuda,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    color: AppColors.hijau,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.verified_user_outlined,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Jaminan Respon < 24 Jam ',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.hijauMuda,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'SLA',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                color: AppColors.hijau,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tim ACare akan memproses aduan Anda, memverifikasi riwayat GPS & rekaman kerja.',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        color: Colors.white,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    // Aktif setelah jenis masalah dipilih dan kronologi diisi.
                    onPressed:
                        _jenisDipilih != null &&
                            _kronologi.text.trim().isNotEmpty &&
                            !_mengirim
                        ? _kirim
                        : null,
                    iconAlignment: IconAlignment.end,
                    icon: _mengirim
                        ? const IndikatorTombol()
                        : const Icon(Icons.send_outlined, size: 18),
                    label: Text(
                      _mengirim ? 'Mengirim...' : 'Kirim Laporan Pengaduan',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.biru,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Laporan Anda terlindungi dan ditangani secara rahasia oleh Tim ACare.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: AppColors.teksSamar,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KategoriAduan extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String keterangan;
  final bool dipilih;
  final VoidCallback onTap;

  const _KategoriAduan({
    required this.ikon,
    required this.judul,
    required this.keterangan,
    required this.dipilih,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: dipilih ? AppColors.biruMuda : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: dipilih ? AppColors.biruTua : AppColors.garisLembut,
            width: 2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: dipilih ? AppColors.biruMuda : AppColors.latar,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                ikon,
                size: 18,
                color: dipilih ? AppColors.biruTua : Colors.black54,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              judul,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: dipilih ? AppColors.biruTua : Colors.black87,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              keterangan,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                color: Colors.black54,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KartuPesananTerkait extends StatelessWidget {
  final Pesanan pesanan;

  const _KartuPesananTerkait({required this.pesanan});

  @override
  Widget build(BuildContext context) {
    final tanggal = DateFormat(
      'd MMM yyyy • HH:mm',
      'id_ID',
    ).format(pesanan.tanggal);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.biruMuda,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      pesanan.kode,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.biruMuda,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '$tanggal WIB',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: AppColors.biruTua,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  pesanan.namaLayanan,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      size: 12,
                      color: AppColors.hijau,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Teknisi: ${pesanan.namaTeknisi}',
                        style: GoogleFonts.plusJakartaSans(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.ac_unit,
              size: 18,
              color: AppColors.biruTua,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChipJenis extends StatelessWidget {
  final String label;
  final bool dipilih;
  final VoidCallback onTap;

  const _ChipJenis({
    required this.label,
    required this.dipilih,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: dipilih ? AppColors.biruTua : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: dipilih ? AppColors.biruTua : AppColors.garis,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dipilih) ...[
              const Icon(Icons.check_circle, size: 13, color: Colors.white),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                color: dipilih ? Colors.white : Colors.black87,
                fontWeight: dipilih ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bukti {
  final String nama;
  final Uint8List data;

  const _Bukti(this.nama, this.data);

  String get ukuranLabel {
    final kb = data.length / 1024;
    return kb < 1024
        ? '${kb.toStringAsFixed(0)} KB'
        : '${(kb / 1024).toStringAsFixed(1)} MB';
  }
}

class _SlotBukti extends StatelessWidget {
  final _Bukti? berkas;
  final bool kosong;
  final VoidCallback onTambah;
  final VoidCallback onHapus;

  const _SlotBukti({
    required this.berkas,
    required this.kosong,
    required this.onTambah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    const tinggi = 86.0;

    if (berkas != null) {
      return Container(
        height: tinggi,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.garis),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            GambarKecil(
              data: berkas!.data,
              judul: berkas!.nama.isEmpty ? 'Bukti pendukung' : berkas!.nama,
              sudut: 0,
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Container(
                  color: Colors.black54,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Text(
                    '${berkas!.nama}\n${berkas!.ukuranLabel}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
            // Area sentuh 32 px (ikon kecil, tapi mudah diketuk).
            Positioned(
              right: 0,
              top: 0,
              child: Semantics(
                button: true,
                label: 'Hapus foto',
                child: InkWell(
                  onTap: onHapus,
                  customBorder: const CircleBorder(),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: CircleAvatar(
                      radius: 12,
                      backgroundColor: Colors.black87,
                      child: Icon(Icons.close, size: 14, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (kosong) {
      return Container(
        height: tinggi,
        decoration: BoxDecoration(
          color: AppColors.latar,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.photo_outlined,
                size: 18,
                color: AppColors.teksNonaktif,
              ),
              const SizedBox(height: 4),
              Text(
                'Foto tambahan',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: AppColors.teksNonaktif,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return InkWell(
      onTap: onTambah,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: tinggi,
        decoration: BoxDecoration(
          color: AppColors.biruMuda,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.biru),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.add_a_photo_outlined,
                size: 20,
                color: AppColors.biruTua,
              ),
              const SizedBox(height: 4),
              Text(
                'Pilih Foto',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: AppColors.biruTua,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'Maks 5MB',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: AppColors.teksSamar,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
