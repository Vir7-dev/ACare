import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'hanya_angka.dart';

class AuthTextField extends StatefulWidget {
  final String hint;
  final IconData icon;
  final TextEditingController controller;
  final bool password;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;

  /// Petunjuk tepat di bawah kolom (mis. aturan kata sandi); diganti pesan
  /// galat di tempat yang sama bila isian belum sesuai.
  final String? helper;

  const AuthTextField({
    super.key,
    required this.hint,
    required this.icon,
    required this.controller,
    this.password = false,
    this.keyboardType,
    this.validator,
    this.textInputAction,
    this.helper,
  });

  @override
  State<AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends State<AuthTextField> {
  bool _sembunyi = true;

  /// Sudut 14 dan garis netral; biru (lebih tebal) saat kolom aktif supaya
  /// pengguna tahu kolom mana yang sedang diisi.
  OutlineInputBorder _border(Color warna, {double tebal = 1}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: warna, width: tebal),
      );

  /// Ikon ikut biru saat kolom aktif, merah saat ada galat.
  static final _warnaIkon = WidgetStateColor.resolveWith((s) {
    if (s.contains(WidgetState.error)) return AppColors.merah;
    if (s.contains(WidgetState.focused)) return AppColors.biru;
    return AppColors.teksSamar;
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: widget.password && _sembunyi,
      keyboardType: widget.keyboardType,
      // Kolom telepon/angka hanya menerima digit.
      inputFormatters: hanyaAngka(widget.keyboardType),
      textInputAction: widget.textInputAction,
      validator: widget.validator,
      style: const TextStyle(fontSize: 14),
      decoration: InputDecoration(
        // Label tetap terlihat (mengecil di atas) setelah kolom diisi, jadi
        // pengguna tidak perlu mengingat kolom mana yang sedang diisi.
        labelText: widget.hint,
        labelStyle: const TextStyle(fontSize: 13, color: AppColors.teksSamar),
        floatingLabelStyle: WidgetStateTextStyle.resolveWith(
          (s) => TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: s.contains(WidgetState.error)
                ? AppColors.merah
                : s.contains(WidgetState.focused)
                ? AppColors.biru
                : AppColors.teksSamar,
          ),
        ),
        helperText: widget.helper,
        helperMaxLines: 2,
        helperStyle: const TextStyle(fontSize: 11, color: AppColors.teksSamar),
        errorMaxLines: 2,
        filled: true,
        fillColor: Colors.white,
        prefixIcon: Icon(widget.icon, size: 22),
        prefixIconColor: _warnaIkon,
        suffixIcon: widget.password
            ? IconButton(
                tooltip: _sembunyi
                    ? 'Tampilkan kata sandi'
                    : 'Sembunyikan kata sandi',
                icon: Icon(
                  _sembunyi
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: AppColors.teksSamar,
                  size: 20,
                ),
                onPressed: () => setState(() => _sembunyi = !_sembunyi),
              )
            : null,
        contentPadding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
        hoverColor: Colors.transparent,
        enabledBorder: _border(AppColors.garis),
        focusedBorder: _border(AppColors.biru, tebal: 1.6),
        errorBorder: _border(AppColors.merah),
        focusedErrorBorder: _border(AppColors.merah, tebal: 1.6),
      ),
    );
  }
}

/// Gaya kolom isian yang sama dengan [AuthTextField], untuk kolom yang tidak
/// memakai widget itu (kode verifikasi, kolom di dialog): sudut 14, garis
/// netral, biru saat aktif, merah saat galat.
InputDecoration gayaKolom({
  String? label,
  String? hint,
  Widget? suffixIcon,
  String? counterText,
}) {
  OutlineInputBorder garis(Color warna, [double tebal = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: warna, width: tebal),
      );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    counterText: counterText,
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: Colors.white,
    hoverColor: Colors.transparent,
    errorMaxLines: 2,
    contentPadding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
    enabledBorder: garis(AppColors.garis),
    focusedBorder: garis(AppColors.biru, 1.6),
    errorBorder: garis(AppColors.merah),
    focusedErrorBorder: garis(AppColors.merah, 1.6),
  );
}
