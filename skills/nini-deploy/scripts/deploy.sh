#!/usr/bin/env bash
# Deploy satu aplikasi Niniworks per rilis. Bawaannya DRY-RUN: hanya mencetak rencana.
#
# Pemakaian:
#   deploy.sh <app-dir> [--source <repo>] [--yes] [--allow-main] [--allow-dirty]
#             [--approve-destructive-migration]
#
# Tata letak <app-dir>:  releases/<rilis>/  current -> releases/<rilis>  shared/.env (izin 600)  backups/
# Lingkungan opsional: PM2_APP, HEALTH_URL, HEALTH_RETRIES, HEALTH_DELAY, HEALTH_TIMEOUT, NINI_BACKUP_SCRIPT.
# Skrip ini tidak memakai sudo, tidak push, tidak mencetak rahasia.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

APP="" SRC="." YES=0 ALLOW_MAIN=0 ALLOW_DIRTY=0 APPROVE_DESTRUCTIVE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --source) [ $# -ge 2 ] || die "--source butuh folder"; SRC="$2"; shift ;;
    --yes) YES=1 ;;
    --allow-main) ALLOW_MAIN=1 ;;
    --allow-dirty) ALLOW_DIRTY=1 ;;
    --approve-destructive-migration) APPROVE_DESTRUCTIVE=1 ;;
    -h|--help) sed -n '2,10p' "${BASH_SOURCE[0]}"; exit 0 ;;
    -*) die "opsi tidak dikenal: $1" ;;
    *) [ -z "$APP" ] || die "terlalu banyak argumen"; APP="$1" ;;
  esac
  shift
done
[ -n "$APP" ] || die "pakai: deploy.sh <app-dir> [--yes]"
[ -d "$APP" ] || die "folder aplikasi tidak ada: $APP"
APP="$(cd "$APP" && pwd)"
ENVF="$APP/shared/.env"
BACKUP="${NINI_BACKUP_SCRIPT:-$HERE/../../nini-server/scripts/backup.sh}"
PM2_APP="${PM2_APP:-$(basename "$APP")}"

# --- pemeriksaan awal (hanya membaca) ---
require_private_file "$ENVF"
git -C "$SRC" rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "$SRC bukan repo git"
BRANCH="$(git -C "$SRC" rev-parse --abbrev-ref HEAD)"
SHA="$(git -C "$SRC" rev-parse --short HEAD)"
DIRTY="$(git -C "$SRC" status --porcelain)"
if [ "$BRANCH" = "main" ] || [ "$BRANCH" = "master" ]; then
  [ "$ALLOW_MAIN" -eq 1 ] || die "branch $BRANCH ditolak. Deploy dari branch kerja yang sudah ditinjau, atau tambah --allow-main bila pemilik memintanya."
  warn "men-deploy dari branch $BRANCH atas permintaan --allow-main."
fi
if [ -n "$DIRTY" ]; then
  [ "$ALLOW_DIRTY" -eq 1 ] || die "pohon kerja kotor. Commit atau simpan perubahan dulu, atau tambah --allow-dirty."
  warn "pohon kerja kotor; hanya commit $SHA yang dipasang, perubahan yang belum di-commit tidak ikut."
fi
if [ -d "$SRC/drizzle" ] && grep -rqiE '\b(DROP[[:space:]]+(TABLE|COLUMN|SCHEMA)|TRUNCATE|DELETE[[:space:]]+FROM)\b' "$SRC/drizzle" 2>/dev/null; then
  [ "$APPROVE_DESTRUCTIVE" -eq 1 ] || die "ada migrasi yang menghapus data (DROP/TRUNCATE/DELETE). Butuh persetujuan terpisah dari pemilik, lalu tambah --approve-destructive-migration."
  warn "migrasi yang menghapus data disetujui lewat --approve-destructive-migration."
fi

PREV=""
[ -L "$APP/current" ] && PREV="$(readlink "$APP/current")"
RELNAME="$(date +%Y%m%d%H%M%S)-$SHA"
REL="$APP/releases/$RELNAME"
PORT="$(env_get "$ENVF" PORT)"; PORT="${PORT:-3000}"
HURL="${HEALTH_URL:-http://127.0.0.1:$PORT/api/health}"

say "Rencana deploy"
say "  aplikasi : $APP (pm2: $PM2_APP)"
say "  sumber   : $BRANCH @ $SHA"
say "  rilis    : $RELNAME (rilis sebelumnya: ${PREV:-tidak ada})"
say "  urutan   : salin kode, npm ci, build, cadangan DB, migrasi, ganti symlink current, pm2 reload, cek $HURL"
say "  gagal    : symlink dikembalikan otomatis ke rilis sebelumnya; DB dipulihkan manual dari cadangan"
say "  simpan   : 3 rilis terbaru"
if [ "$YES" -ne 1 ]; then
  say ""
  say "DRY-RUN: tidak ada yang diubah. Jalankan ulang dengan --yes untuk benar-benar deploy."
  exit 0
fi

say ""
say "Ini akan mengubah server produksi (kode, database, proses)."
confirm_word "deploy"

# --- eksekusi ---
mkdir -p "$APP/releases" "$APP/backups"
mkdir "$REL"
git -C "$SRC" archive HEAD | tar -x -C "$REL"
ln -s "$ENVF" "$REL/.env"
say "[1/6] build"
(cd "$REL" && npm ci && npm run build) || die "build gagal. Rilis $RELNAME dibiarkan untuk diperiksa; current tidak berubah."

say "[2/6] cadangan database sebelum migrasi"
bash "$BACKUP" --env-file "$ENVF" --dir "$APP/backups" --name pre-deploy --yes || die "cadangan gagal, berhenti sebelum migrasi. current tidak berubah."
LATEST="$(ls -t "$APP/backups"/pre-deploy-*.dump 2>/dev/null | head -1 || true)"
say "  cadangan: $LATEST"
say "  restore : bash $HERE/../../nini-server/scripts/restore.sh --env-file '$ENVF' --file '$LATEST' --dir '$APP/backups'"

say "[3/6] migrasi"
if ! (cd "$REL" && DATABASE_URL="$(env_get "$ENVF" DATABASE_URL)" npm run db:migrate); then
  say "Migrasi gagal. current tidak berubah. Bila migrasi sempat berjalan sebagian, pulihkan dari cadangan di atas (butuh izin eksplisit)."
  exit 1
fi

say "[4/6] ganti symlink current"
swap_link "$APP" "releases/$RELNAME"
say "[5/6] pm2 reload"
pm2_reload "$APP" "$PM2_APP"
say "[6/6] cek kesehatan"
if health_check "$HURL"; then
  say "Health sehat. Deploy selesai: $RELNAME"
else
  say "Health GAGAL. Mengembalikan symlink ke rilis sebelumnya (rollback otomatis)."
  if [ -n "$PREV" ]; then
    swap_link "$APP" "$PREV"
    pm2_reload "$APP" "$PM2_APP" || true
    say "current kembali ke $PREV."
  else
    say "Tidak ada rilis sebelumnya untuk dikembalikan."
  fi
  say "Migrasi sudah berjalan; bila skema baru tidak cocok dengan versi lama, pulihkan DB dari $LATEST lewat restore.sh (butuh izin eksplisit)."
  exit 1
fi

# --- rapikan: simpan 3 rilis terbaru, plus current dan sebelumnya ---
CUR="$(basename "$(readlink "$APP/current")")"
PRVN="$(basename "${PREV:-none}")"
n=0
for r in $(ls -1 "$APP/releases" | sort -r); do
  n=$((n+1))
  [ "$n" -le 3 ] && continue
  [ "$r" = "$CUR" ] || [ "$r" = "$PRVN" ] && continue
  [ -n "$r" ] && rm -rf "${APP:?}/releases/${r:?}"
done
exit 0
