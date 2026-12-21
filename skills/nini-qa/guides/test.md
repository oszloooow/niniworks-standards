# Test

- Vitest untuk logika murni: rupiah (`parseMoney`), desimal, OTP (6 angka, kedaluwarsa, 5 percobaan, sekali pakai, hash), batas percobaan login (5 per 15 menit), izin (`can`, `assertCanDeactivate`, `assertCanAssignRole`), kirim ulang (60 detik, 3 per 15 menit).
- Auth server diuji dengan memory adapter, tanpa SMTP sungguhan.
- End-to-end (Playwright): undangan, register, login, lupa password, reset.
- Tulis test gagal dulu, lihat gagal, baru kode.
- Pemasangan komponen ke aplikasi baru: `npm run test:install` di repo `niniworks-ui` (lambat, butuh jaringan).
- Cek lebar: 320, 360, 390, 600, 768, 820, 1024, 1280, 1920, 2560px, plus 667x375 dan 844x390, semua peran.
- Uji skill: beri agent tugas "buat halaman login" tanpa penjelasan lain; hasil harus memakai komponen standar.

## Pemeriksa standar
Jalankan dari repo `niniworks-standards`: `scripts/nini-check [--json] [folder aplikasi]` (bawaan folder saat ini). Agent yang hanya tahu folder skill memakai `<folder skill nini-qa>/../../scripts/nini-check`, mis. `~/.claude/skills/nini-qa/../../scripts/nini-check --json /jalur/aplikasi` (jalur langsung bekerja lewat symlink; `cd` ke sana tidak, pakai `cd -P` bila perlu). Hanya bash dan grep, tanpa jaringan, tidak menulis ke proyek. Keluar 0 bila tanpa pelanggaran, 1 bila ada, 2 bila salah pakai. `--json` untuk mesin.

Yang diperiksa:
- `raw-color`: warna hex di luar token (`tokens.css` dan `src/ui/niniworks/` dilewati).
- `raw-password-input`, `raw-money-input`, `raw-button`, `raw-input`: kontrol buatan sendiri yang melewati `PasswordInput`, `MoneyInput` / `DecimalInput`, `Button`, dan `Input` dari kit.
- `nini-json`: `nini.json` ada, valid, memuat `standard`, `profile` (`web` atau `kiosk`), dan `gaya` (`pro` atau `fun`).
- `standar-lama` (peringatan, tidak menggagalkan): `standard` di `nini.json` lebih lama dari versi pemeriksa (perbandingan semver, 2.10.0 lebih baru dari 2.9.0).
- `data-gaya`: `<html>` di layout tanpa `data-gaya`.
- `og-image` (hanya profil `web`): harus ada `app/opengraph-image`, `openGraph.images`, atau `ninimetadata()`, dan `metadataBase` (sudah termasuk di `ninimetadata()`). Pemeriksa hanya melihat kode; gambarnya tetap diuji di WhatsApp.
- `secret-env`, `secret-key`, `secret-token`: `.env` dilacak atau tidak diabaikan git, kunci privat, pola token API. Nilainya tidak pernah dicetak.
- `query-token`: token, password, atau kode di query string (`?token=`).
- `server-import-in-client`: berkas `"use client"` mengimpor `auth/server` atau `email/send`.
- `unguarded-admin-export`: `createAccount` atau `setActive` diekspor langsung dari berkas `"use server"`.
- `tracked-runtime-data`: berkas data/unggahan runtime (`storage/`, `uploads/`, `public/uploads/`, `*.db`, `*.sqlite*`) dilacak git.
- `missing-health`, `missing-db-migrate`: proyek ber-`drizzle.config` tanpa route `/api/health` atau skrip `"db:migrate"` di `package.json`.
- `kit-lama` (peringatan, tidak menggagalkan): salinan `src/ui/niniworks/` tanpa `kit-version.ts` atau lebih lama dari versi kit terbaru.
- `--security-only`: hanya memeriksa `secret-env`, `secret-key`, `secret-token`, `query-token`, `server-import-in-client`, `unguarded-admin-export`, dan `tracked-runtime-data` (tanpa aturan gaya, `nini.json`, `data-gaya`, atau `og-image`). Dipakai untuk maintenance aplikasi lama pra-v2 atau memindai root repo yang menaruh aplikasi v2 di subfolder (mis. `full-app/`).
- Dilewati dari seluruh pemeriksaan: `node_modules`, `.next`, `out`, `.git`, `dist`, `build`, `coverage`, `public/r`.
- Dilewati dari aturan gaya saja (`secret-*` dan `query-token` tetap diperiksa): `tokens.css`, `src/ui/niniworks/`, berkas metadata/gambar server (`opengraph-image.*`, `twitter-image.*`, `icon.tsx`, `apple-icon.tsx`, `manifest.ts`/`.js`), serta berkas uji dan skrip non-layar (`*.test.*`, `*.spec.*`, `__tests__/`, `scripts/`).

Rahasia (`secret-*`) tidak pernah bisa dikecualikan dengan `nini-ignore`; hanya di folder `test`/`tests`/`fixture`/`fixtures` boleh `nini-fixture-ignore: alasan`, dan itu tetap dilaporkan. Berkas yang dilewati (folder diabaikan, biner, kode di atas 1 MB untuk aturan gaya) dicantumkan di bagian "Dilewati" dan di `skipped` pada `--json`.

Pengecualian beralasan: komentar `// nini-ignore: alasan` di baris yang sama atau baris tepat di atasnya (`{/* nini-ignore: alasan */}` di JSX). Pengecualian tidak disembunyikan: tampil di bagian "Pengecualian yang diizinkan" dengan alasannya, dan tanpa alasan malah menjadi pelanggaran (`ignore-tanpa-alasan`). Jelaskan tiap pengecualian ke pemilik.

Setiap pelanggaran diperbaiki atau dijelaskan ke pemilik. Versi standar terkini ada di `scripts/nini-check --version`.
