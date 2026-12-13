import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:latlong2/latlong.dart';

import 'package:acare_mobile/pages/pelanggan/buat_pesanan_page.dart';
import 'package:acare_mobile/pages/pelanggan/masuk_page.dart';
import 'package:acare_mobile/pages/teknisi/teknisi_shell.dart';
import 'package:acare_mobile/services/auth_service.dart';
import 'package:acare_mobile/services/order_service.dart';
import 'package:acare_mobile/services/perangkat.dart';
import 'package:acare_mobile/services/teknisi_service.dart';
import 'package:acare_mobile/widgets/peta_lokasi.dart';

import 'support/server_palsu.dart';

/// Lupa kata sandi (kode email), chat dari sisi teknisi, dan foto kondisi
/// AC saat membuat pesanan.
void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    PetaLokasi.aktif = false;
  });

  void ukuranHp(WidgetTester tester, {double tinggi = 844}) {
    tester.view.physicalSize = Size(390, tinggi);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('Lupa kata sandi: kode email salah ditolak, kode benar '
      'mengganti kata sandi, lalu bisa masuk', (tester) async {
    ukuranHp(tester);
    await tester.pumpWidget(const MaterialApp(home: MasukPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lupa kata sandi?'));
    await tester.pumpAndSettle();
    expect(find.text('Atur ulang kata sandi'), findsOneWidget);

    // Email kosong: tombol kirim kode nonaktif.
    expect(
      tester
          .widget<ButtonStyleButton>(
            find.ancestor(
              of: find.text('Kirim Kode Verifikasi'),
              matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
            ),
          )
          .onPressed,
      isNull,
    );

    await tester.enterText(find.byType(TextFormField), 'pelanggan@gmail.com');
    await tester.pump();
    await tester.tap(find.text('Kirim Kode Verifikasi'));
    await tester.pumpAndSettle();
    expect(find.text('Cek email Anda'), findsOneWidget);
    expect(find.textContaining('Kirim ulang kode ('), findsOneWidget);
    expect(ServerPalsu.aktif.kodeReset['pelanggan@gmail.com'], isNotNull);

    final kode = find.byKey(const Key('kode-verifikasi'));
    final isian = find.byType(TextFormField);
    await tester.enterText(kode, '111111');
    await tester.enterText(isian.at(1), 'sandiBaru99');
    await tester.enterText(isian.at(2), 'sandiBaru99');
    await tester.pump();
    await tester.tap(find.text('Simpan Kata Sandi Baru'));
    await tester.pumpAndSettle();
    expect(
      find.text('Kode verifikasi salah atau sudah kedaluwarsa.'),
      findsOneWidget,
    );

    await tester.enterText(kode, ServerPalsu.kodeResetContoh);
    await tester.pump();
    await tester.tap(find.text('Simpan Kata Sandi Baru'));
    await tester.pumpAndSettle();
    // Kembali ke layar Masuk dengan email terisi.
    expect(find.text('Selamat Datang!'), findsOneWidget);
    expect(find.text('pelanggan@gmail.com'), findsOneWidget);

    final lama = await AuthService.login(
      'pelanggan@gmail.com',
      ServerPalsu.sandiContoh,
      UserRole.pelanggan,
    );
    expect(lama.berhasil, isFalse);
    final baru = await AuthService.login(
      'pelanggan@gmail.com',
      'sandiBaru99',
      UserRole.pelanggan,
    );
    expect(baru.berhasil, isTrue);

    // Selesaikan hitung mundur "kirim ulang" yang sudah ditutup.
    await tester.pump(const Duration(minutes: 1));
  });

  testWidgets('Teknisi bisa chat pelanggan dari halaman pengerjaan', (
    tester,
  ) async {
    final layanan = TeknisiService.instance..reset();
    addTearDown(layanan.reset);
    Perangkat.koordinatSaatIni = () async => const LatLng(1.135, 104.045);
    ukuranHp(tester, tinggi: 2000);
    ServerPalsu.aktif.tawarkan();
    await ServerPalsu.masukTeknisi();
    await tester.pumpWidget(const MaterialApp(home: TeknisiShell()));
    await tester.pump();
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    await tester.tap(find.text('Terima Pesanan'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Chat pelanggan'));
    await tester.pumpAndSettle();

    expect(find.text('Pelanggan ACare'), findsOneWidget);
    expect(find.text('Dina Safitri'), findsOneWidget);
    await tester.tap(find.text('Saya sedang menuju lokasi.'));
    await tester.pumpAndSettle();
    // Pesan cepat terkirim (chip + gelembung) dan dibalas.
    expect(find.text('Saya sedang menuju lokasi.'), findsNWidgets(2));
    expect(
      ServerPalsu.aktif.chat.values.single.single['isi'],
      'Saya sedang menuju lokasi.',
    );
    // Balasan pelanggan diambil pemeriksaan berkala.
    ServerPalsu.aktif.chat.values.single.add({
      'id': 99,
      'dari': 1,
      'isi': 'Baik, Pak. Saya tunggu.',
      'waktu': DateTime(2026, 11, 26, 14, 31).toIso8601String(),
    });
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text('Baik, Pak. Saya tunggu.'), findsOneWidget);

    layanan.reset();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Foto kondisi AC dipilih dari galeri, tampil, lalu dihapus', (
    tester,
  ) async {
    Perangkat.ambilFoto = () async =>
        XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'unit_ac.jpg');
    ukuranHp(tester);
    await ServerPalsu.masukPelanggan();
    await tester.pumpWidget(
      MaterialApp(
        home: BuatPesananPage(
          layanan: OrderService.layananDenganNama('Cuci AC'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final unggah = find.text('Unggah foto kondisi AC');
    await tester.scrollUntilVisible(
      unggah,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(unggah);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pratinjau-foto-kondisi')), findsOneWidget);

    // Ketuk gambar kecil -> tampil layar penuh, lalu tutup.
    await tester.tap(find.byKey(const Key('pratinjau-foto-kondisi')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pratinjau-gambar')), findsOneWidget);
    await tester.tap(find.byKey(const Key('tutup-pratinjau')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pratinjau-gambar')), findsNothing);

    await tester.tap(find.byTooltip('Hapus foto'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pratinjau-foto-kondisi')), findsNothing);
    expect(find.text('Unggah foto kondisi AC'), findsOneWidget);
  });

  testWidgets('Foto lebih dari 5MB ditolak', (tester) async {
    Perangkat.ambilFoto = () async =>
        XFile.fromData(Uint8List(5 * 1024 * 1024 + 1), name: 'besar.jpg');
    ukuranHp(tester);
    await ServerPalsu.masukPelanggan();
    await tester.pumpWidget(
      MaterialApp(
        home: BuatPesananPage(
          layanan: OrderService.layananDenganNama('Cuci AC'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final unggah = find.text('Unggah foto kondisi AC');
    await tester.scrollUntilVisible(
      unggah,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(unggah);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Ukuran foto maksimal 5MB'), findsOneWidget);
    expect(find.byKey(const Key('pratinjau-foto-kondisi')), findsNothing);
    await tester.pumpAndSettle();
  });

  test('Foto kondisi AC diunggah setelah pesanan dibuat', () async {
    await ServerPalsu.masukPelanggan();
    final dibuat = await OrderService.instance.buat(
      PesananPelanggan(
        idLokasi: 1,
        layanan: OrderService.layananDenganNama('Service AC'),
        jumlahUnit: 1,
        jenisAc: JenisAc.split,
        pk: 1,
        alamat: 'Perumahan Batu Aji Blok C No. 12, Batam',
        detailAlamat: 'Pagar hitam',
        jadwal: DateTime.now(),
        metodeBayar: 'QRIS',
        biayaAwal: 100000,
        fotoKondisi: XFile.fromData(
          Uint8List.fromList([1, 2, 3]),
          name: 'ac.jpg',
        ),
      ),
    );
    expect(dibuat.idFotoKondisi, hasLength(1));
    expect(
      ServerPalsu.aktif.log,
      contains('POST /pesanan/${dibuat.id}/foto-kondisi'),
    );
  });

  testWidgets('Teknisi melihat foto kondisi AC di kartu tawaran', (
    tester,
  ) async {
    final layanan = TeknisiService.instance..reset();
    addTearDown(layanan.reset);
    Perangkat.koordinatSaatIni = () async => const LatLng(1.135, 104.045);
    ukuranHp(tester, tinggi: 2000);
    final p = ServerPalsu.aktif.tawarkan();
    p['foto'] = [
      {'id': 501, 'tahap': 'kondisi'},
    ];
    await ServerPalsu.masukTeknisi();
    await tester.pumpWidget(const MaterialApp(home: TeknisiShell()));
    await tester.pump();
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(find.text('Pesanan Masuk!'), findsOneWidget);
    expect(find.text('Foto kondisi AC dari pelanggan'), findsOneWidget);
    expect(find.byKey(const ValueKey('foto-kondisi-501')), findsOneWidget);
    // Foto diunduh dengan token lalu tampil.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(ServerPalsu.aktif.log, contains('GET /pesanan/${p['id']}/foto/501'));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('foto-kondisi-501')),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );

    layanan.reset();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
