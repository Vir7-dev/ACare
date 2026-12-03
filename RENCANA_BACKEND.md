# Rencana Pengembangan Backend ACare

Persentase = perkiraan bagian yang sudah selesai (per 4 Des 2026).
Gambaran keseluruhan backend: sekitar 93%.

Sudah berjalan: autentikasi (email + kata sandi, Sanctum), profil, alamat, katalog
layanan, alur pesanan dan teknisi, pembayaran Xendit 2 tahap, notifikasi
FCM, dompet dan pencairan teknisi, panel Admin.

## Sedang dikerjakan: alur utama

| # | Tahap | Isi | Selesai |
|---|---|---|---|
| 6 | Chat dua arah | `GET/POST /api/pesanan/{id}/pesan`, notifikasi pesan baru; aplikasi memeriksa pesan baru tiap 3 detik | **100%** (backend + mobile) |
| 7 | Foto kondisi AC | `POST /api/pesanan/{id}/foto-kondisi` (maks. 3), tampil di tawaran dan pekerjaan teknisi | **100%** (backend + mobile) |
| 8 | Lacak teknisi langsung | Posisi teknisi dikirim tiap 15 detik saat menuju lokasi; rute mengikuti jalan dan estimasi waktu dari OSRM (cadangan: garis lurus) | **100%** (backend + mobile) |
| 9 | Pesan jadwal ke teknisi yang sama | Lihat aturan di bawah | **100%** (backend + mobile) |

### Aturan tahap 9 (disepakati 3 Des 2026)

- Pesanan baru selalu "pesan sekarang". Jadwal hanya dari pesanan
  `selesai` (Riwayat "Jadwalkan", kartu "Servis Terakhir" di beranda) ke
  teknisi yang sama: `POST /api/pesanan` dengan `id_pesanan_asal`.
- Waktu: besok s.d. 30 hari, jam 08.00–20.00 WIB.
- `menunggu_konfirmasi`: teknisi menjawab dalam 2 jam di tab Pesanan >
  Terjadwal (`/api/teknisi/jadwal/{id}/terima|tolak`, tolak wajib alasan).
  Ditolak/tidak dijawab → batal, tidak dilempar ke teknisi lain.
- `terjadwal`: tagihan biaya awal dibuat saat diterima; pelanggan bayar
  paling lambat 2 jam (atau 1 jam sebelum jadwal) atau batal otomatis.
- Bentrok dihitung per pesanan: `estimasi_durasi` × unit + 60 menit cadangan
  (+60 menit perjalanan untuk pesan sekarang), untuk pelanggan dan teknisi.
- Pengingat H-1 dan 1 jam sebelum (dilewati bila sudah lewat), tidak dobel.
- Hari H: teknisi "Mulai Perjalanan" mulai 2 jam sebelum jadwal → alur biasa
  (`menuju_lokasi`). Lunas tapi tidak dimulai sampai rentang habis → batal,
  dana `tertahan` (refund biasa).

## Berikutnya (disepakati)

| # | Tahap | Isi | Selesai |
|---|---|---|---|
| 12 | Daftar unit AC | Maks. 5 unit per pesanan, tiap unit jenis/PK/merek sendiri (kolom JSON; kolom lama = unit pertama) | 0% |
| 13 | Kunci data profil | Email terkunci; nama teknisi terkunci; ganti rekening teknisi wajib kata sandi; ikon gembok | 0% |
| 14 | Panduan awal & FAQ | Onboarding 3 layar, FAQ di Pusat Bantuan, teks info singkat | 0% |

## Selesai (3 Des 2026)

| # | Tahap | Isi | Selesai |
|---|---|---|---|
| 2 | Ulasan dan rating | `POST /api/pesanan/{id}/ulasan`; kartu riwayat "★ n · Sudah diulas"; rating di riwayat teknisi; Moderasi Ulasan Admin dari database | **100%** |
| 3 | Refund dari aplikasi | `POST /api/pesanan/{id}/refund`, status di data pesanan, boleh ajukan ulang setelah ditolak; Admin selesai → pembayaran `dikembalikan` | **100%** |
| 4 | Pengaduan dari aplikasi | `GET/POST /api/pengaduan` dengan maks. 3 foto bukti; pilihan pesanan dari riwayat asli | **100%** |
| 5 | Kotak notifikasi | `GET /api/notifikasi`, tandai dibaca satu/semua; lencana lonceng dimuat saat login | **100%** |
| 10 | Perbaikan Admin | Referensi transfer tersimpan, notifikasi ke teknisi/pelanggan saat pengajuan diproses, dashboard per hari WIB | **100%** |

## Dicatat untuk nanti

| # | Tahap | Isi | Selesai |
|---|---|---|---|
| 1 | Lupa kata sandi lewat email | `POST /api/lupa-kata-sandi` (kirim kode 6 digit, berlaku 15 menit, jawaban sama walau email tidak terdaftar) dan `POST /api/lupa-kata-sandi/atur-ulang` (`email`, `kode`, `kata_sandi`, `kata_sandi_confirmation`, cabut semua token). Tabel kode reset, batas percobaan, layanan email (lokal: `MAIL_MAILER=log`) | 0% (tampilan mobile siap) |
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
