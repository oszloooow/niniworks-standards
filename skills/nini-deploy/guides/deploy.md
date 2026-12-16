# Deploy

Skrip dan templat ada di repo standar: `skills/nini-deploy/scripts/deploy.sh`, `skills/nini-deploy/scripts/rollback.sh` (dibantu `lib.sh` dan `skills/nini-server/scripts/common.sh`) dan `skills/nini-deploy/templates/ecosystem.config.js`, `templates/nginx.conf`, `templates/nginx-zones.conf`, `templates/cloudflare-rate-limit.md`. Skrip tidak dijalankan ke server tanpa izin eksplisit pemilik; tanpa `--yes` ia hanya mencetak rencana (DRY-RUN).

`deploy.sh` berjalan DI VPS, dijalankan pemilik (atau agen lewat SSH atas izin eksplisit) terhadap checkout git di server (`--source <folder repo>`), bukan dari laptop. Skrip tidak mengirim kode dari luar; ia mengambil commit HEAD checkout itu (`git archive`), jadi `git pull` (atau checkout branch yang ditinjau) di server dilakukan dulu oleh pemilik.

Tata letak di server: `<app-dir>/releases/<rilis>/`, `current` (symlink ke rilis aktif), `shared/.env` (izin 600), `backups/`. Pemasangan pertama Nginx, PM2, dan Cloudflare dikerjakan pemilik server dengan templat di atas (perintah `sudo` dijalankan pemilik, tidak oleh skrip).

Pemasangan pertama (sekali per aplikasi, oleh pemilik server; perintah sudo dijalankan pemilik):
1. Buat `<app-dir>/{releases,shared,backups}`. Nama folder `<app-dir>` (mis. `/srv/apps/nini-kasir`) sekaligus nama PM2: satu sumber untuk `ecosystem.config.js`, `deploy.sh`, dan `rollback.sh`. Lalu klon seluruh repo standar ke server (mis. `~/niniworks-standards`), bukan hanya folder `scripts/`: `deploy.sh` memakai `lib.sh`, `../../nini-server/scripts/common.sh`, dan `backup.sh` lewat jalur relatif di repo itu.
2. Buat `<app-dir>/shared/.env` berisi daftar env lengkap di `nini-backend/guides/data.md` ("Env aplikasi"): `APP_URL`, `BETTER_AUTH_SECRET`, `DATABASE_URL`, `PORT`, dan `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS`, `SMTP_FROM_NAME`; `chmod 600`. Skrip menolak izin lain, dan menolak deploy bila `APP_URL`, `BETTER_AUTH_SECRET`, `DATABASE_URL`, atau `PORT` tidak ada atau kosong. `PORT` satu sumber untuk PM2, Nginx, dan health check.
3. Salin `templates/ecosystem.config.js` ke `<app-dir>/ecosystem.config.js` apa adanya: nama PM2 = nama folder `<app-dir>`, port dibaca dari `.env`. `deploy.sh` dan `rollback.sh` menolak bila `PM2_APP` atau `APP_NAME` tertulis di berkas itu beda dari nama folder. Pasang `pm2-logrotate` sekali per server.
4. Nginx: pasang `templates/nginx-zones.conf` SEKALI (beserta `/etc/nginx/snippets/cloudflare-realip.conf` dari daftar IP resmi Cloudflare), lalu `templates/nginx.conf` per aplikasi (ganti `APP_DOMAIN` dan `PORT`), `nginx -t`, reload. Aturan Cloudflare: `templates/cloudflare-rate-limit.md` (dua aturan: jalur auth dan `action-per-ip` untuk POST di luar `/api/`).
5. Pastikan `package.json` punya `"db:migrate": "drizzle-kit migrate"` dan route `/api/health` ada.
6. Checkout kode di server pada branch yang sudah ditinjau. Jalankan `deploy.sh <app-dir> --source <checkout>` (DRY-RUN), baca rencana, tunjukkan ke pemilik, lalu ulangi dengan `--yes` setelah izin dan ketik `deploy`. Deploy pertama tidak punya rilis sebelumnya: bila health gagal, proses dihentikan dan `current` dilepas.
7. Setelah sehat, jalankan `scripts/server-audit.sh` dan jadwalkan `backup.sh` (lihat `nini-server/guides/backup-restore.md`).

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
Skrip menolak branch `main` (kecuali `--allow-main`) dan pohon kerja kotor (kecuali `--allow-dirty`), keduanya dengan peringatan; menolak `.env` berizin selain 600; berhenti sebelum migrasi bila cadangan gagal; menolak detached HEAD; memeriksa migrasi BARU (berbeda dari rilis sebelumnya, di folder `out` pada `drizzle.config`, bawaan `drizzle`) dengan daftar izin: tanpa persetujuan hanya CREATE TABLE (bukan `AS SELECT`), INDEX, TYPE, SEQUENCE, SCHEMA (CREATE EXTENSION butuh persetujuan); ALTER TABLE yang semua aksinya ADD atau SET/DROP DEFAULT/DROP NOT NULL; ALTER TYPE ADD VALUE; COMMENT ON; INSERT INTO t (kolom polos) VALUES (...) tanpa panggilan fungsi (selain now(), gen_random_uuid(), CURRENT_TIMESTAMP; tanpa INSERT ... SELECT atau DO UPDATE); ADD kolom tanpa panggilan fungsi lain di DEFAULT (IDENTITY gaya drizzle-kit boleh); CHECK, serta ekspresi dan WHERE parsial pada CREATE INDEX, hanya dengan fungsi bawaan length, char_length, lower, upper, trim, coalesce (ADD CONSTRAINT EXCLUDE dan berkas berisi byte NUL butuh persetujuan); dan pembungkus `DO $$ ... duplicate_object` drizzle lama. Semua yang lain (DROP, DELETE, UPDATE, RENAME, ubah tipe, SET NOT NULL, fungsi, trigger, WITH, SQL yang tidak bisa dipahami) butuh `--approve-destructive-migration` (persetujuan terpisah), dan skrip mencetak berkas serta awal tiap pernyataannya; pemeriksaan ini jaring pengaman, bukan pengganti membaca migrasi; ia melindungi dari kecelakaan, bukan dari migrasi yang sengaja dibuat jahat; gagal bila `drizzle.config` ada tetapi folder migrasi kosong; memakai satu kunci (`shared/.nini.lock`) bersama rollback dan restore; mengganti symlink `current`; cek `/api/health` dengan batas waktu dan mengembalikan symlink sendiri bila health atau pm2 gagal (lalu cek health lagi dan menandai rilis `.failed`); mencatat `shared/.last-good` hanya setelah health lolos; menyimpan 3 rilis. Gagal setelah migrasi: DB tidak otomatis dipulihkan, jalur restore dicetak. Skrip tidak pernah push dan tidak memakai sudo.

Env produksi: daftar lengkap di `nini-backend/guides/data.md`; minimal `APP_URL` (alamat publik, dasar link undangan dan reset), `BETTER_AUTH_SECRET` (32+ karakter acak), `DATABASE_URL` ke `<app>_prod`, `PORT`, dan SMTP. Nilai hanya di `.env` server. Nginx atau Cloudflare memasang batas per IP untuk `/login`, `/register`, `/lupa-password`, `/api/auth`, dan untuk setiap POST ke halaman mana pun di luar `/api/`, karena Next meneruskan server action yang dikirim ke halaman lain, juga yang multipart tanpa header `Next-Action` (`action_zone` di `templates/nginx.conf`: 60 per menit per IP, burst 30; sengaja longgar karena server action juga dipakai untuk simpan biasa). Mode demo tidak menyala di produksi.
