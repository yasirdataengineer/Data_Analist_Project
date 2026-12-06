# TJP-EJS One Hub

Telegram Mini App ("satu pintu untuk pekerjaan Anda") untuk tim TJP / EJS, dibangun dengan **Node.js + Express + EJS**.

| Modul | Fitur |
|---|---|
| **Monitoring Progres** | Evaluasi & penugasan pekerjaan: pemilik membuat penugasan ke PIC, PIC mengisi persentase, hasil/kendala, dan foto terbaru; pemilik mengevaluasi lalu menetapkan Open/Closed |
| **Sistem Absensi** | Absen masuk/pulang (jam, GPS, selfie opsional), rencana pekerjaan, laporan progres harian, pengajuan lembur, riwayat; laporan absensi tim untuk pemilik & management |
| **Sistem Payroll** | Slip gaji bulanan (gaji pokok + tunjangan + lembur − kasbon − potongan), persetujuan lembur, koreksi lembur, kasbon, rekap bulanan + finalisasi slip (mengunci bulan), data gaji |
| **Sistem Proc & Res** | Pengajuan & laporan dana: ajukan kebutuhan → persetujuan pemilik → transfer + bukti → laporan + foto bukti → *Laporan Close*. Jenis pengajuan & kategori tujuan bisa dikelola |
| **Lap Pettycash** | Saldo awal, tambah saldo, transfer pengajuan dari Petty Cash, pengembalian sisa, laporan penggunaan dana per periode |
| **Approval & Bukti Transfer** | Setujui/tolak pengajuan, transfer dengan tanggal, bukti, dan sumber dana (Petty Cash / Rekening Induk TJP) |
| **Cash Flow Project** | Input project & penerimaan project; arus kas = penerimaan − transfer pengeluaran + pengembalian sisa |
| **User Admin / Management** | Tambah karyawan yang sudah membuka bot, ubah peran (Pemilik/Admin/Management/Karyawan) & perusahaan (TJP/EJS), aktifkan atau cabut akses |

### Peran

| Peran | Akses |
|---|---|
| Pemilik | Semua; satu-satunya yang menyetujui pengajuan dan mengubah peran |
| Admin | Payroll, Proc & Res, Petty Cash, Cash Flow Project, pengelolaan pengguna (menambah/mencabut karyawan). Sistem Absensi tidak tersedia |
| Management | Lihat laporan absensi, progres, pengajuan, Petty Cash, dan arus kas proyek |
| Karyawan | Progres (penugasan sendiri), Absensi, slip gaji/kasbon/koreksi lembur, membuat pengajuan |

Aturan uang: hanya transfer dari **Petty Cash** yang mengurangi saldo kas; transfer dari **Rekening Induk TJP** tetap tercatat di arus kas proyek. Penerimaan proyek tidak otomatis menambah Petty Cash; pengisian kas dicatat lewat *Tambah saldo*.

Upah lembur memakai aturan Kepmenakertrans 102/2004 untuk hari kerja: upah per jam = gaji pokok ÷ 173, jam pertama ×1,5, jam berikutnya ×2.

## Cara membuka aplikasi

1. **Di dalam Telegram (Mini App):** buka bot, tekan tombol menu **One Hub**. Login otomatis karena `initData` dari Telegram diverifikasi di server dengan HMAC token bot.
2. **Sebagai aplikasi terpasang (PWA) di Android, iPhone, atau desktop:** buka URL aplikasi di browser, tekan **Masuk dengan Telegram**, lalu **Pasang**.
   - **Android / Chrome / Edge desktop:** tombol **Pasang** di halaman utama memunculkan dialog instalasi.
   - **iPhone / iPad:** buka di Safari → **Bagikan** → **Tambah ke Layar Utama**.

### Masuk dengan Telegram atau WhatsApp (di luar Telegram)

Tidak ada password. Aplikasi menampilkan kode 4 digit dan satu tombol sesuai pilihan:
- **Buka Telegram** (`t.me/<bot>?start=login_…`), atau
- **Buka WhatsApp** (`wa.me/<nomor bisnis>?text=MASUK XXXXXXXX`, pesannya sudah terisi dan tinggal dikirim).

Bot Telegram atau nomor WhatsApp One Hub membalas dengan kode yang sama dan tombol **"Ya, ini saya"**. Setelah ditekan, aplikasi langsung masuk. Pengguna yang belum dikenal masuk ke status *menunggu akses* seperti biasa. Detailnya:
- Link berlaku 5 menit dan hanya bisa dipakai sekali. Permintaan login terikat ke browser yang memulainya lewat cookie bertanda tangan.
- Pencocokan kode mencegah orang lain mengirim link login miliknya ke korban.
- `bot.js` mengonfirmasi ke server lewat `/auth/bot/lookup` dan `/auth/bot/confirm` dengan tanda tangan HMAC dari token bot, jadi hanya proses yang memegang token yang bisa mengonfirmasi.
- Di WhatsApp, hanya nomor yang mengirim pesan `MASUK` yang bisa menekan tombol konfirmasinya.
- Sesi berlaku 30 hari. Tombol **Keluar** ada di bagian bawah halaman utama.

## Notifikasi & WhatsApp

Semua notifikasi lewat satu pintu (`lib/notifier.js`). Setiap pengguna menerimanya di saluran yang terhubung dan dipilihnya di **Profil & notifikasi**: Telegram, WhatsApp, atau keduanya. Notifikasi grup (absen, laporan harian, dll.) tetap dikirim ke grup Telegram, karena WhatsApp Cloud API tidak bisa mengirim ke grup.

Ada tiga cara nomor WhatsApp terhubung ke akun:
1. **Karyawan sendiri:** di **Profil**, tekan **Hubungkan WhatsApp**, lalu kirim pesan `HUBUNGKAN …` dari nomornya dan konfirmasi. Nomor terverifikasi karena pesannya dikirim dari nomor tersebut.
2. **Pemilik/admin:** isi nomornya di **User Admin / Management**.
3. **Login pertama lewat WhatsApp:** membuat akun baru dengan status menunggu akses.

### Setup WhatsApp Cloud API (sekali)

1. Buat Meta App bertipe *Business*, lalu tambahkan produk **WhatsApp**. Daftarkan nomor bisnis khusus (belum dipakai di aplikasi WhatsApp biasa) dan verifikasi bisnis di Meta Business Manager.
2. Buat **System User** dengan token permanen (izin `whatsapp_business_messaging`). Isi `WHATSAPP_TOKEN`, `WHATSAPP_PHONE_NUMBER_ID`, `WHATSAPP_BUSINESS_NUMBER`, dan `WHATSAPP_APP_SECRET`.
3. **Webhook:** di Meta App > WhatsApp > Configuration:
   - Callback URL: `https://<domain>/webhooks/whatsapp`.
   - Verify token: sama dengan `WHATSAPP_VERIFY_TOKEN`.
   - Subscribe field **messages**.
4. **Template notifikasi:** buat di WhatsApp Manager dengan kategori **Utility**, bahasa **Indonesian (id)**, nama `onehub_notifikasi`. Contoh isi body:

   ```
   Notifikasi TJP-EJS One Hub:

   {{1}}

   Buka aplikasi One Hub untuk detail.
   ```

   `{{1}}` diisi teks notifikasi (tanpa baris baru; baris dipisah dengan " · ").

Biaya: pesan template (notifikasi) dikenai tarif per pesan sesuai harga Meta untuk Indonesia. Login lewat WhatsApp dimulai oleh karyawan, jadi balasan konfirmasinya termasuk jendela layanan 24 jam.

PWA menyimpan file statis (CSS, JS, ikon) untuk mempercepat pembukaan dan menampilkan halaman offline saat tidak ada sinyal. Halaman berisi data pribadi atau keuangan **tidak** disimpan di cache.

## Menjalankan

Butuh Node.js 22.9 atau lebih baru.

```bash
npm install
cp .env.example .env      # isi TELEGRAM_BOT_TOKEN, SESSION_SECRET, dll.
npm start                 # web app (port 3000)
npm run bot               # bot Telegram: tombol menu "One Hub" + /start
```

Pengembangan lokal tanpa Telegram: `npm run dev`, lalu buka http://localhost:3000. Form login dev (bisa memilih peran) aktif karena `DEV_LOGIN=1`. **Jangan aktifkan di produksi.**

Tes: `npm test`

## Setup otomatis di Mac

Satu perintah untuk menjalankan One Hub di Mac. Mac menjadi servernya, dan alamat HTTPS-nya disediakan gratis lewat Cloudflare Tunnel:

```bash
git clone https://github.com/yasirdataengineer/Data_Analist_Project.git onehub
cd onehub
bash scripts/setup-mac.sh
```

Yang dilakukan skrip:
1. Memasang yang belum ada: Homebrew, Node.js, cloudflared, dan pm2.
2. Membuat `.env`: meminta token bot (dari @BotFather), mengisi `TELEGRAM_BOT_USERNAME` dan `SESSION_SECRET`, lalu **mendeteksi ID Telegram pemilik** dari pesan `/start` yang Anda kirim ke bot. Data disimpan di `~/OneHub-data` (di luar folder kode).
3. Menyiapkan alamat HTTPS. Pilihannya:
   - **Cepat:** alamat acak `*.trycloudflare.com` yang berubah setiap restart. Bot otomatis mengikuti alamat baru.
   - **Domain sendiri:** alamat tetap, lewat named tunnel Cloudflare.
4. Menjalankan **app, bot, tunnel, dan backup harian (02.00, simpan 30 terakhir di `~/OneHub-backups`)** dengan pm2.
5. Opsional (meminta password Mac): menyala otomatis setelah Mac restart, dan Mac tidak tidur selama tersambung charger.

Skrip aman dijalankan ulang: nilai `.env` dan data yang sudah ada tidak diubah.

| Perintah | Fungsi |
|---|---|
| `pm2 status` | Status app, bot, tunnel, backup |
| `pm2 logs onehub` / `pm2 logs onehub-tunnel` | Log aplikasi / alamat tunnel |
| `bash scripts/update-mac.sh` | Backup → `git pull` → install → restart |
| `bash scripts/backup.sh` | Backup sekarang |
| `pm2 delete ecosystem.config.js` | Menghentikan dan melepas One Hub dari pm2 |

Catatan: Mac harus menyala dan terhubung internet. MacBook tetap tidur kalau layarnya ditutup, kecuali tersambung ke monitor luar dan charger. Dengan tunnel cepat, aplikasi yang sudah dipasang sebagai PWA perlu dibuka ulang dari bot setiap kali alamatnya berubah. Pakai domain sendiri agar alamatnya tetap.

## Menghubungkan ke Telegram

1. Buat bot di [@BotFather](https://t.me/BotFather) dan salin tokennya ke `TELEGRAM_BOT_TOKEN`.
2. Deploy `server.js` ke URL **HTTPS** publik (syarat Telegram Mini App) dan isi `WEBAPP_URL`.
3. Jalankan `npm run bot`. Bot memasang tombol menu **One Hub**, membalas `/start` dengan tombol untuk membuka aplikasi, dan menangani konfirmasi **Masuk dengan Telegram**. Bot menghubungi server di `WEBAPP_URL`, atau di `APP_INTERNAL_URL` bila diisi (mis. `http://localhost:3000` jika satu mesin).
4. Notifikasi: tambahkan bot ke grup, kirim `/id`, lalu isi `TELEGRAM_NOTIFY_CHAT_ID` dengan ID tersebut.
5. Isi `OWNER_TELEGRAM_IDS` dengan ID Telegram pemilik. Karyawan lain cukup membuka bot sekali (statusnya "menunggu akses", pemilik mendapat notifikasi), lalu pemilik/admin menambahkannya di **User Admin / Management**.

## Struktur

```
server.js            entry point + konfigurasi dari env
app.js               Express app, auth Telegram, routing
bot.js               bot long-polling (menu button, /start, /id, konfirmasi login)
ecosystem.config.js  proses pm2 (app, bot, tunnel, backup) untuk Mac
scripts/             setup-mac.sh, update-mac.sh, tunnel.sh, backup.sh
routes/progress.js    Monitoring Progres (penugasan & evaluasi)
routes/attendance.js  Sistem Absensi
routes/payroll.js     Sistem Payroll (perhitungan di lib/payroll.js)
routes/procurement.js Sistem Proc & Res
routes/cash.js        Lap Pettycash, Approval & Transfer, Cash Flow Project (aturan di lib/finance.js)
routes/users.js       User Admin / Management (peran di lib/access.js)
routes/profile.js     Profil: akun terhubung & saluran notifikasi
routes/whatsapp.js    Webhook WhatsApp (login & hubungkan nomor; helper di lib/whatsapp.js)
lib/                  store JSON, validasi Telegram, sesi, tanggal (WIB)
views/               template EJS
public/              CSS, script, manifest PWA, service worker, ikon, halaman offline
data/                db.json & foto upload (dibuat otomatis, tidak di-commit)
```

### Data harus di penyimpanan permanen

Semua data (pengguna, pengajuan, jenis pengajuan, petty cash, dll.) ada di `data/db.json`, dan foto di `data/uploads/`. Kalau folder ini terhapus, misalnya saat redeploy di hosting yang disknya tidak permanen, One Hub mulai dari kosong lagi dengan jenis pengajuan bawaan. Saat itu terjadi, server menulis peringatan `No data file at …` di log.

- **Railway / Render / Fly:** pasang *volume* / *persistent disk*, lalu arahkan `DATA_FILE` dan `UPLOAD_DIR` ke dalamnya (mis. `/data/db.json` dan `/data/uploads`).
- **Mac / VPS:** jangan hapus atau pindahkan folder `data/`, dan backup rutin (Time Machine, salin `data/` ke Google Drive, dll.).

Data disimpan di `data/db.json` (cukup untuk tim kecil). Untuk skala lebih besar, `lib/store.js` bisa diganti dengan database seperti PostgreSQL tanpa mengubah route.
