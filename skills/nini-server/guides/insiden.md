# Aplikasi mati

Garis besar, perintah lengkap ada di `scripts/` (Tugas 13).

Urutan (tahap baca dulu):
1. `pm2 ls` dan `GET /api/health`: mati, restart berulang, atau health gagal?
2. Log terakhir: galat DB, memori (`max_memory_restart`), port bentrok, `.env` hilang.
3. Disk penuh? RAM habis? DB hidup?
4. Nginx dan Cloudflare: apakah galat 52x/502 berasal dari origin?
5. Perbaikan (restart, bebaskan disk, kembalikan versi) minta izin eksplisit; versi lama lewat `nini-deploy` `guides/rollback.md`.
6. Setelah pulih: catat penyebab, durasi, dan pencegahan. Beri tahu pemilik.
