# Standar Versi Demo (Referensi: NiniCafe)

Acuan resmi pembuatan demo site Niniworks adalah **NiniCafe** (`cafe.niniworks.com`, kode di `Pager` dengan `DEMO_MODE=true`). Prinsip utamanya: pengunjung langsung mencoba aplikasi asli tanpa login wall, data terisolasi per pengunjung, dan aplikasi live klien tidak tersentuh.

## 1. Halaman Utama `/` = Demo Hub (Tanpa Login Wall)
- Jangan redirect `/` ke `/login` atau halaman staf yang terkunci password.
- Tampilkan **Demo Hub** bergaya Niniworks (`fun` atau `pro` sesuai aplikasi) berisi kartu 1-klik untuk setiap peran/modul:
  - Contoh `NiniCafe`: `Self-Order Pelanggan`, `Kasir & Antrean Pager` (auto-login `Kasir`), `Panel Admin & Laporan` (auto-login `Owner`), `Jadwal Shift`.
- Route `GET /demo/enter?target=<peran>` otomatis membuat cookie sesi sesuai peran lalu mengarahkan ke halaman tujuan.
- Beri catatan singkat yang jelas bahwa data percobaan hanya berlaku di sesi browser pengunjung.

## 2. Isolasi Data Per Pengunjung
- **Wajib** terpisah 100% dari database dan folder data produksi (`_prod`). Tolak start bila `DEMO_MODE=true` mengarah ke database produksi.
- Pilih strategi isolasi sesuai stack:
  - **SQLite (`better-sqlite3`, standar `NiniCafe`):** gunakan `:memory:` per pengunjung lewat cookie `*_demo_sid` (`HttpOnly`, `SameSite=Lax`, `Secure` di HTTPS). Bungkus factory DB + HTTP app dalam session manager berbatas:
    - Batas maks sesi aktif LRU (bawaan `40`, env `DEMO_MAX_SESSIONS`).
    - Pembersihan idle TTL berkala (bawaan `60 menit`, env `DEMO_SESSION_TTL_MINUTES`).
    - Saat delegasi response dari sub-app, pastikan header `Set-Cookie` untuk `*_demo_sid` yang baru dibuat ikut tersalin ke response akhir.
  - **Client-side murni (tanpa backend):** seed dummy awal + simpan perubahan di `localStorage` browser masing-masing.
  - **PostgreSQL (`pg` + Next.js App Router):** gunakan database khusus `_demo` terpisah dengan tombol `Reset` + auto-reset terjadwal (atau schema per pengunjung bila infrastruktur dan pengujian `AsyncLocalStorage` sudah siap).

## 3. Seed Data Realistis & Berlabel Peran
- Seed dijalankan otomatis & idempoten saat sesi/DB demo dibuat (`src/server/db/seed-demo.ts`).
- **Label peran saja**, tanpa nama orang (nyata atau fiktif): `Owner`, `Admin`, `Kasir`, `Barista`, `Gudang`, `Kurir`.
- Data harus langsung membuat semua halaman tampak hidup (bukan kosong atau layar tutup/404):
  - Contoh `NiniCafe`: branding demo, menu/produk lengkap + add-on, shift berstatus `OPEN`, beberapa transaksi/antrean aktif & selesai, jadwal hari ini, serta contoh ulasan/feedback.

## 4. Tanpa Efek Samping Sungguhan
- **WhatsApp:** pakai gateway mock (tidak menyentuh `wa-auth/` atau mengirim pesan).
- **Pembayaran:** pakai provider `mock` / sandbox (tidak memanggil gateway produksi).
- **Email/OTP:** tidak mengirim email sungguhan; tampilkan kode OTP di layar dengan label demo bila alurnya membutuhkannya.

## 5. Bar Switcher & Tombol Reset (Khusus Mode Demo)
- Tampilkan bar mengambang ringkas (mis. `Demo · Order · POS · Admin · Reset`) hanya saat `DEMO_MODE=true`.
- Injeksikan lewat router/wrapper demo di sisi server atau komponen yang digerbang `DEMO_MODE`, sehingga kode aplikasi produksi tidak ketambahan chrome demo.
- `POST /api/demo/reset` hanya mereset sesi/data demo pemanggil, lalu perbarui cookie sesi agar halaman bisa langsung di-reload tanpa diminta login ulang.

## 6. Deploy Terpisah & Tautan Landing
- Bangun dan jalankan proses demo dari folder/port terpisah (mis. `/var/www/cafe-demo`, PM2 `cafe-demo`, port `3007`) sehingga aplikasi live klien tidak perlu di-restart atau disentuh.
- Pasang `noindex, nofollow` pada Demo Hub dan aplikasi demo operasional agar tidak bersaing dengan halaman utama.
- Kartu di `niniworks.com` diarahkan ke Demo Hub `/` dan memakai screenshot halaman yang sudah terisi penuh (bukan halaman kosong, error 404, atau form login).
