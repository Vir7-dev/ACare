import 'package:flutter/foundation.dart';

import 'api_client.dart';

enum TipeNotifikasi {
  pesanan,
  pembayaran,
  refund,
  sistem;

  /// Dari `tipe` notifikasi di server (sama dengan data FCM).
  static TipeNotifikasi dariServer(String? t) => switch (t) {
    'pembayaran_berhasil' ||
    'pelunasan' ||
    'pelunasan_diterima' ||
    'pelunasan_batal' ||
    'pencairan' => pembayaran,
    'refund' || 'tanpa_teknisi' || 'dana_tertahan' => refund,
    'verifikasi' || null || '' => sistem,
    _ => pesanan,
  };
}

class Notifikasi {
  final int id;
  final String judul;
  final String isi;
  final TipeNotifikasi tipe;
  final DateTime waktu;
  final bool dibaca;

  /// Notifikasi dari push yang belum tersimpan di daftar server.
  final bool lokal;

  const Notifikasi({
    required this.id,
    required this.judul,
    required this.isi,
    required this.tipe,
    required this.waktu,
    this.dibaca = false,
    this.lokal = false,
  });

  factory Notifikasi.dariJson(Map<String, dynamic> j) => Notifikasi(
    id: j['id'] as int,
    judul: j['judul'] as String? ?? '',
    isi: j['isi'] as String? ?? '',
    tipe: TipeNotifikasi.dariServer(j['tipe'] as String?),
    waktu:
        DateTime.tryParse(j['dibuat_pada'] as String? ?? '')?.toLocal() ??
        DateTime.now(),
    dibaca: j['dibaca'] == true,
  );

  Notifikasi tandaiDibaca() => Notifikasi(
    id: id,
    judul: judul,
    isi: isi,
    tipe: tipe,
    waktu: waktu,
    dibaca: true,
    lokal: lokal,
  );
}

/// Kotak notifikasi pengguna (UC-05) dari `GET /api/notifikasi`. Push yang
/// datang saat aplikasi dibuka langsung ditambahkan di atas.
class NotifikasiService {
  NotifikasiService._();

  static final NotifikasiService instance = NotifikasiService._();

  final ValueNotifier<List<Notifikasi>> daftar = ValueNotifier(const []);

  int get belumDibaca => daftar.value.where((n) => !n.dibaca).length;

  /// Muat ulang dari server. Melempar [ApiException] bila gagal.
  Future<void> muat() async {
    final res = await ApiClient.get('/notifikasi');
    daftar.value = [
      for (final j in (res['data'] as List? ?? const []))
        Notifikasi.dariJson(j as Map<String, dynamic>),
    ];
  }

  void tandaiDibaca(int id) {
    final n = daftar.value.where((x) => x.id == id).firstOrNull;
    if (n == null || n.dibaca) return;
    daftar.value = [
      for (final x in daftar.value) x.id == id ? x.tandaiDibaca() : x,
    ];
    if (!n.lokal) _kirimDiam('/notifikasi/$id/dibaca');
  }

  void tandaiSemuaDibaca() {
    if (belumDibaca == 0) return;
    daftar.value = [for (final n in daftar.value) n.tandaiDibaca()];
    _kirimDiam('/notifikasi/dibaca-semua');
  }

  /// Notifikasi baru (dari push saat aplikasi dibuka) di urutan teratas.
  void tambah(String judul, String isi, TipeNotifikasi tipe) {
    // Id negatif: belum ada di server, diganti saat daftar dimuat ulang.
    final idBaru = daftar.value.fold<int>(0, (m, n) => n.id < m ? n.id : m) - 1;
    daftar.value = [
      Notifikasi(
        id: idBaru,
        judul: judul,
        isi: isi,
        tipe: tipe,
        waktu: DateTime.now(),
        lokal: true,
      ),
      ...daftar.value,
    ];
  }

  void reset() => daftar.value = const [];

  /// Tanda dibaca dikirim tanpa menahan tampilan; gagal = dicoba lagi saat
  /// pengguna menandai berikutnya.
  void _kirimDiam(String path) {
    ApiClient.post(path).catchError((Object _) => <String, dynamic>{});
  }
}
