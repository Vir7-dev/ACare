import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/dokumen_ketentuan.dart';
import '../../widgets/auth_button.dart';
import '../../widgets/auth_header.dart';
import '../../widgets/auth_text_field.dart';
import '../../widgets/wave_background.dart';
import '../../widgets/validasi_form.dart';

class DaftarPage extends StatefulWidget {
  const DaftarPage({super.key});

  @override
  State<DaftarPage> createState() => _DaftarPageState();
}

class _DaftarPageState extends State<DaftarPage> with PantauForm<DaftarPage> {
  @override
  GlobalKey<FormState> get kunciForm => _formKey;

  final _formKey = GlobalKey<FormState>();
  final _nama = TextEditingController();
  final _telepon = TextEditingController();
  final _email = TextEditingController();
  final _sandi = TextEditingController();
  final _verifikasi = TextEditingController();

  @override
  void dispose() {
    _nama.dispose();
    _telepon.dispose();
    _email.dispose();
    _sandi.dispose();
    _verifikasi.dispose();
    super.dispose();
  }

  String? _wajib(String? v, String label) =>
      (v == null || v.trim().isEmpty) ? '$label wajib diisi' : null;

  bool _memproses = false;

  /// Galat dari server per kolom (misal email sudah terdaftar). Ditampilkan
  /// di bawah kolomnya dan hilang begitu kolom diubah.
  Map<String, String> _galatServer = {};

  /// Nilai kolom saat galat server diterima.
  Map<String, String> _nilaiGalat = {};

  /// Galat server hanya untuk nilai yang dikirim; hilang begitu diubah.
  String? _server(String kolom, String? v) {
    final galat = _galatServer[kolom];
    if (galat == null) return null;
    final dikirim = _nilaiGalat.putIfAbsent(kolom, () => v ?? '');
    return v == dikirim ? galat : null;
  }

  Future<void> _daftar() async {
    if (_memproses) return;
    setState(() => _galatServer = {});
    if (!_formKey.currentState!.validate()) return;
    setState(() => _memproses = true);
    try {
      await AuthService.daftarPelanggan(
        nama: _nama.text,
        telepon: _telepon.text,
        email: _email.text,
        kataSandi: _sandi.text,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _memproses = false;
        _galatServer = e.galatKolom;
        _nilaiGalat = {};
      });
      if (e.galatKolom.isEmpty) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.pesan)));
      } else {
        _formKey.currentState!.validate();
        periksaForm();
      }
      return;
    }
    if (!mounted) return;
    setState(() => _memproses = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Pendaftaran berhasil, silakan masuk')),
    );
    Navigator.of(context).pop();
  }

  // Tautan sebaris di dalam kalimat. WidgetSpan dipakai (bukan
  // TapGestureRecognizer) agar tidak perlu dispose dan tetap punya efek ketuk.
  InlineSpan _tautan(String teks, VoidCallback onTap) => WidgetSpan(
    alignment: PlaceholderAlignment.baseline,
    baseline: TextBaseline.alphabetic,
    child: Semantics(
      link: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Text(
          teks,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            height: 1.6,
            fontWeight: FontWeight.w700,
            color: AppColors.biruTua,
            decoration: TextDecoration.underline,
            decorationColor: AppColors.biruTua,
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: WaveBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AuthHeader(),
                  const SizedBox(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                    decoration: BoxDecoration(
                      color: AppColors.latar,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1F000000),
                          blurRadius: 16,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      onChanged: periksaForm,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Daftar Akun',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Bergabung dengan ACare dan nikmati\nkemudahan merawat AC',
                            style: GoogleFonts.plusJakartaSans(fontSize: 12),
                          ),
                          const SizedBox(height: 20),
                          AuthTextField(
                            hint: 'Nama',
                            icon: Icons.person_outline,
                            controller: _nama,
                            textInputAction: TextInputAction.next,
                            validator: (v) =>
                                _wajib(v, 'Nama') ?? _server('nama', v),
                          ),
                          const SizedBox(height: 12),
                          AuthTextField(
                            hint: 'Nomor Telepon',
                            icon: Icons.phone_outlined,
                            controller: _telepon,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            validator: (v) {
                              final salah = _wajib(v, 'Nomor telepon');
                              if (salah != null) return salah;
                              final digit = v!.replaceAll(RegExp(r'\D'), '');
                              return digit.length < 9
                                  ? 'Nomor telepon tidak valid'
                                  : _server('no_telepon', v);
                            },
                          ),
                          const SizedBox(height: 12),
                          AuthTextField(
                            hint: 'Email',
                            icon: Icons.mail_outline,
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            validator: (v) {
                              final salah = _wajib(v, 'Email');
                              if (salah != null) return salah;
                              final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                  .hasMatch(v!.trim());
                              return ok
                                  ? _server('email', v)
                                  : 'Format email tidak valid';
                            },
                          ),
                          const SizedBox(height: 12),
                          AuthTextField(
                            hint: 'Kata Sandi',
                            icon: Icons.lock_outline,
                            controller: _sandi,
                            password: true,
                            textInputAction: TextInputAction.next,
                            validator: (v) {
                              final salah = _wajib(v, 'Kata sandi');
                              if (salah != null) return salah;
                              return v!.length < 8
                                  ? 'Kata sandi minimal 8 karakter'
                                  : _server('kata_sandi', v);
                            },
                          ),
                          const SizedBox(height: 12),
                          AuthTextField(
                            hint: 'Verifikasi Kata Sandi',
                            icon: Icons.lock_outline,
                            controller: _verifikasi,
                            password: true,
                            textInputAction: TextInputAction.done,
                            validator: (v) => v != _sandi.text
                                ? 'Kata sandi tidak sama'
                                : null,
                          ),
                          const SizedBox(height: 24),
                          AuthButton(
                            label: _memproses ? 'Memproses...' : 'Daftar',
                            onPressed: formValid ? _daftar : null,
                            memproses: _memproses,
                          ),
                          const SizedBox(height: 16),
                          // Tautan dokumen bisa diketuk (dulu hanya teks
                          // berwarna tanpa aksi).
                          // Satu paragraf rata tengah supaya tautan mengalir
                          // bersama kalimatnya, bukan tombol yang terpisah.
                          SizedBox(
                            width: double.infinity,
                            child: Text.rich(
                              TextSpan(
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  height: 1.6,
                                  color: AppColors.teksSamar,
                                ),
                                children: [
                                  const TextSpan(
                                    text: 'Dengan mendaftar, Anda menyetujui ',
                                  ),
                                  _tautan(
                                    'Syarat dan Ketentuan',
                                    () => tampilkanDokumen(
                                      context,
                                      'Syarat dan Ketentuan',
                                      syaratPelanggan,
                                    ),
                                  ),
                                  const TextSpan(text: ' serta '),
                                  _tautan(
                                    'Kebijakan Privasi',
                                    () => tampilkanDokumen(
                                      context,
                                      'Kebijakan Privasi',
                                      privasiPelanggan,
                                    ),
                                  ),
                                ],
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          // Tautan ke Masuk ada di dalam kartu (seperti
                          // "Belum punya akun?" di halaman Masuk) agar tidak
                          // bertumpuk dengan gelombang latar belakang.
                          const SizedBox(height: 16),
                          const Divider(height: 1, color: AppColors.garis),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Sudah punya akun?',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  color: AppColors.teksSamar,
                                ),
                              ),
                              TextButton(
                                key: const Key('tautan-masuk'),
                                onPressed: () => Navigator.of(context).pop(),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.biruTua,
                                  minimumSize: const Size(0, 40),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  textStyle: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                child: const Text('Masuk'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
