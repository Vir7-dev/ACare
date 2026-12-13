import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/auth_service.dart';
import '../../services/sesi_pengguna.dart';
import '../../theme/app_colors.dart';
import '../../widgets/auth_button.dart';
import '../../widgets/auth_header.dart';
import '../../widgets/auth_text_field.dart';
import '../../widgets/wave_background.dart';
import '../teknisi/registrasi_teknisi_page.dart';
import '../teknisi/teknisi_shell.dart';
import '../umum/lupa_kata_sandi_page.dart';
import '../umum/main_shell.dart';
import 'daftar_page.dart';
import '../../widgets/tombol_kembali.dart';
import '../../widgets/validasi_form.dart';

class MasukPage extends StatefulWidget {
  /// Peran yang dipilih di [RoleSelectPage]; menentukan halaman setelah masuk.
  final UserRole role;

  const MasukPage({super.key, this.role = UserRole.pelanggan});

  @override
  State<MasukPage> createState() => _MasukPageState();
}

class _MasukPageState extends State<MasukPage> with PantauForm<MasukPage> {
  @override
  GlobalKey<FormState> get kunciForm => _formKey;

  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _sandi = TextEditingController();
  bool _memproses = false;

  @override
  void initState() {
    super.initState();
    _isiEmailDariAkun();
  }

  Future<void> _isiEmailDariAkun() async {
    final e = await SesiPengguna.email();
    if (mounted && e != null && _email.text.isEmpty) _email.text = e;
  }

  Future<void> _bukaDaftar() async {
    // Teknisi mendaftar lewat form 3 tahap (data diri, dokumen, rekening).
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => widget.role == UserRole.teknisi
            ? const RegistrasiTeknisiPage()
            : const DaftarPage(),
      ),
    );
    // Setelah mendaftar, email langsung terisi di form masuk.
    await _isiEmailDariAkun();
  }

  @override
  void dispose() {
    _email.dispose();
    _sandi.dispose();
    super.dispose();
  }

  String? _wajib(String? v, String label) =>
      (v == null || v.trim().isEmpty) ? '$label wajib diisi' : null;

  /// Login memakai email yang terdaftar.
  String? _validasiEmail(String? v) {
    final teks = v?.trim() ?? '';
    if (teks.isEmpty) return 'Email wajib diisi';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(teks)) {
      return 'Masukkan email yang valid';
    }
    return null;
  }

  Future<void> _bukaLupaSandi() async {
    final berhasil = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => LupaKataSandiPage(email: _email.text.trim()),
      ),
    );
    if (berhasil != true) return;
    _sandi.clear();
    final e = await SesiPengguna.email();
    if (mounted && e != null) _email.text = e;
  }

  Future<void> _masuk() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _memproses = true);
    final hasil = await AuthService.login(
      _email.text,
      _sandi.text,
      widget.role,
    );
    if (!mounted) return;
    setState(() => _memproses = false);
    switch (hasil.status) {
      case HasilLogin.gagal:
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(hasil.pesan)));
        return;
      case HasilLogin.belumTerverifikasi:
        await _dialog(
          'Akun belum diverifikasi',
          'Akun Anda belum diverifikasi oleh Admin. Kami akan mengirim '
              'notifikasi setelah dokumen Anda selesai diperiksa.',
        );
        return;
      case HasilLogin.ditolak:
        final alasan = hasil.alasan?.trim() ?? '';
        await _dialog(
          'Pendaftaran ditolak',
          alasan.isEmpty
              ? 'Pendaftaran Anda ditolak Admin. Hubungi Pusat Bantuan '
                    'untuk informasi lebih lanjut.'
              : 'Pendaftaran Anda ditolak Admin dengan alasan:\n\n"$alasan"',
        );
        return;
      case HasilLogin.berhasil:
        break;
    }
    if (!mounted) return;
    // Buang pilih peran dan halaman masuk dari stack: Beranda harus jadi
    // halaman pertama. Alur yang kembali ke "halaman pertama" (batal mencari
    // teknisi, selesai bayar) dan tombol back di Beranda tidak boleh membuka
    // pilih peran lagi.
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => widget.role == UserRole.teknisi
            ? const TeknisiShell()
            : const MainShell(),
      ),
      (_) => false,
    );
  }

  Future<void> _dialog(String judul, String isi) => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(judul),
      content: Text(isi),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('OK'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: DenganTombolKembali(
        tooltip: 'Kembali ke pilih peran',
        child: WaveBackground(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AuthHeader(),
                    const SizedBox(height: 28),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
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
                              'Selamat Datang!',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Masuk untuk melanjutkan ke akun Anda',
                              style: GoogleFonts.plusJakartaSans(fontSize: 12),
                            ),
                            const SizedBox(height: 28),
                            AuthTextField(
                              hint: 'Email',
                              icon: Icons.person_outline,
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              validator: _validasiEmail,
                            ),
                            const SizedBox(height: 16),
                            AuthTextField(
                              hint: 'Kata Sandi',
                              icon: Icons.lock_outline,
                              controller: _sandi,
                              password: true,
                              textInputAction: TextInputAction.done,
                              validator: (v) => _wajib(v, 'Kata sandi'),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _memproses ? null : _bukaLupaSandi,
                                child: Text(
                                  'Lupa kata sandi?',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12,
                                    color: AppColors.biruTua,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            AuthButton(
                              label: _memproses ? 'Memproses...' : 'Masuk',
                              onPressed: formValid ? _masuk : null,
                              memproses: _memproses,
                            ),
                            const SizedBox(height: 24),
                            Center(
                              child: Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Belum punya akun? ',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12,
                                      color: AppColors.teksSamar,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: _bukaDaftar,
                                    child: Text(
                                      'Daftar Sekarang',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        color: AppColors.biruTua,
                                      ),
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
              ),
            ),
          ),
        ),
      ),
    );
  }
}
