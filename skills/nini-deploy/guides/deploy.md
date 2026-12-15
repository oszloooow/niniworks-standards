# Deploy

Catatan: langkah Nginx, PM2, dan Cloudflare di bawah adalah garis besar. Perintah lengkap dan skripnya ada di `scripts/` (Tugas 13); sampai ada, jangan mengaku sudah menjalankannya dan tanyakan pemilik untuk detail server.

Prasyarat: izin eksplisit; `npx tsc --noEmit`, `npm test`, `npm run build` hijau; `npm audit` ditinjau.

1. Cadangkan database (`pg_dump` ke berkas bertanggal), catat lokasinya.
2. Catat versi yang sedang jalan (commit atau rilis) untuk rollback.
3. Pasang versi baru: ambil kode, `npm ci`, `npm run build`.
4. Migrasi (`drizzle-kit`). Bila menghapus data: berhenti dan minta persetujuan terpisah.
5. Restart PM2. Konfigurasi: `node_modules/.bin/next start -p <PORT> -H 127.0.0.1`, `max_memory_restart: '500M'`.
6. Cek `GET /api/health` (harus 200 `{ok:true}`; route-nya ditulis oleh `nini-backend`, lihat `nini-backend/guides/data.md`; belum ada berarti deploy ditunda) dan satu layar utama.
7. Laporkan hasil. Bila health gagal: lanjut ke `rollback.md` dan beri tahu pemilik.

Env produksi: `BETTER_AUTH_SECRET` (32+ karakter acak), SMTP, `DATABASE_URL` ke `<app>_prod`. Nilai hanya di `.env` server. Nginx atau Cloudflare memasang batas per IP untuk `/login`, `/register`, `/lupa-password`, `/api/auth`. Mode demo tidak menyala di produksi.
