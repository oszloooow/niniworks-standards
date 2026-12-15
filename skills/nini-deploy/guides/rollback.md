# Rollback

Garis besar; skrip lengkap ada di `scripts/` (Tugas 13).

Kapan: `/api/health` gagal, galat massal setelah deploy, atau pemilik minta.

1. Kembalikan kode ke versi yang dicatat, `npm ci`, `npm run build`, restart PM2.
2. Cek `/api/health`.
3. Migrasi: bila hanya menambah, biasanya aman dibiarkan. Bila ada migrasi merusak, pulihkan dari cadangan langkah 1 deploy; ini mengubah data hidup, jadi minta izin eksplisit dulu dan sebut data yang akan hilang.
4. Laporkan penyebab, versi sekarang, dan data yang terdampak.

Mengganti `BETTER_AUTH_SECRET` bukan rollback: itu membatalkan OTP tertunda.
