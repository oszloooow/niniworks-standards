---
name: nini-deploy
description: "Use when deploying a Niniworks app to the production VPS or rolling back a release. Pakai saat akan deploy atau rollback, selalu minta konfirmasi eksplisit pemilik dulu dan jangan pernah deploy atau push ke main tanpa izin."
---

# nini-deploy

## Gerbang
- Jangan deploy ke produksi atau VPS (SSH, `pm2 restart`, `docker compose up`, ubah DB hidup) dan jangan push ke `main` tanpa konfirmasi eksplisit pemilik.
- Setelah `nini-qa` lolos, ringkas yang berubah, lalu tanya. Pengecualian: pemilik sudah menyuruh deploy di pesannya sekarang ("deploy sekarang").
- Satu izin berlaku untuk satu deploy ini saja.
- Migrasi yang menghapus data butuh persetujuan terpisah.
- Rahasia, IP, dan akses SSH dari `~/.config/niniworks/server.md`, tidak pernah ditulis ke repo atau log.

## Urutan
Test dan build lulus, cadangkan database, pasang versi baru, migrasi, restart PM2, cek `/api/health`. Gagal berarti kembali ke versi sebelumnya.

Aplikasi bind ke `127.0.0.1` di belakang Nginx dan Cloudflare, dengan batas per IP untuk jalur auth.

## Panduan
- `guides/deploy.md`: langkah rinci
- `guides/rollback.md`: kembali ke versi lama
- `scripts/deploy.sh`, `scripts/rollback.sh`, `scripts/adopt-existing.sh` (DRY-RUN bawaan, `--yes` setelah izin) dan `templates/` (PM2, Nginx, `nginx-zones.conf`, aturan Cloudflare)
