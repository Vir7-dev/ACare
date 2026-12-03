import 'package:flutter/material.dart';

import 'package:image_picker/image_picker.dart';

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

  /// Pendaftaran sudah terkirim; halaman boleh ditutup dari tahap mana pun.
  bool _terdaftar = false;
  bool sembunyikanPassword = true;
  bool setuju = false;

  final nama = TextEditingController();
  final telepon = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final jenisKendaraan = TextEditingController();
  final platNomor = TextEditingController();
  final nomorRekening = TextEditingController();
  final namaPemilik = TextEditingController();

  String bank = 'BNI (Bank Negara Indonesia)';
  bool mengirim = false;

  /// Dokumen verifikasi yang wajib diunggah (sesuai SKPPL & Figma).
  static const daftarDokumen = {
    'cv': 'CV',
    'lamaran_kerja': 'Lamaran Kerja',
    'ktp': 'KTP',
    'ijazah': 'Ijazah',
    'pas_foto': 'Pas Foto',
  };

  /// Batas ukuran tiap dokumen.
  static const int maksUkuranByte = 5 * 1024 * 1024;

  /// Berkas yang sudah dipilih per jenis dokumen.
  final Map<String, XFile> dokumen = {};

  /// Galat dari server per kolom (misal email sudah terdaftar).
  Map<String, String> galatServer = {};

  /// Kolom tahap 1 & 3, untuk kembali ke tahap yang galat.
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

  /// Tombol lanjut tahap ini aktif bila isiannya sudah valid.
  bool get _tahapValid => switch (tahap) {
    1 => formValid,
    2 => daftarDokumen.keys.every(dokumen.containsKey),
    _ => formValid && setuju,
  };

  void _keTahap(int t) {
    setState(() => tahap = t);
    // Isian tahap baru dibangun dulu, baru diperiksa.
    WidgetsBinding.instance.addPostFrameCallback((_) => periksaForm());
  }

  void lanjut() {
    // Galat server lama dibuang; pengguna mungkin sudah memperbaikinya.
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
          'Akun kamu menunggu verifikasi Admin. Kami akan mengirim '
          'notifikasi setelah dokumenmu selesai diperiksa, biasanya '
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
    // Pendaftaran selesai: tutup halaman langsung ke Masuk, bukan mundur
    // ke tahap sebelumnya.
    setState(() => _terdaftar = true);
    // Tunggu PopScope dibangun ulang (canPop = true) sebelum menutup.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  /// Galat kolom ditampilkan di tahapnya; galat dokumen atau koneksi lewat
  /// snackbar.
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

  /// Validator kolom: aturan lokal dulu, lalu galat dari server.
  String? Function(String?) dgnServer(
    String kolom, [
    String? Function(String?)? lokal,
  ]) => (v) {
    final salah = (lokal ?? wajib)(v);
    if (salah != null) return salah;
    final galat = galatServer[kolom];
    if (galat == null) return null;
    // Galat server berlaku untuk nilai yang dikirim saja; begitu kolom
    // diubah, galat hilang dan tombol bisa ditekan lagi.
    final dikirim = nilaiGalat.putIfAbsent(kolom, () => v ?? '');
    return v == dikirim ? galat : null;
  };

  /// Nilai kolom saat galat server diterima.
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
    if (!mounted) return;
    setState(() => dokumen[jenis] = berkas);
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
    String? Function(String?)? validator,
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
            keyboardType: keyboard,
            inputFormatters: hanyaAngka(keyboard),
            validator: validator ?? wajib,
            obscureText: passwordField && sembunyikanPassword,
            style: const TextStyle(fontSize: 12),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(fontSize: 11, color: Colors.black38),
              prefixIcon: Icon(icon, color: AppColors.biru, size: 18),
              suffixIcon: passwordField
                  ? IconButton(
                      tooltip: sembunyikanPassword
                          ? 'Tampilkan kata sandi'
                          : 'Sembunyikan kata sandi',
                      onPressed: () {
                        setState(() {
                          sembunyikanPassword = !sembunyikanPassword;
                        });
                      },
                      icon: Icon(
                        sembunyikanPassword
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
        elevation: utama ? 1 : 0,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            judul,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 7),
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: double.infinity,
              height: 86,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.black26),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.cloud_upload_outlined,
                    size: 32,
                    color: Colors.black38,
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          file ?? 'Unggah $judul',
                          style: const TextStyle(fontSize: 11),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'Foto JPG atau PNG | Maks. 5 MB',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.teksSamar,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget tahapPertama() {
    return Column(
      children: [
        const Text(
          'ACare',
          style: TextStyle(
            fontSize: 36,
            fontWeight: FontWeight.bold,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 1),
        const Text(
          'Aplikasi Layanan AC yang Cepat dan Terpercaya',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11),
        ),
        const SizedBox(height: 24),
        const Text(
          'Informasi Pribadi',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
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
        const SizedBox(height: 10),
        const Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Kendaraan Operasional',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 4),
        const Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Ditampilkan ke pelanggan agar mudah mengenali kamu saat datang.',
            style: TextStyle(fontSize: 11, color: AppColors.teksSamar),
          ),
        ),
        const SizedBox(height: 12),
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
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: tombol(teks: 'Selanjutnya', aksi: lanjut, aktif: _tahapValid),
        ),
        const SizedBox(height: 14),
        const Text(
          'Dengan Mendaftar Anda Menyetujui',
          style: TextStyle(fontSize: 11, color: Colors.black45),
        ),
        const Text(
          'Syarat dan Ketentuan ACare',
          style: TextStyle(fontSize: 11, color: AppColors.biru),
        ),
        const SizedBox(height: 8),
        // Jalan kembali ke halaman Masuk (sama dengan Daftar pelanggan).
        Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('Sudah punya akun? Masuk'),
          ),
        ),
      ],
    );
  }

  Widget tahapKedua() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        const Center(
          child: Text(
            'Unggah Dokumen',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 24),
        for (final d in daftarDokumen.entries)
          uploadFoto(
            judul: d.value,
            file: dokumen[d.key] == null ? null : namaBerkas(dokumen[d.key]!),
            onTap: () => pilihDokumen(d.key),
          ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.biruMuda,
            border: Border.all(color: AppColors.biruGaris),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ⓘ Tips',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.biru,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 7),
              Text(
                '• Semua dokumen harus jelas dan tidak buram',
                style: TextStyle(fontSize: 11, color: Colors.black54),
              ),
              Text(
                '• Foto dokumen secara utuh, tidak terpotong',
                style: TextStyle(fontSize: 11, color: Colors.black54),
              ),
              Text(
                '• Ukuran tiap berkas maksimal 5 MB',
                style: TextStyle(fontSize: 11, color: Colors.black54),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            tombol(teks: 'Kembali', aksi: kembali, utama: false),
            tombol(teks: 'Selanjutnya', aksi: lanjut, aktif: _tahapValid),
          ],
        ),
      ],
    );
  }

  Widget tahapKetiga() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        const Center(
          child: Text(
            'Data Rekening Bank',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 25),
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
        const SizedBox(height: 15),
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
        const SizedBox(height: 8),
        // Material transparan supaya efek sentuh ListTile tidak tertutup
        // latar putih kartu (menghilangkan peringatan debug Flutter).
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
            title: const Text.rich(
              TextSpan(
                style: TextStyle(fontSize: 11, color: Colors.black54),
                children: [
                  TextSpan(text: 'Saya Menyetujui '),
                  TextSpan(
                    text: 'Syarat & Ketentuan Kemitraan Teknisi',
                    style: TextStyle(
                      color: AppColors.biru,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                  TextSpan(text: ' serta '),
                  TextSpan(
                    text: 'Kebijakan Privasi',
                    style: TextStyle(
                      color: AppColors.biru,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            tombol(teks: 'Kembali', aksi: kembali, utama: false),
            tombol(teks: 'Registrasi', aksi: lanjut, aktif: _tahapValid),
          ],
        ),
      ],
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
    // Tombol/gesture kembali di tahap 2-3 mundur satu tahap (isian tetap
    // tersimpan); di tahap 1 kembali ke halaman masuk.
    return PopScope(
      canPop: tahap == 1 || _terdaftar,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) kembali();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SizedBox(
                width: double.infinity,
                height: constraints.maxHeight,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(painter: _LatarPainter()),
                    ),
                    SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 95, 18, 30),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 400),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.fromLTRB(15, 22, 15, 18),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.12),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Form(
                              key: formKey,
                              autovalidateMode:
                                  AutovalidateMode.onUserInteraction,
                              onChanged: periksaForm,
                              child: isiTahap(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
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

    paint.color = AppColors.biru;
    final bawah = Path()
      ..moveTo(0, size.height * 0.92)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height * 1.02,
        size.width,
        size.height * 0.87,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(bawah, paint);

    paint.color = AppColors.biruGaris;
    final bawahMuda = Path()
      ..moveTo(0, size.height * 0.89)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height,
        size.width,
        size.height * 0.84,
      )
      ..lineTo(size.width, size.height * 0.93)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height * 1.04,
        0,
        size.height * 0.98,
      )
      ..close();
    canvas.drawPath(bawahMuda, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
