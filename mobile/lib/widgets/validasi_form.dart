import 'package:flutter/widgets.dart';

/// `true` bila semua isian di dalam [Form] milik [kunci] valid, tanpa
/// menampilkan pesan galat. Dipakai untuk mengaktifkan tombol kirim hanya
/// saat form sudah benar (prinsip Constraints / Error Prevention).
///
/// Panggil dari `Form.onChanged` atau setelah frame, jangan saat build.
bool isianValid(GlobalKey<FormState> kunci) {
  final konteks = kunci.currentContext;
  if (konteks == null) return false;
  var valid = true;
  void periksa(Element e) {
    if (!valid) return;
    if (e is StatefulElement && e.state is FormFieldState) {
      if (!(e.state as FormFieldState).isValid) valid = false;
    }
    e.visitChildren(periksa);
  }

  konteks.visitChildElements(periksa);
  return valid;
}

/// Pantau validitas form untuk halaman: pasang [periksaForm] ke
/// `Form.onChanged` dan baca [formValid] untuk tombol kirim.
mixin PantauForm<T extends StatefulWidget> on State<T> {
  GlobalKey<FormState> get kunciForm;

  bool formValid = false;

  @override
  void initState() {
    super.initState();
    // Isian yang sudah terisi otomatis (misal email tersimpan).
    WidgetsBinding.instance.addPostFrameCallback((_) => periksaForm());
  }

  void periksaForm() {
    if (!mounted) return;
    final v = isianValid(kunciForm);
    if (v != formValid) setState(() => formValid = v);
  }
}
