#!/usr/bin/env bash
# Audit server, HANYA MEMBACA. Tidak mengubah apa pun, tidak memakai sudo, tidak mencetak isi rahasia.
#
# Pemakaian: server-audit.sh
# Lingkungan opsional: AUDIT_AUTH_LOG (default /var/log/auth.log), AUDIT_CERT (jalur sertifikat PEM).
# Perintah yang butuh root dilewati dengan catatan; jalankan skrip ini sebagai root sendiri bila perlu
# (misalnya lewat sudo oleh pemilik), skripnya sendiri tidak pernah menaikkan hak.
set -euo pipefail

say() { printf '%s\n' "$*"; }
head1() { printf '\n== %s ==\n' "$1"; }
have() { command -v "$1" >/dev/null 2>&1; }
skip() { say "  (dilewati: $1)"; }

say "Audit server (hanya baca) $(date '+%Y-%m-%d %H:%M')"

head1 "Disk"
df -h / 2>/dev/null | sed 's/^/  /' || skip "df tidak tersedia"
USE="$(df -P / 2>/dev/null | awk 'NR==2{gsub("%","",$5); print $5}' || true)"
if [ -n "${USE:-}" ] && [ "$USE" -ge 85 ] 2>/dev/null; then say "  PERHATIAN: disk terpakai ${USE}%"; fi

head1 "Memori"
if have free; then free -h | sed 's/^/  /'; else skip "free tidak tersedia"; fi

head1 "PM2"
PM2_HOME_DIR="${PM2_HOME:-${HOME:-}/.pm2}"
if [ "$(id -u)" = "0" ]; then
  say "  PERHATIAN: dijalankan sebagai root; daftar PM2 per pengguna, jadi yang tampil milik root, bukan pengguna aplikasi."
fi
PM2_PID="$(cat "$PM2_HOME_DIR/pm2.pid" 2>/dev/null || true)"
if have pm2 && [ -e "$PM2_HOME_DIR/rpc.sock" ] && [ -n "$PM2_PID" ] && kill -0 "$PM2_PID" 2>/dev/null; then
  pm2 status 2>&1 | sed 's/^/  /' || true
else
  say "  daemon tidak aktif untuk pengguna ini (pid di pm2.pid mati atau rpc.sock basi; audit tidak menjalankannya karena pm2 ls akan memulai daemon)."
fi

head1 "Nginx"
if have nginx; then
  if nginx -t >/dev/null 2>&1; then say "  nginx -t: sintaks OK"; else say "  nginx -t: GAGAL atau butuh root"; fi
else skip "nginx tidak ada"; fi

head1 "Port terbuka (listen)"
if have ss; then
  ss -tln 2>/dev/null | sed 's/^/  /' || true
  say "  Harapan: hanya SSH, 80, 443 ke publik; aplikasi di 127.0.0.1."
else skip "ss tidak ada"; fi

head1 "UFW"
if have ufw; then
  ufw status 2>&1 | sed 's/^/  /' || say "  butuh root untuk membaca status"
else skip "ufw tidak ada"; fi

head1 "Fail2ban"
if have fail2ban-client; then
  fail2ban-client status 2>&1 | sed 's/^/  /' || say "  butuh root untuk membaca status"
else skip "fail2ban tidak ada"; fi

head1 "Pembaruan keamanan tertunda"
if have apt; then
  N="$(apt list --upgradable 2>/dev/null | grep -ci 'security' || true)"
  say "  paket dengan pembaruan keamanan: ${N:-0}"
else skip "apt tidak ada"; fi

head1 "Cadangan"
BDIR="${AUDIT_BACKUP_DIR:-}"
if [ -n "$BDIR" ] && [ -d "$BDIR" ]; then
  if [ -n "$(find "$BDIR" -maxdepth 1 -type f -name '*.dump' -mmin -1560 2>/dev/null | head -1)" ]; then
    say "  cadangan terbaru: kurang dari 26 jam (wajar)"
  elif [ -n "$(find "$BDIR" -maxdepth 1 -type f -name '*.dump' 2>/dev/null | head -1)" ]; then
    say "  PERHATIAN: cadangan terbaru lebih dari 26 jam. Cek jadwal backup.sh."
  else
    say "  PERHATIAN: tidak ada berkas cadangan di $BDIR."
  fi
else
  skip "atur AUDIT_BACKUP_DIR ke folder cadangan"
fi

head1 "Ukuran dan rotasi log"
LDIR="${AUDIT_LOG_DIR:-$PM2_HOME_DIR/logs}"
if [ -d "$LDIR" ]; then
  KB="$(du -sk "$LDIR" 2>/dev/null | cut -f1 || true)"
  MB=$(( ${KB:-0} / 1024 ))
  say "  log di $LDIR: ${MB} MB"
  if [ "$MB" -ge "${AUDIT_LOG_WARN_MB:-500}" ]; then say "  PERHATIAN: log besar (>= ${AUDIT_LOG_WARN_MB:-500} MB); pastikan rotasi aktif."; fi
else
  skip "folder log $LDIR tidak ada"
fi
if [ -d "$PM2_HOME_DIR/modules/pm2-logrotate" ] || grep -qs 'pm2\|niniworks' /etc/logrotate.d/* 2>/dev/null; then
  say "  rotasi log: terdeteksi (pm2-logrotate atau logrotate)"
else
  say "  PERHATIAN: rotasi log tidak terdeteksi (pasang pm2-logrotate atau logrotate)."
fi

head1 "Sertifikat"
CERT="${AUDIT_CERT:-}"
if [ -z "$CERT" ]; then
  # Utamakan sertifikat situs; lewati CA origin-pull Cloudflare (itu bukan sertifikat situs).
  for g in ${AUDIT_CERT_GLOBS:-/etc/letsencrypt/live/*/fullchain.pem /etc/ssl/cloudflare/*.pem}; do
    for c in $g; do
      [ -f "$c" ] || continue
      case "$(basename "$c")" in *origin-pull*|*origin_pull*) continue ;; esac
      CERT="$c"; break 2
    done
  done
fi
if [ -n "$CERT" ] && [ -f "$CERT" ] && have openssl; then
  openssl x509 -enddate -noout -in "$CERT" 2>/dev/null | sed 's/^/  /' || true
  if openssl x509 -checkend 2592000 -noout -in "$CERT" >/dev/null 2>&1; then
    say "  berlaku lebih dari 30 hari"
  else
    say "  PERHATIAN: berlaku kurang dari 30 hari atau sudah lewat"
  fi
else
  skip "sertifikat tidak ditemukan; atur AUDIT_CERT"
fi

head1 "Login gagal (SSH)"
LOG="${AUDIT_AUTH_LOG:-/var/log/auth.log}"
if [ -r "$LOG" ]; then
  F="$(grep -c 'Failed password' "$LOG" || true)"
  say "  login gagal di $LOG: ${F:-0}"
else
  skip "log $LOG tidak terbaca"
fi

say ""
say "Selesai. Tidak ada yang diubah. Temuan yang butuh tindakan dilaporkan ke pemilik; tindakannya minta izin."
