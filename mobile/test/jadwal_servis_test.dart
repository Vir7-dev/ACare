import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:latlong2/latlong.dart';

import 'package:acare_mobile/pages/pelanggan/beranda_page.dart';
import 'package:acare_mobile/pages/pelanggan/riwayat_pesanan_page.dart';
import 'package:acare_mobile/pages/teknisi/pesanan_teknisi_page.dart';
import 'package:acare_mobile/services/order_service.dart';
import 'package:acare_mobile/services/perangkat.dart';
import 'package:acare_mobile/services/teknisi_service.dart';
import 'package:acare_mobile/widgets/peta_lokasi.dart';

import 'support/server_palsu.dart';

/// Pesanan terjadwal (jadwal ulang ke teknisi yang sama): pengajuan dari
/// Riwayat, jadwal mendatang di beranda, dan tab Terjadwal teknisi.
void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    PetaLokasi.aktif = false;
  });

  setUp(() {
    OrderService.instance.reset();
    TeknisiService.instance.reset();
    Perangkat.koordinatSaatIni = () async => const LatLng(1.135, 104.045);
  });
  tearDown(() {
    OrderService.instance.reset();
    TeknisiService.instance.reset();
  });

  ServerPalsu server() => ServerPalsu.aktif;

  Future<void> layar(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> bukaRiwayat(WidgetTester tester) async {
    await layar(tester);
    server().tambahRiwayat(layanan: 'Cuci AC', status: 'selesai'); // id 100
    await ServerPalsu.masukPelanggan();
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: RiwayatPesananPage())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jadwalkan'));
    await tester.pumpAndSettle();
    expect(find.text('Jadwalkan Servis'), findsOneWidget);
  }

  ElevatedButton tombolKirim(WidgetTester tester) =>
      tester.widget<ElevatedButton>(find.byKey(const Key('kirim-jadwal')));

  testWidgets('Kalender jadwal: bulan bisa digeser dalam rentang 30 hari, '
      'ringkasan menampilkan jadwal terpilih', (tester) async {
    await bukaRiwayat(tester);

    // Belum memilih: ringkasan berisi petunjuk.
    expect(find.text('Pilih tanggal servis'), findsOneWidget);
    IconButton panah(String k) => tester.widget<IconButton>(find.byKey(Key(k)));
    // Bulan pertama = bulan besok: tidak bisa mundur.
    expect(panah('bulan-sebelumnya').onPressed, isNull);

    await tester.tap(find.byKey(const Key('tanggal-0')));
    await tester.pump();
    expect(find.text('Pilih jam servis'), findsOneWidget);
    await tester.tap(find.byKey(const Key('jam-14')));
    await tester.pump();
    expect(find.textContaining('14.00 WIB'), findsOneWidget);

    // Tanggal terakhir (hari ke-30) selalu ada di bulan berikutnya bila
    // tidak terlihat di bulan ini.
    if (find.byKey(const Key('tanggal-29')).evaluate().isEmpty) {
      await tester.tap(find.byKey(const Key('bulan-berikutnya')));
      await tester.pump();
    }
    expect(find.byKey(const Key('tanggal-29')), findsOneWidget);
    expect(panah('bulan-berikutnya').onPressed, isNull);
  });

  testWidgets('Riwayat -> Jadwalkan: tombol aktif setelah tanggal & jam '
      'dipilih, lalu jadwal terkirim ke teknisi yang sama', (tester) async {
    await bukaRiwayat(tester);

    // Data AC & alamat terisi dari pesanan lama; tanggal & jam belum.
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.textContaining('tanggal, jam'), findsOneWidget);
    expect(tombolKirim(tester).onPressed, isNull);

    await tester.tap(find.byKey(const Key('tanggal-0')));
    await tester.pump();
    expect(tombolKirim(tester).onPressed, isNull);
    await tester.tap(find.byKey(const Key('jam-9')));
    await tester.pump();
    expect(tombolKirim(tester).onPressed, isNotNull);

    await tester.tap(find.byKey(const Key('kirim-jadwal')));
    await tester.pumpAndSettle();

    final baru = server().pesanan.last;
    expect(baru['status'], 'menunggu_konfirmasi');
    expect(baru['id_pesanan_asal'], 100);
    expect((baru['teknisi'] as Map)['nama'], 'Budi Santoso');
    // 09.00 WIB = 02.00 UTC, besok.
    final waktu = DateTime.parse(baru['jadwal_service'] as String);
    expect(waktu.isUtc, isTrue);
    expect(waktu.hour, 2);
    expect(OrderService.instance.jadwal.value, hasLength(1));
    expect(find.text('Jadwalkan Servis'), findsNothing);
  });

  testWidgets('Isi Freon wajib memilih jenis freon; bentrok ditolak server', (
    tester,
  ) async {
    await bukaRiwayat(tester);
    await tester.tap(find.text('Isi Freon'));
    await tester.tap(find.byKey(const Key('tanggal-1')));
    await tester.tap(find.byKey(const Key('jam-20')));
    await tester.pump();
    expect(find.textContaining('jenis freon'), findsOneWidget);
    expect(tombolKirim(tester).onPressed, isNull);

    await tester.tap(find.text('R32'));
    await tester.pump();
    server().bentrokSaatAjukan = true;
    await tester.tap(find.byKey(const Key('kirim-jadwal')));
    await tester.pumpAndSettle();

    expect(
      find.text('Anda sudah punya servis lain di waktu itu.'),
      findsOneWidget,
    );
    expect(find.text('Jadwalkan Servis'), findsOneWidget);
    expect(
      server().pesanan.where((p) => p['status'] == 'menunggu_konfirmasi'),
      isEmpty,
    );

    server().bentrokSaatAjukan = false;
    await tester.tap(find.byKey(const Key('kirim-jadwal')));
    await tester.pumpAndSettle();
    final baru = server().pesanan.last;
    expect((baru['detail_layanan'] as Map)['jenis_freon'], 'R32');
  });

  testWidgets('Beranda: jadwal mendatang tampil dengan tombol Bayar, '
      'lalu bisa dibatalkan', (tester) async {
    await layar(tester);
    final j = server().buatJadwalUji(status: 'terjadwal');
    await ServerPalsu.masukPelanggan();
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: BerandaPage())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Jadwal Mendatang'), findsOneWidget);
    expect(find.text('Menunggu pembayaran'), findsOneWidget);
    expect(find.byKey(const Key('bayar-jadwal')), findsOneWidget);
    // Jadwal tidak dianggap pesanan berjalan.
    expect(find.text('Belum ada pesanan berjalan'), findsOneWidget);

    await tester.tap(find.byKey(const Key('batal-jadwal')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, Batalkan'));
    await tester.pumpAndSettle();

    expect(j['status'], 'dibatalkan');
    expect(find.text('Jadwal Mendatang'), findsNothing);
  });

  group('Teknisi: tab Terjadwal', () {
    Future<void> bukaTab(WidgetTester tester) async {
      await layar(tester);
      await ServerPalsu.masukTeknisi();
      await tester.pumpWidget(
        const MaterialApp(home: PesananTeknisiPage(tabAwal: 1)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Terima permintaan -> menunggu pembayaran pelanggan', (
      tester,
    ) async {
      final j = server().buatJadwalUji();
      await bukaTab(tester);

      expect(find.text('Permintaan Baru (1)'), findsOneWidget);
      await tester.tap(find.byKey(Key('terima-jadwal-${j['id']}')));
      await tester.pumpAndSettle();

      expect(j['status'], 'terjadwal');
      expect(find.text('Menunggu pembayaran'), findsOneWidget);
      expect(find.text('Belum dibayar'), findsOneWidget);
    });

    testWidgets('Tolak wajib alasan; jadwal hilang dari daftar', (
      tester,
    ) async {
      final j = server().buatJadwalUji();
      await bukaTab(tester);

      await tester.tap(find.byKey(Key('tolak-jadwal-${j['id']}')));
      await tester.pumpAndSettle();
      TextButton kirim() => tester.widget<TextButton>(
        find.byKey(const Key('kirim-tolak-jadwal')),
      );
      expect(kirim().onPressed, isNull);

      await tester.enterText(
        find.byKey(const Key('alasan-tolak-jadwal')),
        'Sudah ada jadwal lain',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('kirim-tolak-jadwal')));
      await tester.pumpAndSettle();

      expect(j['status'], 'dibatalkan');
      expect(j['alasan_pembatalan'], 'Ditolak teknisi: Sudah ada jadwal lain');
      expect(find.textContaining('Belum ada jadwal'), findsOneWidget);
    });

    testWidgets(
      'Jadwal lunas: Mulai Perjalanan menjadikannya pekerjaan aktif',
      (tester) async {
        final j = server().buatJadwalUji(status: 'terjadwal', dibayar: true);
        await bukaTab(tester);

        expect(find.text('Sudah dibayar'), findsOneWidget);
        await tester.tap(find.byKey(Key('mulai-jadwal-${j['id']}')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(j['status'], 'menuju_lokasi');
        expect(TeknisiService.instance.pekerjaan.value?.pesanan.id, j['id']);
        expect(TeknisiService.instance.online.value, isTrue);
        TeknisiService.instance.reset();
      },
    );
  });
}
