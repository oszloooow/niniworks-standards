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
  m="$(stat -c %a "$f" 2>/dev/null || stat -f %Lp "$f")"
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
  local oldifs="$IFS"; IFS='&'
  for kv in $query; do
    k="${kv%%=*}"; v="$(urldecode "${kv#*=}")"
    case "$k" in
      host) host="$v" ;;
      sslmode) export PGSSLMODE="$v" ;;
    esac
  done
  IFS="$oldifs"
  [ -n "$db" ] || die "nama database tidak ada di DATABASE_URL"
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

# Kunci bersama deploy, rollback, dan restore: satu folder (mkdir atomik) berisi pid.
LOCK_DIR=""
release_lock() { [ -n "$LOCK_DIR" ] && rm -rf "$LOCK_DIR"; LOCK_DIR=""; }
acquire_lock() {
  local dir="$1" pid
  if mkdir "$dir" 2>/dev/null; then
    :
  else
    pid="$(cat "$dir/pid" 2>/dev/null || true)"
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
      die "operasi lain sedang berjalan (PID $pid, kunci $dir). Tunggu sampai selesai."
    fi
    warn "kunci kedaluwarsa (PID ${pid:-tidak diketahui} tidak aktif) diambil alih."
    rm -rf "$dir"
    mkdir "$dir" 2>/dev/null || die "operasi lain sedang berjalan (kunci $dir)."
  fi
  echo "$$" >"$dir/pid"
  LOCK_DIR="$dir"
}
