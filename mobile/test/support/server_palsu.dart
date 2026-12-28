import 'dart:convert';

import 'package:acare_mobile/services/api_client.dart';
import 'package:acare_mobile/services/auth_service.dart';
import 'package:acare_mobile/services/order_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Tiruan API Laravel di memori untuk widget test. Aturannya mengikuti
/// backend (lihat backend/tests/Feature/Api), supaya test aplikasi menguji
/// alur yang sama tanpa server sungguhan.
class ServerPalsu {
  /// Server yang sedang terpasang di [ApiClient].
  static late ServerPalsu aktif;

  /// Kata sandi semua akun contoh.
  static const sandiContoh = 'rahasia123';

  final List<Map<String, dynamic>> akun = [
    {
      'id': 1,
      'nama': 'Dina Safitri',
      'email': 'pelanggan@gmail.com',
      'no_telepon': '081111111111',
      'kata_sandi': sandiContoh,
      'role': 'pelanggan',
      'status_akun': 'aktif',
      'foto_profil': null,
    },
    {
      'id': 2,
      'nama': 'Rizky Pratama',
      'email': 'teknisi@acare.id',
      'no_telepon': '081200000003',
      'kata_sandi': sandiContoh,
      'role': 'teknisi',
      'status_akun': 'aktif',
      'foto_profil': null,
      'teknisi': {
        'status_verifikasi': 'terverifikasi',
        'alasan_penolakan': null,
        'jenis_kendaraan': 'Honda Beat',
        'plat_nomor': 'BP 1234 AC',
        'deskripsi': 'Berpengalaman 5 tahun menangani AC rumah dan kantor.',
        'nama_bank': 'BNI',
        'no_rekening': '1234567890',
        'atas_nama': 'Rizky Pratama',
      },
    },
  ];

  /// Katalog layanan (sama dengan LayananSeeder).
  final List<Map<String, dynamic>> layanan = [
    {
      'id': 1,
      'nama': 'Cuci AC',
      'deskripsi': 'Membersihkan filter, evaporator, dan bagian dalam AC agar lebih dingin dan hemat listrik.',
      'harga': 75000,
      'estimasi_durasi': 45,
      'bisa_biaya_tambahan': false,
    },
    {
      'id': 2,
      'nama': 'Service AC',
      'deskripsi': 'Perbaikan kerusakan AC seperti tidak dingin, bocor air, bunyi berisik, atau mati total.',
      'harga': 100000,
      'estimasi_durasi': 45,
      'bisa_biaya_tambahan': true,
    },
    {
      'id': 3,
      'nama': 'Isi Freon',
      'deskripsi': 'Pengisian ulang freon berkualitas untuk menjaga performa pendinginan AC tetap optimal.',
      'harga': 150000,
      'estimasi_durasi': 45,
      'bisa_biaya_tambahan': false,
    },
    {
      'id': 4,
      'nama': 'Bongkar Pasang',
      'deskripsi': 'Melayani pemasangan AC baru atau pemindahan dan bongkar pasang unit AC lama.',
      'harga': 100000,
      'estimasi_durasi': 45,
      'bisa_biaya_tambahan': false,
    },
    {
      'id': 5,
      'nama': 'Cek AC',
      'deskripsi': 'Pemeriksaan kondisi AC oleh teknisi, cocok bila Anda belum tahu masalahnya atau sekadar ingin memastikan AC dalam kondisi baik.',
      'harga': 50000,
      'estimasi_durasi': 30,
      'bisa_biaya_tambahan': true,
    },
  ];

  /// Alamat tersimpan: id akun -> daftar alamat.
  final Map<int, List<Map<String, dynamic>>> alamat = {
    1: [
      {
        'id': 1,
        'label': 'Rumah',
        'alamat_lengkap': 'Perumahan Batu Aji Blok C No. 12, Batam',
        'latitude': 1.0436,
        'longitude': 103.9806,
      },
    ],
  };

  /// Id alamat yang sedang dipakai pesanan aktif (tidak bisa dihapus).
  final Set<int> alamatDipakai = {};

  /// Pesanan di server palsu (bentuk sama dengan PesananResource).
  final List<Map<String, dynamic>> pesanan = [];

  /// Teknisi palsu menerima pesanan yang sudah dibayar setelah status
  /// diperiksa sebanyak ini; `null` = tidak pernah ada yang menerima.
  int? terimaSetelahPeriksa = 2;

  final Map<int, int> _jumlahPeriksa = {};

  /// Langsung batalkan pencarian seolah 15 menit tanpa teknisi.
  void habisWaktuPencarian(int id) {
    final p = _p(id);
    p['status'] = 'dibatalkan';
    p['alasan_pembatalan'] =
        'Tidak ada teknisi yang menerima dalam batas waktu';
  }

  Map<String, dynamic> _p(int id) => pesanan.firstWhere((p) => p['id'] == id);

  static const _kunciWaktu = {
    'pengecekan_awal': 'pengecekan',
    'dikerjakan': 'dikerjakan',
    'menunggu_pembayaran': 'menunggu_pembayaran',
    'selesai': 'selesai',
    'tiba': 'tiba',
  };

  /// Teknisi palsu memajukan status pesanan (misal `pengecekan_awal`).
  void majukan(int id, String status) {
    final p = _p(id);
    p['status'] = status;
    if (status == 'selesai' && p['id_teknisi'] == _idTeknisi) {
      // Seperti server: pendapatan teknisi dicatat saat pesanan selesai.
      final total = (p['biaya'] as Map)['total'] as int;
      pendapatanTeknisi.insert(0, {
        'id_pesanan': id,
        'kode': p['kode'],
        'layanan': (p['layanan'] as Map)['nama'],
        'nama_pelanggan': 'Dina Lestari',
        'wilayah': 'Rumah',
        'selesai_pada': DateTime.now().toUtc().toIso8601String(),
        'total_dibayar': total,
        'diterima': total - (total * 10 / 100).round(),
        'rating': null,
      });
    }
    final k = _kunciWaktu[status];
    if (k != null) {
      (p['waktu'] as Map)[k] = DateTime(2026, 11, 26, 14, 30).toIso8601String();
    }
  }

  /// Teknisi palsu mengajukan biaya perbaikan.
  void ajukanBiaya(int id, Map<String, int> item, {String catatan = ''}) {
    final p = _p(id);
    final biaya = p['biaya'] as Map<String, dynamic>;
    for (final e in item.entries) {
      (biaya['rincian'] as List).add({
        'nama': e.key,
        'jenis': 'suku_cadang',
        'jumlah': 1,
        'harga': e.value,
        'subtotal': e.value,
        'ditagih': false,
      });
    }
    biaya['status_biaya'] = 'menunggu';
    biaya['catatan_teknisi'] = catatan;
    majukan(id, 'menunggu_persetujuan_biaya');
  }

  /// Pelanggan menyetujui biaya: seperti server, biaya perbaikan langsung
  /// ditagih dan teknisi menunggu pembayaran sebelum memperbaiki.
  void setujuiBiaya(int id) {
    final p = _p(id);
    final biaya = p['biaya'] as Map<String, dynamic>;
    biaya['status_biaya'] = 'disetujui';
    biaya['total'] = (biaya['rincian'] as List).fold<int>(
      0,
      (a, r) => a + (r['subtotal'] as int),
    );
    final tambahan = (biaya['rincian'] as List)
        .where((r) => r['jenis'] != 'layanan')
        .fold<int>(0, (a, r) => a + (r['subtotal'] as int));
    if (tambahan <= 0) {
      majukan(id, 'dikerjakan');
      return;
    }
    (p['pembayaran'] as List).add({
      'id': id * 10 + 1,
      'jenis': 'pelunasan',
      'status': 'menunggu',
      'jumlah': tambahan,
      'metode': null,
    });
    biaya['batas_bayar'] = DateTime.now()
        .add(const Duration(minutes: 15))
        .toUtc()
        .toIso8601String();
    majukan(id, 'menunggu_pembayaran');
  }

  /// Biaya perbaikan tidak dibayar (dibatalkan pelanggan / lewat batas):
  /// lanjut dengan biaya awal saja.
  void batalBayarBiaya(int id) {
    final p = _p(id);
    final biaya = p['biaya'] as Map<String, dynamic>;
    for (final b in (p['pembayaran'] as List).cast<Map<String, dynamic>>()) {
      if (b['jenis'] == 'pelunasan' && b['status'] == 'menunggu') {
        b['status'] = 'kedaluwarsa';
      }
    }
    biaya['status_biaya'] = 'ditolak';
    biaya['batas_bayar'] = null;
    biaya['total'] = ((biaya['rincian'] as List).first as Map)['subtotal'];
    majukan(id, 'dikerjakan');
  }

  /// Biaya perbaikan dibayar: teknisi mulai memperbaiki.
  void lunasiBiaya(int id) {
    final p = _p(id);
    final bayar = (p['pembayaran'] as List)
        .cast<Map<String, dynamic>>()
        .lastWhere((b) => b['jenis'] == 'pelunasan');
    _lunaskan(id, bayar, 'QRIS');
  }

  /// Teknisi palsu selesai bekerja: semua biaya sudah dibayar sebelumnya.
  void selesaiDikerjakan(int id) => majukan(id, 'selesai');

  /// Pesanan Dina yang sudah dibayar dan diterima teknisi Andi, lalu
  /// dimajukan ke [status]. [biaya] diajukan teknisi (dan disetujui bila
  /// status sudah melewati persetujuan).
  Future<PesananPelanggan> buatPesananUji({
    String layanan = 'Service AC',
    String status = 'pengecekan_awal',
    Map<String, int>? biaya,
  }) async {
    await masukPelanggan();
    final l = this.layanan.firstWhere((x) => x['nama'] == layanan);
    final p = _buatPesanan({
      'id_layanan': l['id'],
      'jumlah_unit': 1,
      'jenis_ac': 'split',
      'pk': 1,
      'id_lokasi': 1,
      'detail_lokasi': 'Pagar hitam',
      'jadwal_service': DateTime.now().toIso8601String(),
    }, 1);
    final bayar = (p['pembayaran'] as List).first as Map<String, dynamic>;
    bayar['status'] = 'berhasil';
    bayar['metode'] = 'QRIS';
    p['bisa_dibatalkan'] = false;
    p['teknisi'] = {
      'id': 2,
      'nama': 'Andi Saputra',
      'no_telepon': '081234567890',
      'jenis_kendaraan': 'Honda Beat',
      'plat_nomor': 'BP 4892 QL',
      'deskripsi': 'Berpengalaman 5 tahun menangani AC rumah dan kantor.',
      'rating': 4.8,
      'jumlah_ulasan': 12,
    };
    pesanan.add(p);
    final id = p['id'] as int;
    majukan(id, 'pengecekan_awal');
    if (biaya != null) ajukanBiaya(id, biaya, catatan: 'Perlu diganti.');
    if (['menunggu_pembayaran', 'dikerjakan', 'selesai'].contains(status)) {
      if (biaya != null) {
        setujuiBiaya(id);
        if (status != 'menunggu_pembayaran') lunasiBiaya(id);
      } else {
        majukan(id, 'dikerjakan');
      }
      if (status == 'selesai') selesaiDikerjakan(id);
    } else if (status != 'pengecekan_awal' && biaya == null) {
      majukan(id, status);
    }
    return PesananPelanggan.dariJson(p);
  }

  // ---------- Sisi teknisi (akun id 2) ----------

  static const _idTeknisi = 2;
  bool teknisiOnline = false;

  /// Pelanggan tiruan menyetujui biaya setelah teknisi memeriksa status
  /// sebanyak ini; `null` = tidak pernah menanggapi.
  int? setujuiSetelahPeriksa = 1;
  int _periksaBiaya = 0;

  /// Masuk sebagai teknisi contoh (Rizky).
  static Future<void> masukTeknisi() async {
    final h = await AuthService.login(
      'teknisi@acare.id',
      sandiContoh,
      UserRole.teknisi,
    );
    if (!h.berhasil) throw StateError('Gagal masuk: ${h.pesan}');
  }

  /// Pesanan baru yang sudah dibayar dan ditawarkan ke teknisi contoh.
  Map<String, dynamic> tawarkan({String layanan = 'Service AC'}) {
    final l = this.layanan.firstWhere((x) => x['nama'] == layanan);
    final p = _buatPesanan({
      'id_layanan': l['id'],
      'jumlah_unit': 1,
      'jenis_ac': 'split',
      'pk': 1,
      'merek': 'Daikin',
      'id_lokasi': 1,
      'detail_lokasi': 'Batu Aji',
      'jadwal_service': DateTime.now().toIso8601String(),
      'catatan': 'AC kamar utama netes air.',
      'detail_layanan': {
        'keluhan': ['Tidak dingin'],
      },
    }, 1);
    ((p['pembayaran'] as List).first as Map)['status'] = 'berhasil';
    p['ditawari'] = _idTeknisi;
    p['foto'] = <Map<String, dynamic>>[];
    pesanan.add(p);
    return p;
  }

  Map<String, dynamic> _jsonPekerjaan(Map<String, dynamic> p) {
    final tawaran = p['status'] == 'mencari_teknisi';
    final l = p['layanan'] as Map<String, dynamic>;
    final biaya = p['biaya'] as Map<String, dynamic>;
    return {
      'id': p['id'],
      'kode': p['kode'],
      'status': p['status'],
      'layanan': l['nama'],
      'bisa_biaya_tambahan': (layanan.firstWhere(
        (x) => x['id'] == l['id'],
      ))['bisa_biaya_tambahan'],
      'jumlah_unit': p['jumlah_unit'],
      'jenis_ac': p['jenis_ac'],
      'pk': p['pk'],
      'merek': p['merek'],
      'unit': p['unit'],
      'biaya_awal': ((biaya['rincian'] as List).first as Map)['subtotal'],
      'persentase_platform': p['persentase_platform'] ?? 10,
      'detail_layanan': p['detail_layanan'],
      'catatan': p['catatan'],
      'pelanggan': {
        'nama': 'Dina Safitri',
        'no_telepon': tawaran ? null : '081111111111',
      },
      'alamat': {
        'alamat_lengkap': (p['alamat'] as Map)['alamat_lengkap'],
        'detail_lokasi': p['detail_lokasi'],
        'latitude': (p['alamat'] as Map)['latitude'],
        'longitude': (p['alamat'] as Map)['longitude'],
      },
      'jarak_km': 2.1,
      'menit_tempuh': 7,
      if (tawaran) 'tawaran': {'sisa_detik': 30},
      'biaya': {
        'rincian': biaya['rincian'],
        'total': biaya['total'],
        'status_biaya': biaya['status_biaya'],
        'catatan': biaya['catatan_teknisi'],
        'batas_bayar': biaya['batas_bayar'],
      },
      'foto': p['foto'] ?? [],
      'waktu': p['waktu'],
      'jenis': p['jenis'] ?? 'sekarang',
      'jadwal': p['jadwal'] == null
          ? null
          : {
              ...(p['jadwal'] as Map<String, dynamic>),
              'sudah_dibayar': _awalLunas(p),
              'bisa_mulai': p['status'] == 'terjadwal' && _awalLunas(p),
            },
    };
  }

  static const _statusJadwal = {'menunggu_konfirmasi', 'terjadwal'};

  /// Teknisi tiruan menolak menerima jadwal karena bentrok.
  bool bentrokSaatTerima = false;

  /// Pelanggan tiruan: pengajuan jadwal ditolak server karena bentrok.
  bool bentrokSaatAjukan = false;

  bool _awalLunas(Map<String, dynamic> p) => (p['pembayaran'] as List).any(
    (b) => b['jenis'] == 'awal' && b['status'] == 'berhasil',
  );

  /// Jadwal dari pesanan selesai Dina ke teknisi contoh (Rizky), status
  /// [status] (`menunggu_konfirmasi` / `terjadwal`), [dibayar] bila
  /// biaya awal sudah lunas.
  Map<String, dynamic> buatJadwalUji({
    String status = 'menunggu_konfirmasi',
    bool dibayar = false,
    String layanan = 'Cuci AC',
    DateTime? waktu,
  }) {
    final l = this.layanan.firstWhere((x) => x['nama'] == layanan);
    final p = _buatPesanan({
      'id_layanan': l['id'],
      'jumlah_unit': 2,
      'jenis_ac': 'split',
      'pk': 1,
      'id_lokasi': 1,
      'jadwal_service': (waktu ?? DateTime.now().add(const Duration(days: 1)))
          .toUtc()
          .toIso8601String(),
    }, 1);
    _jadikanJadwal(p, {'nama': 'Rizky Pratama'});
    pesanan.add(p);
    if (status == 'terjadwal') {
      p['status'] = 'terjadwal';
      p['pembayaran'] = [
        {
          'id': (p['id'] as int) * 10,
          'jenis': 'awal',
          'status': dibayar ? 'berhasil' : 'menunggu',
          'jumlah': (p['biaya'] as Map)['total'],
          'metode': dibayar ? 'QRIS' : null,
        },
      ];
    }
    return p;
  }

  void _jadikanJadwal(Map<String, dynamic> p, Object? teknisi) {
    p['status'] = 'menunggu_konfirmasi';
    p['jenis'] = 'terjadwal';
    p['id_teknisi'] = _idTeknisi;
    p['teknisi'] = teknisi;
    p['pembayaran'] = <Map<String, dynamic>>[];
    p['jadwal'] = {
      'waktu': p['jadwal_service'],
      'batas_konfirmasi': DateTime.now()
          .add(const Duration(hours: 2))
          .toUtc()
          .toIso8601String(),
      'batas_bayar': null,
    };
  }

  static const _statusBekerja = {
    'menuju_lokasi',
    'tiba',
    'pengecekan_awal',
    'menunggu_persetujuan_biaya',
    'dikerjakan',
    'menunggu_pembayaran',
  };

  Map<String, dynamic>? get _pekerjaanTeknisi => pesanan
      .where(
        (p) =>
            p['id_teknisi'] == _idTeknisi &&
            _statusBekerja.contains(p['status']),
      )
      .firstOrNull;

  http.Response? _ruteTeknisi(String rute, Map<String, dynamic> isi) {
    if (rute == 'PUT /teknisi/status') {
      if (isi['online'] != true && _pekerjaanTeknisi != null) {
        return _json(409, {
          'message': 'Selesaikan pesanan yang sedang berjalan sebelum offline.',
          'kode': 'masih_ada_pekerjaan',
        });
      }
      teknisiOnline = isi['online'] == true;
      return _json(200, {
        'data': {'online': teknisiOnline},
      });
    }
    if (rute == 'PUT /teknisi/lokasi') return _json(200, {'data': {}});
    if (rute == 'GET /teknisi/dompet') {
      return _json(200, {'data': _dompetTeknisi()});
    }
    if (rute == 'GET /teknisi/riwayat') {
      return _json(200, {'data': pendapatanTeknisi});
    }
    if (rute == 'POST /teknisi/pencairan') {
      final nominal = (isi['nominal'] as num).toInt();
      if (nominal < 50000) {
        return _galat({'nominal': 'Minimal pencairan Rp50.000.'});
      }
      if (nominal > (_dompetTeknisi()['saldo'] as int)) {
        return _json(422, {
          'message': 'Nominal melebihi saldo yang bisa dicairkan.',
          'kode': 'saldo_tidak_cukup',
        });
      }
      final id = pencairanTeknisi.length + 1;
      pencairanTeknisi.insert(0, {
        'id': id,
        'kode': 'WD-${id.toString().padLeft(6, '0')}',
        'nominal': nominal,
        'status': 'menunggu',
        'label_status': 'Menunggu',
        'rekening': 'BNI • 1234567890 a.n Andi Saputra',
        'alasan_penolakan': null,
        'diajukan_pada': DateTime.now().toUtc().toIso8601String(),
      });
      return _json(201, {'data': _dompetTeknisi()});
    }
    if (rute == 'GET /teknisi/tawaran') {
      final p = teknisiOnline
          ? pesanan
                .where(
                  (p) =>
                      p['ditawari'] == _idTeknisi &&
                      p['status'] == 'mencari_teknisi',
                )
                .firstOrNull
          : null;
      return _json(200, {'data': p == null ? null : _jsonPekerjaan(p)});
    }
    if (rute == 'GET /teknisi/jadwal') {
      final daftar = pesanan
          .where(
            (p) =>
                p['id_teknisi'] == _idTeknisi &&
                _statusJadwal.contains(p['status']),
          )
          .map(_jsonPekerjaan)
          .toList();
      return _json(200, {'data': daftar});
    }
    final mj = RegExp(r'^POST /teknisi/jadwal/(\d+)/(terima|tolak|mulai)$')
        .firstMatch(rute);
    if (mj != null) {
      final p = pesanan
          .where(
            (x) =>
                x['id'] == int.parse(mj.group(1)!) &&
                x['id_teknisi'] == _idTeknisi,
          )
          .firstOrNull;
      if (p == null) return _json(404, {'message': 'Data tidak ditemukan.'});
      final aksi = mj.group(2)!;
      final harus = aksi == 'mulai' ? 'terjadwal' : 'menunggu_konfirmasi';
      if (p['status'] != harus) {
        return _json(409, {
          'message': 'Jadwal ini sudah tidak menunggu tindakan ini.',
          'kode': 'status_tidak_sesuai',
        });
      }
      switch (aksi) {
        case 'terima':
          if (bentrokSaatTerima) {
            return _json(409, {
              'message': 'Jadwal ini bertabrakan dengan jadwal Anda yang lain.',
              'kode': 'bentrok_jadwal',
            });
          }
          p['status'] = 'terjadwal';
          final total = (p['biaya'] as Map)['total'] as int;
          p['pembayaran'] = [
            {
              'id': (p['id'] as int) * 10,
              'jenis': 'awal',
              'status': 'menunggu',
              'jumlah': total,
              'metode': null,
            },
          ];
          (p['jadwal'] as Map)['batas_bayar'] = DateTime.now()
              .add(const Duration(hours: 2))
              .toUtc()
              .toIso8601String();
        case 'tolak':
          if ('${isi['alasan'] ?? ''}'.trim().isEmpty) {
            return _galat({'alasan': 'Tulis alasan menolak jadwal.'});
          }
          p['status'] = 'dibatalkan';
          p['alasan_pembatalan'] = 'Ditolak teknisi: ${isi['alasan']}';
        case 'mulai':
          if (!_awalLunas(p)) {
            return _json(409, {
              'message': 'Jadwal belum bisa dimulai.',
              'kode': 'belum_bisa_dimulai',
            });
          }
          majukan(p['id'] as int, 'menuju_lokasi');
      }
      return _json(200, {'data': _jsonPekerjaan(p)});
    }
    if (rute == 'GET /teknisi/pekerjaan') {
      final p = _pekerjaanTeknisi;
      // Pelanggan tiruan menanggapi biaya.
      if (p != null &&
          p['status'] == 'menunggu_persetujuan_biaya' &&
          setujuiSetelahPeriksa != null &&
          ++_periksaBiaya >= setujuiSetelahPeriksa!) {
        setujuiBiaya(p['id'] as int);
      } else if (p != null &&
          p['status'] == 'menunggu_pembayaran' &&
          setujuiSetelahPeriksa != null) {
        // Pelanggan tiruan membayar pada pemeriksaan berikutnya.
        lunasiBiaya(p['id'] as int);
      }
      return _json(200, {'data': p == null ? null : _jsonPekerjaan(p)});
    }

    final m = RegExp(r'^POST /teknisi/(tawaran|pekerjaan)/(\d+)/([\w-]+)$')
        .firstMatch(rute);
    if (m == null) return null;
    final p = pesanan
        .where((x) => x['id'] == int.parse(m.group(2)!))
        .firstOrNull;
    if (p == null) return _json(404, {'message': 'Data tidak ditemukan.'});
    final id = p['id'] as int;
    String? harus;
    switch (m.group(3)) {
      case 'terima':
        if (p['ditawari'] != _idTeknisi || p['status'] != 'mencari_teknisi') {
          return _json(409, {
            'message':
                'Tawaran ini sudah tidak berlaku. Tunggu tawaran berikutnya.',
            'kode': 'tawaran_tidak_berlaku',
          });
        }
        p['id_teknisi'] = _idTeknisi;
        p['ditawari'] = null;
        p['teknisi'] = {'nama': 'Rizky Pratama'};
        majukan(id, 'menuju_lokasi');
      case 'tolak':
        p['ditawari'] = null;
        return _json(200, {'message': 'Tawaran ditolak.'});
      case 'tiba':
        harus = 'menuju_lokasi';
        if (p['status'] == harus) majukan(id, 'tiba');
      case 'pengecekan':
        harus = 'tiba';
        if (p['status'] == harus) majukan(id, 'pengecekan_awal');
      case 'foto-pemeriksaan':
        (p['foto'] as List).add({
          'id': (p['foto'] as List).length + 1,
          'tahap': 'pemeriksaan',
        });
      case 'biaya':
        harus = 'pengecekan_awal';
        if (p['status'] == harus) {
          ajukanBiaya(id, {
            for (final i in (isi['item'] as List).cast<Map>())
              '${i['nama']}': (i['harga'] as num).toInt(),
          }, catatan: '${isi['catatan'] ?? ''}');
          _periksaBiaya = 0;
        }
      case 'tanpa-biaya':
        harus = 'pengecekan_awal';
        if (p['status'] == harus) majukan(id, 'dikerjakan');
      case 'selesai':
        harus = 'dikerjakan';
        if (p['status'] == harus) selesaiDikerjakan(id);
    }
    if (harus != null && p['status'] == harus) {
      return _json(409, {
        'message': 'Langkah ini tidak sesuai dengan status pesanan saat ini.',
      });
    }
    return _json(200, {'data': _jsonPekerjaan(p)});
  }

  /// Riwayat contoh untuk akun Dina (selesai/dibatalkan).
  void tambahRiwayat({
    required String layanan,
    required String status,
    int total = 100000,
    String? alasan,
    String statusBayar = 'berhasil',
  }) {
    final l = this.layanan.firstWhere((x) => x['nama'] == layanan);
    final id = 100 + pesanan.length;
    pesanan.add({
      'id': id,
      'id_pelanggan': 1,
      'kode': 'AC-${id.toString().padLeft(6, '0')}',
      'status': status,
      'layanan': {'id': l['id'], 'nama': layanan, 'harga': l['harga']},
      'jumlah_unit': 1,
      'jenis_ac': 'split',
      'pk': 1,
      'merek': 'Daikin',
      'alamat': alamat[1]!.first,
      'teknisi': status == 'selesai' ? {'nama': 'Budi Santoso'} : null,
      'biaya': {'total': total, 'rincian': []},
      'pembayaran': [
        {
          'id': id * 10,
          'jenis': 'awal',
          'status': statusBayar,
          'jumlah': total,
        },
      ],
      'alasan_pembatalan': alasan,
      'waktu': {
        'dibuat': DateTime(2026, 10, 1).toIso8601String(),
        status == 'selesai' ? 'selesai' : 'dibatalkan': DateTime(
          2026,
          10,
          1,
          12,
        ).toIso8601String(),
      },
    });
  }

  Map<String, dynamic> _buatPesanan(Map<String, dynamic> isi, int idPelanggan) {
    final l = layanan.firstWhere((l) => l['id'] == isi['id_layanan']);
    final alamatnya = (alamat[idPelanggan] ?? []).firstWhere(
      (a) => a['id'] == isi['id_lokasi'],
    );
    // Seperti server: `unit` (daftar unit AC) atau format lama jumlah_unit.
    final daftarUnit = (isi['unit'] as List?)
        ?.map((u) => Map<String, dynamic>.from(u as Map))
        .toList();
    final pertama = daftarUnit?.first ?? isi;
    final unit = daftarUnit?.length ?? (isi['jumlah_unit'] as num).toInt();
    final total = (l['harga'] as int) * unit;
    final id = 100 + pesanan.length;
    return {
      'id': id,
      'id_pelanggan': idPelanggan,
      'kode': 'AC-${id.toString().padLeft(6, '0')}',
      'status': 'mencari_teknisi',
      'layanan': {'id': l['id'], 'nama': l['nama'], 'harga': l['harga']},
      'jumlah_unit': unit,
      'jenis_ac': pertama['jenis_ac'],
      'pk': pertama['pk'],
      'merek': pertama['merek'],
      'unit':
          daftarUnit ??
          List.generate(
            unit,
            (_) => {
              'jenis_ac': isi['jenis_ac'],
              'pk': isi['pk'],
              'merek': isi['merek'],
            },
          ),
      'alamat': alamatnya,
      'detail_lokasi': isi['detail_lokasi'],
      'jadwal_service': isi['jadwal_service'],
      'detail_layanan': isi['detail_layanan'] ?? {},
      'catatan': isi['catatan'],
      'biaya': {
        'total': total,
        'rincian': [
          {
            'nama': l['nama'],
            'jenis': 'layanan',
            'jumlah': unit,
            'harga': l['harga'],
            'subtotal': total,
            'ditagih': true,
          },
        ],
        'status_biaya': null,
        'catatan_teknisi': null,
      },
      'waktu': {'dibuat': DateTime.now().toIso8601String()},
      'pembayaran': [
        {
          'id': id * 10,
          'jenis': 'awal',
          'status': 'menunggu',
          'jumlah': total,
          'metode': null,
        },
      ],
      'teknisi': null,
      'bisa_dibatalkan': true,
    };
  }

  int _idAlamat = 10;

  /// Tagihan Xendit tiruan dianggap lunas setelah sekian kali diperiksa.
  int bayarLunasSetelahPeriksa = 1;

  /// Tiruan Xendit menolak pembuatan tagihan.
  bool gagalBuatTagihan = false;

  final Map<int, int> _sisaPeriksaBayar = {};

  void _lunaskan(int idPesanan, Map<String, dynamic> bayar, String metode) {
    bayar['status'] = 'berhasil';
    bayar['metode'] = metode;
    bayar['instruksi'] = null;
    if (bayar['jenis'] == 'pelunasan') {
      (_p(idPesanan)['biaya'] as Map)['batas_bayar'] = null;
      majukan(idPesanan, 'dikerjakan');
    }
  }

  /// Jeda setiap respons, untuk menguji tampilan saat menunggu server.
  Duration jeda = Duration.zero;

  /// Notifikasi tersimpan: `id`, `id_penerima`, `judul`, `isi`, `tipe`,
  /// `dibaca`, `dibuat_pada`.
  final List<Map<String, dynamic>> notifikasi = [];

  /// Pengaduan yang dikirim lewat aplikasi.
  final List<Map<String, dynamic>> pengaduan = [];

  /// Pesan chat per id pesanan.
  final Map<int, List<Map<String, dynamic>>> chat = {};
  int _idChat = 0;

  /// Lawan bicara membalas otomatis setiap pesan (null = tidak membalas).
  String? balasanChat;

  static const _statusChat = {
    'menuju_lokasi',
    'tiba',
    'pengecekan_awal',
    'menunggu_persetujuan_biaya',
    'dikerjakan',
    'menunggu_pembayaran',
  };

  /// Gambar PNG 1x1 untuk foto dari server palsu.
  static final pngContoh = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  );

  /// token -> id akun.
  final Map<String, int> token = {};

  /// Kode verifikasi lupa kata sandi yang "dikirim ke email".
  static const kodeResetContoh = '123456';

  /// email -> kode verifikasi yang masih berlaku.
  final Map<String, String> kodeReset = {};

  /// Pendapatan teknisi contoh (Andi), terbaru dulu.
  final List<Map<String, dynamic>> pendapatanTeknisi = [
    {
      'id_pesanan': 1,
      'kode': 'AC-000001',
      'layanan': 'Service AC',
      'nama_pelanggan': 'Budi Santoso',
      'wilayah': 'Nagoya',
      'selesai_pada': '2026-11-15T07:30:00Z',
      'total_dibayar': 200000,
      'diterima': 180000,
      'rating': 5,
    },
    {
      'id_pesanan': 2,
      'kode': 'AC-000002',
      'layanan': 'Cuci AC',
      'nama_pelanggan': 'Rina Melati',
      'wilayah': 'Batam Centre',
      'selesai_pada': '2026-11-14T03:00:00Z',
      'total_dibayar': 75000,
      'diterima': 67500,
      'rating': null,
    },
  ];

  /// Pengajuan pencairan teknisi, terbaru dulu.
  final List<Map<String, dynamic>> pencairanTeknisi = [];

  Map<String, dynamic> _dompetTeknisi() {
    final masuk = pendapatanTeknisi.fold<int>(
      0,
      (a, r) => a + (r['diterima'] as int),
    );
    final keluar = pencairanTeknisi
        .where((p) => p['status'] != 'ditolak')
        .fold<int>(0, (a, p) => a + (p['nominal'] as int));
    final hariIni = DateTime.now();
    final hari = pendapatanTeknisi.where((r) {
      final t = DateTime.parse(r['selesai_pada'] as String).toLocal();
      return t.year == hariIni.year &&
          t.month == hariIni.month &&
          t.day == hariIni.day;
    });
    return {
      'saldo': masuk - keluar,
      'pendapatan_hari_ini': hari.fold<int>(
        0,
        (a, r) => a + (r['diterima'] as int),
      ),
      'total_pendapatan': masuk,
      'minimum_pencairan': 50000,
      'rekening': {
        'nama_bank': 'BNI',
        'no_rekening': '1234567890',
        'atas_nama': 'Andi Saputra',
      },
      'pencairan': pencairanTeknisi,
    };
  }

  /// Token FCM perangkat -> id akun pemiliknya.
  final Map<String, int> perangkat = {};

  /// Semua permintaan yang diterima, misal `POST /masuk`.
  final List<String> log = [];

  int _urut = 0;

  /// Masuk sebagai pelanggan contoh (Dina) lewat API palsu.
  static Future<void> masukPelanggan() async {
    final h = await AuthService.login(
      'pelanggan@gmail.com',
      sandiContoh,
      UserRole.pelanggan,
    );
    if (!h.berhasil) throw StateError('Gagal masuk: ${h.pesan}');
  }

  /// Pasang server baru (data contoh segar) dan kosongkan sesi aplikasi.
  static ServerPalsu pasang() {
    final s = ServerPalsu();
    aktif = s;
    ApiClient.alamat = 'http://acare.test/api';
    ApiClient.klien = MockClient(s._tangani);
    ApiClient.penyimpanan = PenyimpananMemori();
    AuthService.akun.value = null;
    return s;
  }

  static String normalkanTelepon(String n) {
    var a = n.replaceAll(RegExp(r'\D'), '');
    if (a.startsWith('62')) a = '0${a.substring(2)}';
    if (a.startsWith('8')) a = '0$a';
    return a;
  }

  Map<String, dynamic> _publik(Map<String, dynamic> a) => {
    for (final e in a.entries)
      if (e.key != 'kata_sandi' && e.key != 'status_akun') e.key: e.value,
    'terkunci': [if (a['teknisi'] != null) 'nama', 'email'],
  };

  http.Response _json(int status, Map<String, dynamic> isi) => http.Response(
    jsonEncode(isi),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  http.Response _galat(Map<String, String> kolom) => _json(422, {
    'message': kolom.values.first,
    'errors': {
      for (final e in kolom.entries) e.key: [e.value],
    },
  });

  Map<String, dynamic>? _pemilikToken(http.Request r) {
    final h = r.headers['Authorization'] ?? r.headers['authorization'];
    final id = h == null ? null : token[h.replaceFirst('Bearer ', '')];
    if (id == null) return null;
    return akun.firstWhere((a) => a['id'] == id);
  }

  /// Kolom teks dari body multipart (berkas diabaikan).
  Map<String, String> _kolomMultipart(http.Request r) {
    final teks = latin1.decode(r.bodyBytes);
    final hasil = <String, String>{};
    final pola = RegExp(
      r'name="([^"]+)"\r\n(?!Content-Type)(?:\r\n)([\s\S]*?)\r\n--',
    );
    for (final m in pola.allMatches(teks)) {
      hasil[m.group(1)!] = m.group(2)!;
    }
    return hasil;
  }

  int _jumlahBerkas(http.Request r) =>
      RegExp('filename="').allMatches(latin1.decode(r.bodyBytes)).length;

  Map<String, String> _cekUnik(String? email, String? telepon, {int? kecuali}) {
    final g = <String, String>{};
    if (email != null &&
        akun.any((a) => a['email'] == email && a['id'] != kecuali)) {
      g['email'] = 'Email sudah terdaftar.';
    }
    if (telepon != null &&
        akun.any((a) => a['no_telepon'] == telepon && a['id'] != kecuali)) {
      g['no_telepon'] = 'Nomor telepon sudah terdaftar.';
    }
    return g;
  }

  Future<http.Response> _tangani(http.Request r) async {
    if (jeda > Duration.zero) await Future<void>.delayed(jeda);
    final path = r.url.path.replaceFirst('/api', '');
    log.add('${r.method} $path');
    final multipart =
        r.headers['content-type']?.startsWith('multipart/') ?? false;
    final Map<String, dynamic> isi = multipart
        ? _kolomMultipart(r)
        : (r.body.isEmpty ? {} : jsonDecode(r.body) as Map<String, dynamic>);

    switch ('${r.method} $path') {
      case 'POST /daftar':
      case 'POST /daftar/teknisi':
        final email = '${isi['email']}'.trim().toLowerCase();
        final telepon = normalkanTelepon('${isi['no_telepon']}');
        final unik = _cekUnik(email, telepon);
        if (unik.isNotEmpty) return _galat(unik);
        final teknisi = path.endsWith('teknisi');
        if (teknisi && _jumlahBerkas(r) < 5) {
          return _galat({'dokumen.ktp': 'KTP wajib diisi.'});
        }
        final baru = {
          'id': 100 + _urut++,
          'nama': '${isi['nama']}'.trim(),
          'email': email,
          'no_telepon': telepon,
          'kata_sandi': isi['kata_sandi'],
          'role': teknisi ? 'teknisi' : 'pelanggan',
          'status_akun': 'aktif',
          'foto_profil': null,
          if (teknisi)
            'teknisi': {
              'status_verifikasi': 'menunggu',
              'alasan_penolakan': null,
              'jenis_kendaraan': isi['jenis_kendaraan'],
              'plat_nomor': isi['plat_nomor'],
              'deskripsi': null,
              'nama_bank': isi['nama_bank'],
              'no_rekening': isi['no_rekening'],
              'atas_nama': isi['atas_nama'],
            },
        };
        akun.add(baru);
        return _json(201, {'message': 'OK', 'pengguna': _publik(baru)});

      case 'POST /lupa-kata-sandi':
        final email = '${isi['email'] ?? ''}'.trim().toLowerCase();
        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
          return _galat({'email': 'Format email tidak valid.'});
        }
        // Seperti server asli: jawaban sama walau email tidak terdaftar,
        // supaya tidak bisa dipakai menebak email orang lain.
        if (akun.any((a) => a['email'] == email)) {
          kodeReset[email] = kodeResetContoh;
        }
        return _json(200, {
          'message':
              'Bila email terdaftar, kode verifikasi sudah dikirim. '
              'Kode berlaku 15 menit.',
        });

      case 'POST /lupa-kata-sandi/atur-ulang':
        final email = '${isi['email'] ?? ''}'.trim().toLowerCase();
        if (kodeReset[email] == null || kodeReset[email] != isi['kode']) {
          return _galat({
            'kode': 'Kode verifikasi salah atau sudah kedaluwarsa.',
          });
        }
        final baru = '${isi['kata_sandi'] ?? ''}';
        if (baru.length < 8) {
          return _galat({'kata_sandi': 'Kata sandi minimal 8 karakter.'});
        }
        kodeReset.remove(email);
        akun.firstWhere((a) => a['email'] == email)['kata_sandi'] = baru;
        // Semua perangkat yang masuk dengan akun ini dikeluarkan.
        final id = akun.firstWhere((a) => a['email'] == email)['id'];
        token.removeWhere((_, v) => v == id);
        return _json(200, {
          'message': 'Kata sandi berhasil diatur ulang. Silakan masuk.',
        });

      case 'POST /masuk':
        final email = '${isi['email'] ?? ''}'.trim().toLowerCase();
        if (!email.contains('@')) {
          return _galat({'email': 'Format email tidak valid.'});
        }
        final a = akun.where((a) => a['email'] == email).firstOrNull;
        if (a == null || a['kata_sandi'] != isi['kata_sandi']) {
          return _json(401, {
            'message': 'Email atau kata sandi salah.',
            'kode': 'kredensial_salah',
          });
        }
        if (a['role'] != isi['peran']) {
          return _json(403, {
            'message': 'Akun ini terdaftar sebagai peran lain.',
            'kode': 'peran_tidak_sesuai',
          });
        }
        if (a['status_akun'] != 'aktif') {
          return _json(403, {
            'message': 'Akun Anda diblokir. Hubungi Pusat Bantuan ACare.',
            'kode': 'akun_diblokir',
          });
        }
        final t = a['teknisi'] as Map<String, dynamic>?;
        if (t != null && t['status_verifikasi'] == 'ditolak') {
          return _json(403, {
            'message': 'Pendaftaran Anda ditolak Admin.',
            'kode': 'verifikasi_ditolak',
            'alasan': t['alasan_penolakan'],
          });
        }
        if (t != null && t['status_verifikasi'] != 'terverifikasi') {
          return _json(403, {
            'message': 'Akun Anda belum diverifikasi oleh Admin.',
            'kode': 'belum_terverifikasi',
          });
        }
        final baru = 'token-${_urut++}';
        token[baru] = a['id'] as int;
        return _json(200, {'token': baru, 'pengguna': _publik(a)});
    }

    // Semua endpoint di bawah butuh token.
    final saya = _pemilikToken(r);
    if (saya == null) return _json(401, {'message': 'Unauthenticated.'});
    if (saya['status_akun'] != 'aktif') {
      return _json(403, {
        'message': 'Akun Anda diblokir. Hubungi Pusat Bantuan ACare.',
        'kode': 'akun_diblokir',
      });
    }

    switch ('${r.method} $path') {
      case 'PUT /saya/perangkat':
        perangkat[isi['token'] as String] = saya['id'] as int;
        return _json(200, {'message': 'Perangkat terdaftar untuk notifikasi.'});

      case 'DELETE /saya/perangkat':
        if (perangkat[isi['token']] == saya['id']) {
          perangkat.remove(isi['token']);
        }
        return _json(200, {
          'message': 'Notifikasi untuk perangkat ini dimatikan.',
        });

      case 'POST /keluar':
        token.removeWhere((k, v) => r.headers['Authorization'] == 'Bearer $k');
        return _json(200, {'message': 'Anda sudah keluar.'});

      case 'GET /saya':
        return _json(200, {'data': _publik(saya)});

      case 'PUT /saya':
        final email = (isi['email'] as String?)?.trim().toLowerCase();
        final telepon = isi['no_telepon'] == null
            ? null
            : normalkanTelepon('${isi['no_telepon']}');
        final unik = _cekUnik(email, telepon, kecuali: saya['id'] as int);
        if (unik.isNotEmpty) return _galat(unik);
        // Seperti server: email & nama teknisi terkunci, ganti rekening
        // wajib kata sandi.
        if (email != null && email != saya['email']) {
          return _galat({
            'email': 'Email tidak bisa diubah. Hubungi Admin bila perlu.',
          });
        }
        final tk = saya['teknisi'] as Map<String, dynamic>?;
        if (tk != null &&
            isi['nama'] != null &&
            '${isi['nama']}'.trim() != saya['nama']) {
          return _galat({
            'nama':
                'Nama teknisi sesuai data verifikasi dan tidak bisa diubah.',
          });
        }
        final gantiRekening =
            tk != null &&
            [
              'nama_bank',
              'no_rekening',
              'atas_nama',
            ].any((k) => isi.containsKey(k) && '${isi[k]}' != '${tk[k]}');
        if (gantiRekening && isi['kata_sandi'] != saya['kata_sandi']) {
          return _galat({
            'kata_sandi': isi['kata_sandi'] == null
                ? 'Masukkan kata sandi untuk mengganti rekening.'
                : 'Kata sandi tidak sesuai.',
          });
        }
        if (isi['nama'] != null) saya['nama'] = '${isi['nama']}'.trim();
        if (email != null) saya['email'] = email;
        if (telepon != null) saya['no_telepon'] = telepon;
        final t = saya['teknisi'] as Map<String, dynamic>?;
        if (t != null) {
          for (final k in [
            'jenis_kendaraan',
            'plat_nomor',
            'deskripsi',
            'nama_bank',
            'no_rekening',
            'atas_nama',
          ]) {
            if (isi.containsKey(k)) t[k] = isi[k];
          }
        }
        return _json(200, {'data': _publik(saya)});

      case 'POST /saya/foto':
        saya['foto_profil'] = 'http://acare.test/storage/foto-profil/x.jpg';
        return _json(200, {'data': _publik(saya)});

      case 'GET /layanan':
        return _json(200, {'data': layanan});

      case 'GET /alamat':
        return _json(200, {'data': alamat[saya['id']] ?? []});

      case 'POST /alamat':
        if ('${isi['label'] ?? ''}'.trim().isEmpty) {
          return _galat({'label': 'Label alamat wajib diisi.'});
        }
        final baru = {
          'id': _idAlamat++,
          'label': '${isi['label']}'.trim(),
          'alamat_lengkap': '${isi['alamat_lengkap']}'.trim(),
          'latitude': isi['latitude'],
          'longitude': isi['longitude'],
        };
        (alamat[saya['id'] as int] ??= []).add(baru);
        return _json(201, {'data': baru});
    }

    final rute = '${r.method} $path';

    // Kotak notifikasi.
    if (rute == 'GET /notifikasi') {
      final milik = notifikasi.where((n) => n['id_penerima'] == saya['id']);
      return _json(200, {
        'data': [
          for (final n in milik.toList().reversed)
            {
              'id': n['id'],
              'judul': n['judul'],
              'isi': n['isi'],
              'tipe': n['tipe'],
              'dibaca': n['dibaca'] == true,
              'dibuat_pada': n['dibuat_pada'],
            },
        ],
        'belum_dibaca': milik.where((n) => n['dibaca'] != true).length,
      });
    }
    if (rute == 'POST /notifikasi/dibaca-semua') {
      for (final n in notifikasi.where((n) => n['id_penerima'] == saya['id'])) {
        n['dibaca'] = true;
      }
      return _json(200, {'message': 'OK'});
    }
    final cocokNotif = RegExp(r'^POST /notifikasi/(\d+)/dibaca$')
        .firstMatch(rute);
    if (cocokNotif != null) {
      final n = notifikasi
          .where(
            (n) =>
                n['id'] == int.parse(cocokNotif.group(1)!) &&
                n['id_penerima'] == saya['id'],
          )
          .firstOrNull;
      if (n == null) return _json(404, {'message': 'Data tidak ditemukan.'});
      n['dibaca'] = true;
      return _json(200, {'message': 'OK'});
    }

    // Pengaduan.
    if (rute == 'GET /pengaduan') {
      return _json(200, {
        'data': [
          for (final a in pengaduan.reversed)
            if (a['id_pelapor'] == saya['id']) a,
        ],
      });
    }
    if (rute == 'POST /pengaduan') {
      final jenis = '${isi['jenis_pengaduan'] ?? ''}'.trim();
      final deskripsi = '${isi['deskripsi'] ?? ''}'.trim();
      if (jenis.isEmpty || deskripsi.isEmpty) {
        return _galat({'deskripsi': 'Ceritakan kronologi kendala.'});
      }
      final baru = {
        'id': pengaduan.length + 1,
        'id_pelapor': saya['id'],
        'id_pesanan': int.tryParse('${isi['id_pesanan'] ?? ''}'),
        'jenis': jenis,
        'deskripsi': deskripsi,
        'jumlah_bukti': _jumlahBerkas(r),
        'status': 'diajukan',
        'label_status': 'Menunggu ditinjau',
      };
      pengaduan.add(baru);
      return _json(201, {'data': baru});
    }

    // Ulasan dan refund pesanan pelanggan.
    final cocokLayanan = RegExp(r'^POST /pesanan/(\d+)/(ulasan|refund)$')
        .firstMatch(rute);
    if (cocokLayanan != null) {
      final p = pesanan
          .where(
            (x) =>
                x['id'] == int.parse(cocokLayanan.group(1)!) &&
                x['id_pelanggan'] == saya['id'],
          )
          .firstOrNull;
      if (p == null) return _json(404, {'message': 'Data tidak ditemukan.'});
      if (cocokLayanan.group(2) == 'ulasan') {
        if (p['status'] != 'selesai') {
          return _json(409, {
            'message': 'Ulasan bisa diberikan setelah pesanan selesai.',
            'kode': 'pesanan_belum_selesai',
          });
        }
        if (p['ulasan'] != null) {
          return _json(409, {
            'message': 'Anda sudah memberi ulasan untuk pesanan ini.',
            'kode': 'sudah_diulas',
          });
        }
        p['ulasan'] = {
          'rating': isi['rating'],
          'ulasan': isi['ulasan'],
          'tag': isi['tag'] ?? [],
        };
        return _json(200, {'data': p});
      }
      final tertahan = (p['pembayaran'] as List)
          .where((b) => b['status'] == 'tertahan')
          .fold<int>(0, (a, b) => a + (b['jumlah'] as int));
      if (!{'dibatalkan', 'selesai'}.contains(p['status']) || tertahan <= 0) {
        return _json(409, {
          'message': 'Refund hanya untuk pesanan yang sudah berakhir dan dananya tertahan.',
          'kode': 'tidak_bisa_refund',
        });
      }
      final lama = p['refund'] as Map?;
      if (lama != null &&
          !{'ditolak', 'selesai_ditransfer'}.contains(lama['status'])) {
        return _json(409, {
          'message': 'Refund untuk pesanan ini sudah diajukan.',
          'kode': 'refund_sudah_diajukan',
        });
      }
      p['refund'] = {
        'id': 1,
        'status': 'menunggu',
        'nominal': tertahan,
        'nama_bank': isi['nama_bank'],
        'no_rekening': isi['no_rekening'],
        'atas_nama': isi['atas_nama'],
        'alasan_penolakan': null,
        'referensi_transfer': null,
        'diajukan_pada': DateTime(2026, 11, 26, 14).toIso8601String(),
      };
      return _json(200, {'data': p});
    }

    // Chat pelanggan <-> teknisi per pesanan.
    final cocokChat = RegExp(r'^(GET|POST) /pesanan/(\d+)/pesan$')
        .firstMatch(rute);
    if (cocokChat != null) {
      final p = pesanan
          .where(
            (x) =>
                x['id'] == int.parse(cocokChat.group(2)!) &&
                (x['id_pelanggan'] == saya['id'] ||
                    x['id_teknisi'] == saya['id']),
          )
          .firstOrNull;
      if (p == null) return _json(404, {'message': 'Data tidak ditemukan.'});
      final daftar = chat.putIfAbsent(p['id'] as int, () => []);
      final bisaKirim = _statusChat.contains(p['status']);
      Map<String, dynamic> keJson(Map<String, dynamic> m) => {
        'id': m['id'],
        'isi': m['isi'],
        'dari_saya': m['dari'] == saya['id'],
        'dibaca': false,
        'dibuat_pada': m['waktu'],
      };
      if (cocokChat.group(1) == 'GET') {
        final setelah =
            int.tryParse(r.url.queryParameters['setelah'] ?? '') ?? 0;
        return _json(200, {
          'data': [
            for (final m in daftar)
              if ((m['id'] as int) > setelah) keJson(m),
          ],
          'bisa_kirim': bisaKirim,
        });
      }
      final teks = '${isi['isi'] ?? ''}'.trim();
      if (teks.isEmpty) return _galat({'isi': 'Pesan tidak boleh kosong.'});
      if (!bisaKirim) {
        return _json(409, {
          'message': 'Chat hanya bisa dipakai selama pesanan berjalan.',
          'kode': 'chat_ditutup',
        });
      }
      Map<String, dynamic> pesanBaru(Object? dari, String teks) => {
        'id': ++_idChat,
        'dari': dari,
        'isi': teks,
        'waktu': DateTime(2026, 11, 26, 14, 30).toIso8601String(),
      };
      final m = pesanBaru(saya['id'], teks);
      daftar.add(m);
      final balasan = balasanChat;
      if (balasan != null) daftar.add(pesanBaru('lawan', balasan));
      return _json(201, {'data': keJson(m)});
    }

    // Foto kondisi AC: diunggah pelanggan, dibuka pelanggan atau teknisi.
    final cocokFoto = RegExp(
      r'^(GET|POST) /pesanan/(\d+)/(?:foto-kondisi|foto/(\d+))$',
    ).firstMatch(rute);
    if (cocokFoto != null) {
      final p = pesanan
          .where((x) => x['id'] == int.parse(cocokFoto.group(2)!))
          .firstOrNull;
      if (p == null) return _json(404, {'message': 'Data tidak ditemukan.'});
      final daftar = (p['foto'] ??= <Map<String, dynamic>>[]) as List;
      if (cocokFoto.group(1) == 'GET') {
        final id = int.parse(cocokFoto.group(3)!);
        if (!daftar.any((f) => f['id'] == id)) {
          return _json(404, {'message': 'Data tidak ditemukan.'});
        }
        return http.Response.bytes(
          pngContoh,
          200,
          headers: {'content-type': 'image/png'},
        );
      }
      if (p['id_pelanggan'] != saya['id']) {
        return _json(404, {'message': 'Data tidak ditemukan.'});
      }
      final kondisi = daftar.where((f) => f['tahap'] == 'kondisi').length;
      if (kondisi >= 3) {
        return _json(422, {
          'message': 'Maksimal 3 foto kondisi AC.',
          'kode': 'foto_kondisi_penuh',
        });
      }
      daftar.add({'id': 500 + daftar.length, 'tahap': 'kondisi'});
      p['foto_kondisi'] = [
        for (final f in daftar)
          if (f['tahap'] == 'kondisi') {'id': f['id']},
      ];
      return _json(200, {'data': p});
    }

    if (path.startsWith('/teknisi/')) {
      return _ruteTeknisi(rute, isi) ??
          _json(404, {'message': 'Tidak ditemukan.'});
    }
    final milikSaya = pesanan.where((p) => p['id_pelanggan'] == saya['id']);

    if (rute == 'POST /pesanan' && isi['id_pesanan_asal'] != null) {
      final asal = milikSaya
          .where((p) => p['id'] == isi['id_pesanan_asal'])
          .firstOrNull;
      if (asal == null || asal['status'] != 'selesai') {
        return _json(409, {
          'message':
              'Jadwal ulang hanya dari pesanan selesai yang punya teknisi.',
          'kode': 'tidak_bisa_dijadwalkan',
        });
      }
      if (bentrokSaatAjukan) {
        return _json(409, {
          'message': 'Anda sudah punya servis lain di waktu itu.',
          'kode': 'bentrok_jadwal',
        });
      }
      final baru = _buatPesanan(isi, saya['id'] as int);
      _jadikanJadwal(baru, asal['teknisi']);
      baru['id_pesanan_asal'] = asal['id'];
      pesanan.add(baru);
      return _json(201, {'data': baru});
    }

    if (rute == 'POST /pesanan') {
      final aktif = milikSaya.any(
        (p) =>
            !['selesai', 'dibatalkan', ..._statusJadwal].contains(p['status']),
      );
      if (aktif) {
        return _json(409, {
          'message': 'Masih ada pesanan yang sedang berjalan. Selesaikan atau batalkan dulu sebelum memesan lagi.',
          'kode': 'masih_ada_pesanan_aktif',
        });
      }
      final baru = _buatPesanan(isi, saya['id'] as int);
      pesanan.add(baru);
      return _json(201, {'data': baru});
    }

    if (rute == 'GET /pesanan') {
      final status = r.url.queryParameters['status'];
      final hasil = milikSaya
          .where(
            (p) => switch (status) {
              'aktif' => ![
                'selesai',
                'dibatalkan',
                ..._statusJadwal,
              ].contains(p['status']),
              'terjadwal' => _statusJadwal.contains(p['status']),
              null => true,
              _ => p['status'] == status,
            },
          )
          .toList()
          .reversed
          .toList();
      return _json(200, {'data': hasil});
    }

    final cocokPesanan = RegExp(
      r'^(GET|POST) /pesanan/(\d+)(?:/(batal|biaya|pembayaran/(\d+)/(simulasi-lunas|bayar)))?$',
    ).firstMatch(rute);
    if (cocokPesanan != null) {
      final id = int.parse(cocokPesanan.group(2)!);
      final p = milikSaya.where((p) => p['id'] == id).firstOrNull;
      if (p == null) return _json(404, {'message': 'Data tidak ditemukan.'});
      final aksi = cocokPesanan.group(3);
      p['bisa_simulasi_bayar'] = true;
      if (aksi == null) {
        // Pelanggan memeriksa status: tiruan webhook Xendit tiba.
        for (final b
            in (p['pembayaran'] as List).cast<Map<String, dynamic>>()) {
          final sisa = _sisaPeriksaBayar[b['id'] as int];
          if (sisa == null || b['status'] != 'menunggu') continue;
          if (sisa <= 1) {
            _sisaPeriksaBayar.remove(b['id']);
            _lunaskan(id, b, b['metode'] as String? ?? 'QRIS');
            return _json(200, {'data': p});
          }
          _sisaPeriksaBayar[b['id'] as int] = sisa - 1;
        }
      }
      final semuaBayar = (p['pembayaran'] as List).cast<Map<String, dynamic>>();
      final idBayar = int.tryParse(cocokPesanan.group(4) ?? '');
      final bayar = idBayar == null
          ? semuaBayar.firstOrNull ?? <String, dynamic>{'status': 'menunggu'}
          : semuaBayar.firstWhere((b) => b['id'] == idBayar);

      if (aksi == 'biaya') {
        final biaya = p['biaya'] as Map<String, dynamic>;
        final setuju = isi['setuju'] == true;
        if (p['status'] == 'menunggu_pembayaran' && !setuju) {
          batalBayarBiaya(id);
          return _json(200, {'data': p});
        }
        if (p['status'] != 'menunggu_persetujuan_biaya') {
          return _json(409, {
            'message': 'Waktu persetujuan sudah habis, pesanan dilanjutkan dengan biaya awal saja.',
            'kode': 'tidak_ada_persetujuan',
          });
        }
        if (setuju) {
          setujuiBiaya(id);
        } else {
          biaya['status_biaya'] = 'ditolak';
          majukan(id, 'dikerjakan');
        }
      } else if (aksi == 'batal') {
        if (!['mencari_teknisi', ..._statusJadwal].contains(p['status'])) {
          return _json(422, {
            'message':
                'Pesanan tidak bisa dibatalkan karena teknisi sudah ditemukan.',
            'kode': 'tidak_bisa_dibatalkan',
          });
        }
        p['status'] = 'dibatalkan';
        p['bisa_dibatalkan'] = false;
        p['alasan_pembatalan'] =
            isi['alasan'] ?? 'Dibatalkan oleh pelanggan saat mencari teknisi';
        bayar['status'] = bayar['status'] == 'berhasil'
            ? 'tertahan'
            : 'kedaluwarsa';
      } else if (cocokPesanan.group(5) == 'bayar') {
        // Tiruan Xendit: tagihan dibuat; dianggap lunas setelah
        // [bayarLunasSetelahPeriksa] kali pelanggan memeriksa status.
        if (bayar['status'] != 'menunggu') {
          return _json(409, {
            'message': 'Tagihan ini tidak menunggu pembayaran.',
            'kode': 'bukan_tagihan_aktif',
          });
        }
        if (gagalBuatTagihan) {
          return _json(502, {
            'message': 'Tagihan belum bisa dibuat. Coba lagi sebentar lagi atau pilih metode lain.',
            'kode': 'xendit_gagal',
          });
        }
        final kanal = isi['metode'] as String;
        final jenis = kanal == 'QRIS'
            ? 'qr'
            : kanal.endsWith('_VIRTUAL_ACCOUNT')
            ? 'va'
            : 'ewallet';
        bayar['metode'] = kanal;
        bayar['instruksi'] = {
          'metode': kanal,
          'nama_metode': kanal,
          'jenis': jenis,
          'kode': switch (jenis) {
            'qr' => '00020101021226670016ID.CO.QRIS',
            'va' => '8808123456789012',
            _ => null,
          },
          'url': jenis == 'ewallet' ? 'https://ewallet.contoh/bayar' : null,
          'kedaluwarsa_pada': DateTime.now()
              .add(const Duration(minutes: 30))
              .toUtc()
              .toIso8601String(),
        };
        _sisaPeriksaBayar[bayar['id'] as int] = bayarLunasSetelahPeriksa;
      } else if (aksi != null) {
        _lunaskan(id, bayar, 'SIMULASI');
      } else if (p['status'] == 'mencari_teknisi' &&
          bayar['status'] == 'berhasil') {
        // Pelanggan memeriksa status: teknisi palsu menerima setelah beberapa kali.
        final n = _jumlahPeriksa[id] = (_jumlahPeriksa[id] ?? 0) + 1;
        if (terimaSetelahPeriksa != null && n >= terimaSetelahPeriksa!) {
          p['status'] = 'menuju_lokasi';
          p['bisa_dibatalkan'] = false;
          p['teknisi'] = {
            'id': 2,
            'nama': 'Andi Saputra',
            'no_telepon': '081234567890',
            'jenis_kendaraan': 'Honda Beat',
            'plat_nomor': 'BP 4892 QL',
            'deskripsi': 'Berpengalaman 5 tahun menangani AC rumah dan kantor.',
          };
        }
      }
      return _json(200, {'data': p});
    }

    final cocokAlamat = RegExp(r'^(PUT|DELETE) /alamat/(\d+)$')
        .firstMatch('${r.method} $path');
    if (cocokAlamat != null) {
      final daftar = alamat[saya['id'] as int] ?? [];
      final id = int.parse(cocokAlamat.group(2)!);
      final i = daftar.indexWhere((a) => a['id'] == id);
      if (i < 0) return _json(404, {'message': 'Data tidak ditemukan.'});
      if (cocokAlamat.group(1) == 'DELETE') {
        if (alamatDipakai.contains(id)) {
          return _json(422, {
            'message': 'Alamat tidak dapat dihapus karena sedang digunakan pada pesanan aktif.',
            'kode': 'alamat_dipakai',
          });
        }
        daftar.removeAt(i);
        return _json(200, {'message': 'Alamat dihapus.'});
      }
      // Alamat yang dipakai pesanan disimpan sebagai alamat baru.
      final baru = {
        'id': alamatDipakai.contains(id) ? _idAlamat++ : id,
        'label': '${isi['label']}'.trim(),
        'alamat_lengkap': '${isi['alamat_lengkap']}'.trim(),
        'latitude': isi['latitude'],
        'longitude': isi['longitude'],
      };
      daftar[i] = baru;
      return _json(200, {'data': baru});
    }

    switch ('${r.method} $path') {
      case 'PUT /saya/kata-sandi':
        if (isi['kata_sandi_lama'] != saya['kata_sandi']) {
          return _galat({'kata_sandi_lama': 'Kata sandi lama tidak sesuai.'});
        }
        saya['kata_sandi'] = isi['kata_sandi_baru'];
        return _json(200, {'message': 'Kata sandi berhasil diubah.'});
    }

    return _json(404, {'message': 'Tidak ditemukan.'});
  }
}
