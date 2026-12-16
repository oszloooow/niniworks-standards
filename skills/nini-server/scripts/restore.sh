#!/usr/bin/env bash
# Pulihkan database dari cadangan pg_dump -Fc. Bawaannya DRY-RUN.
#
# Pemakaian:
#   restore.sh --env-file <.env izin 600> --file <cadangan.dump> --dir <folder snapshot> [--yes]
# Urutan: verifikasi berkas, snapshot kondisi sekarang (pre-restore-*.dump), baru memulihkan.
# Bila snapshot gagal, restore dibatalkan. Memulihkan menimpa data hidup: minta izin eksplisit pemilik.
# Untuk uji restore, arahkan --env-file ke database sementara, bukan produksi.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
say() { printf '%s\n' "$*"; }
die() { printf 'GAGAL: %s\n' "$*" >&2; exit 1; }

ENVF="" FILE="" DIR="" YES=0
while [ $# -gt 0 ]; do
  case "$1" in
    --env-file) [ $# -ge 2 ] || die "--env-file butuh jalur"; ENVF="$2"; shift ;;
    --file) [ $# -ge 2 ] || die "--file butuh jalur"; FILE="$2"; shift ;;
    --dir) [ $# -ge 2 ] || die "--dir butuh folder"; DIR="$2"; shift ;;
    --yes) YES=1 ;;
    -h|--help) sed -n '2,8p' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) die "argumen tidak dikenal: $1" ;;
  esac
  shift
done
[ -n "$ENVF" ] && [ -n "$FILE" ] && [ -n "$DIR" ] || die "pakai: restore.sh --env-file <.env> --file <dump> --dir <folder> [--yes]"
BACKUP="${NINI_BACKUP_SCRIPT:-$HERE/backup.sh}"
[ -f "$ENVF" ] || die "berkas env tidak ada: $ENVF"
MODE="$(stat -c %a "$ENVF" 2>/dev/null || stat -f %Lp "$ENVF")"
{ [ "$MODE" = "600" ] || [ "$MODE" = "400" ]; } || die "izin $ENVF adalah $MODE, harus 600 (chmod 600)."
[ -f "$FILE" ] || die "berkas cadangan tidak ada: $FILE"
pg_restore --list "$FILE" >/dev/null 2>&1 || die "berkas cadangan rusak atau bukan format custom: $FILE"
URL="$(grep -m1 '^DATABASE_URL=' "$ENVF" | cut -d= -f2- || true)"
URL="${URL%\"}"; URL="${URL#\"}"
[ -n "$URL" ] || die "DATABASE_URL tidak ada di $ENVF"

say "Rencana restore"
say "  sumber    : $FILE (terverifikasi)"
say "  target    : database di DATABASE_URL pada $ENVF (data sekarang akan TERTIMPA)"
say "  langkah   : 1) snapshot kondisi sekarang ke $DIR/pre-restore-*.dump  2) pg_restore --clean --if-exists"
say "  jalan kembali: restore.sh --file <snapshot pre-restore> dengan opsi yang sama"
if [ "$YES" -ne 1 ]; then
  say "DRY-RUN: tidak ada yang diubah. Tambah --yes untuk menjalankan."
  exit 0
fi
printf 'Ini menimpa data hidup. Ketik "restore" lalu Enter untuk melanjutkan: '
ans=""; read -r ans || true; printf '\n'
[ "$ans" = "restore" ] || die "tidak dikonfirmasi, tidak ada yang diubah."

bash "$BACKUP" --env-file "$ENVF" --dir "$DIR" --name pre-restore --yes || die "snapshot kondisi sekarang gagal, restore dibatalkan."
SNAP="$(ls -t "$DIR"/pre-restore-*.dump 2>/dev/null | head -1 || true)"
say "Snapshot kondisi sebelum restore: $SNAP"
say "Kembali ke kondisi itu bila perlu: restore.sh --env-file '$ENVF' --file '$SNAP' --dir '$DIR' --yes"

pg_restore --clean --if-exists --no-owner "$FILE" | PGDATABASE="$URL" psql -q -v ON_ERROR_STOP=1
say "Restore selesai. Cek /api/health dan satu layar utama."
