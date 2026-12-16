# Desain: Niniworks Standards v2

Tanggal: 15 Desember 2026. Status: menunggu review.

Tanda **[usulan]** berarti keputusan itu saya yang isi dan belum kamu setujui.

## 1. Tujuan

Satu standar untuk semua aplikasi Niniworks, yang bisa dipanggil dari AI agent atau IDE apa pun. Hasilnya: aplikasi tampil dan berperilaku sama tanpa dijelaskan ulang tiap sesi.

**Selesai kalau:**
- Agent di Claude Code, Codex, Gemini/Antigravity, dan Cursor menemukan standar ini.
- Aplikasi baru punya login sampai reset password tanpa menulisnya dari nol.
- Demo cafe dan demo mebel jadi contoh yang bisa ditiru aplikasi lain.

**Bukan tujuan:**
- Mengubah aplikasi yang sedang dipakai klien atau operasional.
- Menyeragamkan logika bisnis (akuntansi, stok, antrean).
- Aplikasi mobile native dan landing page.

**Dianggap gagal kalau:** aturannya cuma dokumen yang tidak bisa dipasang, atau tiap aplikasi tetap menulis versi login dan inputnya sendiri.

## 2. Pendekatan

| Pertanyaan | Pilihan | Keputusan |
|---|---|---|
| Fondasi | Buat baru, atau naikkan `niniworks-standards` + `niniworks-ui` | Naikkan yang ada |
| Cara menyusun | (A) bareng percontohan, (B) standar dulu, (C) demo dulu | **A [usulan]**: aturan teruji di layar sungguhan; versi pertama masih akan berubah |
| Stack | (1) satu stack mulai dari demo, (2) cafe asli langsung pindah, (3) dua stack resmi | **1**, Next.js |

## 3. Arsitektur standar

- Next.js App Router, TypeScript, Tailwind v4, `lucide-react`.
- PostgreSQL + Drizzle. SQLite hanya untuk aplikasi satu toko yang sangat ringan **[usulan]**.
- Better Auth untuk akun dan sesi. Menggantikan aturan login buatan sendiri di skill lama **[usulan]**.
- `zod` di setiap masukan server. Izin dicek di server. `audit_log` untuk uang, stok, peran, dan akun.
- Email lewat SMTP (`nodemailer`, sudah dipakai MHC), penyedia diatur lewat `.env` **[usulan]**.
- Proses yang harus hidup terus (mis. WhatsApp) jadi *worker* terpisah.
- VPS + PM2, `GET /api/health`, Vitest.

## 4. Isi paket

Satu skill utama sebagai PM dan lima skill peran:

| Skill | Peran | Isi |
|---|---|---|
| `nini` | PM, yang kamu panggil | Memahami permintaan, memilih peran, urutan kerja, stack dan arsitektur |
| `nini-ui` | Frontend dan desain | Layout, navigasi, tabel, form, toast, routing, identitas, teks |
| `nini-backend` | Backend | Data, izin, auth, OTP, email |
| `nini-qa` | QA dan keamanan | Test, pemeriksa otomatis, cek keamanan |
| `nini-deploy` | DevOps | Deploy dan kembali ke versi lama |
| `nini-server` | Sysadmin | Pantau, cadangan, aplikasi mati |

**Cara PM membagi kerja:**
- Hanya memanggil peran yang dibutuhkan, dan menyebutkan siapa mengerjakan apa sebelum mulai.
- Urutan: rencana disetujui → backend dan UI → QA → deploy (minta izin). Kerja belum selesai sebelum QA lolos.
- Bawaannya satu agent bergantian peran (jalan di semua agent, lebih irit). Agent terpisah hanya bila didukung, pekerjaannya besar, dan kamu minta **[usulan]**.
- Tiap skill peran tetap bisa dipanggil sendiri.

- Menggantikan `niniworks-app-blueprint`.
- **Komponen siap pasang** lewat `template.niniworks.com` (registry shadcn).
- **`AGENTS.md`** untuk IDE yang tidak membaca skill.
- **Pemasang** (`install.sh`) untuk Claude Code, Codex, dan Gemini. Cursor, Windsurf, dan Copilot memakai `AGENTS.md` di root proyek.

Panduan dan komponen harus sejalan: perubahan perilaku mengubah keduanya.

## 5. Tampilan

- Susunan diambil dari cafe dan SGI (`MHC-v2` **[usulan]**).
- Warna Niniworks: aksen `#ff6a00`, tombol utama `#c2410c`. Font Plus Jakarta Sans.
- Hanya mode terang di versi pertama **[usulan]**; warna ditulis sebagai variabel supaya mode gelap bisa menyusul.

### Visual dan dua gaya
Acuan gambar: [assets/dua-gaya.html](assets/dua-gaya.html).

Dasar (sama di kedua gaya): latar kertas `#fbf8f3`, tinta `#1f1a14`, teks redup `#736a5e`, garis tegas 1,5px warna tinta, sudut 4px (menu, tab, tombol aktif 8px), tanpa bayangan lembut.

| | `pro` | `fun` |
|---|---|---|
| Menu aktif | Blok tinta, teks putih, tetes oranye | Latar `#ffe6d2`, garis tinta 2px, bayangan bawah 3px |
| Tab aktif | Garis bawah oranye 3px + tetes | Sama seperti menu aktif |
| Status | Tanpa garis, latar warna 10%, titik tetes | Garis tinta 2px, latar warna 18% |
| Tombol utama | Tanpa bayangan | Bayangan geser 4px oranye |
| Untuk | Keuangan, proyek, gudang, klien perusahaan | Cafe, toko, salon, produk Nini sendiri |

- Status bersudut 6px dan tidak pernah berbayangan, supaya tidak terlihat bisa diklik.
- `nini` memilih gaya dari jenis usaha, menyebutkan alasannya sebelum mulai, bertanya kalau tidak jelas, dan mencatatnya di `nini.json`. Pemilik boleh mengganti.
- Ciri "tetes" diambil dari titik huruf "i" di logo.

### Susunan
**Sidebar** (desktop): logo di atas, menu per grup, badge angka, menu yang tidak diizinkan disembunyikan, bisa diciutkan dan diingat. Kredit Niniworks di bawah.
**Topbar:** judul halaman di kiri; notifikasi dan menu akun (profil, ganti password, keluar) di kanan.
**HP:** 4 menu utama di bawah + "Lainnya". **Tablet:** sidebar ikon.
**Login:** dua panel (identitas di kiri, form di kanan); di HP satu kolom.
**Tabel:** cari, urut, filter, halaman; jadi kartu di layar sempit; tanpa scroll horizontal.
**Form:** label di atas, error di bawah field, tombol simpan tidak bisa diklik dua kali, isian tidak hilang saat gagal.
**Modal:** jadi bottom sheet di HP. Aksi hapus atau void minta konfirmasi dan menyebut nama datanya.
**Keadaan:** setiap daftar punya tampilan memuat, kosong, dan gagal (dengan "Coba lagi").
**Tombol:** tinggi 44px, label satu baris, tidak keluar wadah di 320–2560px.

## 6. Akun dan auth

### Siapa bisa mendaftar
- **Undangan (default) [usulan]:** admin membuat akun; pengguna menerima link sekali pakai (berlaku 24 jam, bisa dikirim ulang) untuk membuat password. Token link ada di fragmen URL (`/buat-password#token=...`), tidak pernah di query. Admin pertama dibuat lewat skrip.
- **Register publik (dinyalakan per aplikasi):** nama, email, password, konfirmasi, persetujuan syarat; akun aktif setelah email diverifikasi dengan OTP. Peran awalnya paling rendah. Email yang sudah terdaftar tidak diberi tahu di layar; pemiliknya dikirimi email **[usulan]**.

### Login
- Isian email atau username + password. Enter mengirim form.
- Pesan gagal selalu sama: "Username/email atau password salah."
- 5 kali gagal dalam 15 menit: ditahan, dengan sisa waktunya **[usulan]**.
- Akun nonaktif: diberi tahu untuk menghubungi admin, hanya setelah password benar.
- Setelah masuk, kembali ke halaman yang dituju (hanya alamat di aplikasi sendiri).
- Sesi 7 hari, diperpanjang saat dipakai **[usulan]**.
- Google login opsional per aplikasi, tidak membuat akun baru.

### Lupa dan reset password
Tiga langkah, masing-masing satu layar:
1. Isi email atau username. Jawaban selalu "Kalau akunnya terdaftar, kode sudah dikirim", supaya orang tidak bisa menebak akun.
2. Isi OTP.
3. Isi password baru dan konfirmasinya. Setelah berhasil, semua sesi lama keluar, email pemberitahuan terkirim, dan pengguna diarahkan ke login.

Akun tanpa email (mis. kasir): admin membuat link reset sekali pakai (`/buat-password#token=...`) **[usulan]**, seperti yang sudah ada di mebel.

### OTP
- 6 angka, berlaku 15 menit, maksimal 5 percobaan, sekali pakai, disimpan dalam bentuk hash (mengikuti `MHC-v2`).
- Kirim ulang aktif setelah 60 detik, maksimal 3 kali per 15 menit **[usulan]**. Kode baru membatalkan kode lama.
- Isian: keyboard angka, bisa tempel 6 angka sekaligus, terisi otomatis dari HP bila didukung.
- Lewat email. WhatsApp bisa ditambah belakangan.

### Password
- Minimal 8 karakter **[usulan]** (sekarang `MHC-v2` 6). Tanpa kewajiban simbol.
- Semua isian password punya tombol mata: default tersembunyi, tiap isian sendiri-sendiri, tidak mengirim form, berlabel "Tampilkan/Sembunyikan password".
- Boleh tempel dan diisi password manager.
- Ganti password dari menu akun meminta password lama.

### PIN kasir
NiNi POS sekarang masuk dengan username + PIN. Di demo cafe **[usulan]**: perangkat didaftarkan lewat login biasa (password), lalu kasir berganti cukup dengan PIN 4–8 angka, dengan batas percobaan yang sama. Di luar perangkat terdaftar, PIN tidak berlaku.

## 7. Email dan notifikasi

Satu template: logo, judul, isi, satu tombol atau kode, kaki berisi nama aplikasi. Ada versi teks biasa. Bahasa Indonesia.

| Email | Kapan |
|---|---|
| Undangan akun | Admin membuat akun |
| OTP verifikasi email | Register |
| OTP lupa password | Langkah 1 lupa password |
| Password berubah | Ganti atau reset |
| Akun dinonaktifkan / diaktifkan | Admin mengubah status |
| Notifikasi bisnis | Kerangka umum (mis. menunggu persetujuan); isinya per aplikasi |

- Gagal kirim tidak membatalkan data yang sudah tersimpan; dicatat dan bisa dikirim ulang. OTP register dan OTP lupa password: jawaban layar tetap sama seperti biasa (register tetap OK walau SMTP gagal), supaya akun tidak bisa ditebak; kegagalan hanya dicatat (`email_failed`) dan pengguna memakai "kirim ulang" **[usulan]**.
- SMTP belum diatur: di lokal kode muncul di log; di produksi aplikasi menampilkan bahwa email belum aktif.
- Kode dan password tidak pernah dicatat di log produksi.
- Notifikasi dalam aplikasi: ikon lonceng dengan daftar dan tanda belum dibaca. Toast hanya untuk hasil aksi barusan.

## 8. Perilaku input

**Rupiah** (mengikuti aturan SGI yang sudah ada):
- Saat diketik: angka polos, keyboard angka. Saat ditinggalkan: `1.500.000`, awalan `Rp` tetap di kiri.
- Menempel `Rp 1.500.000` atau `1500000` menghasilkan nilai sama.
- Kosong berbeda dengan 0. Negatif hanya bila field mengizinkan.
- Disimpan sebagai bilangan bulat. Angka desimal (kuantitas, persen) memakai input desimal dengan koma.
- Di tabel rata kanan dengan `tabular-nums`.

**Lainnya [usulan]:** nomor HP disimpan `62...`; tanggal tampil `15 Des 2026`, zona WIB; email dipangkas dan dikecilkan.

## 9. Perilaku layar

### Form: pop-up, samping, atau halaman
| Bentuk | Dipakai untuk |
|---|---|
| Pop-up (modal) | Konfirmasi dan isian sampai 5 field |
| Panel samping (drawer) | 6–12 field, atau mengubah data sambil melihat daftar |
| Halaman penuh | Lebih dari 12 field, atau ada baris item (transaksi) |

Di HP pop-up jadi lembar bawah, panel samping jadi layar penuh. Kalau isian sudah diubah, menutup (tombol, klik luar, Esc, Back) minta konfirmasi dulu.

### Toast
- Hanya untuk hasil aksi barusan. Error isian ditulis di bawah field.
- Berhasil hilang sendiri 4 detik; gagal tetap sampai ditutup. Maksimal 3.
- Kanan atas di desktop, atas di HP, dan tetap terlihat saat modal terbuka.
- Hapus yang bisa dipulihkan menawarkan "Urungkan".

### Breadcrumb
Hanya untuk halaman berkedalaman dua atau lebih. Item terakhir bukan link. Di HP diganti tombol kembali.

### Routing
- Tiap layar punya alamat sendiri, kebab-case Bahasa Indonesia (`/pengaturan/pengguna`).
- Cari, filter, urutan, dan nomor halaman disimpan di alamat, jadi bisa dibagikan dan bertahan saat refresh.
- Belum login: ke login lalu kembali ke tujuan. Tidak berhak: halaman 403. Tidak ada: 404.

### Pengecualian: PWA atau kiosk satu layar
Aplikasi menyatakan profil ini sejak awal (mis. layar kasir). Tanpa breadcrumb dan perpindahan alamat; tombol Back menutup panel yang terbuka, tidak keluar aplikasi. Bisa dipasang di perangkat. Mode offline tidak termasuk.

## 10. Kelengkapan tiap aplikasi

- **Halaman wajib:** pengguna dan peran, profil, pengaturan usaha (nama, logo, alamat), riwayat aktivitas, 403, 404, error.
- **Identitas Nini:** logo, favicon, gambar pratinjau link, pola nama `Nini…` untuk produk sendiri, kredit "Developed by Niniworks" di sidebar dan login saja, tidak pernah di hasil cetak, dan hilang di domain klien.
- **Kamus teks:** "Simpan", "Batal", "Hapus" (data hilang), "Batalkan" (transaksi di-void); error berbentuk apa yang salah + cara memperbaiki; teks kosong menyebut langkah berikutnya.
- **Pemeriksa otomatis:** menandai warna di luar tema, input uang atau password biasa, dan tombol buatan sendiri.
- **Versi standar** dicatat di tiap aplikasi, dan pemeriksa memberi tahu yang tertinggal.

Dashboard, grafik, laporan, export Excel, dan cetak masuk versi pertama (§17). Menyusul setelah ada layar nyata dari demo: struk thermal dan invoice, import Excel, upload berkas, master data, nomor dokumen dan persetujuan, backup/restore dan catatan error.

**Cara membuat aplikasi** (diwajibkan skill): desain disetujui, rencana, bangun dengan test, pemeriksa dan build lulus, baru minta izin deploy.

## 11. Versi demo

Dikerjakan di percakapan terpisah, sekaligus menguji skill baru. Aturan di bawah tetap jadi acuannya.

- Salinan terpisah dengan data contoh. Aplikasi asli tidak disentuh.
- Tombol "Masuk sebagai" per peran; tanpa nama orang fiktif.
- Tidak mengirim email, WhatsApp, atau pembayaran sungguhan; OTP ditampilkan di layar dengan label demo **[usulan]**.
- Data bisa di-reset.
- Mode demo tidak bisa menyala di database produksi.

## 12. Urutan kerja

Tiap tahap punya rencana implementasi sendiri.

1. **Paket standar:** skill, panduan, komponen, halaman auth, email.
2. **Demo cafe** di Next.js. Layar kerja (kasir, pesanan, admin) dibandingkan: susunan harus sama dengan NiNi POS (screenshot berdampingan, HP/tablet/desktop); warnanya berganti ke Niniworks. Login mengikuti standar.
3. **Demo mebel.**
4. **Aplikasi lain**, satu per satu secara berkala.

Temuan di tahap 2 dan 3 dimasukkan kembali ke paket.

## 13. Cara mengecek

- Vitest untuk rupiah, OTP, batas percobaan, dan izin.
- Test end-to-end: undangan, register, login, lupa password, reset.
- Cek lebar 320–2560px dan HP mendatar.
- Uji skill: beri agent tugas "buat halaman login" tanpa penjelasan lain; hasilnya harus memakai komponen standar.

## 14. Yang diserahkan ke pembangun

Struktur folder komponen, nama tabel, pustaka test end-to-end, dan isi teks mikro yang tidak disebut di sini.

## 15. Di luar versi pertama

Mode offline, mode gelap, OTP WhatsApp, 2FA, multi-bahasa, multi-tenant/SaaS (rencana SaaS cafe tanggal 14 Desember perlu dibahas sendiri).

## 16. Keamanan, deploy, dan server

**Keamanan (`nini-qa`):** izin dan masukan dicek di server; rahasia hanya di `.env` yang tidak masuk git; upload dicek jenis dan ukurannya; header keamanan; cookie `httpOnly` dan `Secure`; audit dependensi sebelum deploy; query lewat Drizzle; data antar pengguna diuji tidak bocor.

**Deploy (`nini-deploy`):** selalu minta konfirmasi dulu. Urutan: test dan build lulus, cadangkan database, pasang versi baru, migrasi, restart PM2, cek `/api/health`. Gagal berarti kembali ke versi sebelumnya. Aplikasi bind ke `127.0.0.1`, di belakang Nginx dan Cloudflare. Migrasi yang menghapus data butuh persetujuan terpisah.

**Server (`nini-server`):** daftar aplikasi dan port, cek RAM dan disk, log dan rotasinya, cadangan harian beserta uji restore berkala, salinan cadangan di luar server **[usulan]**, pembaruan sistem, sertifikat, firewall, dan langkah saat aplikasi mati. Bawaannya hanya membaca; restart, hapus, dan ubah konfigurasi minta izin.

Alamat IP, akses SSH, dan rahasia tidak ditulis di repo; disimpan di berkas lokal `~/.config/niniworks/server.md` **[usulan]**.

## 17. Dashboard dan laporan

**Dashboard:** kartu angka dan grafik. Pengguna mengganti periode dan jenis grafik per kartu, dan pilihannya diingat per pengguna. Susunan kartu tidak bisa digeser atau ditambah.

| Data | Pilihan grafik |
|---|---|
| Tren waktu | Garis, batang |
| Perbandingan antar kategori | Batang tegak, batang mendatar |
| Bagian dari total | Donat, pie, batang mendatar |

- Pie dan donat: maksimal 5 irisan termasuk "Lainnya"; tidak dipakai bila ada nilai negatif.
- Tiap grafik bisa dilihat sebagai tabel, punya tooltip, dan legenda bila lebih dari satu seri. Tidak ada sumbu ganda.
- Urutan warna seri tetap dan sudah lolos uji buta warna; warna mengikuti datanya, bukan peringkatnya.
- Grafik kosong, memuat, dan gagal punya tampilan sendiri.
- Pustaka grafik: Recharts **[usulan]**.

**Laporan:** satu pola: periode, filter, angka ringkasan, grafik, tabel rinci, export Excel, cetak. Export dan cetak memakai filter yang sedang aktif, memuat semua baris (bukan cuma satu halaman), dan menyebut periode serta nama usaha. Cetak tanpa sidebar, tombol, dan kredit Niniworks.
