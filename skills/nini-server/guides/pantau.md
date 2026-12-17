# Pantau

Skrip: `skills/nini-server/scripts/server-audit.sh` (hanya membaca: disk, memori, PM2, `nginx -t`, port, ufw, fail2ban, pembaruan keamanan, sertifikat, jumlah login gagal; tanpa perubahan, tanpa sudo). Perintah yang butuh root dilewati dengan catatan; pemilik yang menjalankannya bila perlu. Atur `AUDIT_CERT`, `AUDIT_AUTH_LOG`, `AUDIT_BACKUP_DIR` (peringatan bila cadangan terbaru lebih dari 26 jam), dan `AUDIT_LOG_DIR`/`AUDIT_LOG_WARN_MB` bila lokasinya berbeda. Skrip tidak menyalakan daemon PM2 (bila tidak aktif ia melapor saja) dan memperingatkan saat dijalankan sebagai root karena daftar PM2 per pengguna.

Periksa (hanya baca):
- Daftar aplikasi dan port (`pm2 ls`); catat di `~/.config/niniworks/server.md`. Aplikasi bind `127.0.0.1`.
- RAM dan swap (`free -h`), disk (`df -h`), proses boros.
- Log aplikasi (`pm2 logs`) dan rotasinya (logrotate atau `pm2-logrotate`). Log tidak boleh memuat kode, password, token.
- `GET /api/health` tiap aplikasi.
- Pembaruan sistem tertunda, masa berlaku sertifikat, aturan firewall (hanya Nginx dan SSH terbuka; aplikasi tidak langsung ke publik).
- Batas per IP untuk jalur auth terpasang di Nginx atau Cloudflare.

Temuan dilaporkan ringkas. Tindakan (restart, bersihkan log, pembaruan, ubah firewall) minta izin per tindakan.
