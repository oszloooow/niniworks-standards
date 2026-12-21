# Cara membuat aplikasi

Urutan wajib: desain, rencana, test, periksa, izin deploy.

1. **Desain.** Tulis dokumen desain: tujuan, pengguna dan peran, layar, data, gaya (`pro` atau `fun`), profil (`web` atau `kiosk`). Tampilkan ke pemilik. Tidak lanjut sebelum disetujui.
2. **Rencana.** Daftar tugas kecil dengan berkas dan perintah uji. Tampilkan ke pemilik bersama desain.
3. **Pasang dasar.** Untuk aplikasi baru gunakan `bash <niniworks-standards>/scripts/nini-create <folder> --gaya <pro|fun> --profile <web|kiosk> --app-name "Nama Aplikasi"` (otomatis membuat proyek Next, memasang registry `niniworks-all.json`, menulis `nini.json`, menyalin templat server/halaman auth, membuat `/api/health`, `db:migrate`, `globals.css`, `layout.tsx`, dan `AGENTS.md`). Untuk aplikasi yang sudah ada wajib tambahkan `--adopt` (lihat `guides/adopsi-app-lama.md`). Manual: `npx shadcn@latest add https://template.niniworks.com/r/niniworks-all.json`, lalu ikuti `src/ui/niniworks/README.md`.
4. **Bangun dengan test.** Kerangka wajib memuat skrip `db:migrate` (`drizzle-kit migrate`), route `/api/health`, dan `PORT` di `.env` (dibutuhkan `nini-deploy`). Tulis test gagal dulu, lalu kode. Backend lewat `nini-backend`, layar lewat `nini-ui`.
5. **Periksa.** `nini-qa`: `npx tsc --noEmit`, `npm test`, `npm run build`, pemeriksa (`scripts/nini-check`, wajib keluar 0; rincian di `nini-qa/guides/test.md`), cek keamanan, cek lebar 320 sampai 2560px.
6. **Izin deploy.** Ringkas yang berubah dan hasil periksa, lalu tanya pemilik. Hanya `nini-deploy` setelah ada ya yang jelas di pesan sekarang.

Jangan push ke `main` atau deploy tanpa konfirmasi eksplisit.
