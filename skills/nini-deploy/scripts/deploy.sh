#!/usr/bin/env bash
# Deploy satu aplikasi Niniworks per rilis. Bawaannya DRY-RUN: hanya mencetak rencana.
# Dijalankan DI VPS, terhadap checkout git (--source). Lihat guides/deploy.md untuk pemasangan pertama.
#
# Pemakaian:
#   deploy.sh <app-dir> --source <repo> [--yes] [--allow-main] [--allow-dirty]
#             [--approve-destructive-migration] [--dry-run]
#
# Tata letak <app-dir>:  releases/<rilis>/  current -> releases/<rilis>  shared/.env (izin 600)  backups/
# Lingkungan opsional: PM2_APP, HEALTH_URL, HEALTH_RETRIES, HEALTH_DELAY, HEALTH_TIMEOUT, NINI_BACKUP_SCRIPT, NINI_BACKUP_HOOK.
# Skrip ini tidak memakai sudo, tidak push, tidak mencetak rahasia, dan mematikan tracing (bash -x).
set -euo pipefail
set +x
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
. "$HERE/lib.sh"

APP="" SRC="." YES=0 DRY=0 ALLOW_MAIN=0 ALLOW_DIRTY=0 APPROVE_DESTRUCTIVE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --source) [ $# -ge 2 ] || die "--source butuh folder"; SRC="$2"; shift ;;
    --yes) YES=1 ;;
    --dry-run) DRY=1 ;;
    --allow-main) ALLOW_MAIN=1 ;;
    --allow-dirty) ALLOW_DIRTY=1 ;;
    --approve-destructive-migration) APPROVE_DESTRUCTIVE=1 ;;
    -h|--help) sed -n '2,12p' "${BASH_SOURCE[0]}"; exit 0 ;;
    -*) die "opsi tidak dikenal: $1" ;;
    *) [ -z "$APP" ] || die "terlalu banyak argumen"; APP="$1" ;;
  esac
  shift
done
[ -n "$APP" ] || die "pakai: deploy.sh <app-dir> --source <repo> [--yes]"
[ "$DRY" -eq 0 ] || [ "$YES" -eq 0 ] || die "--dry-run dan --yes saling bertentangan."
[ -d "$APP" ] || die "folder aplikasi tidak ada: $APP"
APP="$(cd "$APP" && pwd)"
ENVF="$APP/shared/.env"
BACKUP="${NINI_BACKUP_SCRIPT:-$HERE/../../nini-server/scripts/backup.sh}"
PM2_APP="${PM2_APP:-$(basename "$APP")}"
SCAN=""
trap 'release_lock; cleanup_pg; [ -n "$SCAN" ] && rm -rf "$SCAN"' EXIT

# --- pemeriksaan awal (hanya membaca) ---
require_private_file "$ENVF"
if [ -e "$APP/current" ] && [ ! -L "$APP/current" ]; then
  die "$APP/current adalah folder asli, bukan symlink. Pindahkan dulu ke releases/ (mv) lalu buat symlink; skrip tidak menyentuhnya."
fi
PORT="$(env_get "$ENVF" PORT)"
[ -n "$PORT" ] || die "PORT tidak ada di $ENVF. Isi PORT=<angka> (satu sumber untuk PM2, Nginx, dan health check)."
case "$PORT" in *[!0-9]*) die "PORT di $ENVF harus angka" ;; esac
BUILD_MEM_MB="${NINI_BUILD_MAX_OLD_SPACE_MB:-1024}"
case "$BUILD_MEM_MB" in ''|*[!0-9]*) die "NINI_BUILD_MAX_OLD_SPACE_MB harus angka" ;; esac
# Env yang dibaca kode aplikasi (lihat nini-backend/guides/data.md, "Env aplikasi"). Nilai tidak dicetak.
for key in APP_URL BETTER_AUTH_SECRET DATABASE_URL; do
  [ -n "$(env_get "$ENVF" "$key")" ] || die "$key tidak ada atau kosong di $ENVF. Lengkapi dulu (daftar lengkap: nini-backend/guides/data.md)."
done
check_app_name "$APP" "$PM2_APP"
HURL="${HEALTH_URL:-http://127.0.0.1:$PORT/api/health}"
check_health_url_port "${HEALTH_URL:-}" "$PORT"
if [ -f "$APP/ecosystem.config.js" ]; then
  for lit in $(grep -oE '(PORT[[:space:]]*[=:][[:space:]]*|-p[[:space:]]+)[0-9]{2,5}' "$APP/ecosystem.config.js" | grep -oE '[0-9]+$' || true); do
    [ "$lit" = "$PORT" ] || die "ecosystem.config.js memuat port $lit yang beda dari PORT=$PORT di .env. Pakai templat (PORT dibaca dari .env)."
  done
fi

git -C "$SRC" rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "$SRC bukan repo git"
BRANCH="$(git -C "$SRC" rev-parse --abbrev-ref HEAD)"
SHA="$(git -C "$SRC" rev-parse --short HEAD)"
DIRTY="$(git -C "$SRC" status --porcelain)"
[ "$BRANCH" != "HEAD" ] || die "detached HEAD ditolak. Pindah ke branch kerja yang sudah ditinjau dulu."
if [ "$BRANCH" = "main" ] || [ "$BRANCH" = "master" ]; then
  [ "$ALLOW_MAIN" -eq 1 ] || die "branch $BRANCH ditolak. Deploy dari branch kerja yang sudah ditinjau, atau tambah --allow-main bila pemilik memintanya."
  warn "men-deploy dari branch $BRANCH atas permintaan --allow-main."
fi
if [ -n "$DIRTY" ]; then
  [ "$ALLOW_DIRTY" -eq 1 ] || die "pohon kerja kotor. Commit atau simpan perubahan dulu, atau tambah --allow-dirty."
  warn "pohon kerja kotor; hanya commit $SHA yang dipasang, perubahan yang belum di-commit tidak ikut."
fi

# Periksa isi commit yang akan dipasang (bukan pohon kerja).
SCAN="$(mktemp -d)"
git -C "$SRC" archive HEAD package.json | tar -x -C "$SCAN" || die "package.json tidak ada di commit $SHA"
for cfg in drizzle.config.ts drizzle.config.js drizzle.config.mjs drizzle.config.cjs drizzle.config.json; do
  git -C "$SRC" archive HEAD "$cfg" 2>/dev/null | tar -x -C "$SCAN" 2>/dev/null || true
done
OUTDIR="$(drizzle_out_dir "$SCAN")"
git -C "$SRC" archive HEAD "$OUTDIR" 2>/dev/null | tar -x -C "$SCAN" 2>/dev/null || true
grep -q '"db:migrate"' "$SCAN/package.json" || die "package.json tidak punya skrip db:migrate. Tambahkan \"db:migrate\": \"drizzle-kit migrate\" (lihat nini-backend/guides/data.md)."
TRACKED_STORAGE="$(git -C "$SRC" ls-tree -r --name-only HEAD -- storage 2>/dev/null | grep -vE '^storage/\.gitkeep$' || true)"
if [ -n "$TRACKED_STORAGE" ]; then
  die "commit $SHA melacak berkas di dalam 'storage/'. Keluarkan dari git (git rm --cached) dan tambahkan storage/ ke .gitignore supaya unggahan pengguna di shared/storage tidak tertimpa saat deploy."
fi
if has_drizzle_config "$SCAN"; then
  if ! ls "$SCAN/$OUTDIR"/*.sql >/dev/null 2>&1; then
    die "drizzle.config ada tetapi folder migrasi '$OUTDIR' tidak ada atau tanpa berkas .sql di commit $SHA. Jalankan drizzle-kit generate dan commit hasilnya; skrip tidak memindai tanpa migrasi."
  fi
else
  warn "tidak ada drizzle.config di commit; migrasi di '$OUTDIR' dipindai bila ada, tetapi pastikan db:migrate memang memakai folder itu."
fi

# Baca rilis sebelumnya dan pindai migrasi baru. Dipanggil lagi SETELAH kunci diambil, supaya keadaan yang
# dipakai untuk rollback dan pemindaian adalah keadaan yang sama dengan saat eksekusi.
analyze_release() {
  PREV=""
  [ -L "$APP/current" ] && PREV="$(readlink "$APP/current")"
  PREV_DIR=""
  [ -n "$PREV" ] && PREV_DIR="$(cd "$APP" && cd "$PREV" 2>/dev/null && pwd -P || true)"
  local report
  if report="$(scan_destructive "$SCAN" "$PREV_DIR" "$OUTDIR")"; then
    say "Pernyataan migrasi baru yang bukan bentuk aditif yang dikenal:"
    say "$report"
    [ "$APPROVE_DESTRUCTIVE" -eq 1 ] || die "migrasi di atas bisa menghapus atau mengubah data (atau tidak bisa dipastikan aman). Butuh persetujuan terpisah dari pemilik setelah membacanya, lalu tambah --approve-destructive-migration."
    warn "migrasi di atas disetujui lewat --approve-destructive-migration."
  fi
}
PREV="" PREV_DIR=""
analyze_release

RELNAME="$(date +%Y%m%d%H%M%S)-$SHA"
REL="$APP/releases/$RELNAME"

say "Rencana deploy"
say "  aplikasi : $APP (pm2: $PM2_APP, port $PORT)"
say "  sumber   : $BRANCH @ $SHA"
say "  rilis    : $RELNAME (rilis sebelumnya: ${PREV:-tidak ada})"
say "  urutan   : salin kode, tautkan .env & shared/storage, npm ci, build (batas RAM build ${BUILD_MEM_MB}MB), cadangan DB, migrasi, ganti symlink current, pm2 reload, cek $HURL"
say "  gagal    : symlink dikembalikan otomatis ke rilis sebelumnya (bila ada); deploy pertama atau rilis lama hilang: pm2 stop dan current dilepas. DB dipulihkan manual dari cadangan"
say "  simpan   : 3 rilis terbaru (plus current, sebelumnya, dan last-good)"
if [ "$YES" -ne 1 ]; then
  say ""
  say "DRY-RUN: tidak ada yang diubah. Jalankan ulang dengan --yes untuk benar-benar deploy."
  exit 0
fi

say ""
say "Ini akan mengubah server produksi (kode, database, proses)."
confirm_word "deploy"
acquire_lock "$APP/shared/.nini.lock"
analyze_release

# Sinyal (SSH putus = HUP, pipa keluaran putus = PIPE, Ctrl-C = INT, kill = TERM) diperlakukan seperti kegagalan pada tahap itu:
# setelah symlink diganti, rollback otomatis yang sama (recover) dijalankan sebelum keluar. Pada HUP dan
# PIPE (SSH tanpa TTY, "| tee" mati) keluaran tidak bisa ditulis lagi, jadi dialihkan ke shared/deploy-recover.log.
PHASE=prep
on_signal() {
  local sig="$1" code="$2"
  trap '' HUP INT TERM PIPE
  set +e
  case "$sig" in HUP|PIPE)
    exec >>"$APP/shared/deploy-recover.log" 2>&1
    say "$(date '+%Y-%m-%d %H:%M:%S') deploy $RELNAME: keluaran putus ($sig) pada tahap $PHASE." ;;
  esac
  case "$PHASE" in
    swapped) say "Deploy dihentikan sinyal $sig setelah symlink diganti; rollback otomatis dijalankan."; recover ;;
    done) [ "$(last_good "$APP")" = "$RELNAME" ] || write_last_good "$APP" "$RELNAME" ;;
    migrate)
      touch "$REL/.failed"
      say "Deploy dihentikan sinyal $sig saat migrasi. current tidak berubah. Bila migrasi sempat berjalan sebagian, pulihkan dari ${LATEST:-cadangan di backups/} lewat restore.sh (butuh izin eksplisit)." ;;
    *) [ -d "$REL" ] && touch "$REL/.failed"; say "Deploy dihentikan sinyal $sig sebelum symlink diganti. current tidak berubah." ;;
  esac
  exit "$code"
}
trap 'on_signal HUP 129' HUP
trap 'on_signal INT 130' INT
trap 'on_signal TERM 143' TERM
trap 'on_signal PIPE 141' PIPE

# --- eksekusi ---
mkdir -p "$APP/releases" "$APP/backups" "$APP/shared/storage"
chmod 700 "$APP/shared/storage"
mkdir "$REL" 2>/dev/null || die "rilis $RELNAME sudah ada (deploy beruntun dalam satu detik). Tunggu sebentar lalu ulangi."
git -C "$SRC" archive HEAD | tar -x -C "$REL"
ln -s "$ENVF" "$REL/.env"
rm -f "$REL/storage/.gitkeep" 2>/dev/null || true
rmdir "$REL/storage" 2>/dev/null || true
[ ! -e "$REL/storage" ] || die "folder 'storage' di rilis baru tidak kosong; batalkan agar shared/storage aman."
ln -s "$APP/shared/storage" "$REL/storage"
say "[1/6] build (batas RAM build ${BUILD_MEM_MB}MB)"
BUILD_NODE_OPTS="--max-old-space-size=$BUILD_MEM_MB"
if [ -n "${NODE_OPTIONS:-}" ]; then
  case " $NODE_OPTIONS " in
    *"--max-old-space-size="*) BUILD_NODE_OPTS="$NODE_OPTIONS" ;;
    *) BUILD_NODE_OPTS="$NODE_OPTIONS $BUILD_NODE_OPTS" ;;
  esac
fi
(cd "$REL" && npm ci && NODE_OPTIONS="$BUILD_NODE_OPTS" npm run build) || die "build gagal. Rilis $RELNAME dibiarkan untuk diperiksa; current tidak berubah."

say "[2/6] cadangan database sebelum migrasi"
rc=0
bash "$BACKUP" --env-file "$ENVF" --dir "$APP/backups" --name pre-deploy --yes || rc=$?
case "$rc" in
  0) ;;
  2) warn "cadangan lokal jadi, tetapi salinan di LUAR SERVER gagal. Perbaiki kait NINI_BACKUP_HOOK; deploy dilanjutkan." ;;
  *) die "cadangan gagal, berhenti sebelum migrasi. current tidak berubah." ;;
esac
LATEST="$(ls -t "$APP/backups"/pre-deploy-*.dump 2>/dev/null | head -1 || true)"
say "  cadangan: $LATEST"
say "  restore : bash $HERE/../../nini-server/scripts/restore.sh --env-file '$ENVF' --file '$LATEST' --dir '$APP/backups'"

say "[3/6] migrasi"
PHASE=migrate
if ! (cd "$REL" && DATABASE_URL="$(env_get "$ENVF" DATABASE_URL)" npm run db:migrate); then
  say "Migrasi gagal. current tidak berubah. Bila migrasi sempat berjalan sebagian, pulihkan dari cadangan di atas (butuh izin eksplisit)."
  touch "$REL/.failed"
  exit 1
fi

# Dipanggil bila apa pun gagal setelah symlink diganti.
recover() {
  # Pemulihan tidak boleh terputus: sinyal berikutnya diabaikan, dan galat tulis ke terminal yang
  # sudah putus tidak menghentikan langkah berikutnya.
  trap '' HUP INT TERM PIPE
  set +e
  PHASE=recovering
  touch "$REL/.failed"
  if [ -n "$PREV_DIR" ] && [ -d "$PREV_DIR" ]; then
    say "Mengembalikan symlink ke rilis sebelumnya (rollback otomatis): $PREV"
    swap_link "$APP" "$PREV"
    pm2_reload "$APP" "$PM2_APP" || warn "pm2 reload setelah rollback gagal."
    if health_check "$HURL"; then
      rm -f "$PREV_DIR/.rollback-failed"
      say "Rollback berhasil: current kembali ke $PREV dan health sehat."
    else
      warn "rollback selesai tetapi health rilis lama JUGA gagal. Periksa pm2 logs sekarang dan beri tahu pemilik."
    fi
  else
    say "Tidak ada rilis sebelumnya yang bisa dikembalikan (deploy pertama atau rilis lama hilang)."
    say "Menghentikan proses agar kode yang belum terverifikasi tidak terus berjalan."
    pm2 stop "$PM2_APP" || warn "pm2 stop gagal; hentikan manual."
    rm -f "$APP/current"
  fi
  say "Migrasi sudah berjalan; bila skema baru tidak cocok dengan versi lama, pulihkan DB dari ${LATEST:-cadangan di backups/} lewat restore.sh (butuh izin eksplisit)."
}

say "[4/6] ganti symlink current"
PHASE=swapped
swap_link "$APP" "releases/$RELNAME"
say "[5/6] pm2 reload"
if ! pm2_reload "$APP" "$PM2_APP"; then
  say "pm2 reload GAGAL setelah symlink diganti."
  recover
  exit 1
fi
say "[6/6] cek kesehatan"
if ! health_check "$HURL"; then
  say "Health GAGAL."
  recover
  exit 1
fi
PHASE=done
say "Health sehat. Deploy selesai: $RELNAME"
OLD_LG="$(last_good "$APP")"
write_last_good "$APP" "$RELNAME"

# --- rapikan: 3 rilis baku terbaru, plus current, sebelumnya, dan last-good ---
PRVN="$(basename "${PREV:-none}")"
n=0
while IFS= read -r r; do
  valid_release_name "$r" || continue
  n=$((n+1))
  [ "$n" -le 3 ] && continue
  if [ "$r" = "$RELNAME" ] || [ "$r" = "$PRVN" ] || [ "$r" = "$OLD_LG" ]; then continue; fi
  rm -rf "${APP:?}/releases/${r:?}"
done < <(releases_desc "$APP")
exit 0
