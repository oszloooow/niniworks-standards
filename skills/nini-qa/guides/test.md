# Test

- Vitest untuk logika murni: rupiah (`parseMoney`), desimal, OTP (6 angka, kedaluwarsa, 5 percobaan, sekali pakai, hash), batas percobaan login (5 per 15 menit), izin (`can`, `assertCanDeactivate`, `assertCanAssignRole`), kirim ulang (60 detik, 3 per 15 menit).
- Auth server diuji dengan memory adapter, tanpa SMTP sungguhan.
- End-to-end (Playwright): undangan, register, login, lupa password, reset.
- Tulis test gagal dulu, lihat gagal, baru kode.
- Pemasangan komponen ke aplikasi baru: `npm run test:install` di repo `niniworks-ui` (lambat, butuh jaringan).
- Cek lebar: 320, 360, 390, 600, 768, 820, 1024, 1280, 1920, 2560px, plus 667x375 dan 844x390, semua peran.
- Uji skill: beri agent tugas "buat halaman login" tanpa penjelasan lain; hasil harus memakai komponen standar.

## Pemeriksa standar
Skrip `scripts/nini-check` akan dibuat di Tugas 12. Sampai skrip ada, jalankan daftar periksa manual:
```bash
# 1. Warna hex di luar token (hasil harus kosong selain tokens.css)
grep -rnE '#[0-9a-fA-F]{3,8}\b' src --include="*.tsx" --include="*.css" | grep -v 'src/ui/niniworks/tokens.css'
# 2. Input password atau uang buatan sendiri (harus lewat PasswordInput / MoneyInput)
grep -rnE 'type="password"|inputMode="decimal"' src --include="*.tsx" | grep -v 'src/ui/niniworks/'
# 3. Tombol buatan sendiri (harus lewat Button / buttonClass)
grep -rn '<button' src --include="*.tsx" | grep -v 'src/ui/niniworks/'
# 4. Versi standar tercatat
grep -E '"standard": *"2\.' nini.json
```
Setiap temuan diperbaiki atau dijelaskan ke pemilik. Laporkan ini sebagai "daftar periksa manual", bukan "pemeriksa lolos".
