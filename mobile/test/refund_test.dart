import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:acare_mobile/pages/pelanggan/riwayat_pesanan_page.dart';
import 'package:acare_mobile/services/refund_service.dart';

import 'support/server_palsu.dart';

ServerPalsu s0() => ServerPalsu.aktif;

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));
  setUp(RefundService.instance.reset);
  tearDown(RefundService.instance.reset);

  /// Riwayat Dina dari server: satu batal dengan dana tertahan, satu batal
  /// yang refund-nya sudah ditransfer, satu batal yang belum dibayar.
  Future<void> bukaDibatalkan(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final s = ServerPalsu.aktif;
    s.tambahRiwayat(
      layanan: 'Isi Freon',
      status: 'dibatalkan',
      statusBayar: 'tertahan',
      total: 150000,
      alasan: 'Dibatalkan oleh pelanggan saat mencari teknisi',
    ); // #AC-000100
    s.tambahRiwayat(
      layanan: 'Service AC',
      status: 'dibatalkan',
      statusBayar: 'dikembalikan',
      alasan: 'Tidak ada teknisi yang menerima dalam batas waktu',
    ); // #AC-000101
    s.tambahRiwayat(
      layanan: 'Cuci AC',
      status: 'dibatalkan',
      statusBayar: 'kedaluwarsa',
      alasan: 'Pembayaran tidak diselesaikan',
    ); // #AC-000102
    // Refund pesanan #AC-000101 sudah ditransfer Admin (data server).
    s.pesanan.firstWhere((p) => p['kode'] == 'AC-000101')['refund'] = {
      'id': 9,
      'status': 'selesai_ditransfer',
      'nominal': 100000,
      'nama_bank': 'DANA',
      'no_rekening': '081234567890',
      'atas_nama': 'Pelanggan Contoh',
      'alasan_penolakan': null,
      'referensi_transfer': 'TF-DANA-01',
      'diajukan_pada': DateTime(2026, 10, 1, 18).toIso8601String(),
    };
    await ServerPalsu.masukPelanggan();
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: RiwayatPesananPage())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dibatalkan').first);
    await tester.pumpAndSettle();
  }

  testWidgets('Pesanan batal: dana tertahan -> ajukan refund -> menunggu', (
    tester,
  ) async {
    await bukaDibatalkan(tester);

    expect(find.textContaining('Dana tertahan'), findsOneWidget);
    expect(find.text('Refund: Dana sudah ditransfer'), findsOneWidget);
    // Batal sebelum dibayar: tidak ada dana untuk dikembalikan.
    expect(find.text('Belum ada pembayaran'), findsOneWidget);
    expect(find.text('Ajukan Refund'), findsOneWidget);

    await tester.tap(find.text('Ajukan Refund'));
    await tester.pumpAndSettle();
    expect(find.text('Dana yang dikembalikan'), findsOneWidget);

    // Rekening tujuan belum diisi: tombol kirim nonaktif.
    expect(
      tester
          .widget<ButtonStyleButton>(
            find.ancestor(
              of: find.text('Kirim Pengajuan'),
              matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
            ),
          )
          .onPressed,
      isNull,
    );

    // Pilihan tujuan sama lebar dan label satu baris, apa pun yang dipilih.
    void cekTujuan() {
      final bank = tester.getSize(find.text('Rekening Bank'));
      final ewallet = tester.getSize(find.text('E-Wallet'));
      expect(bank.height, ewallet.height);
      expect(bank.height, lessThan(24));
      expect(
        tester.getSize(find.byType(SegmentedButton<TujuanRefund>)).width,
        greaterThan(300),
      );
    }

    cekTujuan();
    await tester.tap(find.text('E-Wallet'));
    await tester.pumpAndSettle();
    cekTujuan();
    await tester.tap(find.text('Nama e-wallet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DANA').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nomor e-wallet'),
      '081234567890',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama pemilik'),
      'Pelanggan Contoh',
    );
    await tester.pump();
    await tester.tap(find.text('Kirim Pengajuan'));
    await tester.pumpAndSettle();

    expect(find.text('Pengajuan refund berhasil dikirim'), findsOneWidget);
    expect(find.text('Refund: Menunggu diproses Admin'), findsOneWidget);
    expect(find.text('Ajukan Refund'), findsNothing);
    expect(RefundService.instance.untuk('#AC-000100')?.namaBank, 'DANA');
    // Tersimpan di server.
    expect(
      (s0().pesanan.firstWhere((p) => p['kode'] == 'AC-000100')['refund']
          as Map)['status'],
      'menunggu',
    );
  });

  testWidgets('Pesanan selesai yang kelebihan bayar bisa diajukan refund', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    s0().tambahRiwayat(layanan: 'Service AC', status: 'selesai');
    s0().tambahRiwayat(layanan: 'Cuci AC', status: 'selesai', total: 75000);
    // Pesanan pertama terbayar dua kali lewat metode berbeda.
    (s0().pesanan.first['pembayaran'] as List).add({
      'id': 5000,
      'jenis': 'awal',
      'status': 'tertahan',
      'jumlah': 100000,
    });
    await ServerPalsu.masukPelanggan();
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: RiwayatPesananPage())),
    );
    await tester.pumpAndSettle();

    // Hanya kartu yang kelebihan bayar yang menampilkannya.
    expect(find.textContaining('Kelebihan bayar'), findsOneWidget);
    await tester.tap(find.text('Ajukan Refund'));
    await tester.pumpAndSettle();
    expect(find.text('Alasan: Kelebihan pembayaran'), findsOneWidget);
    expect(find.textContaining('100.000'), findsOneWidget);
  });

  testWidgets('Detail pembatalan menampilkan tujuan dan status refund', (
    tester,
  ) async {
    await bukaDibatalkan(tester);

    await tester.tap(find.text('Detail Pembatalan').at(1));
    await tester.pumpAndSettle();
    expect(find.textContaining('DANA •••• 7890'), findsOneWidget);
    expect(find.textContaining('Dana sudah ditransfer'), findsWidgets);
  });
}
