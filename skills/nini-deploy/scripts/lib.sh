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
last_good() {
  local v
  v="$(cat "$1/shared/.last-good" 2>/dev/null || true)"
  if valid_release_name "$v"; then printf '%s' "$v"; fi
}
# HEALTH_URL (bila diatur) harus memakai PORT yang sama dengan .env.
check_health_url_port() {
  local url="$1" port="$2" hp hport
  [ -n "$url" ] || return 0
  hp="${url#*://}"; hp="${hp%%/*}"
  case "$hp" in *:*) hport="${hp##*:}" ;; *) hport="" ;; esac
  [ "$hport" = "$port" ] || die "port di HEALTH_URL ($hport) tidak sama dengan PORT di .env ($port)."
}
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

# Normalisasi SQL: satu aliran untuk seluruh berkas. Komentar (-- dan /* */ bersarang) menjadi satu spasi,
# isi string '...' (dengan '' sebagai escape) dan "..." dikosongkan, badan dollar-quoted disalin apa adanya
# (dianggap kode, karena DO $$ ... $$ menjalankan SQL), baris baru menjadi spasi. Bila string atau komentar
# tidak tertutup, mencetak penanda __TAK_TERTUTUP__ (pemanggil menganggapnya merusak).
sql_normalize() {
  awk '
  BEGIN { st = 0; out = "" }
  {
    n = length($0); i = 1
    while (i <= n) {
      c = substr($0, i, 1); c2 = substr($0, i, 2)
      if (st == 0) {
        if (c2 == "--") { break }
        else if (c2 == "/*") { st = 2; depth = 1; i += 2; out = out " "; continue }
        else if (c == "\047") { st = 1; out = out c; i++; continue }
        else if (c == "\"") { st = 4; out = out c; i++; continue }
        else if (c == "$") {
          rest = substr($0, i)
          if (match(rest, /^\$[A-Za-z_]*\$/)) { tag = substr(rest, 1, RLENGTH); st = 3; out = out tag; i += RLENGTH; continue }
        }
        out = out c; i++
      } else if (st == 1) {
        if (c == "\047") { if (substr($0, i + 1, 1) == "\047") { i += 2; continue } st = 0; out = out c }
        i++
      } else if (st == 4) {
        if (c == "\"") { if (substr($0, i + 1, 1) == "\"") { i += 2; continue } st = 0; out = out c }
        i++
      } else if (st == 2) {
        if (c2 == "/*") { depth++; i += 2 }
        else if (c2 == "*/") { depth--; i += 2; if (depth == 0) { st = 0 } }
        else i++
      } else if (st == 3) {
        if (substr($0, i, length(tag)) == tag) { st = 0; out = out tag; i += length(tag) }
        else { out = out c; i++ }
      }
    }
    out = out " "
    if (st == 0) { } 
  }
  END { if (st != 0) print "__TAK_TERTUTUP__"; print out }
  '
}

# 0 (benar) bila isi SQL (stdin) memuat perintah yang menghapus atau mengubah bentuk data.
sql_is_destructive() {
  local norm stmts
  norm="$(sql_normalize)"
  case "$norm" in *__TAK_TERTUTUP__*) return 0 ;; esac
  stmts="$(printf '%s' "$norm" | tr ';' '\n' | tr -s '[:space:]' ' ')"
  # Pisah per pernyataan; spasi pengaman di tepi supaya kata utuh cocok.
  if printf '%s\n' "$stmts" | sed 's/^/ /; s/$/ /' | grep -qiE ' DROP +(TABLE|COLUMN|SCHEMA|DATABASE) | TRUNCATE | ALTER +COLUMN .* (SET +DATA +)?TYPE | RENAME +(TO|COLUMN|TABLE) '; then
    return 0
  fi
  if printf '%s\n' "$stmts" | sed 's/^/ /; s/$/ /' | grep -iE ' DELETE +FROM ' | grep -qviE ' WHERE '; then
    return 0
  fi
  return 1
}

# Pindai migrasi baru (belum ada atau berbeda dari rilis sebelumnya) di folder migrasi $3 (bawaan drizzle).
# Mengembalikan 0 bila ada yang menghapus data atau tidak bisa dipindai dengan yakin.
scan_destructive() {
  local newdir="$1" olddir="$2" outdir="${3:-drizzle}" f old
  for f in "$newdir/$outdir"/*.sql; do
    [ -f "$f" ] || continue
    old="$olddir/$outdir/$(basename "$f")"
    if [ -n "$olddir" ] && [ -f "$old" ] && cmp -s "$f" "$old"; then continue; fi
    if sql_is_destructive <"$f"; then
      return 0
    fi
  done
  return 1
}

# Folder keluaran migrasi dari drizzle.config.* (bawaan drizzle). Menolak jalur absolut atau keluar repo.
drizzle_out_dir() {
  local dir="$1" cfg out="drizzle"
  for cfg in "$dir"/drizzle.config.ts "$dir"/drizzle.config.js "$dir"/drizzle.config.mjs "$dir"/drizzle.config.cjs "$dir"/drizzle.config.json; do
    [ -f "$cfg" ] || continue
    local m
    m="$(grep -oE "out[\"']?[[:space:]]*:[[:space:]]*[\"'\`][^\"'\`]+[\"'\`]" "$cfg" | head -1 | sed -E "s/^out[\"']?[[:space:]]*:[[:space:]]*[\"'\`]//; s/[\"'\`]\$//" || true)"
    [ -z "$m" ] || out="$m"
    break
  done
  out="${out#./}"; out="${out%/}"
  case "$out" in /*|..|../*|*/../*|*/..|"") die "out di drizzle.config tidak aman: '$out' (harus relatif di dalam repo)." ;; esac
  printf '%s' "$out"
}
has_drizzle_config() {
  local dir="$1" cfg
  for cfg in "$dir"/drizzle.config.ts "$dir"/drizzle.config.js "$dir"/drizzle.config.mjs "$dir"/drizzle.config.cjs "$dir"/drizzle.config.json; do
    [ -f "$cfg" ] && return 0
  done
  return 1
}
