import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/auth_button.dart';
import '../../widgets/auth_text_field.dart';
import 'ubah_kata_sandi_page.dart' show validasiKataSandi;
import '../../widgets/validasi_form.dart';

/// Lupa kata sandi: kode verifikasi 6 digit dikirim ke email akun, lalu
/// pengguna membuat kata sandi baru. Mengembalikan `true` bila berhasil.
class LupaKataSandiPage extends StatefulWidget {
  /// Email yang sudah diisi di layar Masuk (bila ada).
  final String? email;

  const LupaKataSandiPage({super.key, this.email});

  @override
  State<LupaKataSandiPage> createState() => _LupaKataSandiPageState();
}

class _LupaKataSandiPageState extends State<LupaKataSandiPage> {
  static const _jedaKirimUlang = 60;

  final _formEmail = GlobalKey<FormState>();
  final _formBaru = GlobalKey<FormState>();
  late final _email = TextEditingController(
    text: (widget.email ?? '').contains('@') ? widget.email : '',
  );
  final _kode = TextEditingController();
  final _sandi = TextEditingController();
  final _ulangi = TextEditingController();

  /// Tahap 2 (isi kode dan kata sandi baru) setelah kode dikirim.
  bool _kodeTerkirim = false;
  bool _memproses = false;
  int _sisaDetik = 0;
  Timer? _timer;

  /// Tombol hanya aktif bila isian tahapnya sudah valid.
  bool _emailValid = false;
  bool _baruValid = false;

  @override
  void initState() {
    super.initState();
    // Email terisi dari layar Masuk.
    WidgetsBinding.instance.addPostFrameCallback((_) => _periksaEmail());
  }

  void _periksaEmail() {
    if (!mounted) return;
    final v = isianValid(_formEmail);
    if (v != _emailValid) setState(() => _emailValid = v);
  }

  void _periksaBaru() {
    if (!mounted) return;
    final v = isianValid(_formBaru);
    if (v != _baruValid) setState(() => _baruValid = v);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _kode.dispose();
    _sandi.dispose();
    _ulangi.dispose();
    super.dispose();
  }

  void _pesan(String teks) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(teks)));

  void _mulaiHitungMundur() {
    _timer?.cancel();
    setState(() => _sisaDetik = _jedaKirimUlang);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _sisaDetik--);
      if (_sisaDetik <= 0) t.cancel();
    });
  }

  Future<void> _kirimKode() async {
    if (!_kodeTerkirim && !_formEmail.currentState!.validate()) return;
    setState(() => _memproses = true);
    try {
      final pesan = await AuthService.mintaKodeReset(_email.text);
      if (!mounted) return;
      setState(() => _kodeTerkirim = true);
      _mulaiHitungMundur();
      _pesan(pesan);
    } on ApiException catch (e) {
      if (mounted) _pesan(e.pesan);
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  Future<void> _simpan() async {
    if (!_formBaru.currentState!.validate()) return;
    setState(() => _memproses = true);
    try {
      await AuthService.aturUlangKataSandi(
        email: _email.text,
        kode: _kode.text,
        baru: _sandi.text,
      );
      if (!mounted) return;
      _pesan(
        'Kata sandi berhasil diubah. Silakan masuk dengan kata sandi baru.',
      );
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) _pesan(e.pesan);
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  String? _validasiEmail(String? v) {
    final teks = v?.trim() ?? '';
    if (teks.isEmpty) return 'Email wajib diisi';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(teks)) {
      return 'Masukkan email yang valid';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lupa Kata Sandi'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Center(
              child: Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: AppColors.biruMuda,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _kodeTerkirim
                      ? Icons.mark_email_read_outlined
                      : Icons.lock_reset,
                  size: 36,
                  color: AppColors.biruTua,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _kodeTerkirim ? 'Cek email kamu' : 'Atur ulang kata sandi',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _kodeTerkirim
                  ? 'Masukkan 6 digit kode yang kami kirim ke '
                        '${_email.text.trim()}, lalu buat kata sandi baru.'
                  : 'Masukkan email akunmu. Kami akan mengirim kode '
                        'verifikasi untuk membuat kata sandi baru.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: AppColors.teksSamar,
              ),
            ),
            const SizedBox(height: 24),
            if (!_kodeTerkirim) _tahapEmail() else _tahapKode(),
          ],
        ),
      ),
    );
  }

  Widget _tahapEmail() => Form(
    key: _formEmail,
    autovalidateMode: AutovalidateMode.onUserInteraction,
    onChanged: _periksaEmail,
    child: Column(
      children: [
        AuthTextField(
          hint: 'Email',
          icon: Icons.mail_outline,
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          validator: _validasiEmail,
        ),
        const SizedBox(height: 24),
        AuthButton(
          label: _memproses ? 'Mengirim...' : 'Kirim Kode Verifikasi',
          onPressed: _emailValid ? _kirimKode : null,
          memproses: _memproses,
        ),
      ],
    ),
  );

  Widget _tahapKode() => Form(
    key: _formBaru,
    autovalidateMode: AutovalidateMode.onUserInteraction,
    onChanged: _periksaBaru,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          key: const Key('kode-verifikasi'),
          controller: _kode,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: GoogleFonts.plusJakartaSans(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: 8,
          ),
          decoration: InputDecoration(
            hintText: '••••••',
            counterText: '',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
          validator: (v) =>
              (v ?? '').length == 6 ? null : 'Masukkan 6 digit kode verifikasi',
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _sisaDetik > 0 || _memproses ? null : _kirimKode,
            child: Text(
              _sisaDetik > 0
                  ? 'Kirim ulang kode ($_sisaDetik detik)'
                  : 'Kirim ulang kode',
            ),
          ),
        ),
        const SizedBox(height: 8),
        AuthTextField(
          hint: 'Kata sandi baru',
          icon: Icons.lock_outline,
          controller: _sandi,
          password: true,
          textInputAction: TextInputAction.next,
          helper: 'Minimal 8 karakter dan mengandung huruf serta angka.',
          validator: validasiKataSandi,
        ),
        const SizedBox(height: 16),
        AuthTextField(
          hint: 'Ulangi kata sandi baru',
          icon: Icons.lock_outline,
          controller: _ulangi,
          password: true,
          textInputAction: TextInputAction.done,
          validator: (v) =>
              v != _sandi.text ? 'Konfirmasi kata sandi tidak sama' : null,
        ),
        const SizedBox(height: 24),
        AuthButton(
          label: _memproses ? 'Menyimpan...' : 'Simpan Kata Sandi Baru',
          onPressed: _baruValid ? _simpan : null,
          memproses: _memproses,
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _memproses
              ? null
              : () => setState(() {
                  _kodeTerkirim = false;
                  _kode.clear();
                }),
          child: const Text('Ganti email'),
        ),
      ],
    ),
  );
}
