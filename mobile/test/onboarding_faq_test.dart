import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:acare_mobile/pages/pelanggan/pengaduan_page.dart';
import 'package:acare_mobile/pages/role_select_page.dart';
import 'package:acare_mobile/pages/umum/onboarding_page.dart';
import 'package:acare_mobile/pages/umum/pusat_bantuan_page.dart';
import 'package:acare_mobile/pages/umum/splash_page.dart';
import 'package:acare_mobile/services/sesi_pengguna.dart';

/// Panduan awal (sekali saat pertama dibuka) dan FAQ Pusat Bantuan.
void main() {
  void ukuranHp(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> lewatiSplash(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashPage()));
    await tester.pump(const Duration(milliseconds: 1900));
    await tester.pump(const Duration(milliseconds: 1900));
    await tester.pumpAndSettle();
  }

  testWidgets('Pertama dibuka: 3 layar panduan, lalu pilih peran; '
      'berikutnya langsung pilih peran', (tester) async {
    ukuranHp(tester);
    SharedPreferences.setMockInitialValues({});

    await lewatiSplash(tester);
    expect(find.byType(OnboardingPage), findsOneWidget);
    expect(find.text('Pesan servis AC dengan mudah'), findsOneWidget);

    await tester.tap(find.byKey(const Key('lanjut-onboarding')));
    await tester.pumpAndSettle();
    expect(find.text('Pantau teknisi secara langsung'), findsOneWidget);
    await tester.tap(find.byKey(const Key('lanjut-onboarding')));
    await tester.pumpAndSettle();
    expect(
      find.text('Bayar aman, servis berikutnya terjadwal'),
      findsOneWidget,
    );
    expect(find.text('Mulai'), findsOneWidget);

    await tester.tap(find.byKey(const Key('lanjut-onboarding')));
    await tester.pumpAndSettle();
    expect(find.byType(RoleSelectPage), findsOneWidget);
    expect(await SesiPengguna.onboardingSelesai(), isTrue);

    await lewatiSplash(tester);
    expect(find.byType(OnboardingPage), findsNothing);
    expect(find.byType(RoleSelectPage), findsOneWidget);
  });

  testWidgets('Panduan bisa dilewati', (tester) async {
    ukuranHp(tester);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: OnboardingPage()));

    await tester.tap(find.byKey(const Key('lewati-onboarding')));
    await tester.pumpAndSettle();
    expect(find.byType(RoleSelectPage), findsOneWidget);
    expect(await SesiPengguna.onboardingSelesai(), isTrue);
  });

  testWidgets('FAQ sesuai peran, bisa dicari, dan menuju pengaduan', (
    tester,
  ) async {
    ukuranHp(tester);
    await tester.pumpWidget(const MaterialApp(home: PusatBantuanPage()));

    expect(find.text('Kenapa ada biaya tambahan?'), findsOneWidget);
    expect(find.text('Bagaimana cara menerima pesanan?'), findsNothing);

    await tester.tap(find.text('Kenapa ada biaya tambahan?'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('hanya ditagih bila kamu menekan Setuju'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('cari-faq')), 'refund');
    await tester.pump();
    expect(find.text('Bagaimana cara mengajukan refund?'), findsOneWidget);
    expect(find.text('Kenapa ada biaya tambahan?'), findsNothing);

    await tester.enterText(find.byKey(const Key('cari-faq')), 'zzz');
    await tester.pump();
    expect(find.text('Tidak ada pertanyaan yang cocok.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('cari-faq')), '');
    await tester.pump();
    await tester.scrollUntilVisible(
      find.byKey(const Key('buka-pengaduan')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('buka-pengaduan')));
    await tester.pumpAndSettle();
    expect(find.byType(PengaduanPage), findsOneWidget);
  });

  testWidgets('FAQ teknisi', (tester) async {
    ukuranHp(tester);
    await tester.pumpWidget(
      const MaterialApp(home: PusatBantuanPage(teknisi: true)),
    );
    expect(find.text('Bagaimana cara menerima pesanan?'), findsOneWidget);
    expect(find.text('Kenapa ada biaya tambahan?'), findsNothing);
  });
}
