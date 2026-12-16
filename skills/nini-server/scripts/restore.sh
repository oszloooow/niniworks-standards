#!/usr/bin/env bash
# Pulihkan database dari cadangan pg_dump -Fc. Bawaannya DRY-RUN.
#
# Pemakaian:
#   restore.sh --env-file <.env izin 600> --file <cadangan.dump> --dir <folder snapshot> [--yes]
# Urutan: verifikasi berkas, snapshot kondisi sekarang (pre-restore-*.dump), baru memulihkan.
# Memulihkan dalam satu transaksi (psql -1, ON_ERROR_STOP): gagal di tengah berarti tidak ada yang berubah.
# Bila snapshot gagal (keluar 1), restore dibatalkan. Memulihkan menimpa data hidup: minta izin eksplisit pemilik.
# Untuk uji restore, arahkan --env-file ke database sementara, bukan produksi.
set -euo pipefail
set +x
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
. "$HERE/common.sh"

ENVF="" FILE="" DIR="" YES=0 DRY=0
while [ $# -gt 0 ]; do
  case "$1" in
    --env-file) [ $# -ge 2 ] || die "--env-file butuh jalur"; ENVF="$2"; shift ;;
    --file) [ $# -ge 2 ] || die "--file butuh jalur"; FILE="$2"; shift ;;
    --dir) [ $# -ge 2 ] || die "--dir butuh folder"; DIR="$2"; shift ;;
    --yes) YES=1 ;;
    --dry-run) DRY=1 ;;
    -h|--help) sed -n '2,8p' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) die "argumen tidak dikenal: $1" ;;
  esac
  shift
done
[ -n "$ENVF" ] && [ -n "$FILE" ] && [ -n "$DIR" ] || die "pakai: restore.sh --env-file <.env> --file <dump> --dir <folder> [--yes]"
BACKUP="${NINI_BACKUP_SCRIPT:-$HERE/backup.sh}"
[ "$DRY" -eq 0 ] || [ "$YES" -eq 0 ] || die "--dry-run dan --yes saling bertentangan."
require_private_file "$ENVF"
[ -f "$FILE" ] || die "berkas cadangan tidak ada: $FILE"
pg_restore --list "$FILE" >/dev/null 2>&1 || die "berkas cadangan rusak atau bukan format custom: $FILE"
trap 'release_lock; cleanup_pg' EXIT
db_export_env "$ENVF"

say "Rencana restore"
say "  sumber    : $FILE (terverifikasi)"
say "  target    : $PG_DESC (data sekarang akan TERTIMPA)"
say "  langkah   : 1) snapshot kondisi sekarang ke $DIR/pre-restore-*.dump  2) pg_restore --clean --if-exists"
say "  jalan kembali: restore.sh --file <snapshot pre-restore> dengan opsi yang sama"
if [ "$YES" -ne 1 ]; then
  say "DRY-RUN: tidak ada yang diubah. Tambah --yes untuk menjalankan."
  exit 0
fi
printf 'Ini menimpa data hidup. Ketik "restore" lalu Enter untuk melanjutkan: '
ans=""; read -r ans || true; printf '\n'
[ "$ans" = "restore" ] || die "tidak dikonfirmasi, tidak ada yang diubah."

acquire_lock "$(dirname "$ENVF")/.nini.lock"
rc=0
bash "$BACKUP" --env-file "$ENVF" --dir "$DIR" --name pre-restore --yes || rc=$?
case "$rc" in
  0) ;;
  2) warn "snapshot lokal jadi, tetapi salinan di LUAR SERVER gagal; restore dilanjutkan." ;;
  *) die "snapshot kondisi sekarang gagal, restore dibatalkan." ;;
esac
SNAP="$(ls -t "$DIR"/pre-restore-*.dump 2>/dev/null | head -1 || true)"
say "Snapshot kondisi sebelum restore: $SNAP"
say "Kembali ke kondisi itu bila perlu: restore.sh --env-file '$ENVF' --file '$SNAP' --dir '$DIR' --yes"

pg_restore --clean --if-exists --no-owner "$FILE" | psql -q -1 -v ON_ERROR_STOP=1
say "Restore selesai. Cek /api/health dan satu layar utama."
