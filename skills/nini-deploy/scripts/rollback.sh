#!/usr/bin/env bash
# Kembalikan symlink current ke rilis terakhir yang sehat. Bawaannya DRY-RUN.
#
# Pemakaian: rollback.sh <app-dir> [--to <nama-rilis>] [--yes] [--dry-run]
# Tujuan bawaan: rilis .last-good (dicatat deploy setelah health lolos), atau rilis layak terbaru
# yang lebih tua dari current. Rilis bertanda .failed, .rolled-back (pernah ditinggalkan lewat rollback),
# .rollback-failed (pernah gagal sebagai tujuan rollback), atau tanpa build .next tidak dipilih otomatis
# (.rolled-back dan .rollback-failed masih boleh lewat --to; .failed tidak).
# Tidak menyentuh database. Tidak memakai sudo, tidak mencetak rahasia, tracing dimatikan.
set -euo pipefail
set +x
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

APP="" TO="" TO_SET=0 YES=0 DRY=0
while [ $# -gt 0 ]; do
  case "$1" in
    --to) [ $# -ge 2 ] || die "--to butuh nama rilis"; TO="$2"; TO_SET=1; shift ;;
    --yes) YES=1 ;;
    --dry-run) DRY=1 ;;
    -h|--help) sed -n '2,8p' "${BASH_SOURCE[0]}"; exit 0 ;;
    -*) die "opsi tidak dikenal: $1" ;;
    *) [ -z "$APP" ] || die "terlalu banyak argumen"; APP="$1" ;;
  esac
  shift
done
[ -n "$APP" ] || die "pakai: rollback.sh <app-dir> [--to rilis] [--yes]"
[ "$DRY" -eq 0 ] || [ "$YES" -eq 0 ] || die "--dry-run dan --yes saling bertentangan."
[ -d "$APP" ] || die "folder aplikasi tidak ada: $APP"
APP="$(cd "$APP" && pwd)"
ENVF="$APP/shared/.env"
PM2_APP="${PM2_APP:-$(basename "$APP")}"
trap 'release_lock' EXIT
check_app_name "$APP" "$PM2_APP"
[ -L "$APP/current" ] || die "tidak ada symlink current di $APP"
CUR="$(basename "$(readlink "$APP/current")")"

if [ "$TO_SET" -eq 1 ]; then
  if [ -z "$TO" ] || [ "$TO" = "." ] || [ "$TO" = ".." ] || ! [[ "$TO" =~ ^[A-Za-z0-9._-]+$ ]]; then
    die "nama rilis tidak valid: '$TO' (hanya huruf, angka, titik, garis bawah, tanda hubung)."
  fi
  [ -d "$APP/releases/$TO" ] || die "rilis tidak ada: $TO"
  [ -d "$APP/releases/$TO/.next" ] || die "rilis $TO tidak punya build .next, tidak bisa dijalankan."
  [ ! -e "$APP/releases/$TO/.failed" ] || die "rilis $TO bertanda .failed (deploy sebelumnya gagal), tidak dipilih."
else
  TO="$(pick_rollback_target "$APP" "$CUR")" || die "tidak ada rilis sehat sebelumnya untuk dikembalikan."
fi
[ "$TO" != "$CUR" ] || die "rilis tujuan sama dengan yang sedang jalan."

PORT="$(env_get "$ENVF" PORT 2>/dev/null || true)"
[ -n "$PORT" ] || die "PORT tidak ada di $ENVF."
check_health_url_port "${HEALTH_URL:-}" "$PORT"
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
acquire_lock "$APP/shared/.nini.lock"

# Penanda: rilis yang ditinggalkan diberi .rolled-back (tidak dipilih otomatis lagi, --to tetap boleh);
# tujuan yang gagal (pm2 atau health) diberi .rollback-failed agar rollback berikutnya tidak memilihnya
# otomatis. Bukan .failed (itu khusus deploy gagal): penyebabnya bisa di luar rilis, jadi --to tetap boleh.
mark_failed() { touch "$APP/releases/$TO/.rollback-failed" 2>/dev/null || true; }
mark_ok() { rm -f "$APP/releases/$TO/.rolled-back" "$APP/releases/$TO/.rollback-failed"; write_last_good "$APP" "$TO"; }
# Sinyal (SSH putus, pipa keluaran putus, Ctrl-C, kill) setelah symlink diganti: rollback tetap diselesaikan (pm2 reload, health)
# dan hasilnya dicatat, supaya tidak tertinggal rilis yang belum diperiksa tanpa penanda.
SWAPPED=0
on_signal() {
  local sig="$1" code="$2"
  trap '' HUP INT TERM PIPE
  set +e
  case "$sig" in HUP|PIPE) exec >>"$APP/shared/deploy-recover.log" 2>&1 ;; esac
  if [ "$SWAPPED" -eq 1 ]; then
    say "$(date '+%Y-%m-%d %H:%M:%S') rollback ke $TO dihentikan sinyal $sig setelah symlink diganti; pm2 reload dan health tetap diperiksa."
    if pm2_reload "$APP" "$PM2_APP" && health_check "$HURL"; then
      mark_ok; say "Rollback ke $TO sehat dan dicatat sebagai last-good."
    else
      mark_failed; say "Rollback ke $TO TIDAK sehat dan ditandai .rollback-failed. Periksa pm2 logs dan beri tahu pemilik."
    fi
  fi
  exit "$code"
}
trap 'on_signal HUP 129' HUP
trap 'on_signal INT 130' INT
trap 'on_signal TERM 143' TERM
trap 'on_signal PIPE 141' PIPE

[ -d "$APP/releases/$CUR" ] && touch "$APP/releases/$CUR/.rolled-back"
SWAPPED=1
swap_link "$APP" "releases/$TO"
if ! pm2_reload "$APP" "$PM2_APP"; then
  mark_failed
  say "pm2 reload GAGAL setelah rollback ke $TO (ditandai .rollback-failed). Periksa pm2 logs dan beri tahu pemilik."
  exit 1
fi
if health_check "$HURL"; then
  mark_ok
  say "Rollback selesai: current sekarang $TO. Catat penyebab dan beri tahu pemilik."
else
  mark_failed
  say "Health GAGAL setelah rollback ke $TO (ditandai .rollback-failed). Periksa log (pm2 logs) dan beri tahu pemilik; jalankan rollback lagi untuk rilis yang lebih lama, atau pilih dengan --to."
  exit 1
fi
