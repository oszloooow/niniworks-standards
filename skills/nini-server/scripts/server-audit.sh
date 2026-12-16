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
if have pm2; then pm2 status 2>&1 | sed 's/^/  /' || true; else skip "pm2 tidak ada"; fi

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

head1 "Sertifikat"
CERT="${AUDIT_CERT:-}"
if [ -z "$CERT" ]; then
  for c in /etc/letsencrypt/live/*/fullchain.pem /etc/ssl/cloudflare/*.pem; do
    [ -f "$c" ] && { CERT="$c"; break; }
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
