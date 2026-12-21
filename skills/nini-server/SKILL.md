---
name: nini-server
description: "Use for Niniworks VPS operations including monitoring apps and ports, RAM, disk, PM2 or Nginx logs, daily backups, restore drills, updates, SSL certificates, firewall, and incidents. Pakai untuk pemantauan dan perawatan server."
---

# nini-server

## Aturan
- Bawaannya hanya membaca (status, log, df, free). Restart, hapus, dan ubah konfigurasi minta izin eksplisit dulu.
- Jangan deploy atau restart produksi tanpa konfirmasi pemilik.
- Alamat IP, akses SSH, dan rahasia tidak ditulis di repo atau log. Simpan di berkas lokal `~/.config/niniworks/server.md` (di luar repo).
- Kode, password, dan token tidak dicatat di log.
- Konfirmasi aksi destruktif dengan menyebut apa yang hilang.

## Panduan
- `guides/pantau.md`: daftar aplikasi dan port, RAM, disk, log, sistem, sertifikat, firewall
- `guides/backup-restore.md`: cadangan harian, uji restore, salinan di luar server
- `guides/insiden.md`: aplikasi mati
- `guides/hardening.md`: SSH, fail2ban, ufw **[usulan]**
- `scripts/server-audit.sh` (hanya baca), `scripts/backup.sh`, `scripts/restore.sh` (DRY-RUN bawaan, `--yes` setelah izin)
