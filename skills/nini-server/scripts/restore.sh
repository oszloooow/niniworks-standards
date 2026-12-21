#!/usr/bin/env bash
# Pulihkan database dari cadangan pg_dump -Fc. Bawaannya DRY-RUN.
#
# Pemakaian:
#   restore.sh --env-file <.env izin 600> --file <cadangan.dump> --dir <folder snapshot> [--app <app-dir>] [--yes]
# --app wajib bila --env-file tidak berada di <app-dir>/shared (misalnya uji restore ke database sementara).
# Urutan: verifikasi berkas, snapshot kondisi sekarang (pre-restore-*.dump), baru memulihkan.
# Jaminan: pg_restore --single-transaction --exit-on-error. Galat pertama menghentikan dan membatalkan seluruh
# transaksi, jadi pemulihan setengah jalan tidak meninggalkan objek yang sudah terhapus oleh --clean.
# Bukan jaminan: objek di luar dump, ekstensi/role global, dan apa pun yang dijalankan aplikasi saat restore.
# Bila snapshot gagal (keluar 1), restore dibatalkan. Memulihkan menimpa data hidup: minta izin eksplisit pemilik.
# Untuk uji restore, arahkan --env-file ke database sementara, bukan produksi.
set -euo pipefail
set +x
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
. "$HERE/common.sh"

ENVF="" FILE="" SFILE="" DIR="" APP="" YES=0 DRY=0
while [ $# -gt 0 ]; do
  case "$1" in
    --env-file) [ $# -ge 2 ] || die "--env-file butuh jalur"; ENVF="$2"; shift ;;
    --file) [ $# -ge 2 ] || die "--file butuh jalur"; FILE="$2"; shift ;;
    --storage-file) [ $# -ge 2 ] || die "--storage-file butuh jalur"; SFILE="$2"; shift ;;
    --dir) [ $# -ge 2 ] || die "--dir butuh folder"; DIR="$2"; shift ;;
    --app) [ $# -ge 2 ] || die "--app butuh folder"; APP="$2"; shift ;;
    --yes) YES=1 ;;
    --dry-run) DRY=1 ;;
    -h|--help) sed -n '2,8p' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) die "argumen tidak dikenal: $1" ;;
  esac
  shift
done
[ -n "$ENVF" ] && [ -n "$FILE" ] && [ -n "$DIR" ] || die "pakai: restore.sh --env-file <.env> --file <dump> --dir <folder> [--storage-file <tar.gz>] [--yes]"
BACKUP="${NINI_BACKUP_SCRIPT:-$HERE/backup.sh}"
[ "$DRY" -eq 0 ] || [ "$YES" -eq 0 ] || die "--dry-run dan --yes saling bertentangan."
require_private_file "$ENVF"
[ -f "$FILE" ] || die "berkas cadangan tidak ada: $FILE"
pg_restore --list "$FILE" >/dev/null 2>&1 || die "berkas cadangan rusak atau bukan format custom: $FILE"
if [ -n "$SFILE" ]; then
  [ -f "$SFILE" ] || die "berkas cadangan storage tidak ada: $SFILE"
  tar -tzf "$SFILE" >/dev/null 2>&1 || die "arsip storage rusak: $SFILE"
  if tar -tzf "$SFILE" | grep -qE '(^/|^\.\./|/\.\./|^\.\.$)'; then
    die "arsip storage memuat jalur tidak aman: $SFILE"
  fi
fi
# Kunci restore harus sama dengan kunci deploy: <app>/shared/.nini.lock.
SHARED=""
if [ -n "$APP" ]; then
  [ -d "$APP/shared" ] || die "--app $APP tidak punya folder shared/"
  SHARED="$(cd "$APP" && pwd)/shared"
else
  SHARED="$(app_shared_dir "$ENVF")" || SHARED=""
fi
if [ "$YES" -eq 1 ] && [ -z "$SHARED" ]; then
  die "folder aplikasi tidak bisa ditentukan dari --env-file. Tambahkan --app <app-dir> supaya restore memakai kunci yang sama dengan deploy."
fi
trap 'release_lock; cleanup_pg' EXIT
db_export_env "$ENVF"

say "Rencana restore"
say "  sumber    : $FILE (terverifikasi)"
say "  target    : $PG_DESC (data sekarang akan TERTIMPA)"
if [ -n "$SFILE" ]; then
  say "  storage   : pulihkan dari $SFILE ke ${SHARED:-<shared>}/storage (snapshot dulu bila ada isi)"
elif [ -f "${FILE%.dump}.storage.tar.gz" ]; then
  say "  storage   : tidak diubah (tersedia ${FILE%.dump}.storage.tar.gz; tambahkan --storage-file bila ingin memulihkan storage)"
else
  say "  storage   : tidak diubah"
fi
say "  langkah   : 1) snapshot kondisi sekarang ke $DIR/pre-restore-*.dump  2) pg_restore --clean --if-exists"
say "  jalan kembali: restore.sh --file <snapshot pre-restore> dengan opsi yang sama"
if [ "$YES" -ne 1 ]; then
  say "DRY-RUN: tidak ada yang diubah. Tambah --yes untuk menjalankan."
  exit 0
fi
printf 'Ini menimpa data hidup. Ketik "restore" lalu Enter untuk melanjutkan: '
ans=""; read -r ans || true; printf '\n'
[ "$ans" = "restore" ] || die "tidak dikonfirmasi, tidak ada yang diubah."

acquire_lock "$SHARED/.nini.lock"
rc=0
bash "$BACKUP" --env-file "$ENVF" --dir "$DIR" --name pre-restore --yes || rc=$?
case "$rc" in
  0) ;;
  2) warn "snapshot lokal jadi, tetapi salinan di LUAR SERVER gagal; restore dilanjutkan." ;;
  *) die "snapshot kondisi sekarang gagal, restore dibatalkan." ;;
esac
SNAP="$(ls -t "$DIR"/pre-restore-*.dump 2>/dev/null | head -1 || true)"
say "Snapshot kondisi sebelum restore: $SNAP"
say "Kembali ke kondisi itu bila perlu: restore.sh --env-file '$ENVF' --file '$SNAP' --dir '$DIR' --app '${SHARED%/shared}' --yes"

# Satu transaksi dan berhenti di galat pertama (koneksi dari PG* dan PGPASSFILE; tanpa URL atau sandi di argumen).
# --single-transaction membuat seluruh pemulihan (termasuk DROP dari --clean) di-rollback bila ada galat.
if ! pg_restore --single-transaction --exit-on-error --clean --if-exists --no-owner -d "$PGDATABASE" "$FILE"; then
  printf 'GAGAL: pg_restore berhenti dengan galat. Karena satu transaksi, database seharusnya tidak berubah; periksa dulu.\n' >&2
  printf 'Snapshot kondisi sebelum restore ada di: %s\n' "${SNAP:-$DIR/pre-restore-*.dump}" >&2
  printf 'Kembali ke kondisi itu bila perlu: restore.sh --env-file "%s" --file "%s" --dir "%s" --app "%s" --yes\n' "$ENVF" "${SNAP:-<snapshot>}" "$DIR" "${SHARED%/shared}" >&2
  exit 1
fi
if [ -n "$SFILE" ]; then
  SNEW="$SHARED/.storage.new.$$"
  SOLD="$SHARED/.storage.old.$$"
  rm -rf "$SNEW" "$SOLD"
  mkdir -p "$SNEW"
  chmod 700 "$SNEW"
  if ! tar -xzf "$SFILE" -C "$SNEW"; then
    rm -rf "$SNEW"
    die "gagal mengekstrak arsip storage $SFILE. DB sudah dipulihkan; storage lama tidak disentuh."
  fi
  [ -d "$SHARED/storage" ] && mv "$SHARED/storage" "$SOLD"
  mv "$SNEW" "$SHARED/storage"
  rm -rf "$SOLD"
  say "Storage dipulihkan dari $SFILE ke $SHARED/storage."
fi
say "Restore selesai. Cek /api/health dan satu layar utama."
