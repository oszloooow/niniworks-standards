---
name: nini-qa
description: "Use after finishing code and before requesting deploy of any Niniworks app to run Vitest, tsc, build, nini-check, security checks, and responsive viewport checks. Pakai sebagai gerbang kualitas wajib sebelum minta izin deploy."
---

# nini-qa

Gerbang sebelum deploy. Jalankan sendiri dan tempel hasilnya; jangan klaim lolos tanpa hasil.

## Wajib hijau
1. `npx tsc --noEmit`
2. `npm test` (Vitest)
3. `npm run build`
4. Pemeriksa standar: `scripts/nini-check [--json] [folder]` (dari repo `niniworks-standards`; hanya butuh bash dan grep, tanpa jaringan). Dari folder skill ini jalurnya `<folder skill nini-qa>/../../scripts/nini-check`, mis. `~/.claude/skills/nini-qa/../../scripts/nini-check --json .` (juga lewat symlink skill terpasang, karena `..` di jalur berkas mengikuti target symlink). Jangan `cd` ke `<folder skill>/../..` (shell menghitung `..` secara logis dan berakhir di `~/.claude`); bila butuh foldernya: `cd -P <folder skill>/../..`. Wajib keluar 0 sebelum menyatakan selesai; tempel hasilnya. Pelanggaran diperbaiki; pengecualian hanya dengan komentar `nini-ignore: alasan` yang tetap dilaporkan. Peringatan versi lama (`standar-lama`) disampaikan ke pemilik. Rincian di `guides/test.md`. Jangan pernah menyatakan pemeriksa lolos bila skripnya tidak dijalankan.
5. Cek keamanan (`guides/keamanan.md`).
6. Cek tampilan 320 sampai 2560px dan HP mendatar, di gaya `pro` dan `fun`, tanpa scroll horizontal.

## Kasus wajib diuji
- `1.500.000,00` ditempel menjadi 1500000.
- Submit diketuk dua kali: satu permintaan.
- ` Owner@Toko.ID ` dan `owner@toko.id` satu akun, termasuk batas percobaan.
- SMTP gagal saat lupa password: jawaban layar sama.
- OTP kedaluwarsa saat mengetik password baru: pesan dan kirim ulang, password tidak hilang.
- Data antar pengguna tidak bocor; aksi tanpa izin ditolak server.
- Profil `web`, di alamat yang sudah terpasang: tempel alamat aplikasi di WhatsApp, gambar pratinjau muncul dengan nama atau logo yang benar. Sebelum deploy butir ini dicatat "belum diuji", lalu diuji setelah deploy.

## Mode aplikasi baru vs maintenance aplikasi lama
- **Aplikasi baru / standar v2** (punya `nini.json`): wajib `scripts/nini-check` penuh keluar 0. Bila aplikasi berada di subfolder repo (mis. `full-app/`), jalankan pemeriksaan penuh pada subfolder aplikasi itu dan `scripts/nini-check --security-only` pada root repo.
- **Maintenance aplikasi lama (pra-v2)** (belum punya `nini.json` dan pemilik hanya meminta perbaikan bug/perubahan kecil, bukan migrasi v2): wajib `npx tsc --noEmit`, `npm test`, `npm run build`, dan `scripts/nini-check --security-only .` keluar 0. Catat di laporan QA bahwa aplikasi masih pra-v2.

## Panduan
- `guides/test.md`: apa yang diuji dan bagaimana
- `guides/keamanan.md`: daftar cek keamanan
