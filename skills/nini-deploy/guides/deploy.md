# Deploy

Skrip dan templat ada di repo standar: `skills/nini-deploy/scripts/{deploy,rollback}.sh` (dibantu `lib.sh`) dan `skills/nini-deploy/templates/{ecosystem.config.js,nginx.conf,cloudflare-rate-limit.md}`. Skrip tidak dijalankan ke server tanpa izin eksplisit pemilik; tanpa `--yes` ia hanya mencetak rencana (DRY-RUN).

Tata letak di server: `<app-dir>/releases/<rilis>/`, `current` (symlink ke rilis aktif), `shared/.env` (izin 600), `backups/`. Pemasangan pertama Nginx, PM2, dan Cloudflare dikerjakan pemilik server dengan templat di atas (perintah `sudo` dijalankan pemilik, tidak oleh skrip).

Prasyarat: izin eksplisit; `npx tsc --noEmit`, `npm test`, `npm run build` hijau; `npm audit` ditinjau.

1. Cadangkan database (`pg_dump` ke berkas bertanggal), catat lokasinya.
2. Catat versi yang sedang jalan (commit atau rilis) untuk rollback.
3. Pasang versi baru: ambil kode, `npm ci`, `npm run build`.
4. Migrasi (`drizzle-kit`). Bila menghapus data: berhenti dan minta persetujuan terpisah.
5. Restart PM2. Konfigurasi: `node_modules/.bin/next start -p <PORT> -H 127.0.0.1`, `max_memory_restart: '500M'`.
6. Cek `GET /api/health` (harus 200 `{ok:true}`; route-nya ditulis oleh `nini-backend`, lihat `nini-backend/guides/data.md`; belum ada berarti deploy ditunda) dan satu layar utama.
7. Laporkan hasil. Bila health gagal: lanjut ke `rollback.md` dan beri tahu pemilik.

Menjalankan (urutan 1 sampai 7 di atas dikerjakan `deploy.sh`):
```
bash deploy.sh <app-dir> --source <repo>          # DRY-RUN: hanya rencana
bash deploy.sh <app-dir> --source <repo> --yes    # setelah izin pemilik; lalu ketik "deploy"
```
Skrip menolak branch `main` (kecuali `--allow-main`) dan pohon kerja kotor (kecuali `--allow-dirty`), keduanya dengan peringatan; menolak `.env` berizin selain 600; berhenti sebelum migrasi bila cadangan gagal; menolak migrasi DROP/TRUNCATE/DELETE tanpa `--approve-destructive-migration` (persetujuan terpisah); mengganti symlink `current`; cek `/api/health` dengan batas waktu dan mengembalikan symlink sendiri bila gagal; menyimpan 3 rilis. Skrip tidak pernah push dan tidak memakai sudo.

Env produksi: `BETTER_AUTH_SECRET` (32+ karakter acak), SMTP, `DATABASE_URL` ke `<app>_prod`. Nilai hanya di `.env` server. Nginx atau Cloudflare memasang batas per IP untuk `/login`, `/register`, `/lupa-password`, `/api/auth` (`templates/nginx.conf` dan `templates/cloudflare-rate-limit.md`). Mode demo tidak menyala di produksi.
