#!/usr/bin/env bash
# Fungsi bersama deploy.sh dan rollback.sh. Dimuat dengan `source`, bukan dijalankan langsung.
set -euo pipefail
set +x
# shellcheck source=../../nini-server/scripts/common.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../../nini-server/scripts/common.sh"

# Minta ketikan kata persis dari stdin. Gagal bila tidak cocok.
confirm_word() {
  local word="$1" ans=""
  printf 'Ketik "%s" lalu Enter untuk melanjutkan (apa pun selain itu membatalkan): ' "$word"
  read -r ans || true
  printf '\n'
  [ "$ans" = "$word" ] || die "tidak dikonfirmasi, tidak ada yang diubah."
}

# Ganti symlink current: atomik lewat mv -T bila ada (GNU), kalau tidak ln -sfn. Nama sementara unik per proses.
swap_link() {
  local app="$1" target="$2" tmp
  tmp="$app/.current.new.$$"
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

# Nama rilis baku: 14 angka, tanda hubung, lalu karakter aman. Hanya nama baku yang pernah dipangkas.
valid_release_name() { [[ "$1" =~ ^[0-9]{14}-[A-Za-z0-9._-]+$ ]]; }
# Daftar rilis, terbaru dulu, satu per baris (glob, jadi aman untuk nama berspasi).
releases_desc() {
  local d
  for d in "$1/releases"/*/; do
    [ -d "$d" ] || continue
    d="${d%/}"; basename "$d"
  done | LC_ALL=C sort -r
}
# Rilis layak dikembalikan: folder ada, punya build .next, tidak bertanda .failed.
release_ok() { [ -d "$1/releases/$2/.next" ] && [ ! -e "$1/releases/$2/.failed" ]; }
last_good() { cat "$1/shared/.last-good" 2>/dev/null || true; }
write_last_good() {
  local app="$1" name="$2" tmp
  tmp="$app/shared/.last-good.tmp.$$"
  printf '%s\n' "$name" >"$tmp"
  mv -f "$tmp" "$app/shared/.last-good"
}

# Pilih tujuan rollback: last-good bila bukan current dan layak, kalau tidak rilis layak terbaru yang lebih tua dari current.
pick_rollback_target() {
  local app="$1" cur="$2" lg r
  lg="$(last_good "$app")"
  if [ -n "$lg" ] && [ "$lg" != "$cur" ] && release_ok "$app" "$lg"; then
    printf '%s' "$lg"; return 0
  fi
  while IFS= read -r r; do
    if [ "$r" \< "$cur" ] && release_ok "$app" "$r"; then printf '%s' "$r"; return 0; fi
  done < <(releases_desc "$app")
  return 1
}

# Pindai migrasi baru (belum ada atau berbeda dari rilis sebelumnya), tanpa komentar SQL.
# Mengembalikan 0 bila ada perintah yang menghapus data.
scan_destructive() {
  local newdir="$1" olddir="$2" f old
  for f in "$newdir"/drizzle/*.sql; do
    [ -f "$f" ] || continue
    old="$olddir/drizzle/$(basename "$f")"
    if [ -n "$olddir" ] && [ -f "$old" ] && cmp -s "$f" "$old"; then continue; fi
    if awk '{ line=$0; out="";
        while (length(line)>0) {
          if (inc) { i=index(line,"*/"); if (i) { inc=0; line=substr(line,i+2) } else { line="" } }
          else { i=index(line,"/*"); j=index(line,"--");
            if (j && (!i || j<i)) { out=out substr(line,1,j-1); line="" }
            else if (i) { out=out substr(line,1,i-1); inc=1; line=substr(line,i+2) }
            else { out=out line; line="" } } }
        print out }' "$f" | grep -qiE 'DROP[[:space:]]+(TABLE|COLUMN|SCHEMA)|TRUNCATE|DELETE[[:space:]]+FROM'; then
      return 0
    fi
  done
  return 1
}
