# Adopsi aplikasi lama (anti-hilang data)

Aturan wajib saat menerapkan standar atau skill Niniworks ke aplikasi lokal atau VPS yang sudah memiliki data dan berkas pengguna.

## Prinsip utama
- Pastikan pohon kerja git bersih sebelum mulai (commit atau stash dulu).
- Cadangkan database (PostgreSQL atau SQLite) dan folder unggahan sebelum menyentuh kode atau skema.
- **Dilarang** menjalankan `drizzle-kit push --force`, `DROP TABLE`, `TRUNCATE`, atau menghapus berkas `.db` SQLite. Penambahan tabel baru (mis. tabel Better Auth) wajib lewat migrasi SQL aditif dan backfill data lama bila perlu.
- **Dilarang** menimpa `.env` atau mengganti `BETTER_AUTH_SECRET` / secret sesi aktif tanpa izin eksplisit pemilik (mengganti secret membatalkan OTP tertunda dan sesi).

## Di laptop (repo aplikasi)
Gunakan mode `--adopt` pada `scripts/nini-create` agar berkas yang sudah ada tidak pernah ditimpa:
```bash
bash <niniworks-standards>/scripts/nini-create <folder-aplikasi> --gaya <pro|fun> --profile <web|kiosk> --adopt
```
- Tanpa `--adopt`, skrip menolak berjalan bila folder sudah berisi `package.json`, `.env`, `.git`, `data/`, `uploads/`, atau `storage/`.
- Dengan `--adopt`, berkas `.env`, `data/*`, `uploads/*`, `storage/*`, `src/lib/*`, `src/app/layout.tsx`, dan `src/app/globals.css` yang sudah ada dipertahankan utuh.
- Skrip juga menyisipkan blok standar ke `AGENTS.md` tanpa menghapus blok Next.js 16 (`<!-- BEGIN:nextjs-agent-rules -->`).

## Di VPS (tata letak rilis)
Pindahkan folder aplikasi lama yang datar (mis. `/var/www/<app>`) ke tata letak `<app-dir>/{releases,shared/storage,backups,current}` dengan:
```bash
bash skills/nini-deploy/scripts/adopt-existing.sh <folder-lama> --to <app-dir>          # DRY-RUN
bash skills/nini-deploy/scripts/adopt-existing.sh <folder-lama> --to <app-dir> --yes    # setelah izin pemilik; ketik "adopt"
```
- Folder lama **tidak diubah dan tidak dihapus**.
- Berkas `.env` disalin ke `shared/.env` (izin `600`, isinya tidak dicetak).
- Folder `storage/`, `uploads/`, `public/uploads/`, dan `data/` (termasuk SQLite `.db`) disalin ke `shared/storage/` lalu ditautkan kembali lewat symlink ke dalam rilis aktif sehingga jalur lama tetap berjalan.
- Verifikasi PM2, Nginx, dan `/api/health` sampai stabil sebelum menghapus folder lama secara manual.
