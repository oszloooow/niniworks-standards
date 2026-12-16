# Cara membuat aplikasi

Urutan wajib: desain, rencana, test, periksa, izin deploy.

1. **Desain.** Tulis dokumen desain: tujuan, pengguna dan peran, layar, data, gaya (`pro` atau `fun`), profil (`web` atau `kiosk`). Tampilkan ke pemilik. Tidak lanjut sebelum disetujui.
2. **Rencana.** Daftar tugas kecil dengan berkas dan perintah uji. Tampilkan ke pemilik bersama desain.
3. **Pasang dasar.** `npx shadcn@latest add https://template.niniworks.com/r/niniworks-all.json`, lalu ikuti `src/ui/niniworks/README.md` (impor `tokens.css`, `jakarta.variable`, `ToastProvider`, `data-gaya` di `<html>`, `ninimetadata()`). Tulis `nini.json`.
4. **Bangun dengan test.** Kerangka wajib memuat skrip `db:migrate` (`drizzle-kit migrate`), route `/api/health`, dan `PORT` di `.env` (dibutuhkan `nini-deploy`). Tulis test gagal dulu, lalu kode. Backend lewat `nini-backend`, layar lewat `nini-ui`.
5. **Periksa.** `nini-qa`: `npx tsc --noEmit`, `npm test`, `npm run build`, pemeriksa (`scripts/nini-check`, wajib keluar 0; rincian di `nini-qa/guides/test.md`), cek keamanan, cek lebar 320 sampai 2560px.
6. **Izin deploy.** Ringkas yang berubah dan hasil periksa, lalu tanya pemilik. Hanya `nini-deploy` setelah ada ya yang jelas di pesan sekarang.

Jangan push ke `main` atau deploy tanpa konfirmasi eksplisit.
