# Serah terima aplikasi klien (beli putus)

Checklist wajib sebelum menyerahkan aplikasi *beli putus* ke domain atau server milik klien.

## 1. Domain dan identitas merek
- Set `APP_URL` di `.env` produksi ke domain resmi klien (tanpa `/` di akhir).
- Pastikan `BrandFooter` ("Developed by Niniworks") tidak tampil di domain klien (mode bawaan `auto` menyembunyikannya otomatis; set `NEXT_PUBLIC_BRAND_FOOTER=never` bila perlu).
- Ganti `app/opengraph-image.tsx`, ikon tab (`icon.png`), dan `apple-icon.png` dengan nama atau logo klien, lalu uji pratinjau link di WhatsApp setelah terpasang.

## 2. Keamanan dan kebersihan data
- Pastikan mode demo tidak aktif dan seluruh data contoh, akun demo, serta seed uji sudah dibersihkan.
- Buat akun `Owner` asli klien lewat `scripts/seed-admin.ts` dan kirim link undangan lewat kanal pribadi.
- Rotasi `BETTER_AUTH_SECRET`, sandi database, dan kredensial SMTP ke akun milik klien.
- Pastikan tidak ada kunci privat, token, IP server Niniworks, atau berkas `.env` di dalam repo.

## 3. Kemandirian kode
- Seluruh komponen `src/ui/niniworks/` sudah berada di dalam repo aplikasi sehingga klien bisa `npm ci && npm run build` tanpa bergantung pada `template.niniworks.com`.
- Catat `standard` di `nini.json` dan `NINI_KIT_VERSION` di `src/ui/niniworks/kit-version.ts`.

## 4. Operasional dan cadangan
- Pasang `nginx-zones.conf`, `nginx.conf`, dan aturan rate-limit Cloudflare untuk jalur auth serta Server Actions.
- Jadwalkan `backup.sh` harian (database + `shared/storage`) dengan `NINI_BACKUP_HOOK` ke penyimpanan luar server milik klien.
- Lakukan uji `restore.sh` ke database sementara (bukan produksi) dan serahkan ringkasan cara backup/restore ke pemilik.
