#!/usr/bin/env bash
# Cadangan database PostgreSQL (pg_dump -Fc), diverifikasi, dengan masa simpan. Bawaannya DRY-RUN.
#
# Pemakaian:
#   backup.sh --env-file <berkas .env izin 600> --dir <folder> [--name db] [--keep-days 30] [--yes]
# DATABASE_URL dibaca dari berkas env, dipecah menjadi PGHOST/PGPORT/PGUSER/PGDATABASE dan sandi masuk
# berkas PGPASSFILE sementara izin 600 (dihapus saat selesai). Tidak lewat argumen, tidak dicetak.
# Kait salinan di luar server: NINI_BACKUP_HOOK=<program> dipanggil dengan satu argumen, jalur berkas cadangan
# (contoh isi kait: rclone copyto ke penyimpanan terpisah). Keluar 0 sukses, 1 gagal (tidak ada cadangan baru),
# 2 cadangan lokal OK tetapi kait luar server gagal (pemanggil boleh lanjut dengan peringatan keras).
# Berkas lama dihapus hanya setelah cadangan baru selesai dan lolos pg_restore --list.
set -euo pipefail
set +x
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
. "$HERE/common.sh"

ENVF="" DIR="" NAME="db" KEEP=30 YES=0 DRY=0
while [ $# -gt 0 ]; do
  case "$1" in
    --env-file) [ $# -ge 2 ] || die "--env-file butuh jalur"; ENVF="$2"; shift ;;
    --dir) [ $# -ge 2 ] || die "--dir butuh folder"; DIR="$2"; shift ;;
    --name) [ $# -ge 2 ] || die "--name butuh nama"; NAME="$2"; shift ;;
    --keep-days) [ $# -ge 2 ] || die "--keep-days butuh angka"; KEEP="$2"; shift ;;
    --yes) YES=1 ;;
    --dry-run) DRY=1 ;;
    -h|--help) sed -n '2,12p' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) die "argumen tidak dikenal: $1" ;;
  esac
  shift
done
[ -n "$ENVF" ] && [ -n "$DIR" ] || die "pakai: backup.sh --env-file <.env> --dir <folder> [--yes]"
case "$KEEP" in ''|*[!0-9]*) die "--keep-days harus angka" ;; esac
case "$NAME" in ''|*[!A-Za-z0-9_-]*) die "--name hanya huruf, angka, - dan _" ;; esac
[ "$DRY" -eq 0 ] || [ "$YES" -eq 0 ] || die "--dry-run dan --yes saling bertentangan."
require_private_file "$ENVF"
PART=""
trap 'cleanup_pg; [ -n "$PART" ] && rm -f "$PART"' EXIT
db_export_env "$ENVF"

TS="$(date +%Y%m%d-%H%M%S)"
FINAL="$DIR/$NAME-$TS.dump"
say "Rencana cadangan"
say "  tujuan   : $FINAL (izin 600, format custom pg_dump -Fc)"
say "  verifikasi: pg_restore --list"
say "  database : $PG_DESC"
say "  retensi  : hapus $NAME-*.dump yang lebih tua dari $KEEP hari, hanya setelah yang baru terverifikasi"
say "  luar server: ${NINI_BACKUP_HOOK:-belum ada kait (atur NINI_BACKUP_HOOK)}"
if [ "$YES" -ne 1 ]; then
  say "DRY-RUN: tidak ada yang dibuat. Tambah --yes untuk menjalankan."
  exit 0
fi

umask 077
mkdir -p "$DIR"
PART="$DIR/.$NAME-$TS.partial"
if ! pg_dump -Fc -f "$PART"; then
  die "pg_dump gagal. Cadangan lama tidak disentuh."
fi
if ! pg_restore --list "$PART" >/dev/null 2>&1; then
  die "cadangan tidak lolos pg_restore --list. Cadangan lama tidak disentuh."
fi
mv "$PART" "$FINAL"
say "Cadangan jadi dan terverifikasi: $FINAL"

find "$DIR" -maxdepth 1 -type f -name "$NAME-*.dump" -mtime +"$KEEP" ! -name "$(basename "$FINAL")" -exec rm -f {} + 
say "Retensi $KEEP hari diterapkan."

if [ -n "${NINI_BACKUP_HOOK:-}" ]; then
  if "$NINI_BACKUP_HOOK" "$FINAL"; then
    say "Salinan di luar server selesai."
  else
    printf 'PERINGATAN: kait salinan di luar server GAGAL. Cadangan lokal aman, salinan luar belum ada.\n' >&2
    exit 2
  fi
else
  say "Catatan: belum ada salinan di luar server. Atur NINI_BACKUP_HOOK."
fi
