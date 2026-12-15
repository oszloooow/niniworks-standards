#!/usr/bin/env bash
# Uji pemeriksa standar. Jalankan: bash tests/nini-check.sh
set -u
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK="$REPO/scripts/nini-check"
FX="$REPO/tests/fixtures/nini-check"
FAILS=0
ok() { echo "OK   $1"; }
bad() { echo "FAIL $1"; FAILS=$((FAILS+1)); }
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

OUT=""; RC=0
run() { OUT="$("$CHECK" "$@" 2>&1)"; RC=$?; }
has() { printf '%s' "$OUT" | grep -qF -- "$1"; }
expect() { # nama rc fragmen...
  local name="$1" rc="$2"; shift 2
  if [ "$RC" -ne "$rc" ]; then bad "$name (exit $RC, mau $rc)"; return; fi
  local f
  for f in "$@"; do has "$f" || { bad "$name (tidak ada: $f)"; return; }; done
  ok "$name"
}

# bersih
run "$FX/clean"
expect "fixture bersih lolos" 0 "LOLOS" "Pengecualian"
has "tombol ini dipakai pustaka pihak ketiga" && ok "pengecualian dilaporkan dengan alasan" || bad "pengecualian dilaporkan dengan alasan"
run --json "$FX/clean"
expect "json bersih" 0 '"ok":true' '"standard":"2.0.0"' '"rule":"raw-button"'

# satu fixture per aturan
v() { run "$FX/violations/$1"; expect "aturan $1" 1 "[$2]" "$3" "GAGAL"; run --json "$FX/violations/$1"; expect "json $1" 1 '"ok":false' "\"rule\":\"$2\""; }
v raw-color raw-color "Warna hex di luar token"
v raw-password-input raw-password-input "PasswordInput"
v raw-money-input raw-money-input "MoneyInput"
v raw-button raw-button "Tombol buatan sendiri"
v raw-input raw-input "Input buatan sendiri"
v query-token query-token "Token di query string"
v ignore-tanpa-alasan ignore-tanpa-alasan "alasan"
v nini-json-hilang nini-json "nini.json tidak ada"
v nini-json-rusak nini-json "tidak valid"
v data-gaya data-gaya "data-gaya"

# cmp_ver langsung: 2.10.0 > 2.9.0 (bukan perbandingan string)
cv() { ( NINI_CHECK_LIB=1 . "$CHECK"; cmp_ver "$1" "$2" ); }
[ "$(cv 2.10.0 2.9.0)" = 1 ] && [ "$(cv 2.9.0 2.10.0)" = -1 ] && [ "$(cv 2.0.0 2.0.0)" = 0 ] && [ "$(cv 1.99.99 2.0.0)" = -1 ] && [ "$(cv 2.0.0-rc.1 2.0.0)" = -1 ] && [ "$(cv 10.0.0 9.9.9)" = 1 ] && ok "cmp_ver semver benar" || bad "cmp_ver semver benar"

# versi lama: peringatan, bukan gagal
run "$FX/warnings/standar-lama"
expect "versi lama hanya peringatan" 0 "PERINGATAN" "1.9.0" "2.0.0" "LOLOS"
run --json "$FX/warnings/standar-lama"
expect "json versi lama" 0 '"ok":true' '"rule":"standar-lama"'

# perbandingan semver: 2.10.0 > 2.9.0, dan versi lebih baru tidak diperingatkan
mkdir -p "$T/sv/src/app"; cp "$FX/clean/src/app/layout.tsx" "$T/sv/src/app/"
for pair in "2.9.9:ok" "2.0.0:ok" "2.10.0:ok" "10.0.0:ok" "1.99.99:lama" "2.0.0-beta.1:lama"; do
  ver="${pair%%:*}"; want="${pair##*:}"
  printf '{ "standard": "%s", "profile": "web", "gaya": "pro" }\n' "$ver" > "$T/sv/nini.json"
  run "$T/sv"
  if [ "$want" = lama ]; then
    [ $RC -eq 0 ] && has "standar-lama" && ok "semver $ver < 2.0.0" || bad "semver $ver < 2.0.0"
  else
    [ $RC -eq 0 ] && ! has "standar-lama" && ok "semver $ver >= 2.0.0" || bad "semver $ver >= 2.0.0"
  fi
done

# folder diabaikan
cp -R "$FX/clean" "$T/ign"
for d in node_modules .next out .git public/r; do
  mkdir -p "$T/ign/$d/x"
  printf 'export const a = <button style={{color:"#123456"}}><input type="password"/></button>;\n// -----BEGIN RSA PRIVATE KEY-----\n' > "$T/ign/$d/x/bad.tsx"
done
run "$T/ign"; expect "folder yang diabaikan tidak diperiksa" 0 "LOLOS"

# spasi di path
mkdir -p "$T/dir dengan spasi"; cp -R "$FX/clean/." "$T/dir dengan spasi/"
run "$T/dir dengan spasi"; expect "path dengan spasi (bersih)" 0 "LOLOS"
cp "$FX/violations/raw-button/src/app/page.tsx" "$T/dir dengan spasi/src/app/page.tsx"
run "$T/dir dengan spasi"; expect "path dengan spasi (temuan)" 1 "[raw-button]" "page.tsx:1"

# rahasia (dirakit saat uji supaya repo ini tidak memuat pola rahasia)
mkdir -p "$T/sec" ; cp -R "$FX/clean/." "$T/sec/"
BEGIN="-----BEGIN"; KEY="PRIVATE KEY-----"
printf '%s RSA %s\nabc\n' "$BEGIN" "$KEY" > "$T/sec/src/app/kunci.ts.txt"
run "$T/sec"; expect "private key terdeteksi" 1 "[secret-key]" "kunci.ts.txt:1"
rm "$T/sec/src/app/kunci.ts.txt"
printf 'export const t = "%s%s";\n' "ghp_" "abcdefghijklmnopqrstuvwxyz0123456789" > "$T/sec/src/app/t.ts"
run "$T/sec"; expect "token github terdeteksi" 1 "[secret-token]" "t.ts:1"
run --json "$T/sec"; has 'abcdefghijklmnopqrstuvwxyz0123456789' && bad "nilai rahasia tidak dicetak" || ok "nilai rahasia tidak dicetak"
printf '// nini-ignore: nilai uji palsu untuk fixture\nexport const t = "%s%s";\n' "ghp_" "abcdefghijklmnopqrstuvwxyz0123456789" > "$T/sec/src/app/t.ts"
run "$T/sec"; expect "pengecualian rahasia dilaporkan" 0 "LOLOS" "nilai uji palsu"
rm "$T/sec/src/app/t.ts"
printf 'AKIA%s\n' "ABCDEFGHIJKLMNOP" > "$T/sec/README.md"
run "$T/sec"; expect "kunci AWS di md terdeteksi" 1 "[secret-token]" "README.md:1"
rm "$T/sec/README.md"

# .env: di luar git tanpa .gitignore -> gagal; dengan .gitignore -> lolos
printf 'BETTER_AUTH_SECRET=xyz\n' > "$T/sec/.env"
run "$T/sec"; expect ".env tanpa .gitignore gagal" 1 "[secret-env]"
printf '.env\n.env.*\n' > "$T/sec/.gitignore"
run "$T/sec"; expect ".env diabaikan .gitignore lolos" 0 "LOLOS"
# .env dilacak git
if command -v git >/dev/null 2>&1; then
  G="$T/gitproj"; mkdir -p "$G"; cp -R "$FX/clean/." "$G/"
  ( cd "$G" && git init -q && printf 'A=1\n' > .env && git add -f .env nini.json src && git -c user.email=t@t -c user.name=t commit -qm x )
  run "$G"; expect ".env dilacak git gagal" 1 "[secret-env]" "dilacak"
  ( cd "$G" && git rm -q --cached .env && printf '.env\n' > .gitignore )
  run "$G"; expect ".env tidak dilacak dan diabaikan lolos" 0 "LOLOS"
  ( cd "$G" && rm .gitignore )
  run "$G"; expect ".env tidak diabaikan git gagal" 1 "[secret-env]"
fi

# kode keluar 2 untuk folder tidak ada, bantuan, versi, tidak menulis ke proyek
run "$T/tidak-ada"; [ $RC -eq 2 ] && ok "folder tidak ada: exit 2" || bad "folder tidak ada: exit 2"
run --help; [ $RC -eq 0 ] && has "--json" && ok "--help" || bad "--help"
run --version; [ $RC -eq 0 ] && has "2.0.0" && ok "--version" || bad "--version"
before="$(cd "$FX/clean" && find . -type f -exec cksum {} + | sort)"
run "$FX/clean"
after="$(cd "$FX/clean" && find . -type f -exec cksum {} + | sort)"
[ "$before" = "$after" ] && ok "proyek yang diperiksa tidak diubah" || bad "proyek yang diperiksa tidak diubah"

# versi tunggal: semua contoh nini.json di repo memakai versi yang sama dengan skrip
CUR="$("$CHECK" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)"
if grep -rIhoE '"standard": *"[0-9.]+"' "$REPO/skills" "$REPO/AGENTS.md" "$REPO/docs/superpowers/specs" | grep -v "\"$CUR\"" | grep -q .; then bad "contoh nini.json di skill memakai versi $CUR"; else ok "contoh nini.json di skill memakai versi $CUR"; fi

echo
if [ "$FAILS" -eq 0 ]; then echo "SEMUA LOLOS"; else echo "$FAILS GAGAL"; exit 1; fi
