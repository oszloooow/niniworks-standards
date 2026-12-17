#!/usr/bin/env bash
# Fungsi bersama skrip deploy dan server. Dimuat dengan `source`, bukan dijalankan langsung.
# Tracing (bash -x) dimatikan di sini dan di skrip pemanggil karena fungsi di bawah menangani rahasia.
set -euo pipefail
set +x

say() { printf '%s\n' "$*"; }
warn() { printf 'PERINGATAN: %s\n' "$*" >&2; }
die() { printf 'GAGAL: %s\n' "$*" >&2; exit 1; }

# Nilai kunci dari berkas env tanpa mengeksekusinya. Tidak pernah dicetak.
env_get() {
  local file="$1" key="$2" v
  v="$(grep -m1 "^${key}=" "$file" 2>/dev/null | cut -d= -f2- || true)"
  v="${v%\"}"; v="${v#\"}"; v="${v%\'}"; v="${v#\'}"
  printf '%s' "$v"
}

# Berkas rahasia harus izin 600 (atau 400).
require_private_file() {
  local f="$1" m
  [ -f "$f" ] || die "berkas tidak ada: $f"
  m="$(stat -L -c %a "$f" 2>/dev/null || stat -L -f %Lp "$f")"
  if [ "$m" != "600" ] && [ "$m" != "400" ]; then
    die "izin $f adalah $m, harus 600. Perbaiki dengan: chmod 600 '$f'"
  fi
}

# Dekode persen (%40 menjadi @). Garis miring terbalik dilindungi dulu.
urldecode() {
  local s="${1//\\/\\\\}"
  s="${s//%/\\x}"
  printf '%b' "$s"
}

# Pecah DATABASE_URL dari berkas env menjadi variabel libpq (PGHOST, PGPORT, PGUSER, PGDATABASE,
# PGSSLMODE) dan simpan sandi di berkas PGPASSFILE sementara izin 600 (dihapus oleh cleanup_pg).
# libpq tidak menerima URI di PGDATABASE, dan URL tidak boleh lewat argumen atau tercetak.
# Harus dipanggil di shell yang sama (bukan di $( ... )) agar variabel ter-ekspor.
PG_TMP=""
cleanup_pg() { [ -n "$PG_TMP" ] && rm -rf "$PG_TMP"; PG_TMP=""; }
db_export_env() {
  { set +x; } 2>/dev/null
  local envf="$1" url rest query authority path userinfo hostport user pass host port db kv k v
  url="$(env_get "$envf" DATABASE_URL)"
  [ -n "$url" ] || die "DATABASE_URL tidak ada di $envf"
  case "$url" in
    postgresql://*) rest="${url#postgresql://}" ;;
    postgres://*) rest="${url#postgres://}" ;;
    *) die "DATABASE_URL harus berawalan postgresql:// atau postgres://" ;;
  esac
  query=""
  case "$rest" in *\?*) query="${rest#*\?}"; rest="${rest%%\?*}" ;; esac
  authority="${rest%%/*}"
  path=""
  case "$rest" in */*) path="${rest#*/}" ;; esac
  userinfo=""; hostport="$authority"
  case "$authority" in *@*) userinfo="${authority%@*}"; hostport="${authority##*@}" ;; esac
  user="${userinfo%%:*}"; pass=""
  case "$userinfo" in *:*) pass="${userinfo#*:}" ;; esac
  host="$hostport"; port=""
  case "$hostport" in
    \[*\]*) host="${hostport%%]*}"; host="${host#\[}"; case "$hostport" in *\]:*) port="${hostport##*\]:}" ;; esac ;;
    *:*) host="${hostport%:*}"; port="${hostport##*:}" ;;
  esac
  db="${path%%/*}"
  user="$(urldecode "$user")"; pass="$(urldecode "$pass")"; db="$(urldecode "$db")"; host="$(urldecode "$host")"
  unset PGHOST PGPORT PGUSER PGDATABASE PGSSLMODE PGPASSFILE PGPASSWORD PGSERVICE PGSERVICEFILE
  local oldifs="$IFS" sslmode=""; IFS='&'
  for kv in $query; do
    [ -n "$kv" ] || continue
    case "$kv" in *=*) ;; *) IFS="$oldifs"; die "kunci query DATABASE_URL tanpa '=': '$kv'" ;; esac
    k="${kv%%=*}"; v="$(urldecode "${kv#*=}")"
    case "$k" in
      host) host="$v" ;;
      port) port="$v" ;;
      user) user="$v" ;;
      dbname) db="$v" ;;
      password) pass="$v" ;;
      sslmode) sslmode="$v" ;;
      *) IFS="$oldifs"; die "kunci query DATABASE_URL tidak didukung: '$k' (didukung: host, port, user, dbname, password, sslmode)" ;;
    esac
  done
  IFS="$oldifs"
  [ -z "$sslmode" ] || export PGSSLMODE="$sslmode"
  [ -n "$db" ] || die "nama database tidak ada di DATABASE_URL"
  # libpq memperlakukan PGDATABASE/-d yang memuat "=" atau "://" sebagai string koneksi.
  case "$db" in *=*|*://*) die "nama database tidak boleh memuat '=' atau '://'" ;; esac
  [ -n "$host" ] && export PGHOST="$host"
  [ -n "$port" ] && export PGPORT="$port"
  [ -n "$user" ] && export PGUSER="$user"
  export PGDATABASE="$db"
  if [ -n "$pass" ]; then
    PG_TMP="$(mktemp -d)"
    chmod 700 "$PG_TMP"
    local esc="${pass//\\/\\\\}"; esc="${esc//:/\\:}"
    local u="${user//\\/\\\\}"; u="${u//:/\\:}"
    ( umask 077; printf '*:*:*:%s:%s\n' "$u" "$esc" >"$PG_TMP/pgpass" )
    chmod 600 "$PG_TMP/pgpass"
    export PGPASSFILE="$PG_TMP/pgpass"
  fi
  PG_DESC="host=${PGHOST:-(soket lokal)} port=${PGPORT:-bawaan} db=$PGDATABASE user=${PGUSER:-bawaan}"
}

# Folder <app>/shared dari jalur --env-file: telusuri symlink SATU per satu dan berhenti di folder bernama
# "shared" (jalur logis, tidak mengikuti .env yang menunjuk ke luar aplikasi).
app_shared_dir() {
  local f="$1" d t n=0
  while [ "$n" -lt 20 ]; do
    d="$(cd "$(dirname "$f")" 2>/dev/null && pwd)" || return 1
    if [ "$(basename "$d")" = "shared" ]; then printf '%s' "$d"; return 0; fi
    [ -L "$f" ] || return 1
    t="$(readlink "$f")"
    case "$t" in /*) f="$t" ;; *) f="$d/$t" ;; esac
    n=$((n+1))
  done
  return 1
}

# Kunci bersama deploy, rollback, dan restore: satu folder (mkdir atomik) berisi pid.
LOCK_DIR=""
# Hanya hapus kunci yang masih milik proses ini (pid sama). Bila kunci sudah diambil alih proses lain
# (misalnya dianggap basi), kunci baru itu tidak ikut terhapus.
release_lock() {
  if [ -n "$LOCK_DIR" ] && [ "$(cat "$LOCK_DIR/pid" 2>/dev/null || true)" = "$$" ]; then rm -rf "$LOCK_DIR"; fi
  LOCK_DIR=""
}
file_age() {
  local m now
  m="$(stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || echo 0)"
  now="$(date +%s)"
  echo $(( now - m ))
}
# kill -0 gagal dengan EPERM untuk proses pengguna lain, padahal prosesnya hidup: cek juga lewat ps.
pid_alive() { kill -0 "$1" 2>/dev/null || ps -p "$1" >/dev/null 2>&1; }
lock_busy() {
  die "operasi lain sedang berjalan ($1, kunci $2). Tunggu sampai selesai. Hanya bila yakin tidak ada proses itu (cek: ps -p <PID>), hapus kunci dengan: rm -rf '$2'"
}
acquire_lock() {
  local dir="$1" pid
  if ! mkdir "$dir" 2>/dev/null; then
    pid="$(cat "$dir/pid" 2>/dev/null || true)"
    if [ -n "$pid" ]; then
      if pid_alive "$pid"; then lock_busy "PID $pid" "$dir"; fi
    else
      # Pemilik kunci mungkin baru membuat folder dan belum menulis pid: anggap hidup selama 5 detik pertama.
      [ "$(file_age "$dir")" -lt 5 ] && lock_busy "kunci baru dibuat, pid belum tertulis" "$dir"
    fi
    warn "kunci kedaluwarsa (PID ${pid:-tidak ada} tidak aktif) diambil alih."
    # Ambil alih atomik: pindahkan folder lama dulu. Bila yang terpindah ternyata bukan kunci basi tadi
    # (proses lain sudah mengambil alih di antaranya), kembalikan dan menyerah.
    if mv "$dir" "$dir.stale.$$" 2>/dev/null; then
      if [ "$(cat "$dir.stale.$$/pid" 2>/dev/null || true)" != "$pid" ]; then
        # Kembalikan hanya bila jalurnya masih kosong (mv ke folder yang ada akan memasukkannya ke dalamnya).
        [ -e "$dir" ] || mv "$dir.stale.$$" "$dir" 2>/dev/null || true
        lock_busy "kunci direbut proses lain" "$dir"
      fi
      rm -rf "$dir.stale.$$"
    fi
    mkdir "$dir" 2>/dev/null || lock_busy "kunci direbut proses lain" "$dir"
  fi
  LOCK_DIR="$dir"
  # pid ditulis atomik: tulis ke berkas sementara lalu rename.
  echo "$$" >"$dir/pid.tmp.$$"
  mv -f "$dir/pid.tmp.$$" "$dir/pid"
}
