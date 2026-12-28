# Panduan Menjalankan ACare sebagai Demo Publik

ACare dijalankan sebagai **proyek demo**, bukan layanan sungguhan: pembayaran memakai Xendit mode Test, peta memakai server publik OSM/OSRM, dan pengguna diminta tidak memasukkan data asli.

> Repo ini publik. Jangan pernah commit `.env`, kunci Xendit, App Password, kunci Brevo, atau file Firebase. Semua rahasia hanya diisi di `.env` lokal atau di menu Variables hosting.

## Pilihan tempat

| | Railway Free | cloudflared dari laptop |
|---|---|---|
| Biaya | Rp0, tanpa kartu, jatah pemakaian $5/bulan | Rp0 |
| Laptop harus menyala | Tidak | Ya |
| Alamat | Tetap (`*.up.railway.app`) | Berubah tiap dijalankan (tetap bila punya domain) |
| APK | Cukup dibuat sekali | Dibuat ulang tiap alamat berubah |
| Email | Lewat Brevo (SMTP diblokir) | Gmail SMTP bisa dipakai |
| Cocok untuk | Demo yang dibagikan ke orang lain | Presentasi singkat |

Alamat API tertanam di dalam APK, jadi alamat yang tetap jauh lebih praktis.

## A. Railway

Paket Free hanya memberi 1 volume 0,5 GB. Karena itu demo memakai **SQLite**, supaya database dan foto unggahan tersimpan di volume yang sama. Tidak perlu layanan MySQL.

1. Masuk ke railway.com dengan GitHub, buat project baru dari repo ini.
2. Di **Settings** layanan: isi **Root Directory** dengan `/backend`, lalu di **Networking** klik **Generate Domain**.
3. Tambahkan **Volume** ke layanan itu dengan mount path `/app/storage/app`.
4. Buat kunci aplikasi di laptop, dari folder `backend`: `php artisan key:generate --show`.
5. Isi **Variables** (ganti yang bertanda `<...>`):

   ```env
   APP_NAME=ACare
   APP_ENV=production
   APP_DEBUG=false
   APP_KEY=<hasil langkah 4>
   APP_URL=https://<alamat>.up.railway.app
   PROXY_TEPERCAYA=*
   LOG_CHANNEL=stderr

   DB_CONNECTION=sqlite
   DB_DATABASE=/app/storage/app/acare.sqlite
   CACHE_STORE=file
   SESSION_DRIVER=file
   SESSION_SECURE_COOKIE=true
   QUEUE_CONNECTION=sync

   MODE_DEMO=true
   DEMO_SANDI_ADMIN=<kata sandi Admin, minimal 8 karakter>
   DEMO_SANDI_AKUN=<kata sandi akun pelanggan & teknisi contoh>

   XENDIT_SECRET_KEY=<kunci Test, diawali xnd_development_>
   XENDIT_WEBHOOK_TOKEN=<token webhook mode Test>

   MAIL_MAILER=brevo
   BREVO_API_KEY=<kunci API Brevo>
   MAIL_FROM_ADDRESS=<email pengirim yang sudah diverifikasi di Brevo>
   MAIL_FROM_NAME=ACare

   FIREBASE_CREDENTIALS=<isi file JSON service account, satu baris>
   FIREBASE_PROJECT_ID=<id project Firebase>
   ```

6. Deploy pertama: isi **Custom Start Command** dengan perintah berikut supaya layanan dan akun contoh dibuat.

   ```bash
   php artisan migrate --force && php artisan db:seed --force && /start-container.sh
   ```

   Setelah berhasil, kosongkan lagi. Deploy berikutnya menjalankan migrasi secara otomatis.
7. Buka `https://<alamat>/up` (harus tampil hijau), lalu `https://<alamat>/admin/login` dan masuk dengan `admin@acare.id`.
8. Di dashboard Xendit mode Test, isi URL webhook: `https://<alamat>/api/xendit/webhook`.

Yang perlu diketahui tentang paket Free:

- Layanan tidur setelah 5–10 menit tidak dipakai dan bangun saat ada permintaan. Permintaan pertama lebih lambat.
- Tidak ada cron. Batas waktu pesanan tetap berjalan karena diperiksa setiap aplikasi dibuka, tetapi pengingat jadwal (H-1 dan 1 jam) tidak terkirim selama layanan tidur.
- Layanan berhenti bila jatah $5 bulan itu habis.

## B. cloudflared dari laptop

1. Di `backend/.env` isi `PROXY_TEPERCAYA=*`, lalu `php artisan config:clear`.
2. Ganti kata sandi ketiga akun contoh, karena kata sandi bawaan `password` tertulis di repo publik:

   ```bash
   php artisan akun:kata-sandi admin@acare.id
   php artisan akun:kata-sandi pelanggan@acare.id
   php artisan akun:kata-sandi teknisi@acare.id
   ```

   Jangan jalankan `php artisan db:seed` setelahnya; di lokal perintah itu mengembalikan kata sandi menjadi `password`.
3. Jalankan server, penjadwal, dan terowongan di tiga terminal:

   ```bash
   php artisan serve
   php artisan schedule:work
   cloudflared tunnel --url http://localhost:8000
   ```

4. Isi `APP_URL` dan URL webhook Xendit dengan alamat `https://….trycloudflare.com` yang muncul. Isi juga `APP_DEBUG=false` selama demo.

## Email

**Gmail (laptop atau server yang tidak memblokir SMTP).** Aktifkan Verifikasi 2 Langkah, buat Sandi Aplikasi di <https://myaccount.google.com/apppasswords>, lalu:

```env
MAIL_MAILER=smtp
MAIL_SCHEME=null
MAIL_HOST=smtp.gmail.com
MAIL_PORT=587
MAIL_USERNAME=alamat@gmail.com
MAIL_PASSWORD=<16 huruf Sandi Aplikasi, tanpa spasi>
MAIL_FROM_ADDRESS=alamat@gmail.com
MAIL_FROM_NAME="ACare"
```

**Brevo (Railway).** Daftar gratis (300 email/hari), verifikasi satu alamat pengirim, buat kunci API, lalu isi `MAIL_MAILER=brevo` dan `BREVO_API_KEY`.

- Aplikasi mengirim lewat HTTPS, jadi blokir SMTP di Railway tidak berpengaruh.
- Bila pengirimnya alamat Gmail, Brevo mengganti alamat yang terlihat penerima menjadi `...@...brevosend.com`. Alamat sendiri baru bisa tampil bila punya domain. Minta penguji memeriksa folder Spam.
- Biarkan **Block unknown IP addresses** di menu Security Brevo mati, karena alamat IP Railway bisa berubah.

Uji dengan `php artisan mail:tes alamat@email`.

## Membuat APK demo

Dari folder `mobile`:

```bash
flutter build apk --release --dart-define=API_URL=https://<alamat>/api
```

## Mencoba alur lengkap

1. Masuk sebagai teknisi di satu HP, aktifkan status online, izinkan lokasi.
2. Masuk sebagai pelanggan di HP lain dengan alamat paling jauh 20 km dari teknisi, lalu pesan.
3. Pilih metode bayar, lalu tekan **Simulasikan Pembayaran (mode uji)**. Tombol ini hanya muncul bila `MODE_DEMO=true` dan tidak pernah muncul dengan kunci Xendit Live.
