class Teknisi {
  final String nama;
  final String rating;
  final int jumlahUlasan;
  final String kendaraan;
  final String plat;
  final String telepon;
  final String testimoni;
  final bool terverifikasi;

  const Teknisi({
    required this.nama,
    required this.rating,
    required this.jumlahUlasan,
    required this.kendaraan,
    required this.plat,
    required this.telepon,
    required this.testimoni,
    this.terverifikasi = true,
  });

  /// Cadangan bila data teknisi dari server belum ada (seharusnya tidak
  /// terjadi setelah teknisi ditemukan). Tidak berisi data palsu.
  static const belumAda = Teknisi(
    nama: 'Teknisi',
    rating: '-',
    jumlahUlasan: 0,
    kendaraan: '-',
    plat: '-',
    telepon: '',
    testimoni: '',
    terverifikasi: false,
  );
}
