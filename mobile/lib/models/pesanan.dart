import 'unit_ac.dart';

enum StatusPesanan { selesai, dibatalkan }

/// Pesanan yang sudah selesai atau dibatalkan (halaman Riwayat).
class Pesanan {
  /// Id di server.
  final int? id;
  final String kode;
  final DateTime tanggal;
  final String namaLayanan;
  final String detailUnit;
  final String namaTeknisi;
  final int totalBiaya;
  final StatusPesanan status;
  final String? alasanBatal;

  /// Pesanan batal yang sudah dibayar: dana menunggu refund. Pesanan batal
  /// yang belum dibayar tidak punya dana untuk dikembalikan.
  final bool danaTertahan;

  /// Dana tertahan yang bisa diajukan refund (dari server). Pada pesanan
  /// selesai berarti kelebihan bayar.
  final int nominalTertahan;

  /// Rating ulasan pelanggan (1-5); `null` bila belum diulas.
  final int? ratingUlasan;

  /// Data pesanan untuk mengisi form jadwal ulang (dari server).
  final int? idLokasi;
  final String jenisAc;
  final double pk;
  final String? merek;
  final int jumlahUnit;

  /// Daftar unit AC (kosong untuk data lama/contoh).
  final List<UnitAc> unit;

  /// Unit AC lengkap; data lama dibentuk dari kolom tunggal.
  List<UnitAc> get daftarUnit => unit.isNotEmpty
      ? unit
      : List.filled(
          jumlahUnit,
          UnitAc(jenis: JenisAc.dariNama(jenisAc), pk: pk, merek: merek),
        );

  /// Teknisi pesanan ini bisa dijadwalkan lagi (pesanan selesai).
  bool get bisaDijadwalkan =>
      id != null && status == StatusPesanan.selesai && namaTeknisi != '-';

  const Pesanan({
    this.id,
    required this.kode,
    required this.tanggal,
    required this.namaLayanan,
    required this.detailUnit,
    required this.namaTeknisi,
    required this.totalBiaya,
    required this.status,
    this.alasanBatal,
    this.danaTertahan = true,
    this.nominalTertahan = 0,
    this.ratingUlasan,
    this.idLokasi,
    this.jenisAc = 'split',
    this.pk = 1,
    this.merek,
    this.jumlahUnit = 1,
    this.unit = const [],
  });

  /// Dari `PesananResource` (status `selesai` atau `dibatalkan`).
  factory Pesanan.dariJson(Map<String, dynamic> j) {
    final waktu = j['waktu'] as Map<String, dynamic>? ?? const {};
    final batal = j['status'] == 'dibatalkan';
    final tanggal =
        DateTime.tryParse(
          (batal ? waktu['dibatalkan'] : waktu['selesai']) as String? ??
              waktu['dibuat'] as String? ??
              '',
        )?.toLocal() ??
        DateTime.now();
    final pembayaran = (j['pembayaran'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    int jumlah(Set<String> status) => pembayaran
        .where((p) => status.contains(p['status']))
        .fold(0, (a, p) => a + ((p['jumlah'] as num?)?.toInt() ?? 0));
    final tertahan = jumlah({'tertahan'});
    final unit = (j['jumlah_unit'] as num?)?.toInt() ?? 1;
    final pk = (j['pk'] as num?)?.toDouble();
    final merek = (j['merek'] as String?)?.trim();
    final daftar = UnitAc.daftarDariJson(j['unit']);
    final beragam = daftar.length > 1 && daftar.any((u) => u != daftar.first);
    return Pesanan(
      id: j['id'] as int?,
      kode: '#${j['kode']}',
      tanggal: tanggal,
      namaLayanan:
          (j['layanan'] as Map<String, dynamic>?)?['nama'] as String? ?? '-',
      detailUnit: beragam
          ? ringkasUnitAc(daftar)
          : [
              '$unit Unit AC',
              if (merek != null && merek.isNotEmpty) merek,
              if (pk != null)
                '${pk == pk.roundToDouble() ? pk.toInt() : pk} PK',
            ].join(' '),
      namaTeknisi:
          (j['teknisi'] as Map<String, dynamic>?)?['nama'] as String? ?? '-',
      totalBiaya: batal
          ? jumlah({'tertahan', 'dikembalikan'})
          : ((j['biaya'] as Map<String, dynamic>?)?['total'] as num?)
                    ?.toInt() ??
                0,
      status: batal ? StatusPesanan.dibatalkan : StatusPesanan.selesai,
      alasanBatal: j['alasan_pembatalan'] as String?,
      danaTertahan: tertahan > 0,
      nominalTertahan: tertahan,
      ratingUlasan: ((j['ulasan'] as Map?)?['rating'] as num?)?.toInt(),
      idLokasi: (j['alamat'] as Map?)?['id'] as int?,
      jenisAc: j['jenis_ac'] as String? ?? 'split',
      pk: pk ?? 1,
      merek: merek,
      jumlahUnit: unit,
      unit: daftar,
    );
  }
}
