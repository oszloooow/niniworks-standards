# Standar Versi Demo (Referensi: NiniCafe & NiniOffice)

Acuan resmi pembuatan demo site Niniworks adalah **NiniCafe** (`cafe.niniworks.com`, repo mandiri `ninicafe-demo`) dan **NiniOffice** (`office.niniworks.com`, repo mandiri `ninioffice-demo`). Prinsip utamanya: demo berdiri mandiri di repo terpisah, menjadi acuan standar visual & UX Niniworks untuk klien baru, pengunjung langsung mencoba aplikasi asli tanpa login wall, data terisolasi per pengunjung, dan aplikasi live klien tidak tersentuh.

## 0. Kemandirian Repo & Standar Visual Demo
- **Wajib repo terpisah dari aplikasi klien:** setiap demo hidup di repo sendiri dengan konvensi nama `<produk>-demo` (mis. `ninicafe-demo`, `ninioffice-demo`) di dalam folder `Niniworks/`.
- **Tidak perlu link atau sync ke app klien lama:** banyak aplikasi klien lama memakai tampilan atau alur khusus yang berbeda dari standar Niniworks saat ini. Demo berdiri sendiri tanpa ketergantungan ke repo app klien.
- **Acuan tampilan untuk klien baru (*what you demo is what the client gets*):** setiap app demo wajib mengikuti standar penuh Niniworks:
  - Mempunyai `nini.json` di root dengan `standard`, `profile` (`web`/`kiosk`), `gaya` (`fun`/`pro`), dan `seo: "internal"` (atau `noindex`).
  - Memakai design tokens & komponen standar dari `niniworks-ui` (`template.niniworks.com`).
  - Menyajikan layar dan alur operasional interaktif asli (bukan mockup statis atau form tiruan).
  - Lolos gerbang kualitas yang sama (`npx tsc --noEmit`, unit/integration test, `npm run build`, dan `nini-check`).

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

## 6. Cara Pakai (Untuk Pengunjung & Developer)

### Untuk Pengunjung Demo Hub
1. Buka halaman utama demo (mis. `https://cafe.niniworks.com/`) tanpa perlu login.
2. Pilih kartu peran atau modul yang ingin dicoba (mis. **Self-Order**, **Kasir / POS**, **Admin / Owner**, atau **Jadwal**).
3. Bebas tambah, ubah, atau hapus data contoh, karena semua perubahan **hanya tersimpan di sesi browser kamu sendiri** dan tidak memengaruhi pengunjung lain atau data produksi.
4. Gunakan bar mengambang (`Demo · <Modul> · Reset`) di pojok layar untuk pindah peran dengan cepat.
5. Klik **Reset Data Demo** kapan saja bila ingin mengembalikan data ke kondisi seed awal.

### Struktur Visual Demo Hub yang Direkomendasikan
- **Header ringkas:** ikon + nama produk + subtitel singkat + badge `Mode Demo Interaktif`.
- **Hero utama:** judul langsung ke inti ("Coba alur ... lengkap tanpa login"), 1 kalimat penjelasan, dan kotak catatan bahwa data terisolasi khusus sesi browser.
- **Grid kartu peran seimbang:** hindari baris gantung `3 + 1` di desktop (pakai `2×2` untuk 4 kartu atau `4×1` bila layar cukup lebar). Tiap kartu punya badge peran, judul, deskripsi 2 baris, dan tombol CTA jelas.
- **Panel bawah:** tombol `Reset Data Demo` + tautan `Kembali ke Niniworks`.
- **Footer minimal:** keterangan bagian dari seri demo Niniworks + info auto-cleanup saat tidak aktif.

### Checklist Implementasi untuk Developer / Agent
1. Buat repo mandiri `<produk>-demo` di dalam folder `Niniworks/` (terpisah dari repo aplikasi klien) dengan `nini.json` dan komponen `niniworks-ui`, lalu aktifkan mode demo (`DEMO_MODE=true` atau client-side demo) yang menolak start bila mengarah ke DB berakhiran `_prod`.
2. Buat `seed-demo.ts` yang idempoten dengan data realistis berlabel peran (tanpa nama pribadi).
3. Bungkus aplikasi dalam session manager berbatas (TTL + LRU) atau schema/storage terpisah per pengunjung.
4. Pasang route `/` (Demo Hub), `GET /demo/enter?target=<peran>` (auto-set cookie sesi), dan `POST /api/demo/reset` (reset sesi pemanggil + perbarui cookie sesi).
5. Injeksi bar switcher hanya pada response HTML saat mode demo aktif.
6. Deploy di folder, port, dan proses PM2 (atau static hosting) terpisah dari aplikasi live klien.

## 7. Deploy Terpisah & Tautan Landing
- Bangun dan jalankan proses demo dari folder/port terpisah (mis. `/var/www/cafe-demo`, PM2 `cafe-demo`, port `3007`) sehingga aplikasi live klien tidak perlu di-restart atau disentuh.
- Pasang `noindex, nofollow` pada Demo Hub dan aplikasi demo operasional agar tidak bersaing dengan halaman utama.
- Kartu di `niniworks.com` diarahkan ke Demo Hub `/` dan memakai screenshot halaman yang sudah terisi penuh (bukan halaman kosong, error 404, atau form login).
