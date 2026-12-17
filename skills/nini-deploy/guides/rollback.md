# Rollback

Skrip: `skills/nini-deploy/scripts/rollback.sh <app-dir>` (tujuan bawaan: rilis `shared/.last-good`, atau rilis sehat terbaru yang lebih tua; rilis bertanda `.failed`, rilis yang pernah ditinggalkan lewat rollback (`.rolled-back`, masih bisa dipilih dengan `--to`), rilis bertanda `.rollback-failed`, atau tanpa build tidak dipilih; tujuan yang gagal pm2 atau health ditandai `.rollback-failed` (bukan `.failed`, karena penyebabnya bisa di luar rilis, misalnya DB mati: `--to` tetap menerimanya dan keberhasilan berikutnya menghapus penandanya; `.failed` hanya untuk deploy gagal dan selalu ditolak); sinyal seperti SSH putus setelah symlink diganti tidak meninggalkan rilis tanpa pemeriksaan: pm2 reload dan health tetap dijalankan, hasilnya dicatat, pada SSH atau pipa keluaran putus, keluaran ke `shared/deploy-recover.log`) (DRY-RUN; `--yes` setelah izin pemilik, lalu ketik "rollback"; `--to <rilis>` untuk memilih rilis). Ia mengganti symlink `current` ke rilis sebelumnya, reload PM2, dan cek `/api/health`. Ia tidak menyentuh database.

Kapan: `/api/health` gagal, galat massal setelah deploy, atau pemilik minta.

1. Kembalikan ke rilis sebelumnya (`rollback.sh`; rilis lama tetap utuh di `releases/`, tanpa build ulang).
2. Cek `/api/health`.
3. Migrasi: bila hanya menambah, biasanya aman dibiarkan. Bila ada migrasi merusak, pulihkan dari cadangan langkah 1 deploy dengan `skills/nini-server/scripts/restore.sh` (ia mengambil snapshot kondisi sekarang dulu); ini mengubah data hidup, jadi minta izin eksplisit dulu dan sebut data yang akan hilang.
4. Laporkan penyebab, versi sekarang, dan data yang terdampak.

Mengganti `BETTER_AUTH_SECRET` bukan rollback: itu membatalkan OTP tertunda.
