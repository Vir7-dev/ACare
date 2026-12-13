import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:latlong2/latlong.dart';

import 'package:acare_mobile/pages/pelanggan/detail_pesanan_page.dart';
import 'package:acare_mobile/pages/pelanggan/kelola_alamat_page.dart';
import 'package:acare_mobile/pages/pelanggan/profil_page.dart';
import 'package:acare_mobile/pages/pelanggan/riwayat_pesanan_page.dart';
import 'package:acare_mobile/pages/teknisi/dompet_teknisi_page.dart';
import 'package:acare_mobile/pages/teknisi/teknisi_shell.dart';
import 'package:acare_mobile/services/perangkat.dart';
import 'package:acare_mobile/services/teknisi_service.dart';
import 'package:acare_mobile/widgets/indikator_tombol.dart';
import 'package:acare_mobile/widgets/peta_lokasi.dart';

import 'support/server_palsu.dart';

/// Loading state terlihat: indikator saat daftar pertama kali dimuat, dan
/// tombol berubah (indikator + teks proses) selama permintaan berjalan.
/// Server palsu diberi jeda supaya keadaan "sedang memproses" bisa dilihat.
void main() {
  const jeda = Duration(milliseconds: 600);

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    PetaLokasi.aktif = false;
  });

  setUp(() {
    TeknisiService.instance.reset();
    Perangkat.ambilFoto = () async =>
        XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'foto.jpg');
    Perangkat.koordinatSaatIni = () async => const LatLng(1.135, 104.045);
  });

  tearDown(TeknisiService.instance.reset);

  ServerPalsu server() => ServerPalsu.aktif;

  Future<void> buka(WidgetTester tester, Widget halaman) async {
    tester.view.physicalSize = const Size(390, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: halaman));
  }

  /// Satu langkah kecil, lalu jeda server selesai.
  Future<void> tungguServer(WidgetTester tester) async {
    await tester.pump(jeda);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
  }

  Future<void> tutup(WidgetTester tester) async {
    TeknisiService.instance.reset();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('Riwayat: indikator dulu, bukan "Belum ada pesanan"', (
    tester,
  ) async {
    server().tambahRiwayat(layanan: 'Cuci AC', status: 'selesai');
    await ServerPalsu.masukPelanggan();
    server().jeda = jeda;
    await buka(tester, const RiwayatPesananPage());
    await tester.pump();

    expect(find.byKey(const Key('memuat-riwayat')), findsOneWidget);
    expect(find.text('Belum ada pesanan'), findsNothing);

    await tungguServer(tester);
    expect(find.byKey(const Key('memuat-riwayat')), findsNothing);
    expect(find.text('Cuci AC'), findsWidgets);
  });

  testWidgets('Riwayat kosong: keadaan kosong baru tampil setelah dimuat', (
    tester,
  ) async {
    await ServerPalsu.masukPelanggan();
    server().jeda = jeda;
    await buka(tester, const RiwayatPesananPage());
    await tester.pump();
    expect(find.text('Belum ada pesanan'), findsNothing);
    await tungguServer(tester);
    expect(find.text('Belum ada pesanan'), findsOneWidget);
  });

  testWidgets('Alamat tersimpan: indikator saat pertama dimuat', (
    tester,
  ) async {
    await ServerPalsu.masukPelanggan();
    server().jeda = jeda;
    await buka(tester, const KelolaAlamatPage());
    await tester.pump();

    expect(find.byKey(const Key('memuat-alamat')), findsOneWidget);
    expect(find.text('Belum ada alamat tersimpan'), findsNothing);

    await tungguServer(tester);
    expect(find.byKey(const Key('memuat-alamat')), findsNothing);
    expect(find.text('Rumah'), findsWidgets);
  });

  testWidgets('Dompet: indikator dulu, lalu saldo; ajukan pencairan '
      'menampilkan "Mengajukan..."', (tester) async {
    await ServerPalsu.masukTeknisi();
    server().jeda = jeda;
    await buka(tester, const DompetTeknisiPage());
    await tester.pump();

    expect(find.byKey(const Key('memuat-dompet')), findsOneWidget);
    expect(find.text('Rp 0'), findsNothing);

    await tungguServer(tester);
    expect(find.byKey(const Key('memuat-dompet')), findsNothing);
    expect(find.textContaining('247.500'), findsWidgets);

    await tester.enterText(find.byType(TextField).first, '100000');
    await tester.pump();
    await tester.tap(find.text('Ajukan Pencairan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajukan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Mengajukan...'), findsOneWidget);
    expect(find.byType(IndikatorTombol), findsOneWidget);

    await tungguServer(tester);
    expect(find.text('Pengajuan terkirim'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  });

  testWidgets('Simpan profil menampilkan "Menyimpan..."', (tester) async {
    await ServerPalsu.masukPelanggan();
    await buka(tester, const ProfilPage());
    await tester.pumpAndSettle();
    server().jeda = jeda;

    await tester.tap(find.text('Edit Profil'));
    await tester.pump();
    await tester.tap(find.text('Simpan Perubahan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Menyimpan...'), findsOneWidget);
    expect(find.text('Simpan Perubahan'), findsNothing);

    await tungguServer(tester);
    await tester.pumpAndSettle();
    expect(find.text('Perubahan disimpan'), findsOneWidget);
  });

  testWidgets('Setuju biaya: tombol menampilkan indikator, lalu lanjut', (
    tester,
  ) async {
    final p = await server().buatPesananUji(biaya: {'Kompresor': 900000});
    await buka(tester, DetailPesananPage(pesanan: p));
    await tester.pumpAndSettle();
    server().jeda = jeda;

    await tester.ensureVisible(find.text('Setuju'));
    await tester.pump();
    await tester.tap(find.text('Setuju'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(IndikatorTombol), findsOneWidget);

    await tungguServer(tester);
    await tester.pumpAndSettle();
    expect(find.byType(IndikatorTombol), findsNothing);
    // Disetujui -> halaman bayar biaya perbaikan.
    expect(find.text('Ringkasan Pesanan'), findsOneWidget);
  });

  testWidgets('Teknisi: online, terima pesanan, kirim biaya, dan selesaikan '
      'order menampilkan proses', (tester) async {
    server().tawarkan();
    await ServerPalsu.masukTeknisi();
    await buka(tester, const TeknisiShell());
    await tester.pump();
    server().jeda = jeda;

    // Nyalakan online: teks "Mengaktifkan..." selama menunggu server.
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Mengaktifkan...'), findsOneWidget);
    await tungguServer(tester);
    await tungguServer(tester);
    expect(find.text('Siap menerima pesanan'), findsOneWidget);
    for (
      var i = 0;
      i < 20 && find.text('Pesanan Masuk!').evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.text('Pesanan Masuk!'), findsOneWidget);

    // Terima pesanan.
    await tester.tap(find.text('Terima Pesanan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Menerima...'), findsOneWidget);
    await tungguServer(tester);
    await tester.pumpAndSettle();
    expect(find.text('Pengerjaan Servis'), findsOneWidget);

    server().jeda = Duration.zero;
    await tester.tap(find.text('Saya Sudah Tiba'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mulai Pengecekan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Input Biaya Perbaikan'));
    await tester.pumpAndSettle();

    // Kirim rincian biaya.
    final isian = find.byType(TextFormField);
    await tester.enterText(isian.at(0), 'Las pipa');
    await tester.enterText(isian.at(1), '120000');
    await tester.enterText(isian.at(2), 'Freon R32');
    await tester.enterText(isian.at(3), '150000');
    await tester.pump();
    server().jeda = jeda;
    server().setujuiSetelahPeriksa = 1;
    await tester.tap(find.text('Kirim Rincian Biaya'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Mengirim...'), findsOneWidget);
    await tungguServer(tester);
    await tester.pump(const Duration(milliseconds: 400));

    // Disetujui pelanggan (pemeriksaan berkala), lalu upload bukti.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.tap(find.text('Selesai & Unggah Bukti Kerja'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sebelum'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sesudah'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Pipa dilas.');
    await tester.pump();
    await tester.tap(find.text('Konfirmasi & Selesaikan Pesanan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Mengunggah bukti...'), findsOneWidget);
    await tungguServer(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('masuk ke dompet'), findsOneWidget);

    await tutup(tester);
  });
}
