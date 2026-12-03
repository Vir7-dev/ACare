# Rencana Pengembangan Backend ACare

Persentase = perkiraan bagian yang sudah selesai (per 3 Des 2026).
Gambaran keseluruhan backend: sekitar 75%.

Sudah berjalan: autentikasi (email/HP, Sanctum), profil, alamat, katalog
layanan, alur pesanan dan teknisi, pembayaran Xendit 2 tahap, notifikasi
FCM, dompet dan pencairan teknisi, panel Admin.

## Sedang dikerjakan: alur utama

| # | Tahap | Isi | Selesai |
|---|---|---|---|
| 6 | Chat dua arah | `GET/POST /api/pesanan/{id}/pesan`, notifikasi pesan baru; aplikasi memeriksa pesan baru tiap 3 detik | **100%** (backend + mobile) |
| 7 | Foto kondisi AC | `POST /api/pesanan/{id}/foto-kondisi` (maks. 3), tampil di tawaran dan pekerjaan teknisi | **100%** (backend + mobile) |
| 8 | Lacak teknisi langsung | Posisi teknisi dikirim tiap 15 detik saat menuju lokasi; rute mengikuti jalan dan estimasi waktu dari OSRM (cadangan: garis lurus) | **100%** (backend + mobile) |
| 9 | Pesan jadwal ke teknisi yang sama | Pesanan pertama hanya "pesan sekarang"; setelah selesai, pelanggan bisa menjadwalkan servis ke teknisi itu | 0% (alur perlu disepakati) |

### Pertanyaan untuk tahap 9

1. Apakah teknisi harus menerima/menolak jadwal yang diajukan pelanggan,
   atau langsung terjadwal?
2. Kapan pelanggan membayar biaya awal: saat mengajukan jadwal, atau
   setelah teknisi menyetujui?
3. Bila teknisi menolak atau tidak menanggapi: pesanan batal (dana
   dikembalikan/tertahan), atau ditawarkan ke teknisi lain?
4. Seberapa jauh jadwal boleh dipilih (misal maksimal 30 hari ke depan,
   jam operasional 08.00–20.00)?
5. Perlu pengingat untuk teknisi dan pelanggan (misal H-1 dan 1 jam
   sebelum)?

## Dicatat untuk nanti

| # | Tahap | Isi | Selesai |
|---|---|---|---|
| 1 | Lupa kata sandi lewat email | `POST /api/lupa-kata-sandi` (kirim kode 6 digit, berlaku 15 menit, jawaban sama walau email tidak terdaftar) dan `POST /api/lupa-kata-sandi/atur-ulang` (`email`, `kode`, `kata_sandi`, `kata_sandi_confirmation`, cabut semua token). Tabel kode reset, batas percobaan, layanan email (lokal: `MAIL_MAILER=log`) | 0% (tampilan mobile siap) |
| 2 | Ulasan dan rating | `POST /api/pesanan/{id}/ulasan` (rating 1–5, ulasan, tag); rating di riwayat pelanggan dan teknisi; Moderasi Ulasan Admin dari tabel `rating_ulasan` (sekarang data contoh, wilayah Admin) | 15% |
| 3 | Refund dari aplikasi | Ajukan dan lihat status refund untuk pesanan dengan pembayaran `tertahan` (tabel `pengajuan_dana` jenis `refund`); mobile `RefundService` masih data contoh | 40% (Admin sudah) |
| 4 | Pengaduan dari aplikasi | `POST /api/pengaduan` (jenis, deskripsi, maks 3 foto bukti), riwayat pengaduan pelanggan; halaman Pengaduan mobile masih belum terkirim ke server | 40% (Admin sudah) |
| 5 | Kotak notifikasi | `GET /api/notifikasi`, tandai dibaca (satu/semua); tabel `notifikasi` sudah diisi `Pemberitahu`; mobile `NotifikasiService` masih data contoh | 50% |
| 10 | Perbaikan Admin | Simpan referensi transfer pencairan (kolom baru di `pengajuan_dana`), notifikasi ke teknisi saat pencairan diproses, grafik dashboard dikelompokkan per hari WIB | 10% |
| 11 | Persiapan rilis | Server HTTPS, cron `schedule:run`, kunci Xendit live + URL webhook, konfigurasi email, cadangan database, `APP_DEBUG=false` | 0% |

## Catatan lain

- Pelacakan: masih polling (posisi tiap 15 detik), aplikasi teknisi harus
  terbuka (belum ada lokasi latar belakang), OSRM memakai server demo
  publik (profil mobil). Cukup untuk tugas semester.

- Saat pelanggan ganti metode bayar, kode VA/QR lama masih bisa dibayar
  (webhook tetap dikenali lewat `reference_id`).
- Berkas tidak terpakai: `mobile/lib/pages/pelanggan/daftar_pelanggan_page.dart`.
- Setelah teknisi menyelesaikan order, pemeriksaan berkala bisa memuat lagi
  pekerjaan berstatus `menunggu_pembayaran`; perlu diputuskan apakah teknisi
  dianggap masih sibuk sampai pelanggan melunasi.
- `FIREBASE_CREDENTIALS` di `backend/.env.example` terisi; pastikan bukan
  kunci asli.
