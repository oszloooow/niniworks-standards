# Niniworks Agent Standards (`AGENTS.md`)

Letakkan salinan file ini di root proyek aplikasi Niniworks (atau baca langsung dari repo `niniworks-standards`) agar **model atau coding IDE apa pun** (Antigravity, Claude Code, Codex, Cursor, Windsurf, Copilot) otomatis mengikuti standar yang sama.

## 0. Identitas & Suara Niniworks
- **Identitas:** Niniworks (`niniworks.com`) — web app & eksperimen digital dari Nini.
- **Vibe:** *"Fun tools. Gets the job done."* — simpel, santai, langsung beres, tanpa jargon korporat atau kata-kata kaku/cringe.
- **Penamaan Produk Demo/Internal:** Pendek dengan awalan `Nini` + fungsi (mis. `NiniCafe`, `NiniShop`, `NiniBuild`, `NiniKitchen`, `NiniCash`).
- **Aset & Registry:** `template.niniworks.com` (komponen UI + favicon oranye + OG card).

## 1. Standar Bisnis & UX
- **Anti-Ribet Operational UX:** Gunakan bahasa operasional sehari-hari dalam Bahasa Indonesia. Jangan tampilkan istilah akuntansi mentah (kode COA, debit/kredit jurnal, tutup buku manual) ke staf operasional — hitung posisi keuangan otomatis di latar belakang.
- **Master Data Dinamis Terhubung:** Jangan hardcode opsi referensi (kategori, satuan, merek, lokasi, akun bank/kas, kategori pengeluaran, peran). Buat sebagai Master Data dinamis dengan soft-deactivation (`is_active`) dan inline quick-add.
- **Ergonomi Daftar Universal:** Semua tabel & laporan wajib punya pencarian multi-kolom, sorting (`asc`/`desc`), dan pagination.
- **Penamaan Demo Berbasis Peran:** Gunakan label peran (`Owner`, `Admin Toko`, `Kasir`, `Gudang`, `Kurir`), tanpa nama orang fiktif.
- **Desain & Rencana di Awal:** Sebelum membangun app atau modul besar baru, susun Design Doc dan Implementation Plan untuk direview user dulu.
- **Verifikasi Sebelum Setuju:** Cek data/kode aktual sebelum menyetujui usulan arsitektur/skema; beri masukan jujur jika ada konflik domain.
- **Konfirmasi Sebelum Deploy:** Jangan pernah deploy ke produksi/VPS, restart PM2, atau push ke `main` tanpa konfirmasi eksplisit user.

## 2. Stack & Visual Niniworks
- **Stack Default:** Next.js App Router + TypeScript + Tailwind CSS v4 + `lucide-react`, PostgreSQL + `drizzle-orm` (atau SQLite WAL untuk app ringan), `zod`, `@node-rs/argon2` + session cookie DB + RBAC `can()` + `audit_log`, **Vitest**, `exceljs` + `@media print`.
- **UI Kit:** Pasang lewat `npx shadcn@latest add https://template.niniworks.com/r/niniworks-all.json`.
  - Plus Jakarta Sans, lembut & lega, aksen default oranye Niniworks (override 1 variabel `--nw-accent` untuk klien beli putus).
  - Tanpa scroll horizontal di HP/tablet/desktop; sidebar bisa di-collapse; tabel jadi kartu + accordion di HP.
  - Tombol: satu tinggi 44px, label satu baris (wadahnya yang turun baris), aksi per baris sama lebar, tidak keluar wadah di 320–2560px. Kartu/tabel mengikuti lebar wadah (`@container`, batas 672px); tanpa `truncate` di sel tabel.
  - `<BrandFooter />` mungil (`print:hidden`) hanya tampil di sidebar & login saat diakses via `*.niniworks.com` / `localhost`, otomatis hilang di domain klien sendiri.
- **Produksi VPS:** Wajib ada `GET /api/health` (`SELECT 1`), PM2 langsung `node_modules/.bin/next start -p <PORT> -H 127.0.0.1` (`max_memory_restart: '500M'`), nama DB `<app>_prod`.
- **Verifikasi Lokal:** `npx tsc --noEmit`, `npm test`, dan `npm run build` wajib hijau sebelum meminta konfirmasi deploy.
