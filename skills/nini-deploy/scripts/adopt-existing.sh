#!/usr/bin/env bash
# Adopsi folder aplikasi lama (datar) ke tata letak standar <app-dir>/{releases,shared/storage,backups,current}
# tanpa menghapus atau mengubah folder lama, dan tanpa menghilangkan .env, SQLite .db, atau unggahan.
# Bawaannya DRY-RUN.
#
# Pemakaian: adopt-existing.sh <folder-lama> --to <app-dir> [--yes] [--dry-run]
set -euo pipefail
set +x
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

LEGACY="" APP="" YES=0 DRY=0
while [ $# -gt 0 ]; do
  case "$1" in
    --to) [ $# -ge 2 ] || die "--to butuh folder tujuan"; APP="$2"; shift ;;
    --yes) YES=1 ;;
    --dry-run) DRY=1 ;;
    -h|--help) sed -n '2,6p' "${BASH_SOURCE[0]}"; exit 0 ;;
    -*) die "opsi tidak dikenal: $1" ;;
    *) [ -z "$LEGACY" ] || die "terlalu banyak argumen"; LEGACY="$1" ;;
  esac
  shift
done

[ -n "$LEGACY" ] && [ -n "$APP" ] || die "pakai: adopt-existing.sh <folder-lama> --to <app-dir> [--yes]"
[ "$DRY" -eq 0 ] || [ "$YES" -eq 0 ] || die "--dry-run dan --yes saling bertentangan."
[ -d "$LEGACY" ] || die "folder lama tidak ada: $LEGACY"
LEGACY_ABS="$(cd "$LEGACY" && pwd -P)"
mkdir -p "$(dirname "$APP")"
APP_PARENT="$(cd "$(dirname "$APP")" && pwd -P)"
APP_ABS="$APP_PARENT/$(basename "$APP")"
if [ -d "$APP" ]; then APP_ABS="$(cd "$APP" && pwd -P)"; fi

case "$APP_ABS/" in
  "$LEGACY_ABS/"*) die "folder tujuan tidak boleh sama dengan atau berada di dalam folder lama." ;;
esac
case "$LEGACY_ABS/" in
  "$APP_ABS/"*) die "folder lama tidak boleh berada di dalam folder tujuan." ;;
esac
if [ -e "$APP_ABS/current" ] || [ -L "$APP_ABS/current" ]; then
  die "$APP_ABS/current sudah ada. Tidak menimpa aplikasi yang sudah berjalan."
fi
if [ -e "$APP_ABS/shared/.env" ]; then
  die "$APP_ABS/shared/.env sudah ada. Tidak menimpa berkas env yang sudah ada."
fi

ENV_SRC=""
ENV_NAME=""
for cand in .env.production .env .env.local; do
  if [ -f "$LEGACY_ABS/$cand" ]; then
    ENV_SRC="$LEGACY_ABS/$cand"
    ENV_NAME="$cand"
    break
  fi
done
[ -n "$ENV_SRC" ] || die "tidak ada berkas .env.production, .env, atau .env.local di $LEGACY_ABS."

DATA_DIRS=()
for d in storage uploads public/uploads data; do
  [ -d "$LEGACY_ABS/$d" ] && DATA_DIRS+=("$d")
done

RELNAME="$(date +%Y%m%d%H%M%S)-adopted"
REL="$APP_ABS/releases/$RELNAME"

say "Rencana adopsi aplikasi lama"
say "  asal    : $LEGACY_ABS (TIDAK diubah atau dihapus)"
say "  tujuan  : $APP_ABS (rilis: $RELNAME)"
say "  env     : salin $ENV_NAME ke shared/.env (izin 600, isi tidak dicetak)"
if [ "${#DATA_DIRS[@]}" -gt 0 ]; then
  say "  data    : salin ke shared/storage dan tautkan balik: ${DATA_DIRS[*]}"
else
  say "  data    : tidak ada folder storage/uploads/public\/uploads/data (buat shared/storage kosong)"
fi
say "  langkah : salin berkas ke releases/$RELNAME, tautkan .env & storage, arahkan symlink current"
if [ "$YES" -ne 1 ]; then
  say ""
  say "DRY-RUN: tidak ada yang diubah. Jalankan ulang dengan --yes untuk benar-benar mengadopsi."
  exit 0
fi

confirm_word "adopt"
mkdir -p "$APP_ABS/releases" "$APP_ABS/shared/storage" "$APP_ABS/backups"
chmod 700 "$APP_ABS/shared/storage"
cp "$ENV_SRC" "$APP_ABS/shared/.env"
chmod 600 "$APP_ABS/shared/.env"

for d in "${DATA_DIRS[@]}"; do
  if [ "$d" = "storage" ]; then
    if [ -n "$(ls -A "$LEGACY_ABS/storage" 2>/dev/null)" ]; then
      cp -Rp "$LEGACY_ABS/storage/." "$APP_ABS/shared/storage/"
    fi
  else
    mkdir -p "$APP_ABS/shared/storage/$(dirname "$d")"
    rm -rf "$APP_ABS/shared/storage/$d"
    cp -Rp "$LEGACY_ABS/$d" "$APP_ABS/shared/storage/$d"
  fi
done

mkdir -p "$REL"
tar -C "$LEGACY_ABS" --exclude='.git' --exclude='.env' --exclude='.env.*' --exclude='./storage' -cf - . | tar -C "$REL" -xf -
ln -s "$APP_ABS/shared/.env" "$REL/.env"
rm -rf "$REL/storage"
ln -s "$APP_ABS/shared/storage" "$REL/storage"

for d in "${DATA_DIRS[@]}"; do
  [ "$d" = "storage" ] && continue
  rm -rf "$REL/$d"
  mkdir -p "$(dirname "$REL/$d")"
  ln -s "$APP_ABS/shared/storage/$d" "$REL/$d"
done

swap_link "$APP_ABS" "releases/$RELNAME"
if [ -d "$REL/.next" ]; then
  write_last_good "$APP_ABS" "$RELNAME"
fi
say "Adopsi selesai: $APP_ABS/current -> releases/$RELNAME"
say "Folder lama tetap utuh di $LEGACY_ABS. Periksa pm2, Nginx, dan /api/health sebelum menghapus folder lama secara manual."
