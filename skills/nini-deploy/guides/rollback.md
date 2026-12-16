# Rollback

Skrip: `skills/nini-deploy/scripts/rollback.sh <app-dir>` (tujuan bawaan: rilis `shared/.last-good`, atau rilis sehat terbaru yang lebih tua; rilis bertanda `.failed` atau tanpa build tidak dipilih) (DRY-RUN; `--yes` setelah izin pemilik, lalu ketik "rollback"; `--to <rilis>` untuk memilih rilis). Ia mengganti symlink `current` ke rilis sebelumnya, reload PM2, dan cek `/api/health`. Ia tidak menyentuh database.

Kapan: `/api/health` gagal, galat massal setelah deploy, atau pemilik minta.

1. Kembalikan ke rilis sebelumnya (`rollback.sh`; rilis lama tetap utuh di `releases/`, tanpa build ulang).
2. Cek `/api/health`.
3. Migrasi: bila hanya menambah, biasanya aman dibiarkan. Bila ada migrasi merusak, pulihkan dari cadangan langkah 1 deploy dengan `skills/nini-server/scripts/restore.sh` (ia mengambil snapshot kondisi sekarang dulu); ini mengubah data hidup, jadi minta izin eksplisit dulu dan sebut data yang akan hilang.
4. Laporkan penyebab, versi sekarang, dan data yang terdampak.

Mengganti `BETTER_AUTH_SECRET` bukan rollback: itu membatalkan OTP tertunda.
