import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/unit_ac.dart';
import '../theme/app_colors.dart';

/// Isian satu unit AC di form (bisa belum lengkap).
class DrafUnitAc {
  JenisAc? jenis;
  double? pk;
  final TextEditingController merek;

  DrafUnitAc({this.jenis, this.pk, String merek = ''})
    : merek = TextEditingController(text: merek);

  factory DrafUnitAc.dari(UnitAc u) =>
      DrafUnitAc(jenis: u.jenis, pk: u.pk, merek: u.merek ?? '');

  /// Salinan isian unit ini (untuk "Tambah unit" yang mirip unit terakhir).
  DrafUnitAc salin() => DrafUnitAc(jenis: jenis, pk: pk, merek: merek.text);

  bool get lengkap => jenis != null && pk != null;

  UnitAc keUnit() {
    final m = merek.text.trim();
    return UnitAc(jenis: jenis!, pk: pk!, merek: m.isEmpty ? null : m);
  }

  void dispose() => merek.dispose();
}

/// Daftar isian unit AC (maks. [maksUnitAc]): tiap unit punya jenis, PK,
/// dan merek sendiri. Pemilik daftar menyimpan [unit] dan membuang
/// controllernya; [onBerubah] dipanggil setiap ada perubahan.
class EditorUnitAc extends StatelessWidget {
  const EditorUnitAc({
    super.key,
    required this.unit,
    required this.onBerubah,
    this.tampilkanGalat = false,
  });

  final List<DrafUnitAc> unit;
  final VoidCallback onBerubah;

  /// Tandai unit yang belum lengkap (setelah pengguna mencoba lanjut).
  final bool tampilkanGalat;

  /// Isian yang belum lengkap, misal "jenis AC unit 2".
  static List<String> kurang(List<DrafUnitAc> unit) => [
    for (var i = 0; i < unit.length; i++) ...[
      if (unit[i].jenis == null)
        unit.length == 1 ? 'jenis AC' : 'jenis AC unit ${i + 1}',
      if (unit[i].pk == null)
        unit.length == 1 ? 'kapasitas PK' : 'PK unit ${i + 1}',
    ],
  ];

  void _tambah() {
    unit.add(unit.isEmpty ? DrafUnitAc() : unit.last.salin());
    onBerubah();
  }

  void _hapus(int i) {
    unit.removeAt(i).dispose();
    onBerubah();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < unit.length; i++) _kartu(i),
        if (unit.length < maksUnitAc)
          OutlinedButton.icon(
            key: const Key('tambah-unit-ac'),
            onPressed: _tambah,
            icon: const Icon(Icons.add, size: 18),
            label: Text('Tambah unit AC (${unit.length}/$maksUnitAc)'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.biru,
              side: const BorderSide(color: AppColors.biruGaris),
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          )
        else
          Text(
            'Maksimal $maksUnitAc unit AC dalam satu pesanan.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              color: AppColors.teksSamar,
            ),
          ),
      ],
    );
  }

  Widget _kartu(int i) {
    final u = unit[i];
    final galat = tampilkanGalat && !u.lengkap;
    return Container(
      key: Key('unit-ac-$i'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: galat ? AppColors.merah : AppColors.garisLembut,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Unit ${i + 1}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (unit.length > 1)
                IconButton(
                  key: Key('hapus-unit-ac-$i'),
                  tooltip: 'Hapus unit ${i + 1}',
                  onPressed: () => _hapus(i),
                  icon: const Icon(Icons.delete_outline, size: 20),
                  color: AppColors.merah,
                )
              else
                const SizedBox(height: 40),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final j in JenisAc.values)
                _chip(j.label, u.jenis == j, () {
                  u.jenis = j;
                  onBerubah();
                }),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final pk in pilihanPk)
                _chip('${labelPk(pk)} PK', u.pk == pk, () {
                  u.pk = pk;
                  onBerubah();
                }),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            key: Key('merek-unit-ac-$i'),
            controller: u.merek,
            maxLength: 50,
            onChanged: (_) => onBerubah(),
            style: const TextStyle(fontSize: 12),
            decoration: InputDecoration(
              labelText: 'Merek AC (opsional)',
              hintText: 'Contoh: Daikin, Panasonic',
              counterText: '',
              isDense: true,
              prefixIcon: const Icon(
                Icons.business_outlined,
                color: AppColors.biru,
                size: 18,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          if (galat)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Pilih jenis AC dan kapasitas PK unit ini',
                style: const TextStyle(fontSize: 11, color: AppColors.merah),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool dipilih, VoidCallback onTap) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(20),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: dipilih ? AppColors.biruMuda : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: dipilih ? AppColors.biru : AppColors.garis,
          width: 1.5,
        ),
      ),
      child: Text(
        label,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          color: dipilih ? AppColors.biru : Colors.black87,
          fontWeight: dipilih ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
    ),
  );
}
