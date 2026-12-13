import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:acare_mobile/pages/pelanggan/daftar_page.dart';
import 'package:acare_mobile/pages/pelanggan/kelola_alamat_page.dart';
import 'package:acare_mobile/pages/role_select_page.dart';
import 'package:acare_mobile/pages/teknisi/registrasi_teknisi_page.dart';
import 'package:acare_mobile/widgets/peta_lokasi.dart';

import 'support/server_palsu.dart';

/// Constraints (tombol aktif setelah form valid, kolom hanya angka) dan
/// Easy Reversal (tombol kembali, batalkan hapus alamat).
void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    PetaLokasi.aktif = false;
  });

  void ukuranHp(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  VoidCallback? tombol(WidgetTester tester, String teks) => tester
      .widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text(teks),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        ),
      )
      .onPressed;

  testWidgets('Pilih peran -> Masuk -> kembali ke pilih peran', (tester) async {
    ukuranHp(tester);
    await tester.pumpWidget(const MaterialApp(home: RoleSelectPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lanjutkan'));
    await tester.pumpAndSettle();
    expect(find.text('Selamat Datang!'), findsOneWidget);

    await tester.tap(find.byTooltip('Kembali ke pilih peran'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk sebagai'), findsOneWidget);
  });

  testWidgets('Daftar: tombol nonaktif sampai valid, validasi saat '
      'mengetik, telepon hanya angka, bisa kembali', (tester) async {
    ukuranHp(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const DaftarPage()),
              ),
              child: const Text('buka'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();

    expect(tombol(tester, 'Daftar'), isNull);

    final f = find.byType(TextFormField);
    // Huruf dan simbol di kolom telepon dibuang.
    await tester.enterText(f.at(1), '08ab12-34x5678');
    await tester.pump();
    expect(
      tester.widget<TextFormField>(f.at(1)).controller!.text,
      '0812345678',
    );

    // Pesan galat tampil saat mengetik, sebelum menekan tombol.
    await tester.enterText(f.at(2), 'bukan-email');
    await tester.pump();
    expect(find.text('Format email tidak valid'), findsOneWidget);
    expect(tombol(tester, 'Daftar'), isNull);

    await tester.enterText(f.at(0), 'Orang Baru');
    await tester.enterText(f.at(2), 'baru@gmail.com');
    await tester.enterText(f.at(3), 'rahasia123');
    await tester.enterText(f.at(4), 'rahasia123');
    await tester.pump();
    expect(find.text('Format email tidak valid'), findsNothing);
    expect(tombol(tester, 'Daftar'), isNotNull);

    await tester.ensureVisible(find.byKey(const Key('tautan-masuk')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('tautan-masuk')));
    await tester.pumpAndSettle();
    expect(find.text('buka'), findsOneWidget);
  });

  testWidgets('Daftar: email terdaftar ditandai, hilang saat diubah, '
      'tombol aktif lagi', (tester) async {
    ukuranHp(tester);
    await tester.pumpWidget(const MaterialApp(home: DaftarPage()));
    final f = find.byType(TextFormField);
    await tester.enterText(f.at(0), 'Orang Lain');
    await tester.enterText(f.at(1), '081999999999');
    await tester.enterText(f.at(2), 'pelanggan@gmail.com');
    await tester.enterText(f.at(3), 'rahasia123');
    await tester.enterText(f.at(4), 'rahasia123');
    await tester.pump();
    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();

    expect(find.text('Email sudah terdaftar.'), findsOneWidget);
    expect(tombol(tester, 'Daftar'), isNull);

    await tester.enterText(f.at(2), 'dina.baru@gmail.com');
    await tester.pump();
    expect(find.text('Email sudah terdaftar.'), findsNothing);
    expect(tombol(tester, 'Daftar'), isNotNull);
  });

  testWidgets('Registrasi teknisi: kembali mundur satu tahap, lalu ke '
      'halaman sebelumnya', (tester) async {
    ukuranHp(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const RegistrasiTeknisiPage(),
                ),
              ),
              child: const Text('halaman masuk'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('halaman masuk'));
    await tester.pumpAndSettle();

    expect(tombol(tester, 'Selanjutnya'), isNull);
    Future<void> isi(String hint, String teks) =>
        tester.enterText(find.widgetWithText(TextFormField, hint), teks);
    await isi('Masukkan nama lengkap', 'Budi Teknisi');
    await isi('Masukkan nomor telepon', '0813abc77778888');
    await isi('Masukkan email', 'budi.teknisi@gmail.com');
    await isi('Minimal 8 karakter', 'rahasia123');
    await isi('Masukkan ulang kata sandi', 'rahasia123');
    await isi('Contoh: Honda Beat', 'Honda Beat');
    await isi('Contoh: BP 1234 AC', 'BP 1 AA');
    await tester.pump();
    expect(find.text('081377778888'), findsOneWidget);
    expect(tombol(tester, 'Selanjutnya'), isNotNull);

    await tester.ensureVisible(find.text('Selanjutnya'));
    await tester.pump();
    await tester.tap(find.text('Selanjutnya'));
    await tester.pumpAndSettle();
    expect(find.text('Unggah Dokumen'), findsOneWidget);

    // Kembali dari tahap 2 -> tahap 1, isian tetap ada.
    await tester.ensureVisible(find.text('Kembali'));
    await tester.pump();
    await tester.tap(find.text('Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('Budi Teknisi'), findsOneWidget);

    // Tahap 1 -> halaman sebelumnya.
    // Tautan "Sudah punya akun? Masuk": teks dan tombol terpisah.
    final masuk = find.widgetWithText(TextButton, 'Masuk');
    await tester.ensureVisible(masuk);
    await tester.pump();
    await tester.tap(masuk);
    await tester.pumpAndSettle();
    expect(find.text('halaman masuk'), findsOneWidget);
  });

  testWidgets('Hapus alamat bisa dibatalkan dari snackbar', (tester) async {
    ukuranHp(tester);
    await ServerPalsu.masukPelanggan();
    await tester.pumpWidget(const MaterialApp(home: KelolaAlamatPage()));
    await tester.pumpAndSettle();
    expect(find.text('Rumah'), findsOneWidget);

    await tester.tap(find.byTooltip('Hapus alamat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(find.text('"Rumah" dihapus'), findsOneWidget);
    expect(ServerPalsu.aktif.alamat[1], isEmpty);

    await tester.tap(find.text('Batalkan'));
    await tester.pumpAndSettle();
    expect(find.text('"Rumah" dikembalikan'), findsOneWidget);
    expect(find.text('Rumah'), findsOneWidget);
    expect(ServerPalsu.aktif.alamat[1]!.single['label'], 'Rumah');
    await tester.pump(const Duration(seconds: 5));
  });
}
