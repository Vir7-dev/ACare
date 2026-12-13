/// Jenis AC yang bisa dipilih pelanggan.
enum JenisAc {
  split('Split'),
  cassette('Cassette'),
  standing('Standing'),
  window('Window');

  final String label;
  const JenisAc(this.label);

  /// Dari nilai server (`split`, `cassette`, ...); tidak dikenal = split.
  static JenisAc dariNama(Object? nama) =>
      values.where((e) => e.name == nama).firstOrNull ?? split;
}

/// Pilihan kapasitas PK di aplikasi (sama dengan server).
const List<double> pilihanPk = [0.5, 1, 1.5, 2];

/// Jumlah unit AC maksimal dalam satu pesanan (sama dengan server).
const int maksUnitAc = 5;

/// Label PK yang rapi: `0.5`, `1`, `1.5`, `2`.
String labelPk(double pk) =>
    pk == pk.roundToDouble() ? pk.toStringAsFixed(0) : pk.toString();

/// Satu unit AC dalam pesanan. Tiap unit boleh berbeda jenis/PK/merek.
class UnitAc {
  final JenisAc jenis;
  final double pk;
  final String? merek;

  const UnitAc({required this.jenis, required this.pk, this.merek});

  factory UnitAc.dariJson(Map<String, dynamic> j) {
    final merek = (j['merek'] as String?)?.trim();
    return UnitAc(
      jenis: JenisAc.dariNama(j['jenis_ac']),
      pk: (j['pk'] as num?)?.toDouble() ?? 1,
      merek: merek == null || merek.isEmpty ? null : merek,
    );
  }

  /// Daftar unit dari `unit` di JSON server; kosong bila tidak ada.
  static List<UnitAc> daftarDariJson(Object? daftar) => [
    for (final u in (daftar is List ? daftar : const []))
      if (u is Map) UnitAc.dariJson(u.cast<String, dynamic>()),
  ];

  Map<String, Object> keJson() => {
    'jenis_ac': jenis.name,
    'pk': pk,
    'merek': ?merek,
  };

  /// Misal "Split 1 PK • Daikin".
  String get label =>
      '${jenis.label} ${labelPk(pk)} PK${merek == null ? '' : ' • $merek'}';

  @override
  bool operator ==(Object other) =>
      other is UnitAc &&
      other.jenis == jenis &&
      other.pk == pk &&
      other.merek == merek;

  @override
  int get hashCode => Object.hash(jenis, pk, merek);
}

/// Ringkasan daftar unit: semua sama → "2 Unit AC Split 1 PK • Daikin";
/// berbeda → "3 Unit AC: Split 1 PK, Cassette 2 PK, Window 0.5 PK".
String ringkasUnitAc(List<UnitAc> unit) {
  if (unit.isEmpty) return '';
  if (unit.every((u) => u == unit.first)) {
    return '${unit.length} Unit AC ${unit.first.label}';
  }
  return '${unit.length} Unit AC: ${unit.map((u) => u.label).join(', ')}';
}
