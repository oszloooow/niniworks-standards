# Niniworks Agent Standards (`AGENTS.md`)

Salin berkas ini ke root proyek aplikasi Niniworks lewat `bash niniworks-standards/scripts/nini-init-agents <folder-proyek>` (agar blok `<!-- BEGIN:nextjs-agent-rules -->` milik Next.js 16 tetap aman) supaya agent atau IDE apa pun (Claude Code, Codex, Gemini/Antigravity, Cursor, Windsurf, Copilot) mengikuti standar yang sama. Versi lengkap ada di skill `nini` (`skills/nini/SKILL.md`); IDE yang membaca skill cukup memanggil `nini`.

## 0. Identitas
- Niniworks (`niniworks.com`): web app dan eksperimen digital dari Nini. Vibe: "Fun tools. Gets the job done." Santai, langsung beres, tanpa jargon korporat.
- Produk sendiri bernama `Nini` + fungsi (`NiniCafe`, `NiniShop`, `NiniKitchen`).
- Semua teks tampilan Bahasa Indonesia.

## 1. Cara kerja
- Pembagian peran: `nini` (PM), `nini-ui`, `nini-backend`, `nini-qa`, `nini-deploy`, `nini-server`. Tanpa alat skill, baca `skills/<nama>/SKILL.md`.
- Tanya sekali di awal: gaya `pro` atau `fun`, profil `web` atau `kiosk`. Catat di `nini.json`: `{"standard":"2.0.0","profile":"web","gaya":"pro"}`; pasang `data-gaya` di `<html>`.
- Urutan: desain disetujui, rencana, bangun dengan test, periksa, minta izin deploy. Kerja belum selesai sebelum `npx tsc --noEmit`, `npm test`, `npm run build`, dan `scripts/nini-check` (repo `niniworks-standards`, keluar 0) hijau. Dari skill terpasang jalurnya `<folder skill nini-qa>/../../scripts/nini-check`, mis. `~/.claude/skills/nini-qa/../../scripts/nini-check --json .`.
- Verifikasi data dan kode nyata sebelum menyetujui usulan; bantah dengan bukti bila bentrok, lalu ikuti keputusan pemilik.

## 2. Aturan keselamatan
- Jangan deploy ke produksi atau VPS, restart PM2, atau push ke `main` tanpa konfirmasi eksplisit pemilik (kecuali pemilik menyuruh deploy di pesannya sekarang).
- Rahasia, IP, dan akses SSH tidak masuk repo (simpan di `~/.config/niniworks/server.md`). Kode, password, dan token tidak masuk log atau URL.
- Aksi hapus atau batalkan minta konfirmasi dan menyebut nama datanya.
- Excel export menetralkan sel berawalan rumus. Laporan dan export tidak memuat kredit Niniworks.
- Izin dicek di server; menyembunyikan tombol di UI bukan keamanan.
- Data contoh berlabel peran (`Owner`, `Admin Toko`, `Kasir`), tanpa nama orang, nyata atau fiktif.
- Bahasa operasional untuk staf, tanpa istilah akuntansi mentah. Opsi referensi berupa master data dinamis (`is_active`).

## 3. Stack
Next.js App Router, TypeScript, Tailwind v4, `lucide-react`, PostgreSQL + Drizzle, Better Auth, `zod`, `nodemailer` (SMTP), Recharts, `exceljs`, Vitest, Playwright. VPS + PM2 + Nginx + Cloudflare, `GET /api/health`, bind `127.0.0.1`.

## 4. Komponen
Dari registry `template.niniworks.com` (shadcn): `niniworks-base`, `form-kit`, `app-shell`, `feedback`, `data-table`, `auth`, `auth-server`, `email`, `pages`, `chart`, `report`, `niniworks-all`.
`npx shadcn@latest add https://template.niniworks.com/r/niniworks-all.json`, lalu baca `src/ui/niniworks/README.md`.
- Aksen `#ff6a00`, tombol utama `#c2410c`, latar `#fbf8f3`, tinta `#1f1a14`, Plus Jakarta Sans, mode terang, warna lewat variabel.
- Kontrol 44px, label tombol satu baris, tanpa scroll horizontal di 320 sampai 2560px.
- Pakai `MoneyInput`, `DecimalInput`, `PasswordInput`, `OtpInput`; jangan buat sendiri.
- Pindah halaman setelah simpan di `onClose`, bukan `onSubmit`. Token undangan atau reset di fragmen URL (`#token=`).
- Berkas server-only (`email/send.ts`, `auth/server/*`) tidak diimpor dari klien.
- Password minimal 8 karakter. OTP 6 angka, 15 menit, 5 percobaan. Login: 5 gagal per 15 menit ditahan.
