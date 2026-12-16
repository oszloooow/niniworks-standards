#!/usr/bin/env bash
# Kembalikan symlink current ke rilis sebelumnya. Bawaannya DRY-RUN.
#
# Pemakaian: rollback.sh <app-dir> [--to <nama-rilis>] [--yes]
# Tidak menyentuh database. Skrip ini tidak memakai sudo dan tidak mencetak rahasia.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

APP="" TO="" YES=0
while [ $# -gt 0 ]; do
  case "$1" in
    --to) [ $# -ge 2 ] || die "--to butuh nama rilis"; TO="$2"; shift ;;
    --yes) YES=1 ;;
    -h|--help) sed -n '2,6p' "${BASH_SOURCE[0]}"; exit 0 ;;
    -*) die "opsi tidak dikenal: $1" ;;
    *) [ -z "$APP" ] || die "terlalu banyak argumen"; APP="$1" ;;
  esac
  shift
done
[ -n "$APP" ] || die "pakai: rollback.sh <app-dir> [--to rilis] [--yes]"
[ -d "$APP" ] || die "folder aplikasi tidak ada: $APP"
APP="$(cd "$APP" && pwd)"
ENVF="$APP/shared/.env"
PM2_APP="${PM2_APP:-$(basename "$APP")}"
[ -L "$APP/current" ] || die "tidak ada symlink current di $APP"
CUR="$(basename "$(readlink "$APP/current")")"

if [ -z "$TO" ]; then
  for r in $(ls -1 "$APP/releases" | sort -r); do
    if [ "$r" \< "$CUR" ]; then TO="$r"; break; fi
  done
fi
[ -n "$TO" ] || die "tidak ada rilis sebelumnya untuk dikembalikan."
case "$TO" in */*|..*) die "nama rilis tidak valid: $TO" ;; esac
[ -d "$APP/releases/$TO" ] || die "rilis tidak ada: $TO"
[ "$TO" != "$CUR" ] || die "rilis tujuan sama dengan yang sedang jalan."

PORT="$(env_get "$ENVF" PORT 2>/dev/null || true)"; PORT="${PORT:-3000}"
HURL="${HEALTH_URL:-http://127.0.0.1:$PORT/api/health}"

say "Rencana rollback"
say "  aplikasi : $APP (pm2: $PM2_APP)"
say "  dari     : $CUR"
say "  ke       : $TO"
say "  langkah  : ganti symlink current, pm2 reload, cek $HURL"
say "  database : TIDAK diubah. Bila ada migrasi merusak sejak rilis itu, pulihkan dari cadangan lewat restore.sh (butuh izin eksplisit)."
if [ "$YES" -ne 1 ]; then
  say ""
  say "DRY-RUN: tidak ada yang diubah. Jalankan ulang dengan --yes untuk benar-benar rollback."
  exit 0
fi
confirm_word "rollback"

swap_link "$APP" "releases/$TO"
pm2_reload "$APP" "$PM2_APP"
if health_check "$HURL"; then
  say "Rollback selesai: current sekarang $TO. Catat penyebab dan beri tahu pemilik."
else
  say "Health GAGAL setelah rollback ke $TO. Periksa log (pm2 logs) dan beri tahu pemilik; coba rilis yang lebih lama dengan --to."
  exit 1
fi
