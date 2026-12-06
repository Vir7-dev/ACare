import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:acare_mobile/models/pesanan.dart';
import 'package:acare_mobile/pages/pelanggan/buat_pesanan_page.dart';
import 'package:acare_mobile/pages/pelanggan/jadwalkan_servis_page.dart';
import 'package:acare_mobile/services/order_service.dart';

import 'support/server_palsu.dart';

/// Daftar unit AC: tiap unit boleh berbeda jenis/PK/merek, maks. 5.
void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));
  setUp(() => OrderService.instance.reset());
  tearDown(() => OrderService.instance.reset());

  Future<void> buka(WidgetTester tester, Widget halaman) async {
    tester.view.physicalSize = const Size(390, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await ServerPalsu.masukPelanggan();
    await tester.pumpWidget(MaterialApp(home: halaman));
    await tester.pumpAndSettle();
  }

  Finder diUnit(int i, String teks) => find.descendant(
    of: find.byKey(Key('unit-ac-$i')),
    matching: find.text(teks),
  );

  test('Ringkasan unit: sama digabung, berbeda dirinci', () {
    const a = UnitAc(jenis: JenisAc.split, pk: 1, merek: 'Daikin');
    const b = UnitAc(jenis: JenisAc.cassette, pk: 2);
    expect(ringkasUnitAc([a, a]), '2 Unit AC Split 1 PK • Daikin');
    expect(
      ringkasUnitAc([a, b]),
      '2 Unit AC: Split 1 PK • Daikin, Cassette 2 PK',
    );
    expect(a.keJson(), {'jenis_ac': 'split', 'pk': 1.0, 'merek': 'Daikin'});
    expect(b.keJson().containsKey('merek'), isFalse);
  });

  testWidgets('Pesan dengan dua unit berbeda: ringkasan merinci tiap unit', (
    tester,
  ) async {
    await buka(
      tester,
      BuatPesananPage(layanan: OrderService.layananDenganNama('Cuci AC')),
    );

    await tester.tap(diUnit(0, 'Split'));
    await tester.tap(diUnit(0, '1 PK'));
    await tester.enterText(find.byKey(const Key('merek-unit-ac-0')), 'Daikin');
    await tester.pump();

    // Unit baru menyalin isian unit terakhir, lalu diubah.
    await tester.tap(find.byKey(const Key('tambah-unit-ac')));
    await tester.pump();
    expect(find.byKey(const Key('unit-ac-1')), findsOneWidget);
    await tester.tap(diUnit(1, 'Cassette'));
    await tester.tap(diUnit(1, '2 PK'));
    await tester.enterText(find.byKey(const Key('merek-unit-ac-1')), '');
    await tester.pump();

    await tester.enterText(
      find.widgetWithText(
        TextFormField,
        'Contoh: Blok C No. 12, sebelah warung',
      ),
      'Blok C No. 12',
    );
    await tester.pump();
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    expect(find.text('Ringkasan Pembayaran'), findsOneWidget);
    expect(
      find.textContaining('2 Unit AC: Split 1 PK • Daikin, Cassette 2 PK'),
      findsWidgets,
    );
  });

  testWidgets('Maksimal 5 unit dan unit bisa dihapus', (tester) async {
    await buka(
      tester,
      BuatPesananPage(layanan: OrderService.layananDenganNama('Cuci AC')),
    );
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const Key('tambah-unit-ac')));
      await tester.pump();
    }
    expect(find.byKey(const Key('unit-ac-4')), findsOneWidget);
    expect(find.byKey(const Key('tambah-unit-ac')), findsNothing);
    expect(find.text('Maksimal 5 unit AC dalam satu pesanan.'), findsOneWidget);
    // Unit tambahan belum diisi: jenis/PK tiap unit tercantum di "Lengkapi".
    expect(find.textContaining('jenis AC unit 5'), findsOneWidget);

    await tester.tap(find.byKey(const Key('hapus-unit-ac-4')));
    await tester.pump();
    expect(find.byKey(const Key('unit-ac-4')), findsNothing);
    expect(find.byKey(const Key('tambah-unit-ac')), findsOneWidget);
  });

  testWidgets('Jadwalkan: unit dari pesanan lama terisi dan dikirim', (
    tester,
  ) async {
    final asal = Pesanan(
      id: 100,
      kode: '#AC-000100',
      tanggal: DateTime(2026, 10, 1),
      namaLayanan: 'Cuci AC',
      detailUnit: '2 Unit AC',
      namaTeknisi: 'Budi Santoso',
      totalBiaya: 150000,
      status: StatusPesanan.selesai,
      idLokasi: 1,
      unit: const [
        UnitAc(jenis: JenisAc.split, pk: 1, merek: 'Daikin'),
        UnitAc(jenis: JenisAc.standing, pk: 2),
      ],
    );
    ServerPalsu.aktif.tambahRiwayat(layanan: 'Cuci AC', status: 'selesai');
    await buka(tester, JadwalkanServisPage(asal: asal));

    expect(find.byKey(const Key('unit-ac-1')), findsOneWidget);
    await tester.tap(find.byKey(const Key('tanggal-0')));
    await tester.tap(find.byKey(const Key('jam-10')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('kirim-jadwal')));
    await tester.pumpAndSettle();

    final unit = ServerPalsu.aktif.pesanan.last['unit'] as List;
    expect(unit, hasLength(2));
    expect((unit[1] as Map)['jenis_ac'], 'standing');
    expect((unit[1] as Map)['pk'], 2.0);
    expect((unit[0] as Map)['merek'], 'Daikin');
  });
}
