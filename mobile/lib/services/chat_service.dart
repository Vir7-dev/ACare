import 'api_client.dart';

/// Satu pesan chat dari server.
class PesanServer {
  final int id;
  final String isi;
  final bool dariSaya;
  final DateTime waktu;

  const PesanServer({
    required this.id,
    required this.isi,
    required this.dariSaya,
    required this.waktu,
  });

  factory PesanServer.dariJson(Map<String, dynamic> j) => PesanServer(
    id: j['id'] as int,
    isi: j['isi'] as String? ?? '',
    dariSaya: j['dari_saya'] == true,
    waktu:
        DateTime.tryParse(j['dibuat_pada'] as String? ?? '')?.toLocal() ??
        DateTime.now(),
  );
}

/// Chat pelanggan ↔ teknisi lewat `/api/pesanan/{id}/pesan`.
class ChatService {
  ChatService._();

  /// Pesan setelah id [setelah] (semua bila `null`) dan apakah pesan baru
  /// masih bisa dikirim. Melempar [ApiException] bila gagal.
  static Future<(List<PesanServer>, bool)> muat(
    int idPesanan, {
    int? setelah,
  }) async {
    final q = setelah == null ? '' : '?setelah=$setelah';
    final res = await ApiClient.get('/pesanan/$idPesanan/pesan$q');
    final daftar = [
      for (final j in (res['data'] as List? ?? const []))
        PesanServer.dariJson(j as Map<String, dynamic>),
    ];
    return (daftar, res['bisa_kirim'] != false);
  }

  /// Kirim pesan teks. Melempar [ApiException] bila ditolak server.
  static Future<PesanServer> kirim(int idPesanan, String isi) async {
    final res = await ApiClient.post('/pesanan/$idPesanan/pesan', {'isi': isi});
    return PesanServer.dariJson(res['data'] as Map<String, dynamic>);
  }
}
