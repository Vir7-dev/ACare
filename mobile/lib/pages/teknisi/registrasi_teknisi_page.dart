import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:image_picker/image_picker.dart';

import '../../widgets/pratinjau_gambar.dart';
import '../../widgets/hanya_angka.dart';

import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../services/perangkat.dart';
import '../../theme/app_colors.dart';
import '../../widgets/validasi_form.dart';

class RegistrasiTeknisiPage extends StatefulWidget {
  const RegistrasiTeknisiPage({super.key});

  @override
  State<RegistrasiTeknisiPage> createState() => _RegistrasiTeknisiPageState();
}

class _RegistrasiTeknisiPageState extends State<RegistrasiTeknisiPage>
    with PantauForm<RegistrasiTeknisiPage> {
  @override
  GlobalKey<FormState> get kunciForm => formKey;

  final formKey = GlobalKey<FormState>();

  int tahap = 1;

  bool _terdaftar = false;
  bool sembunyikanPassword = true;
  bool sembunyikanKonfirmasiPassword = true;
  bool setuju = false;

  final nama = TextEditingController();
  final telepon = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final konfirmasiPassword = TextEditingController();
  final jenisKendaraan = TextEditingController();
  final platNomor = TextEditingController();
  final nomorRekening = TextEditingController();
  final namaPemilik = TextEditingController();

  String bank = 'BNI (Bank Negara Indonesia)';
  bool mengirim = false;

  static const daftarDokumen = {
    'cv': 'CV',
    'lamaran_kerja': 'Lamaran Kerja',
    'ktp': 'KTP',
    'ijazah': 'Ijazah',
    'pas_foto': 'Pas Foto',
  };

  static const int maksUkuranByte = 5 * 1024 * 1024;

  final Map<String, XFile> dokumen = {};

  /// Isi berkas untuk pratinjau dokumen yang sudah dipilih.
  final Map<String, Uint8List> isiDokumen = {};

  Map<String, String> galatServer = {};

  static const kolomTahap1 = {
    'nama', 'no_telepon', 'email', 'kata_sandi', 'jenis_kendaraan',
    'plat_nomor', //
  };
  static const kolomTahap3 = {'nama_bank', 'no_rekening', 'atas_nama'};

  String namaBerkas(XFile f) => f.name.isEmpty ? 'Berkas terpilih' : f.name;

  @override
  void dispose() {
    nama.dispose();
    telepon.dispose();
    email.dispose();
    password.dispose();
    konfirmasiPassword.dispose();
    jenisKendaraan.dispose();
    platNomor.dispose();
    nomorRekening.dispose();
    namaPemilik.dispose();
    super.dispose();
  }

  String? wajib(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Bagian ini wajib diisi';
    }
    return null;
  }

  bool get _tahapValid => switch (tahap) {
    1 => formValid,
    2 => daftarDokumen.keys.every(dokumen.containsKey),
    _ => formValid && setuju,
  };

  void _keTahap(int t) {
    setState(() => tahap = t);
    WidgetsBinding.instance.addPostFrameCallback((_) => periksaForm());
  }

  void lanjut() {
    galatServer = {};
    if (tahap == 1) {
      if (!formKey.currentState!.validate()) return;
      _keTahap(2);
      return;
    }

    if (tahap == 2) {
      final kurang = daftarDokumen.entries
          .where((e) => !dokumen.containsKey(e.key))
          .map((e) => e.value)
          .toList();
      if (kurang.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Dokumen wajib diunggah: ${kurang.join(', ')}'),
          ),
        );
        return;
      }

      _keTahap(3);
      return;
    }

    if (!formKey.currentState!.validate()) return;

    if (!setuju) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Anda harus menyetujui syarat dan ketentuan.'),
        ),
      );
      return;
    }

    _kirim();
  }

  Future<void> _kirim() async {
    setState(() {
      mengirim = true;
      galatServer = {};
    });
    try {
      await AuthService.registerTeknisi(
        nama: nama.text,
        telepon: telepon.text,
        email: email.text,
        kataSandi: password.text,
        bank: bank,
        nomorRekening: nomorRekening.text,
        namaPemilik: namaPemilik.text,
        jenisKendaraan: jenisKendaraan.text.trim(),
        platNomor: platNomor.text.trim().toUpperCase(),
        dokumen: dokumen,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      _tampilkanGalat(e);
      return;
    }
    if (!mounted) return;
    setState(() => mengirim = false);

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Pendaftaran berhasil'),
        content: const Text(
          'Akun Anda menunggu verifikasi Admin. Kami akan mengirim '
          'notifikasi setelah dokumen Anda selesai diperiksa, biasanya '
          'dalam 1x24 jam.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Kembali ke Masuk'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() => _terdaftar = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  void _tampilkanGalat(ApiException e) {
    final kolom = e.galatKolom.keys;
    final tahapGalat = kolom.any(kolomTahap1.contains)
        ? 1
        : kolom.any(kolomTahap3.contains)
        ? 3
        : null;
    setState(() {
      mengirim = false;
      galatServer = e.galatKolom;
      nilaiGalat = {};
      if (tahapGalat != null) tahap = tahapGalat;
    });
    if (tahapGalat != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        formKey.currentState?.validate();
        periksaForm();
      });
    }
    final lain = e.galatKolom.entries
        .where(
          (g) => !kolomTahap1.contains(g.key) && !kolomTahap3.contains(g.key),
        )
        .map((g) => g.value)
        .toList();
    if (e.galatKolom.isEmpty || lain.isNotEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(lain.isEmpty ? e.pesan : lain.join('\n'))),
        );
    }
  }

  String? Function(String?) dgnServer(
    String kolom, [
    String? Function(String?)? lokal,
  ]) => (v) {
    final salah = (lokal ?? wajib)(v);
    if (salah != null) return salah;
    final galat = galatServer[kolom];
    if (galat == null) return null;
    final dikirim = nilaiGalat.putIfAbsent(kolom, () => v ?? '');
    return v == dikirim ? galat : null;
  };

  Map<String, String> nilaiGalat = {};

  Future<void> pilihDokumen(String jenis) async {
    final berkas = await Perangkat.ambilFoto();
    if (berkas == null || !mounted) return;
    if (await berkas.length() > maksUkuranByte) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ukuran berkas maksimal 5 MB')),
      );
      return;
    }
    final isi = await berkas.readAsBytes();
    if (!mounted) return;
    setState(() {
      dokumen[jenis] = berkas;
      isiDokumen[jenis] = isi;
    });
  }

  void kembali() {
    if (tahap > 1) {
      _keTahap(tahap - 1);
    } else {
      Navigator.maybePop(context);
    }
  }

  Widget input({
    required String label,
    required String hint,
    required IconData icon,
    required TextEditingController controller,
    TextInputType keyboard = TextInputType.text,
    bool passwordField = false,
    bool konfirmasiPasswordField = false,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.teks),
          ),
          const SizedBox(height: 5),
          TextFormField(
            controller: controller,
            keyboardType: keyboard,
            inputFormatters: hanyaAngka(keyboard),
            validator: validator ?? wajib,
            obscureText: (passwordField && sembunyikanPassword) ||
                (konfirmasiPasswordField && sembunyikanKonfirmasiPassword),
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(fontSize: 13, color: AppColors.teksSamar),
              errorMaxLines: 2,
              filled: true,
              fillColor: Colors.white,
              hoverColor: Colors.transparent,
              prefixIcon: Icon(icon, color: AppColors.biru, size: 18),
              suffixIcon: (passwordField || konfirmasiPasswordField)
                  ? IconButton(
                      tooltip: (passwordField
                              ? sembunyikanPassword
                              : sembunyikanKonfirmasiPassword)
                          ? 'Tampilkan kata sandi'
                          : 'Sembunyikan kata sandi',
                      onPressed: () {
                        setState(() {
                          if (passwordField) {
                            sembunyikanPassword = !sembunyikanPassword;
                          } else {
                            sembunyikanKonfirmasiPassword =
                                !sembunyikanKonfirmasiPassword;
                          }
                        });
                      },
                      icon: Icon(
                        (passwordField
                                ? sembunyikanPassword
                                : sembunyikanKonfirmasiPassword)
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 17,
                        color: AppColors.teksSamar,
                      ),
                    )
                  : null,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 15,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.garis),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.biru, width: 1.6),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.merah),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.merah, width: 1.6),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget tombol({
    required String teks,
    required VoidCallback aksi,
    bool utama = true,
    bool aktif = true,
  }) {
    return ElevatedButton(
      onPressed: mengirim || !aktif ? null : aksi,
      style: ElevatedButton.styleFrom(
        backgroundColor: utama ? AppColors.biru : Colors.white,
        foregroundColor: utama ? Colors.white : AppColors.biru,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        minimumSize: const Size(0, 46),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
      child: mengirim && utama
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(teks, style: const TextStyle(fontSize: 13)),
    );
  }

  Widget uploadFoto({
    required String judul,
    required String? file,
    required VoidCallback onTap,
    Uint8List? isi,
  }) {
    final sudahDipilih = file != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: sudahDipilih ? AppColors.hijauMuda : Colors.white,
              border: Border.all(color: sudahDipilih ? AppColors.hijau : AppColors.garis),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                // Sudah dipilih: gambar kecil yang bisa diketuk untuk
                // memeriksa dokumen sebelum dikirim.
                if (isi != null)
                  GambarKecil(
                    key: Key('pratinjau-dokumen-$judul'),
                    data: isi,
                    lebar: 40,
                    tinggi: 40,
                    judul: judul,
                  )
                else
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: sudahDipilih ? AppColors.hijauMuda : AppColors.biruMuda,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      sudahDipilih ? Icons.check_rounded : Icons.cloud_upload_outlined,
                      color: sudahDipilih ? AppColors.hijau : AppColors.biru,
                      size: 20,
                    ),
                  ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(judul, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.teks)),
                      const SizedBox(height: 3),
                      Text(
                        sudahDipilih ? file : 'JPG atau PNG • Maksimal 5 MB',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: sudahDipilih ? AppColors.hijau : AppColors.teksSamar),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(sudahDipilih ? Icons.edit_outlined : Icons.add_circle_outline_rounded, size: 19, color: AppColors.biru),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(tahap == 1 ? 17 : 15),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.garisLembut),
        boxShadow: const [
          BoxShadow(
            color: Color(0x100B3D69),
            blurRadius: 22,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _stepper() {
    const labels = ['Data Diri', 'Dokumen', 'Rekening'];
    const icons = [
      Icons.person_outline_rounded,
      Icons.description_outlined,
      Icons.account_balance_outlined,
    ];

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12, bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.garisLembut),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D0B3D69),
            blurRadius: 16,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: SizedBox(
        height: 55,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Stack(
              alignment: Alignment.topCenter,
              children: [
                Positioned(
                  left: constraints.maxWidth / 6,
                  right: constraints.maxWidth / 6,
                  top: 15,
                  child: Container(
                    height: 2,
                    decoration: BoxDecoration(
                      color: AppColors.garisLembut,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Positioned(
                  left: constraints.maxWidth / 6,
                  top: 15,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: (constraints.maxWidth * (tahap - 1) / 3).clamp(
                      0.0,
                      constraints.maxWidth * 2 / 3,
                    ).toDouble(),
                    height: 2,
                    decoration: BoxDecoration(
                      color: AppColors.biru,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Row(
                  children: List.generate(3, (index) {
                    final nomor = index + 1;
                    final selesai = tahap > nomor;
                    final aktif = tahap == nomor;
                    final tercapai = tahap >= nomor;
                    return Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: tercapai
                                  ? AppColors.biru
                                  : AppColors.latar,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: tercapai
                                    ? AppColors.biru
                                    : AppColors.garis,
                                width: aktif ? 2 : 1,
                              ),
                            ),
                            child: Icon(
                              selesai ? Icons.check_rounded : icons[index],
                              size: 16,
                              color: tercapai
                                  ? Colors.white
                                  : AppColors.teksNonaktif,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            labels[index],
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.1,
                              color: tercapai
                                  ? AppColors.biru
                                  : AppColors.teksSamar,
                              fontWeight:
                                  aktif ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget tahapPertama() {
    return Column(
      children: [
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(
                child: Text(
                  'Informasi Pribadi',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.teks),
                ),
              ),
              const SizedBox(height: 20),
              input(
                label: 'Nama Lengkap',
                hint: 'Masukkan nama lengkap',
                icon: Icons.person_outline,
                controller: nama,
                validator: dgnServer('nama'),
              ),
              input(
                label: 'Nomor telepon',
                hint: 'Masukkan nomor telepon',
                icon: Icons.phone_outlined,
                controller: telepon,
                keyboard: TextInputType.phone,
                validator: dgnServer('no_telepon', (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nomor telepon wajib diisi';
                  }
                  if (!RegExp(r'^[0-9+ ]{8,16}$').hasMatch(value.trim())) {
                    return 'Nomor telepon tidak valid';
                  }
                  return null;
                }),
              ),
              input(
                label: 'Email',
                hint: 'Masukkan email',
                icon: Icons.mail_outline,
                controller: email,
                keyboard: TextInputType.emailAddress,
                validator: dgnServer('email', (value) {
                  if (value == null ||
                      !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim())) {
                    return 'Email tidak valid';
                  }
                  return null;
                }),
              ),
              input(
                label: 'Kata sandi',
                hint: 'Minimal 8 karakter',
                icon: Icons.lock_outline,
                controller: password,
                passwordField: true,
                validator: dgnServer('kata_sandi', (value) {
                  if (value == null || value.length < 8) {
                    return 'Kata sandi minimal 8 karakter';
                  }
                  return null;
                }),
              ),
              input(
                label: 'Konfirmasi Kata Sandi',
                hint: 'Masukkan ulang kata sandi',
                icon: Icons.lock_reset_outlined,
                controller: konfirmasiPassword,
                konfirmasiPasswordField: true,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Konfirmasi kata sandi wajib diisi';
                  }
                  if (value != password.text) {
                    return 'Kata sandi tidak sama';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kendaraan Operasional',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 5),
              const Text(
                'Ditampilkan ke pelanggan agar mudah mengenali Anda saat datang.',
                style: TextStyle(fontSize: 11, color: AppColors.teksSamar),
              ),
              const SizedBox(height: 16),
              input(
                label: 'Jenis Kendaraan',
                hint: 'Contoh: Honda Beat',
                icon: Icons.two_wheeler,
                controller: jenisKendaraan,
                validator: dgnServer(
                  'jenis_kendaraan',
                  (value) => (value == null || value.trim().isEmpty)
                      ? 'Jenis kendaraan wajib diisi'
                      : null,
                ),
              ),
              input(
                label: 'Plat Nomor',
                hint: 'Contoh: BP 1234 AC',
                icon: Icons.pin_outlined,
                controller: platNomor,
                validator: dgnServer('plat_nomor', (value) {
                  final v = (value ?? '').trim().toUpperCase();
                  if (v.isEmpty) return 'Plat nomor wajib diisi';
                  if (!RegExp(r'^[A-Z]{1,2}\s?\d{1,4}\s?[A-Z]{0,3}$').hasMatch(v)) {
                    return 'Format plat tidak valid, contoh: BP 1234 AC';
                  }
                  return null;
                }),
              ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: tombol(teks: 'Selanjutnya', aksi: lanjut, aktif: _tahapValid),
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Sudah punya akun?',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.biru,
                  padding: const EdgeInsets.only(left: 5, right: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Masuk',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget tahapKedua() {
    return _panel(
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 2),
        const Center(
          child: Text(
            'Unggah Dokumen',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 8),
        for (final d in daftarDokumen.entries)
          uploadFoto(
            judul: d.value,
            file: dokumen[d.key] == null ? null : namaBerkas(dokumen[d.key]!),
            isi: isiDokumen[d.key],
            onTap: () => pilihDokumen(d.key),
          ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.biruMuda,
            border: Border.all(color: AppColors.biruGaris),
            borderRadius: BorderRadius.circular(13),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tips Mengunggah',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.biru,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 7),
              Text(
                '• Semua dokumen harus jelas dan tidak buram',
                style: TextStyle(fontSize: 11, color: AppColors.teksSamar),
              ),
              Text(
                '• Foto dokumen secara utuh, tidak terpotong',
                style: TextStyle(fontSize: 11, color: AppColors.teksSamar),
              ),
              Text(
                '• Ukuran tiap berkas maksimal 5 MB',
                style: TextStyle(fontSize: 11, color: AppColors.teksSamar),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            tombol(teks: 'Kembali', aksi: kembali, utama: false),
            tombol(teks: 'Selanjutnya', aksi: lanjut, aktif: _tahapValid),
          ],
        ),
      ],
      ),
    );
  }

  Future<void> _tampilkanDokumen(String judul, List<String> isi) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(judul, style: const TextStyle(fontWeight: FontWeight.w700)),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Informasi berikut merupakan contoh struktur dokumen. Sesuaikan isi final dengan kebijakan resmi ACare sebelum aplikasi digunakan.',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.teksSamar,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const SizedBox(height: 12),
                ...isi.map(
                  (paragraf) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      paragraf,
                      style: const TextStyle(fontSize: 13, height: 1.45),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  void _bukaSyaratKemitraan() {
    _tampilkanDokumen(
      'Syarat & Ketentuan Kemitraan Teknisi',
      const [
        '1. Pendaftaran. Calon teknisi wajib memberikan data diri, informasi kendaraan, data rekening, dan dokumen yang benar serta dapat dipertanggungjawabkan.',
        '2. Verifikasi. Pendaftaran dan dokumen akan diperiksa oleh Admin ACare. Pengajuan belum dianggap disetujui sebelum proses verifikasi selesai.',
        '3. Pelayanan. Teknisi yang diterima wajib menjaga komunikasi, bersikap profesional, dan melaksanakan pekerjaan sesuai pesanan serta standar layanan ACare.',
        '4. Keamanan akun. Teknisi bertanggung jawab menjaga kerahasiaan kata sandi dan tidak membagikan akses akun kepada pihak lain.',
        '5. Perubahan ketentuan. Ketentuan kemitraan dapat diperbarui. Perubahan resmi harus diinformasikan melalui kanal komunikasi ACare.',
      ],
    );
  }

  void _bukaKebijakanPrivasi() {
    _tampilkanDokumen(
      'Kebijakan Privasi',
      const [
        '1. Data yang dikumpulkan. ACare dapat meminta nama, nomor telepon, email, informasi kendaraan, data rekening, serta dokumen identitas dan pendukung untuk keperluan pendaftaran.',
        '2. Penggunaan data. Data digunakan untuk memproses pendaftaran, memverifikasi identitas dan dokumen, mengelola akun teknisi, serta mendukung operasional layanan.',
        '3. Perlindungan data. Data pribadi harus dikelola secara aman dan hanya diakses oleh pihak yang memiliki kewenangan sesuai kebutuhan operasional dan ketentuan yang berlaku.',
        '4. Hak pengguna. Teknisi dapat menghubungi pengelola ACare untuk meminta informasi mengenai data yang diproses atau menyampaikan permintaan terkait data pribadinya.',
        '5. Kontak. Tambahkan alamat email atau kanal resmi ACare untuk pertanyaan dan permintaan terkait privasi sebelum kebijakan ini dipublikasikan.',
      ],
    );
  }

  Widget tahapKetiga() {
    return _panel(          
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 2),
        const Center(
          child: Text(
            'Data Rekening Bank',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.teks),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Pilih Bank Penerima',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          value: bank,
          decoration: InputDecoration(
            prefixIcon: const Icon(
              Icons.account_balance_outlined,
              color: AppColors.biru,
              size: 18,
            ),
            filled: true,
            fillColor: AppColors.biruMuda,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.biruGaris),
            ),
          ),
          items: const [
            DropdownMenuItem(
              value: 'BNI (Bank Negara Indonesia)',
              child: Text(
                'BNI (Bank Negara Indonesia)',
                style: TextStyle(fontSize: 11),
              ),
            ),
            DropdownMenuItem(
              value: 'BRI (Bank Rakyat Indonesia)',
              child: Text(
                'BRI (Bank Rakyat Indonesia)',
                style: TextStyle(fontSize: 11),
              ),
            ),
            DropdownMenuItem(
              value: 'BCA (Bank Central Asia)',
              child: Text(
                'BCA (Bank Central Asia)',
                style: TextStyle(fontSize: 11),
              ),
            ),
            DropdownMenuItem(
              value: 'Mandiri',
              child: Text('Mandiri', style: TextStyle(fontSize: 11)),
            ),
          ],
          onChanged: (value) {
            if (value != null) setState(() => bank = value);
          },
        ),
        const SizedBox(height: 11),
        input(
          label: 'Nomor Rekening',
          hint: 'Masukkan nomor rekening',
          icon: Icons.credit_card_outlined,
          controller: nomorRekening,
          keyboard: TextInputType.number,
          validator: dgnServer('no_rekening'),
        ),
        input(
          label: 'Nama Pemilik Rekening',
          hint: 'Masukkan nama pemilik rekening',
          icon: Icons.person_outline,
          controller: namaPemilik,
          validator: dgnServer('atas_nama'),
        ),
        const SizedBox(height: 3),
        Material(
          type: MaterialType.transparency,
          child: CheckboxListTile(
            value: setuju,
            onChanged: (value) {
              setState(() => setuju = value ?? false);
            },
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: AppColors.biru,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Saya menyetujui',
                  style: TextStyle(fontSize: 11, color: Colors.black54),
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    InkWell(
                      onTap: _bukaSyaratKemitraan,
                      child: const Text(
                        'Syarat & Ketentuan Kemitraan Teknisi',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.biru,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                    const Text(' serta ', style: TextStyle(fontSize: 11)),
                    InkWell(
                      onTap: _bukaKebijakanPrivasi,
                      child: const Text(
                        'Kebijakan Privasi',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.biru,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 9),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            tombol(teks: 'Kembali', aksi: kembali, utama: false),
            tombol(teks: 'Registrasi', aksi: lanjut, aktif: _tahapValid),
          ],
        ),
      ],
      ),
    );
  }

  Widget isiTahap() {
    switch (tahap) {
      case 1:
        return tahapPertama();
      case 2:
        return tahapKedua();
      default:
        return tahapKetiga();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: tahap == 1 || _terdaftar,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) kembali();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final lebar = constraints.maxWidth;
            final paddingHorizontal = lebar < 360 ? 14.0 : 20.0;

            return Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: _LatarPainter()),
                ),
                SafeArea(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      paddingHorizontal,
                      10,
                      paddingHorizontal,
                      18,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 470),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              height: 62,
                              child: Image.asset(
                                'assets/images/logo-acare.png',
                                width: 100,
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) =>
                                    const SizedBox.shrink(),
                              ),
                            ),
                            _stepper(),
                            Form(
                              key: formKey,
                              autovalidateMode:
                                  AutovalidateMode.onUserInteraction,
                              onChanged: periksaForm,
                              child: isiTahap(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LatarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();

    paint.color = AppColors.biru;
    final atas = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.62, 0)
      ..lineTo(0, size.height * 0.16)
      ..close();
    canvas.drawPath(atas, paint);

    paint.color = AppColors.biruGaris;
    final atasMuda = Path()
      ..moveTo(0, size.height * 0.07)
      ..quadraticBezierTo(
        size.width * 0.25,
        size.height * 0.04,
        size.width * 0.65,
        0,
      )
      ..lineTo(size.width * 0.82, 0)
      ..lineTo(0, size.height * 0.19)
      ..close();
    canvas.drawPath(atasMuda, paint);

  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
