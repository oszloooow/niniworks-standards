# Pantau

Garis besar, perintah lengkap ada di `scripts/` (Tugas 13). Sampai ada, jalankan perintah baca saja yang disebut di sini.

Periksa (hanya baca):
- Daftar aplikasi dan port (`pm2 ls`); catat di `~/.config/niniworks/server.md`. Aplikasi bind `127.0.0.1`.
- RAM dan swap (`free -h`), disk (`df -h`), proses boros.
- Log aplikasi (`pm2 logs`) dan rotasinya (logrotate atau `pm2-logrotate`). Log tidak boleh memuat kode, password, token.
- `GET /api/health` tiap aplikasi.
- Pembaruan sistem tertunda, masa berlaku sertifikat, aturan firewall (hanya Nginx dan SSH terbuka; aplikasi tidak langsung ke publik).
- Batas per IP untuk jalur auth terpasang di Nginx atau Cloudflare.

Temuan dilaporkan ringkas. Tindakan (restart, bersihkan log, pembaruan, ubah firewall) minta izin per tindakan.
