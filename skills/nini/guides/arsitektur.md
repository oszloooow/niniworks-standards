# Arsitektur

- Next.js App Router. Logika server (Better Auth, OTP, email) di berkas terpisah dari layar. Layar auth presentasional dan menerima adapter `AuthClient`, jadi bisa diuji tanpa server.
- Berkas server-only (`email/send.ts`, semua di `auth/server/`) tidak pernah diimpor dari komponen klien (`"use client"`). Impor hanya dari server action, route handler, atau komponen server.
- Izin dicek di server pada setiap server action dan route handler. Menyembunyikan tombol atau menu di UI bukan keamanan.
- `audit_log` append-only untuk uang, stok, peran, dan akun (`userId`, `entity`, `entityId`, `action`, `before`, `after`, `createdAt`).
- Proses yang harus hidup terus (mis. WhatsApp) jadi worker terpisah di PM2.
- Produksi: `GET /api/health` (`SELECT 1`), PM2 menjalankan `node_modules/.bin/next start -p <PORT> -H 127.0.0.1` dengan `max_memory_restart: '500M'`, nama DB `<app>_prod`, di belakang Nginx dan Cloudflare.
- Versi standar dicatat di `nini.json` (`standard`). Pemeriksa memberi tahu aplikasi yang tertinggal.
- Master data dinamis (`is_active`, tambah cepat di tempat). Daftar punya cari multi-kolom, urut, dan halaman.

## Struktur aplikasi yang diharapkan
`src/ui/niniworks/` (komponen terpasang, jangan diedit sembarangan), `src/lib/nini-auth` (hasil salinan `*.template.ts`), `src/app/` (rute kebab-case Bahasa Indonesia).
