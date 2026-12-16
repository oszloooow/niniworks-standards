#!/usr/bin/env bash
# Fungsi bersama deploy.sh dan rollback.sh. Dimuat dengan `source`, bukan dijalankan langsung.
set -euo pipefail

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

# Minta ketikan kata persis dari stdin. Gagal bila tidak cocok.
confirm_word() {
  local word="$1" ans=""
  printf 'Ketik "%s" lalu Enter untuk melanjutkan (apa pun selain itu membatalkan): ' "$word"
  read -r ans || true
  printf '\n'
  [ "$ans" = "$word" ] || die "tidak dikonfirmasi, tidak ada yang diubah."
}

# Ganti symlink current sesempit mungkin (atomik bila mv -T tersedia).
swap_link() {
  local app="$1" target="$2" tmp
  tmp="$app/.current.new"
  ln -sfn "$target" "$tmp"
  if mv -T "$tmp" "$app/current" 2>/dev/null; then
    return 0
  fi
  ln -sfn "$target" "$app/current"
  rm -f "$tmp"
}

pm2_reload() {
  local app="$1" name="$2"
  if [ -f "$app/ecosystem.config.js" ]; then
    (cd "$app" && pm2 startOrReload "$app/ecosystem.config.js" --update-env)
  else
    pm2 reload "$name"
  fi
}

# GET /api/health dengan batas waktu; ulangi HEALTH_RETRIES kali.
health_check() {
  local url="$1" tries="${HEALTH_RETRIES:-5}" delay="${HEALTH_DELAY:-3}" t="${HEALTH_TIMEOUT:-5}" i=1 body
  while [ "$i" -le "$tries" ]; do
    if body="$(curl -fsS --max-time "$t" "$url" 2>/dev/null)" && printf '%s' "$body" | grep -q '"ok"[[:space:]]*:[[:space:]]*true'; then
      return 0
    fi
    say "  health belum sehat (percobaan $i dari $tries)"
    sleep "$delay"
    i=$((i+1))
  done
  return 1
}
