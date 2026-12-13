import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:acare_mobile/pages/umum/main_shell.dart';
import 'package:acare_mobile/services/layanan_service.dart';
import 'package:acare_mobile/services/notifikasi_service.dart';

import 'support/server_palsu.dart';

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('id_ID');
  });

  Future<void> bukaShell(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: MainShell()));
  }

  testWidgets('Beranda menampilkan seluruh bagian', (tester) async {
    await bukaShell(tester);

    expect(find.text('Selamat Datang!'), findsOneWidget);
    // Belum pernah servis: kartu Servis Terakhir disembunyikan.
    expect(find.text('SERVIS TERAKHIR'), findsNothing);
    expect(find.text('Kategori Layanan'), findsOneWidget);
    expect(find.text('Sedang Berlangsung'), findsOneWidget);
  });

  testWidgets('Navigasi bawah pindah ke Riwayat', (tester) async {
    await bukaShell(tester);

    await tester.tap(find.text('Riwayat').last);
    await tester.pumpAndSettle();

    expect(find.text('Riwayat Pesanan'), findsOneWidget);
  });

  testWidgets('Lihat Detail -> Pilih -> buka form pesanan', (tester) async {
    await bukaShell(tester);

    await tester.tap(find.text('Lihat Detail'));
    await tester.pumpAndSettle();
    expect(find.text('Layanan AC'), findsOneWidget);
    // Setiap layanan menampilkan deskripsi lengkap dari katalog server.
    expect(
      find.textContaining('Membersihkan filter, evaporator'),
      findsOneWidget,
    );

    await tester.tap(find.text('Pilih').first);
    await tester.pumpAndSettle();
    // Alur sekarang: pilih layanan -> form detail pesanan.
    expect(find.text('Detail Pesanan'), findsOneWidget);
  });

  testWidgets('Pilih Lokasi membuka daftar dan menyimpan pilihan', (
    tester,
  ) async {
    // Alamat tersimpan dimuat dari server setelah masuk.
    await ServerPalsu.masukPelanggan();
    await bukaShell(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pilih Lokasi'));
    await tester.pumpAndSettle();
    // Daftar berisi alamat tersimpan pelanggan.
    expect(find.text('Rumah'), findsOneWidget);
    expect(find.text('Kelola alamat tersimpan'), findsOneWidget);

    await tester.tap(find.text('Rumah'));
    await tester.pumpAndSettle();

    // label tombol berubah dari "Pilih Lokasi" ke alamat terpilih
    expect(
      find.text('Perumahan Batu Aji Blok C No. 12, Batam'),
      findsOneWidget,
    );
    expect(find.text('Pilih Lokasi'), findsNothing);
  });

  testWidgets('Beranda memuat katalog dan harga dari server', (tester) async {
    ServerPalsu.aktif.layanan[0]['harga'] = 80000;
    await ServerPalsu.masukPelanggan();
    await bukaShell(tester);
    await tester.pumpAndSettle();

    expect(ServerPalsu.aktif.log, contains('GET /layanan'));
    final cuci = LayananService.instance.katalog.value.first;
    expect(cuci.id, 1);
    expect(cuci.harga, 80000);
    // Ikon tetap dari aplikasi walau data dari server.
    expect(cuci.ikon, Icons.water_drop_outlined);
  });

  testWidgets('Lonceng membuka daftar notifikasi dari server', (tester) async {
    ServerPalsu.aktif.notifikasi.addAll([
      {
        'id': 1,
        'id_penerima': 1,
        'judul': 'Pembayaran berhasil',
        'isi': 'Pembayaran sudah kami terima.',
        'tipe': 'pembayaran_berhasil',
        'dibaca': true,
        'dibuat_pada': DateTime(2026, 11, 20).toIso8601String(),
      },
      {
        'id': 2,
        'id_penerima': 1,
        'judul': 'Waktunya servis berkala',
        'isi': 'Sudah 3 bulan sejak servis terakhir.',
        'tipe': 'pengingat',
        'dibaca': false,
        'dibuat_pada': DateTime(2026, 11, 25).toIso8601String(),
      },
    ]);
    await ServerPalsu.masukPelanggan();
    await bukaShell(tester);

    await tester.tap(find.byIcon(Icons.notifications_none));
    await tester.pumpAndSettle();

    expect(find.text('Notifikasi'), findsOneWidget);
    expect(find.text('Waktunya servis berkala'), findsOneWidget);

    // Ketuk notifikasi -> tandai dibaca.
    expect(NotifikasiService.instance.belumDibaca, 1);
    await tester.tap(find.text('Waktunya servis berkala'));
    await tester.pump();
    expect(NotifikasiService.instance.belumDibaca, 0);
    await tester.pumpAndSettle();
    // Tanda dibaca tersimpan di server.
    expect(ServerPalsu.aktif.notifikasi.last['dibaca'], isTrue);
    expect(ServerPalsu.aktif.log, contains('POST /notifikasi/2/dibaca'));
    NotifikasiService.instance.reset();
  });

  testWidgets('Notifikasi hanya lewat lonceng: tidak ada menu di Profil', (
    tester,
  ) async {
    ServerPalsu.aktif.notifikasi.add({
      'id': 1,
      'id_penerima': 1,
      'judul': 'Teknisi menuju lokasi',
      'isi': 'Teknisi sedang dalam perjalanan.',
      'tipe': 'pesanan',
      'dibaca': false,
      'dibuat_pada': DateTime(2026, 11, 25).toIso8601String(),
    });
    await ServerPalsu.masukPelanggan();
    await bukaShell(tester);
    await tester.pumpAndSettle();

    // Titik merah di lonceng menandai notifikasi belum dibaca.
    expect(find.byKey(const Key('titik-notifikasi')), findsOneWidget);

    await tester.tap(find.text('Profil').last);
    await tester.pumpAndSettle();
    expect(find.text('Ubah Kata Sandi'), findsOneWidget);
    expect(find.text('Notifikasi'), findsNothing);
    NotifikasiService.instance.reset();
  });
}
