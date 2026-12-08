# Backend ACare

API dan panel Admin untuk aplikasi pemesanan servis AC ACare.

## Lingkungan

- Laravel 13, PHP 8.4, MySQL 8.4 (lokal lewat Laragon, database `acare`)
- Test memakai SQLite in-memory: `php artisan test`
- Gaya kode: `vendor/bin/pint --dirty` sebelum commit

## Konvensi

- Penamaan berbahasa Indonesia: tabel `pengguna`, kunci `id_pengguna`,
  waktu `dibuat_pada` / `diubah_pada` (atur `CREATED_AT` / `UPDATED_AT`
  di model).
- Semua peran (pelanggan, teknisi, admin) ada di tabel `pengguna`; model
  autentikasinya `App\Models\Pengguna`. Tidak ada tabel `users`.
- Aplikasi mobile login dengan token Laravel Sanctum (`auth:sanctum`).
- Jangan mengubah migrasi yang sudah masuk `main`; buat migrasi baru.
- Trigger dan CHECK constraint hanya untuk MySQL, dibungkus
  `if (DB::getDriverName() === 'mysql')` agar test SQLite tetap jalan.

## API mobile (`routes/api.php`)

| Endpoint | Keterangan |
|---|---|
| `POST /api/daftar` | Daftar pelanggan |
| `POST /api/daftar/teknisi` | Daftar teknisi (multipart, 5 dokumen `dokumen[cv\|lamaran_kerja\|ktp\|ijazah\|pas_foto]`), status `menunggu` |
| `POST /api/masuk` | `email`, `kata_sandi`, `peran` → `token` + `pengguna` (nomor telepon tidak dipakai untuk login, tetap wajib saat daftar) |
| `POST /api/lupa-kata-sandi` | `email` → kode 6 digit ke email (hash di tabel bawaan `password_reset_tokens`, berlaku 15 menit, kode baru menggantikan lama; hitungan salah di cache); jawaban sama walau email tidak terdaftar; 1x per email per 60 detik (429 `terlalu_banyak_percobaan`); 503 `email_gagal` bila SMTP gagal |
| `POST /api/lupa-kata-sandi/atur-ulang` | `email`, `kode`, `kata_sandi` + `_confirmation` (min. 8); 5x salah → kode hangus; berhasil → semua token akun dicabut |
| `POST /api/keluar` | Cabut token perangkat ini |
| `GET/PUT /api/saya` | Data akun + `terkunci` (kolom yang tidak bisa diubah: `email`, dan `nama` untuk teknisi; nilai sama tetap diterima). Ubah sebagian (teknisi juga kendaraan, deskripsi, rekening). Ganti rekening (`nama_bank`/`no_rekening`/`atas_nama`) wajib `kata_sandi` |
| `POST /api/saya/foto` | Foto profil (disk `public`) |
| `PUT /api/saya/kata-sandi` | Mengeluarkan perangkat lain |
| `PUT/DELETE /api/saya/perangkat` | Daftar / lepas token FCM perangkat (`token`); satu token milik satu akun (pindah bila akun lain masuk di HP yang sama) |
| `GET /api/layanan` | Katalog layanan aktif + harga awal |
| `GET/POST /api/alamat`, `PUT/DELETE /api/alamat/{id}` | Alamat tersimpan pelanggan; ubah alamat yang sudah dipakai pesanan = baris baru (id baru), yang lama di-soft-delete |
| `GET/POST /api/pesanan`, `GET /api/pesanan/{id}` | Pesanan pelanggan; `?status=aktif\|terjadwal\|selesai\|dibatalkan`. Unit AC: `unit[]` (1–5, tiap unit `jenis_ac`, `pk`, `merek` opsional; disimpan di `pesanan.unit_ac`, kolom `jenis_ac/pk/merek` = unit pertama) atau format lama `jumlah_unit` + `jenis_ac/pk/merek`; respons selalu memuat `unit`. Dengan `id_pesanan_asal` (pesanan `selesai` miliknya) = jadwal ulang ke teknisi yang sama (`App\Services\JadwalServis`): besok s.d. 30 hari, 08.00–20.00 WIB (`jadwal_tidak_valid`), bentrok → 409 `bentrok_jadwal`; tanpa itu = pesan sekarang (`jadwal_service` = sekarang). Data `jenis`, blok `jadwal`, dan `teknisi.rating` (rata-rata ulasan yang ditampilkan, null bila belum ada) + `teknisi.jumlah_ulasan` |
| `POST /api/pesanan/{id}/batal` | Saat `mencari_teknisi`, `menunggu_konfirmasi`, atau `terjadwal` (teknisi diberi notifikasi `jadwal_batal`); tagihan belum dibayar → `kedaluwarsa`, sudah dibayar → `tertahan` |
| `POST /api/pesanan/{id}/biaya` | Pelanggan `setuju` true/false atas rincian biaya teknisi. Setuju → `menunggu_pembayaran` + tagihan `pelunasan` (biaya perbaikan), batas bayar 15 menit (`biaya.batas_bayar`). Saat `menunggu_pembayaran`, `setuju=false` membatalkan tagihan itu (lanjut biaya awal) |
| `POST /api/pesanan/{id}/pembayaran/{idPembayaran}/bayar` | `metode` = channel Xendit (`QRIS`, `BNI\|BRI\|MANDIRI_VIRTUAL_ACCOUNT`, `DANA`, `SHOPEEPAY`) → `pembayaran[].instruksi` berisi kode QR / nomor VA / tautan e-wallet (berlaku 30 menit); 503 `pembayaran_belum_siap` bila kunci kosong, 502 `xendit_gagal` |
| `POST /api/pesanan/{id}/pembayaran/{idPembayaran}/simulasi-lunas` | Hanya env `local`/`testing`: tagihan sudah dibuat di Xendit → minta Xendit simulasi bayar; belum → langsung lunas |
| `POST /api/xendit/webhook` | Dari Xendit, wajib header `x-callback-token` = `XENDIT_WEBHOOK_TOKEN`; hanya `payment.capture` SUCCEEDED yang diproses |
| `POST /api/pesanan/{id}/foto-kondisi` | Pelanggan, multipart `foto` (jpg/png ≤ 5 MB), maks. 3 per pesanan (`foto_kondisi_penuh`), ditolak setelah pesanan selesai/batal (`pesanan_berakhir`); tampil di `foto_kondisi` pesanan dan `foto` (tahap `kondisi`) di tawaran/pekerjaan teknisi |
| `GET /api/pesanan/{id}/foto/{idFoto}` | Foto (disk privat), untuk pelanggan pemilik & teknisinya; teknisi yang sedang ditawari boleh membuka foto `kondisi` |
| `GET/POST /api/pesanan/{id}/pesan` | Chat pelanggan ↔ teknisi pesanan itu (lainnya 404). `GET ?setelah={idPesan}` hanya pesan lebih baru + `bisa_kirim`; pesan lawan ditandai dibaca. `POST isi` (≤ 1000) hanya saat teknisi menuju lokasi s.d. dikerjakan (`chat_ditutup`), lawan bicara diberi notifikasi `pesan` |
| `POST /api/pesanan/{id}/ulasan` | Pelanggan, pesanan `selesai` (`pesanan_belum_selesai`), sekali (`sudah_diulas`): `rating` 1–5, `ulasan` ≤ 500, `tag[]`; teknisi diberi notifikasi `ulasan_baru`; tampil di `ulasan` pesanan dan rating riwayat teknisi (kecuali disembunyikan Admin) |
| `POST /api/pesanan/{id}/refund` | Pelanggan, pesanan `dibatalkan` dengan pembayaran `tertahan` (`tidak_bisa_refund`): `nama_bank`, `no_rekening` (angka 5–30), `atas_nama`; satu pengajuan aktif (`refund_sudah_diajukan`, boleh ulang setelah ditolak); status di `refund` pesanan |
| `GET/POST /api/pengaduan` | Pelanggan & teknisi: riwayat pengaduan sendiri; kirim `jenis_pengaduan`, `deskripsi` ≤ 1000, `id_pesanan` opsional (harus miliknya), `bukti[]` maks. 3 jpg/png ≤ 5 MB (disk privat `pengaduan/{id}`) |
| `GET /api/notifikasi`, `POST /api/notifikasi/{id}/dibaca`, `POST /api/notifikasi/dibaca-semua` | Kotak notifikasi (100 terbaru + `belum_dibaca`) dari tabel `notifikasi` yang diisi `Pemberitahu` |
| `PUT /api/teknisi/status`, `PUT /api/teknisi/lokasi` | Online/offline (online wajib kirim lokasi), lokasi berkala (aplikasi: tiap 15 detik saat menuju lokasi, selain itu tiap 5 menit); pelanggan melihat `teknisi.lokasi` selama `menuju_lokasi`/`tiba`; saat `menuju_lokasi` ditambah `lokasi.rute` (`jarak_meter`, `durasi_detik`, `titik` [lat,lng]) dari OSRM (`App\Services\Rute`), null bila OSRM gagal |
| `GET /api/teknisi/tawaran`, `POST /api/teknisi/tawaran/{id}/terima\|tolak` | Tawaran 30 detik ke teknisi terdekat |
| `GET /api/teknisi/jadwal`, `POST /api/teknisi/jadwal/{id}/terima\|tolak\|mulai` | Jadwal mendatang teknisi. Terima (bentrok → `bentrok_jadwal`) membuat tagihan awal, batas bayar 2 jam; tolak wajib `alasan`; mulai hanya bila lunas, dari 2 jam sebelum jadwal (`belum_bisa_dimulai`, `masih_ada_pekerjaan`) |
| `GET /api/teknisi/pekerjaan`, `POST /api/teknisi/pekerjaan/{id}/tiba\|pengecekan\|foto-pemeriksaan\|biaya\|tanpa-biaya\|selesai` | Langkah kerja teknisi, harus berurutan (409 bila tidak) |
| `GET /api/teknisi/dompet`, `GET /api/teknisi/riwayat`, `POST /api/teknisi/pencairan` | Saldo (`Teknisi::saldo()`), pendapatan hari ini (WIB), rekening, riwayat pencairan; riwayat pekerjaan selesai dari `pendapatan`; pencairan `nominal` min. 50.000 dan ≤ saldo (`saldo_tidak_cukup`), butuh rekening lengkap (`rekening_belum_lengkap`), rekening disalin ke pengajuan |

- Galat: `{message, kode?}`; validasi 422 `{message, errors}` berbahasa
  Indonesia (pesan di `App\Http\Requests\Api\ApiRequest`).
- `kode` masuk: `kredensial_salah`, `peran_tidak_sesuai`, `akun_diblokir`,
  `belum_terverifikasi`, `verifikasi_ditolak` (+ `alasan`),
  `terlalu_banyak_percobaan` (5x salah → kunci 60 detik).
- Nomor HP diseragamkan ke `08…` (`App\Support\NomorTelepon`).
- Dokumen teknisi di disk privat `local` (`dokumen-teknisi/{id}`), tidak
  bisa dibuka lewat URL publik.
- Token berlaku 30 hari (`SANCTUM_EXPIRATION`, menit). Akun yang diblokir
  ditolak middleware `akun.aktif`; rute khusus peran memakai `peran:pelanggan`.
- Pesanan baru: status `mencari_teknisi` + pembayaran `awal` berstatus
  `menunggu`. Tawaran ke teknisi baru dikirim setelah pembayaran awal lunas.
  Satu pelanggan hanya boleh punya satu pesanan aktif (409
  `masih_ada_pesanan_aktif`).
- Harga layanan satu nilai (`layanan.harga`) = biaya awal per unit; biaya
  tambahan hanya lewat rincian biaya teknisi yang disetujui pelanggan.
- Alur pesanan ada di `App\Services\AlurPesanan`: pembayaran awal lunas →
  ditawarkan ke teknisi terdekat (terverifikasi, online, lokasi < 30 menit,
  radius 20 km, tidak sibuk) lewat `id_teknisi_ditawari` → terima mengisi
  `id_teknisi`. 15 menit tanpa teknisi → batal otomatis, dana `tertahan`.
  Biaya ditolak/lewat 5 menit → lanjut dengan biaya awal. Biaya disetujui →
  `menunggu_pembayaran` (teknisi tetap sibuk di lokasi) → lunas →
  `dikerjakan`; tidak dibayar 15 menit atau dibatalkan pelanggan → tagihan
  `kedaluwarsa`, biaya `ditolak`, lanjut dengan biaya awal (dibayar
  terlambat → `tertahan`). Selesai dikerjakan → langsung `selesai` + baris
  `pendapatan` (tidak ada tagihan setelah pekerjaan).
- Pembayaran lewat Xendit Payment Request API v3 (`App\Services\Xendit`,
  `api-version: 2024-11-11`). `reference_id` = `pembayaran-{id}`, jadi
  webhook dari payment request lama (pelanggan ganti metode) tetap dikenali.
  Lunas hanya dari Xendit: webhook, atau cadangan saat `GET /api/pesanan/{id}`
  menanyakan status ke Xendit (maks. tiap 5 detik per tagihan). Webhook ganda
  aman (hanya tagihan `menunggu`/`kedaluwarsa` yang diproses). Test memakai
  `Http::fake`, tanpa internet.
- Notifikasi: `PesananObserver` / `PembayaranObserver` memanggil
  `App\Services\Pemberitahu` untuk tiap perpindahan status (tawaran ke
  teknisi, teknisi ditemukan/tiba, persetujuan biaya, pelunasan, selesai,
  batal otomatis). Dicatat di tabel `notifikasi`, lalu dikirim lewat FCM
  HTTP v1 (`App\Services\Fcm`, service account di `FIREBASE_CREDENTIALS`)
  setelah transaksi selesai dan setelah respons dikirim (tanpa queue
  worker). Token perangkat yang ditolak FCM dihapus otomatis. Test tidak
  pernah memakai kunci asli (dikosongkan di `phpunit.xml`).
- Admin Pencairan & Refund: `referensi_transfer` disimpan saat "Selesai
  Ditransfer"; refund selesai mengubah pembayaran `tertahan` →
  `dikembalikan` (kembali bila dipulihkan); pemohon diberi notifikasi
  (`pencairan`/`refund`) saat disetujui, ditransfer, atau ditolak.
- Admin Kelola Pengguna: berkas dokumen teknisi dibuka lewat
  `GET /admin/pengguna/dokumen/{idDokumen}` (disk privat, hanya Admin yang
  masuk, `no-store`); hasil pemeriksaan per dokumen di kolom
  `dokumen_verifikasi.status` (`menunggu`/`valid`/`tidak_valid`) +
  `diperiksa_pada`. Verifikasi massal butuh semua dokumen `valid`.
- Admin Moderasi Ulasan memakai tabel `rating_ulasan` (`ditampilkan`,
  `alasan_disembunyikan`), kode tampilan `ULS-{id_rating 6 digit}`.
- Dashboard Admin mengelompokkan pesanan per jam/hari dalam WIB.
- Rute jalan teknisi → pelanggan lewat OSRM (`App\Services\Rute`): bawaan
  server demo publik `router.project-osrm.org` (tanpa kunci API, ±1
  permintaan/detik, hanya untuk pengembangan), ganti lewat `RUTE_OSRM_URL`,
  matikan dengan `RUTE_AKTIF=false`. Hasil disimpan di cache 120 detik per
  pasangan titik (dibulatkan ±11 m). Test mematikannya di `phpunit.xml` dan
  memakai `Http::fake`.
- Email: `App\Mail\NotifikasiAcareMail` (template `emails/notifikasi`).
  Cek konfigurasi `MAIL_*` dengan `php artisan mail:tes {email}`; lokal
  tanpa server SMTP pakai `MAIL_MAILER=log` (email masuk ke
  `storage/logs/laravel.log`) atau Mailpit di port 1025. Test memakai
  `MAIL_MAILER=array`.
- Batas waktu diperiksa setiap permintaan API dan oleh `pesanan:proses`
  (scheduler tiap menit). Lokal: `php artisan schedule:work`.

## Aturan bisnis penting

- Status pesanan (11): `mencari_teknisi`, `menuju_lokasi`, `tiba`,
  `pengecekan_awal`, `menunggu_persetujuan_biaya`, `dikerjakan`,
  `menunggu_pembayaran`, `selesai`, `dibatalkan`, ditambah untuk pesanan
  terjadwal `menunggu_konfirmasi` (teknisi menjawab ≤ 2 jam) dan
  `terjadwal` (bayar biaya awal ≤ 2 jam, lalu menunggu hari H). Jadwal
  tidak dihitung sebagai pesanan aktif. Pelanggan melihat versi ringkas
  (`Pesanan::LABEL_PELANGGAN`).
- Bentrok jadwal dihitung per pesanan: `estimasi_durasi` × unit + 60 menit
  cadangan (+60 menit perjalanan untuk pesan sekarang), untuk pelanggan dan
  teknisi. Pengingat `pengingat_jadwal` H-1 dan 1 jam sebelum.
- Pembayaran 2 tahap lewat Xendit: biaya awal sebelum mencari teknisi,
  biaya perbaikan saat disetujui pelanggan (sebelum teknisi memperbaiki,
  `Pesanan::BATAS_BAYAR_BIAYA_MENIT` = 15). Jenis di database tetap
  `pelunasan`.
- Biaya perbaikan dari teknisi hanya ditagih bila `status_biaya`
  disetujui pelanggan. Pelanggan punya waktu 5 menit
  (`Pesanan::BATAS_PERSETUJUAN_MENIT`); lewat dari itu dianggap ditolak.
- Pelanggan bisa membatalkan saat `mencari_teknisi` atau jadwal yang belum dimulai.
- Komisi platform per layanan (`layanan.persentase_platform`, bawaan 10%),
  dicatat di `pendapatan` saat pesanan selesai. Pencairan minimal Rp50.000.
- Akun admin, pelanggan, dan teknisi contoh ada di `PenggunaSeeder`
  (kata sandi `password`).
