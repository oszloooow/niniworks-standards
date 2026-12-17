# Aplikasi mati

Mulai dari `skills/nini-server/scripts/server-audit.sh` (hanya baca) untuk gambaran cepat; langkah perbaikan di bawah tetap minta izin.

Urutan (tahap baca dulu):
1. `pm2 ls` dan `GET /api/health`: mati, restart berulang, atau health gagal?
2. Log terakhir: galat DB, memori (`max_memory_restart`), port bentrok, `.env` hilang.
3. Disk penuh? RAM habis? DB hidup?
4. Nginx dan Cloudflare: apakah galat 52x/502 berasal dari origin?
5. Perbaikan (restart, bebaskan disk, kembalikan versi) minta izin eksplisit; versi lama lewat `nini-deploy` `guides/rollback.md`.
6. Setelah pulih: catat penyebab, durasi, dan pencegahan. Beri tahu pemilik.
