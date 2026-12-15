# Test

- Vitest untuk logika murni: rupiah (`parseMoney`), desimal, OTP (6 angka, kedaluwarsa, 5 percobaan, sekali pakai, hash), batas percobaan login (5 per 15 menit), izin (`can`, `assertCanDeactivate`, `assertCanAssignRole`), kirim ulang (60 detik, 3 per 15 menit).
- Auth server diuji dengan memory adapter, tanpa SMTP sungguhan.
- End-to-end (Playwright): undangan, register, login, lupa password, reset.
- Tulis test gagal dulu, lihat gagal, baru kode.
- Pemasangan komponen ke aplikasi baru: `npm run test:install` di repo `niniworks-ui` (lambat, butuh jaringan).
- Cek lebar: 320, 360, 390, 600, 768, 820, 1024, 1280, 1920, 2560px, plus 667x375 dan 844x390, semua peran.
- Uji skill: beri agent tugas "buat halaman login" tanpa penjelasan lain; hasil harus memakai komponen standar.
