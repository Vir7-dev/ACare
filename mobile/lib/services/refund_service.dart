import 'package:flutter/foundation.dart';

import 'api_client.dart';

enum TujuanRefund {
  rekening('Rekening Bank'),
  eWallet('E-Wallet');

  final String label;
  const TujuanRefund(this.label);
}

enum StatusRefund {
  menunggu('Menunggu diproses Admin'),
  disetujui('Disetujui, menunggu transfer'),
  ditolak('Ditolak'),
  selesai('Dana sudah ditransfer');

  final String label;
  const StatusRefund(this.label);

  static StatusRefund dariServer(String? s) => switch (s) {
    'disetujui' => disetujui,
    'ditolak' => ditolak,
    'selesai_ditransfer' => selesai,
    _ => menunggu,
  };
}

/// Pengajuan refund pelanggan untuk pesanan yang dibatalkan (UC-17).
/// Dana dikembalikan manual oleh Admin ke rekening/e-wallet tujuan.
class PengajuanRefund {
  final String kodePesanan;
  final int nominal;
  final TujuanRefund tujuan;
  final String namaBank;
  final String nomor;
  final String atasNama;
  final StatusRefund status;
  final DateTime diajukanPada;
  final String? alasanPenolakan;
  final String? referensiTransfer;

  const PengajuanRefund({
    required this.kodePesanan,
    required this.nominal,
    required this.tujuan,
    required this.namaBank,
    required this.nomor,
    required this.atasNama,
    required this.diajukanPada,
    this.status = StatusRefund.menunggu,
    this.alasanPenolakan,
    this.referensiTransfer,
  });

  /// Dari `refund` di `PesananResource`.
  factory PengajuanRefund.dariJson(String kode, Map<String, dynamic> j) {
    final bank = j['nama_bank'] as String? ?? '-';
    return PengajuanRefund(
      kodePesanan: kode,
      nominal: (j['nominal'] as num?)?.toInt() ?? 0,
      tujuan: RefundService.daftarEWallet.contains(bank)
          ? TujuanRefund.eWallet
          : TujuanRefund.rekening,
      namaBank: bank,
      nomor: j['no_rekening'] as String? ?? '',
      atasNama: j['atas_nama'] as String? ?? '',
      diajukanPada:
          DateTime.tryParse(j['diajukan_pada'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
      status: StatusRefund.dariServer(j['status'] as String?),
      alasanPenolakan: j['alasan_penolakan'] as String?,
      referensiTransfer: j['referensi_transfer'] as String?,
    );
  }

  /// Nomor tujuan yang disamarkan, misal "•••• 7890".
  String get nomorSamar =>
      nomor.length <= 4 ? nomor : '•••• ${nomor.substring(nomor.length - 4)}';

  /// Refund ditolak Admin: pelanggan boleh mengajukan lagi.
  bool get bisaDiajukanUlang => status == StatusRefund.ditolak;
}

/// Pengajuan refund pelanggan lewat `POST /api/pesanan/{id}/refund`.
/// Status terbaru ikut dimuat bersama riwayat pesanan.
class RefundService {
  RefundService._();

  static final RefundService instance = RefundService._();

  static const daftarBank = ['BCA', 'BNI', 'BRI', 'Mandiri'];
  static const daftarEWallet = ['DANA', 'OVO', 'ShopeePay', 'GoPay'];

  /// Pengajuan per kode pesanan (misal `#AC-000101`).
  final ValueNotifier<Map<String, PengajuanRefund>> pengajuan = ValueNotifier(
    const {},
  );

  PengajuanRefund? untuk(String kodePesanan) => pengajuan.value[kodePesanan];

  /// Simpan status refund dari data pesanan server (`null` = belum ada).
  void simpanDariServer(String kode, Object? json) {
    final baru = Map.of(pengajuan.value);
    if (json is Map<String, dynamic>) {
      baru[kode] = PengajuanRefund.dariJson(kode, json);
    } else {
      baru.remove(kode);
    }
    pengajuan.value = baru;
  }

  /// Ajukan refund untuk pesanan [idPesanan]. Mengembalikan pesan galat
  /// atau `null` bila berhasil.
  Future<String?> ajukan({
    required int idPesanan,
    required String kodePesanan,
    required String namaBank,
    required String nomor,
    required String atasNama,
  }) async {
    try {
      final res = await ApiClient.post('/pesanan/$idPesanan/refund', {
        'nama_bank': namaBank,
        'no_rekening': nomor,
        'atas_nama': atasNama,
      });
      simpanDariServer(
        kodePesanan,
        (res['data'] as Map<String, dynamic>?)?['refund'],
      );
      return null;
    } on ApiException catch (e) {
      return e.pesan;
    }
  }

  void reset() => pengajuan.value = const {};
}
