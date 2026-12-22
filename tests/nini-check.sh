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
mkdir -p "$T/sv/src/app"; cp "$FX/clean/src/app/layout.tsx" "$FX/clean/src/app/meta.ts" "$T/sv/src/app/"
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
# I1: rahasia tidak pernah bisa di-nini-ignore
TOK="ghp_abcdefghijklmnopqrstuvwxyz0123456789"
printf '// nini-ignore: nilai uji palsu\nexport const t = "%s";\n' "$TOK" > "$T/sec/src/app/t.ts"
run "$T/sec"; expect "nini-ignore baris atas tidak menutup token" 1 "[secret-token]" "GAGAL"
printf 'export const t = "%s"; // nini-ignore: nilai uji palsu\n' "$TOK" > "$T/sec/src/app/t.ts"
run "$T/sec"; expect "nini-ignore baris sama tidak menutup token" 1 "[secret-token]"
printf '// nini-fixture-ignore: nilai uji palsu\nexport const t = "%s";\n' "$TOK" > "$T/sec/src/app/t.ts"
run "$T/sec"; expect "penanda fixture ditolak di luar folder tests/fixtures" 1 "[secret-token]"
rm "$T/sec/src/app/t.ts"
mkdir -p "$T/sec/tests/fixtures"
printf '// nini-fixture-ignore: nilai uji palsu untuk fixture\nexport const t = "%s";\n' "$TOK" > "$T/sec/tests/fixtures/t.ts"
run "$T/sec"; expect "penanda fixture di tests/fixtures dilaporkan sebagai pengecualian" 0 "LOLOS" "nilai uji palsu"
printf '// nini-ignore: x\nexport const t = "%s";\n' "$TOK" > "$T/sec/tests/fixtures/t.ts"
run "$T/sec"; expect "nini-ignore biasa tetap tidak menutup token di fixtures" 1 "[secret-token]"
printf '// nini-fixture-ignore:\nexport const t = "%s";\n' "$TOK" > "$T/sec/tests/fixtures/t.ts"
run "$T/sec"; expect "penanda fixture tanpa alasan gagal" 1 "[secret-token]"
rm -r "$T/sec/tests"
printf '// nini-ignore: contoh\n%s RSA %s\n' "$BEGIN" "$KEY" > "$T/sec/src/app/k.txt"
run "$T/sec"; expect "kunci privat tidak bisa di-nini-ignore" 1 "[secret-key]"
rm "$T/sec/src/app/k.txt"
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

# I2: JSON selalu valid, termasuk nama berkas dengan karakter kontrol
valid_json() { # berkas
  if command -v node >/dev/null 2>&1; then node -e 'JSON.parse(require("fs").readFileSync(process.argv[1],"utf8"))' "$1" 2>/dev/null
  else python3 -m json.tool "$1" >/dev/null 2>&1; fi
}
mkdir -p "$T/ctl/src/app"; cp "$FX/clean/nini.json" "$T/ctl/"; cp "$FX/clean/src/app/layout.tsx" "$T/ctl/src/app/"
CN="$(printf 'a\nb\tc\rd\001e')"
printf 'export const x = <button>Simpan</button>;\n' > "$T/ctl/src/app/$CN.tsx"
"$CHECK" --json "$T/ctl" > "$T/ctl.json" 2>&1; RC=$?
[ $RC -eq 1 ] && valid_json "$T/ctl.json" && grep -q 'u000a' "$T/ctl.json" && grep -q 'u0009' "$T/ctl.json" && ok "json valid dengan nama berkas berkontrol" || bad "json valid dengan nama berkas berkontrol"
OUT="$("$CHECK" "$T/ctl" 2>&1)"; RC=$?
[ $RC -eq 1 ] && [ "$(printf '%s' "$OUT" | grep -c '\[raw-button\]')" = 1 ] && ok "teks: karakter kontrol diganti, satu baris temuan" || bad "teks: karakter kontrol diganti, satu baris temuan"
mkdir -p "$T/ctl2"; cp -R "$FX/clean/." "$T/ctl2/"
printf 'export const q = "%s";\n// \\ " backslash dan kutip\n' 'https://x/r?token=a"b\c' > "$T/ctl2/src/app/q.ts"
"$CHECK" --json "$T/ctl2" > "$T/ctl2.json" 2>&1; valid_json "$T/ctl2.json" && ok "json valid dengan kutip dan backslash di cuplikan" || bad "json valid dengan kutip dan backslash di cuplikan"
rm -r "$T/ctl" "$T/ctl2"

# I3: tidak melewati diam-diam
mkdir -p "$T/big"; cp -R "$FX/clean/." "$T/big/"
{ i=0; while [ $i -lt 20000 ]; do printf 'baris isi biasa nomor %05d tanpa rahasia apa pun di sini sama sekali ok\n' $i; i=$((i+1)); done; printf 'AKIA%s\n' "ABCDEFGHIJKLMNOP"; head -c 1000000 /dev/zero | tr '\0' ' '; echo; } > "$T/big/data.txt"
[ "$(wc -c < "$T/big/data.txt")" -gt 2000000 ] || bad "fixture besar kurang dari 2 MB"
run "$T/big"; expect "kunci di berkas teks 2 MB tetap ketemu" 1 "[secret-token]" "data.txt:20001"
{ printf 'export const b = <button>x</button>;\n'; head -c 2000000 /dev/zero | tr '\0' ' '; echo; } > "$T/big/src/app/besar.tsx"
rm "$T/big/data.txt"
run "$T/big"; expect "berkas kode besar dilaporkan Dilewati" 0 "Dilewati" "besar.tsx" "1 MB"
run --json "$T/big"; has '"skipped":[' && has 'besar.tsx' && ok "json punya skipped" || bad "json punya skipped"
head -c 2000 /dev/urandom > "$T/big/bin.dat"; printf '\000\001\002' >> "$T/big/bin.dat"
run "$T/big"; expect "berkas biner dilaporkan Dilewati" 0 "bin.dat" "biner"
rm -r "$T/big"

# minor
mkdir -p "$T/mi"; cp -R "$FX/clean/." "$T/mi/"
mi() { # nama isi aturan(1=gagal) [berkas]
  local f="${4:-src/app/m.tsx}"; printf '%s\n' "$2" > "$T/mi/$f"
  run "$T/mi"
  if [ "$3" = ok ]; then [ $RC -eq 0 ] && ok "$1" || bad "$1 (exit $RC)"; else [ $RC -eq 1 ] && has "[$3]" && ok "$1" || bad "$1 (exit $RC)"; fi
  rm "$T/mi/$f"
}
mi "rgb() di luar token" 'export const c = { color: "rgb(255, 0, 0)" };' raw-color
mi "hsl() di luar token" 'export const c = { color: "hsla(10 50% 50% / 0.5)" };' raw-color
mi "rgb(var(--x)) boleh" 'export const c = { color: "rgb(var(--x))" };' ok
mi "searchParams.set token" 'export const f = (u: URL, t: string) => u.searchParams.set("token", t);' query-token
mi "URLSearchParams token" 'export const f = (t: string) => new URLSearchParams({ token: t });' query-token
mi "href anchor tidak menutup satu baris" '<a href="#add" style={{ color: "#fff" }}>x</a>;' raw-color
mi "href anchor saja boleh" '<a href="#add">x</a>;' ok
mi "selektor id CSS bukan warna" '#add { margin: 0; }' ok src/app/m.css
mi "selektor id CSS ber-koma bukan warna" 'a, #bad {' ok src/app/m.css
mi "nilai CSS tetap warna" 'a { border: 1px solid #fff; }' raw-color src/app/m.css
mi "Tailwind bracket tetap warna" 'export const c = <p className="bg-[#fff]">x</p>;' raw-color
mi "entitas HTML bukan warna" 'export const c = <p>&#39;halo&#39; &#x27;</p>;' ok
printf 'export const m = <input type="number" inputMode="decimal" name="harga" />;\n' > "$T/mi/src/app/m.tsx"
run "$T/mi"; [ "$(printf '%s' "$OUT" | grep -c 'raw-money-input')" = 1 ] && ok "money dan number satu baris dilaporkan sekali" || bad "money dan number satu baris dilaporkan sekali"
rm "$T/mi/src/app/m.tsx"
printf '// <html lang="id" data-gaya="pro">\nexport default function L({ children }) { return <html lang="id"><body>{children}</body></html>; }\n' > "$T/mi/src/app/layout.tsx"
run "$T/mi"; expect "data-gaya di komentar tidak dihitung" 1 "[data-gaya]"
printf '{/* data-gaya */}\nexport default function L({ children }) { return <html lang="id"><body>{children}</body></html>; }\n' > "$T/mi/src/app/layout.tsx"
run "$T/mi"; expect "data-gaya di komentar JSX tidak dihitung" 1 "[data-gaya]"
cp "$FX/clean/src/app/layout.tsx" "$T/mi/src/app/layout.tsx"
run -- "$T/mi"; expect "opsi -- diterima" 0 "LOLOS"
mkdir -p "$T/-aneh"; cp -R "$FX/clean/." "$T/-aneh/"
( cd "$T" && OUT="$("$CHECK" -- -aneh 2>&1)"; RC=$?; [ $RC -eq 0 ] && echo "$OUT" | grep -q LOLOS ) && ok "folder berawalan - lewat --" || bad "folder berawalan - lewat --"
mkdir -p "$T/build"; cp -R "$FX/violations/raw-button/." "$T/build/"
run "$T/build"; expect "folder yang bernama build tetap diperiksa" 1 "[raw-button]"
for sh in zsh sh; do
  if command -v $sh >/dev/null 2>&1; then
    OUT="$($sh "$CHECK" "$FX/clean" 2>&1)"; RC=$?; [ $RC -eq 0 ] && has LOLOS && ok "dijalankan lewat $sh" || bad "dijalankan lewat $sh (exit $RC)"
  fi
done
# semver sesuai aturan prerelease
sv() { [ "$(NINI_CHECK_LIB=1 . "$CHECK"; cmp_ver "$1" "$2")" = "$3" ]; }
okpre=1
prev=""
for v in 1.0.0-alpha 1.0.0-alpha.1 1.0.0-alpha.beta 1.0.0-beta 1.0.0-beta.2 1.0.0-beta.11 1.0.0-rc.1 1.0.0; do
  if [ -n "$prev" ]; then sv "$prev" "$v" -1 || okpre=0; sv "$v" "$prev" 1 || okpre=0; fi
  prev="$v"
done
sv 2.0.0+build.5 2.0.0 0 || okpre=0
[ $okpre -eq 1 ] && ok "prerelease semver berurutan" || bad "prerelease semver berurutan"

# ---- ronde 2 ----
# N1: tidak ada loop exec tak berujung (POSIXLY_CORRECT)
tmo() { "$@" & local p=$!; ( sleep 15; kill -9 $p ) >/dev/null 2>&1 & local k=$!; wait $p; local r=$?; kill $k 2>/dev/null; return $r; }
OUT="$(POSIXLY_CORRECT=1 tmo bash "$CHECK" "$FX/clean" 2>&1)"; RC=$?
[ $RC -eq 0 ] && has LOLOS && ok "POSIXLY_CORRECT=1 bash tidak looping" || bad "POSIXLY_CORRECT=1 bash tidak looping (exit $RC)"
OUT="$(POSIXLY_CORRECT=1 tmo sh "$CHECK" "$FX/clean" 2>&1)"; RC=$?
[ $RC -eq 0 ] && has LOLOS && ok "POSIXLY_CORRECT=1 sh tidak looping" || bad "POSIXLY_CORRECT=1 sh tidak looping (exit $RC)"
OUT="$(NINI_REEXEC=1 POSIXLY_CORRECT=1 tmo bash "$CHECK" "$FX/clean" 2>&1)"; RC=$?
[ $RC -eq 2 ] && has "bash" && ok "re-exec hanya sekali, lalu pesan jelas exit 2" || bad "re-exec hanya sekali (exit $RC)"

# N2: reason tidak membocorkan rahasia
mkdir -p "$T/n2/tests/fixtures"; cp -R "$FX/clean/." "$T/n2/"
TOK="ghp_abcdefghijklmnopqrstuvwxyz0123456789"
printf '/* nini-fixture-ignore: x */ export const k = "%s";\n' "$TOK" > "$T/n2/tests/fixtures/k.ts"
run "$T/n2"; expect "komentar blok: lolos sebagai pengecualian" 0 "LOLOS" "alasan: x"
has "$TOK" && bad "token tidak muncul di teks (komentar blok)" || ok "token tidak muncul di teks (komentar blok)"
run --json "$T/n2"; has "$TOK" && bad "token tidak muncul di json (komentar blok)" || ok "token tidak muncul di json (komentar blok)"
printf '// nini-fixture-ignore: contoh %s\nexport const k = "%s";\n' "$TOK" "$TOK" > "$T/n2/tests/fixtures/k.ts"
run "$T/n2"; has "$TOK" && bad "token di dalam alasan tidak dicetak" || ok "token di dalam alasan tidak dicetak"
printf '<!-- nini-ignore: aman --> <button>x</button> %s\n' "$TOK" > "$T/n2/tests/fixtures/k.tsx"
run --json "$T/n2"; has "$TOK" && bad "token di baris tombol tidak dicetak" || ok "token di baris tombol tidak dicetak"
printf '{/* nini-ignore: pustaka */}\n' > /dev/null
rm "$T/n2/tests/fixtures/k.ts" "$T/n2/tests/fixtures/k.tsx"

# N3: nilai query token disamarkan
printf 'export const f = () => fetch("/x?token=SUPERSECRETVALUE123");\nexport const g = (u: URL) => u.searchParams.set("token", "SUPERSECRETVALUE123");\nexport const h = new URLSearchParams({ token: "SUPERSECRETVALUE123" });\nexport const i = <button>%s</button>;\n' "$TOK" > "$T/n2/src/app/q.tsx"
run "$T/n2"; expect "query-token ditemukan" 1 "[query-token]"
has "SUPERSECRETVALUE123" && bad "nilai token query tidak dicetak (teks)" || ok "nilai token query tidak dicetak (teks)"
has "$TOK" && bad "pola rahasia di cuplikan lain disamarkan (teks)" || ok "pola rahasia di cuplikan lain disamarkan (teks)"
run --json "$T/n2"
has "SUPERSECRETVALUE123" && bad "nilai token query tidak dicetak (json)" || ok "nilai token query tidak dicetak (json)"
has "$TOK" && bad "pola rahasia di cuplikan lain disamarkan (json)" || ok "pola rahasia di cuplikan lain disamarkan (json)"
rm "$T/n2/src/app/q.tsx"
# nama berkas yang mirip token
printf 'export const a = 1;\n%s\n' "x" > "$T/n2/src/app/$TOK.tsx"
printf '<button>x</button>\n' >> "$T/n2/src/app/$TOK.tsx"
run "$T/n2"; has "$TOK" && bad "nama berkas mirip token disamarkan (teks)" || ok "nama berkas mirip token disamarkan (teks)"
run --json "$T/n2"; has "$TOK" && bad "nama berkas mirip token disamarkan (json)" || ok "nama berkas mirip token disamarkan (json)"
rm -r "$T/n2"

# N4: akar pemindaian berupa symlink
ln -s "$FX/violations/raw-button" "$T/link"
run "$T/link"; expect "symlink ke proyek dipindai" 1 "[raw-button]"
mkdir -p "$T/real/sub"; cp -R "$FX/violations/raw-button/." "$T/real/sub/"; ln -s "$T/real/sub" "$T/real/sublink"
run "$T/real/sublink"; expect "symlink dalam path dipindai" 1 "[raw-button]"

# minor ronde 2
mkdir -p "$T/m2"; cp -R "$FX/clean/." "$T/m2/"
m2() { local f="${4:-src/app/m.css}"; printf '%s\n' "$2" > "$T/m2/$f"; run "$T/m2"
  if [ "$3" = ok ]; then [ $RC -eq 0 ] && ok "$1" || bad "$1 (exit $RC)"; else [ $RC -eq 1 ] && has "[$3]" && ok "$1" || bad "$1 (exit $RC)"; fi; rm "$T/m2/$f"; }
m2 "solid#fff dianggap warna" 'a { border: 1px solid#fff; }' raw-color
m2 "URL dengan fragmen bukan warna" 'a { background: url(x.png#add); }' ok
m2 "/* di dalam string bukan komentar" 'export const r = "/api/*";' ok src/app/m.ts
printf 'export const r = "/api/*";\nexport default function L({ children }) { return <html lang="id"><body data-gaya="pro">{children}</body></html>; }\n' > "$T/m2/src/app/layout.tsx"
run "$T/m2"; expect "data-gaya di <body> bukan di <html>" 1 "[data-gaya]"
printf 'export const r = "/api/*";\nexport default function L({ children }) {\n  return <html\n    lang="id"\n    data-gaya="fun"\n  ><body>{children}</body></html>;\n}\n' > "$T/m2/src/app/layout.tsx"
run "$T/m2"; expect "tag <html> multibaris dengan data-gaya lolos" 0 "LOLOS"
printf 'const m = "/api/*"; // lalu\nexport default function L({ children }) { return <html lang="id"><body>{children}</body></html>; } // data-gaya\n' > "$T/m2/src/app/layout.tsx"
run "$T/m2"; expect "string /* tidak menelan sisa berkas; komentar akhir baris diabaikan" 1 "[data-gaya]"

# ---- minor tertunda (Task 12) ----
mkdir -p "$T/m3"; cp -R "$FX/clean/." "$T/m3/"
# kutip ter-escape dan token terpecah dua string
printf 'export const e = "/x?token=\\"ESCSECRET111\\"";\nexport const s = "/x?token=" + "SPLITSECRET222";\nexport const t = `/x?api_key=` + `TPLSECRET333`;\nexport const u = "/x?token=\x27QSECRET444\x27";\n' > "$T/m3/src/app/q.ts"
run "$T/m3"; expect "query-token kutip ter-escape dan terpecah ditemukan" 1 "[query-token]"
for s in ESCSECRET111 SPLITSECRET222 TPLSECRET333 QSECRET444; do has "$s" && bad "nilai $s disamarkan (teks)" || ok "nilai $s disamarkan (teks)"; done
run --json "$T/m3"
for s in ESCSECRET111 SPLITSECRET222 TPLSECRET333 QSECRET444; do has "$s" && bad "nilai $s disamarkan (json)" || ok "nilai $s disamarkan (json)"; done
run "$T/m3"; has "bukan di ?token=." && ok "pesan tetap ?token=. (tidak disamarkan)" || bad "pesan tetap ?token=. (tidak disamarkan)"
printf 'export const v = (t: string) => "/x?token=" + t;\n' > "$T/m3/src/app/q.ts"
run "$T/m3"; has '"/x?token=" + t' && ok "variabel setelah + tidak disamarkan" || bad "variabel setelah + tidak disamarkan"
rm "$T/m3/src/app/q.ts"
# symlink di dalam root dicantumkan
mkdir -p "$T/m3out"; printf '<button>x</button>\n' > "$T/m3out/b.tsx"
ln -s "$T/m3out" "$T/m3/src/app/tautan"; ln -s "$T/m3out/b.tsx" "$T/m3/src/app/b.tsx"
run "$T/m3"; expect "symlink di dalam root dicantumkan di Dilewati" 0 "Dilewati" "src/app/tautan" "src/app/b.tsx" "symlink"
run --json "$T/m3"; has '"file":"src/app/tautan"' && ok "json skipped memuat symlink" || bad "json skipped memuat symlink"
rm "$T/m3/src/app/tautan" "$T/m3/src/app/b.tsx"
# data-gaya utuh, bukan substring
L="$T/m3/src/app/layout.tsx"
printf 'export default function L({ children }) { return <html lang="id" data-gayanya="pro"><body>{children}</body></html>; }\n' > "$L"
run "$T/m3"; expect "data-gayanya bukan data-gaya" 1 "[data-gaya]"
printf 'export default function L({ children }) { return <html lang="id" xdata-gaya="pro"><body>{children}</body></html>; }\n' > "$L"
run "$T/m3"; expect "xdata-gaya bukan data-gaya" 1 "[data-gaya]"
printf 'export const X = () => <htmlfoo data-gaya="pro" />;\nexport default function L({ children }) { return <html lang="id"><body>{children}</body></html>; }\n' > "$L"
run "$T/m3"; expect "<htmlfoo> bukan <html>" 1 "[data-gaya]"
printf 'export default function L({ children }) { return <htmlfoo data-gaya="pro">{children}</htmlfoo>; }\n' > "$L"
run "$T/m3"; expect "hanya <htmlfoo>: tidak ada <html>" 1 "[data-gaya]" "Tidak ada layout"
printf 'export default function L({ children }) { return <html data-gaya={gaya} lang="id"><body>{children}</body></html>; }\n' > "$L"
run "$T/m3"; expect "data-gaya={..} tetap lolos" 0 "LOLOS"
cp "$FX/clean/src/app/layout.tsx" "$L"
# byte NUL
printf 'export const b = <button>x</button>;\000\nexport const c = "/x?token=NULSECRET555";\n' > "$T/m3/src/app/n.tsx"
"$CHECK" --json "$T/m3" > "$T/m3.json" 2>"$T/m3.err"; RC=$?
[ $RC -eq 1 ] && valid_json "$T/m3.json" && ok "NUL: json tetap valid" || bad "NUL: json tetap valid (exit $RC)"
grep -q '"line":1,"rule":"raw-button"' "$T/m3.json" && grep -q '"line":2,"rule":"query-token"' "$T/m3.json" && ok "NUL: temuan dengan nomor baris" || bad "NUL: temuan dengan nomor baris"
grep -q NULSECRET555 "$T/m3.json" && bad "NUL: nilai token disamarkan" || ok "NUL: nilai token disamarkan"
[ -s "$T/m3.err" ] && bad "NUL: tanpa galat di stderr ($(head -c 200 "$T/m3.err"))" || ok "NUL: tanpa galat di stderr"
rm "$T/m3/src/app/n.tsx"
printf 'teks\000\nAKIA%s\n' "ABCDEFGHIJKLMNOP" > "$T/m3/catatan.txt"
run "$T/m3"; expect "NUL tidak menyembunyikan rahasia" 1 "[secret-token]" "catatan.txt:2"
rm -r "$T/m3" "$T/m3out"

# ---- gambar pratinjau link (profil web) ----
OG="$T/og"; mkdir -p "$OG"; cp -R "$FX/clean/." "$OG/"; rm -f "$OG/src/app/meta.ts"
META="$OG/src/app/meta.ts"
BASE='metadataBase: new URL("https://toko.example")'
og() { # nama isi-meta(kosong=tanpa berkas) ok|gagal
  [ -n "$2" ] && printf '%s\n' "$2" > "$META"
  run "$OG"
  if [ "$3" = ok ]; then [ $RC -eq 0 ] && ! has "[og-image]" && ok "$1" || bad "$1 (exit $RC)"
  else [ $RC -eq 1 ] && has "[og-image]" && ok "$1" || bad "$1 (exit $RC)"; fi
  rm -f "$META"
}
og "web tanpa gambar pratinjau gagal" "" gagal
run --json "$OG"; expect "json og-image" 1 '"ok":false' '"rule":"og-image"'
og "openGraph.images + metadataBase lolos" "export const metadata = { $BASE, openGraph: { images: [\"/og.png\"] } };" ok
og "openGraph multibaris bersarang lolos" "export const metadata = {
  $BASE,
  openGraph: {
    siteName: \`Toko \${nama}\`,
    images: [{ url: \"/og.png\", width: 1200 }],
  },
};" ok
og "ninimetadata( saja lolos (sudah berisi metadataBase)" 'export const metadata = ninimetadata({ appName: "Toko", baseUrl: "https://toko.example" });' ok
og "gambar tanpa metadataBase gagal" 'export const metadata = { openGraph: { images: ["/og.png"] } };' gagal
og "metadataBase tanpa gambar gagal" "export const metadata = { $BASE, openGraph: { title: \"Toko\" } };" gagal
og "images di luar openGraph tidak dihitung" "export const metadata = { $BASE, openGraph: { title: \"Toko\" } };
export const config = { images: [] };" gagal
og "komentar tidak dihitung" "// export const metadata = ninimetadata({});
/* $BASE, openGraph: { images: [] } */" gagal
mkdir -p "$OG/src/ui/niniworks"
printf 'export function ninimetadata(a) { return { metadataBase: 1, openGraph: { images: [] } }; }\n' > "$OG/src/ui/niniworks/identity.ts"
og "definisi ninimetadata di kit tidak dihitung" "" gagal
printf 'export default function Image() { return null; }\n' > "$OG/src/app/opengraph-image.tsx"
og "opengraph-image + metadataBase lolos" "export const metadata = { $BASE };" ok
og "opengraph-image tanpa metadataBase gagal" "" gagal
rm "$OG/src/app/opengraph-image.tsx"
: > "$OG/src/app/opengraph-image.png"
og "opengraph-image.png statis dihitung" "export const metadata = { $BASE };" ok
rm "$OG/src/app/opengraph-image.png"
mkdir -p "$OG/public"; : > "$OG/public/opengraph-image.png"
og "opengraph-image di luar app/ tidak dihitung" "export const metadata = { $BASE };" gagal
rm -r "$OG/public"
printf '{ "standard": "2.0.0", "profile": "kiosk", "gaya": "pro" }\n' > "$OG/nini.json"
og "profil kiosk tidak diwajibkan" "" ok

# ---- gambar pratinjau link, situs HTML statis (tanpa Next.js) ----
ST="$T/statis"; mkdir -p "$ST"; cp "$FX/clean/nini.json" "$ST/"
st() { # nama isi-head ok|gagal
  printf '<!doctype html>\n<html lang="id" data-gaya="pro">\n<head>\n%s\n</head>\n<body></body>\n</html>\n' "$2" > "$ST/index.html"
  run "$ST"
  if [ "$3" = ok ]; then [ $RC -eq 0 ] && ! has "[og-image]" && ok "$1" || bad "$1 (exit $RC)"
  else [ $RC -eq 1 ] && has "[og-image]" && ok "$1" || bad "$1 (exit $RC)"; fi
}
st "statis og:image https lolos" '<meta property="og:image" content="https://toko.example/og.png" />' ok
st "statis meta multibaris, content lebih dulu, lolos" '<meta content="https://toko.example/og.jpg?v=1"
  property="og:image">' ok
st "statis tanpa og:image gagal" '<meta property="og:title" content="Toko">' gagal
st "statis og:image relatif gagal" '<meta property="og:image" content="/og.png">' gagal
st "statis og:image http gagal" '<meta property="og:image" content="http://toko.example/og.png">' gagal
st "statis og:image dalam komentar gagal" '<!-- <meta property="og:image" content="https://toko.example/og.png"> -->' gagal
st "statis og:image:width saja tidak dihitung" '<meta property="og:image:width" content="https://toko.example/og.png">' gagal
st "statis data-content tidak dihitung" '<meta property="og:image" data-content="https://toko.example/og.png">' gagal
printf '{ "dependencies": { "next": "16.0.0" } }\n' > "$ST/package.json"
st "proyek Next tidak lolos hanya lewat index.html" '<meta property="og:image" content="https://toko.example/og.png">' gagal
rm "$ST/package.json"; : > "$ST/next.config.mjs"
st "proyek dengan next.config tidak lolos hanya lewat index.html" '<meta property="og:image" content="https://toko.example/og.png">' gagal

# ---- pengecualian metadata gambar server, uji, skrip, dan --security-only ----
EX="$T/ex"; mkdir -p "$EX/src/app" "$EX/tests" "$EX/scripts"
cp "$FX/clean/nini.json" "$EX/"
cp "$FX/clean/src/app/layout.tsx" "$FX/clean/src/app/meta.ts" "$EX/src/app/"
printf 'export default function Image() { return <div style={{ background: "#ff6a00" }}><button>x</button></div>; }\n' > "$EX/src/app/opengraph-image.tsx"
printf 'export default function manifest() { return { background_color: "#fbf8f3", theme_color: "#1f1a14" }; }\n' > "$EX/src/app/manifest.ts"
printf 'export const c = "#ff6a00"; export const b = <button>uji</button>;\n' > "$EX/tests/warna.test.ts"
printf 'export const c = "#1f1a14";\n' > "$EX/scripts/seed.ts"
run "$EX"; expect "metadata gambar, manifest, uji, dan skrip bebas aturan gaya" 0 "LOLOS" "Dilewati" "opengraph-image.tsx" "manifest.ts" "warna.test.ts" "seed.ts"
# rahasia dan query-token tetap tertangkap di berkas yang dikecualikan dari gaya
TOK_EX="ghp_abcdefghijklmnopqrstuvwxyz0123456789"
printf 'export const u = "/x?token=RAHASIA999";\nexport default function Image() { return null; }\n' > "$EX/src/app/opengraph-image.tsx"
run "$EX"; expect "query-token di opengraph-image.tsx tetap gagal" 1 "[query-token]"
has "RAHASIA999" && bad "nilai token query disamarkan di opengraph-image.tsx" || ok "nilai token query disamarkan di opengraph-image.tsx"
printf 'export const t = "%s";\n' "$TOK_EX" > "$EX/scripts/seed.ts"
run "$EX"; expect "secret-token di scripts/seed.ts tetap gagal" 1 "[secret-token]"
has "$TOK_EX" && bad "nilai secret-token disamarkan di scripts/seed.ts" || ok "nilai secret-token disamarkan di scripts/seed.ts"
rm -rf "$EX"

# --security-only untuk aplikasi lama pra-v2
LEG="$T/legacy"; mkdir -p "$LEG/src/app"
printf 'export const b = <button style={{ color: "#123456" }}>x</button>;\n' > "$LEG/src/app/page.tsx"
run --security-only "$LEG"; expect "--security-only lolos tanpa nini.json/data-gaya dan abaikan gaya" 0 "LOLOS"
printf 'export const q = "/x?token=ABC123";\n' > "$LEG/src/app/q.ts"
run --security-only "$LEG"; expect "--security-only tetap tangkap query-token" 1 "[query-token]"
has "ABC123" && bad "--security-only menyamarkan nilai query-token" || ok "--security-only menyamarkan nilai query-token"
rm "$LEG/src/app/q.ts"
printf 'AKIA%s\n' "ABCDEFGHIJKLMNOP" > "$LEG/catatan.txt"
run --security-only "$LEG"; expect "--security-only tetap tangkap secret-token" 1 "[secret-token]"
rm -rf "$LEG"

# ---- kontrak server, data runtime di git, /api/health, db:migrate, dan versi kit ----
SV="$T/svrules"; mkdir -p "$SV/src/app"
cp "$FX/clean/nini.json" "$SV/"
cp "$FX/clean/src/app/layout.tsx" "$FX/clean/src/app/meta.ts" "$SV/src/app/"
printf '"use client";\nimport { createFlows } from "@/ui/niniworks/auth/server/flows";\nexport const C = () => createFlows;\n' > "$SV/src/app/c.tsx"
run "$SV"; expect "server-import-in-client gagal" 1 "[server-import-in-client]"
run --security-only "$SV"; expect "server-import-in-client tetap gagal pada --security-only" 1 "[server-import-in-client]"
rm "$SV/src/app/c.tsx"
printf '"use server";\nexport async function createAccount() {}\n' > "$SV/src/app/a.ts"
run "$SV"; expect "unguarded-admin-export gagal" 1 "[unguarded-admin-export]"
run --security-only "$SV"; expect "unguarded-admin-export tetap gagal pada --security-only" 1 "[unguarded-admin-export]"
rm "$SV/src/app/a.ts"
printf 'export default {};\n' > "$SV/drizzle.config.ts"
printf '{ "scripts": { "build": "next build" } }\n' > "$SV/package.json"
run "$SV"; expect "missing-health dan missing-db-migrate gagal bila drizzle.config ada" 1 "[missing-health]" "[missing-db-migrate]"
mkdir -p "$SV/src/app/api/health"; printf 'export function GET() { return Response.json({ ok: true }); }\n' > "$SV/src/app/api/health/route.ts"
printf '{ "scripts": { "build": "next build", "db:migrate": "drizzle-kit migrate" } }\n' > "$SV/package.json"
run "$SV"; expect "health + db:migrate lengkap lolos" 0 "LOLOS"
mkdir -p "$SV/src/ui/niniworks"; printf ':root {}\n' > "$SV/src/ui/niniworks/tokens.css"
run "$SV"; expect "kit tanpa kit-version.ts memberi peringatan kit-lama" 0 "PERINGATAN" "[kit-lama]" "LOLOS"
printf 'export const NINI_KIT_VERSION = "2.0.0";\n' > "$SV/src/ui/niniworks/kit-version.ts"
run "$SV"; expect "kit versi lama memberi peringatan kit-lama" 0 "PERINGATAN" "[kit-lama]" "2.0.0" "LOLOS"
printf 'export const NINI_KIT_VERSION = "2.1.0";\n' > "$SV/src/ui/niniworks/kit-version.ts"
run "$SV"; [ $RC -eq 0 ] && ! has "[kit-lama]" && ok "kit versi terbaru tanpa peringatan kit-lama" || bad "kit versi terbaru tanpa peringatan kit-lama"
if command -v git >/dev/null 2>&1; then
  mkdir -p "$SV/storage"
  printf 'upload-rahasia\n' > "$SV/storage/foto.jpg"
  ( cd "$SV" && git init -q && git add -f storage/foto.jpg nini.json src drizzle.config.ts package.json && git -c user.email=t@t -c user.name=t commit -qm x )
  run "$SV"; expect "tracked-runtime-data gagal bila storage/ dilacak git" 1 "[tracked-runtime-data]"
  run --security-only "$SV"; expect "tracked-runtime-data tetap gagal pada --security-only" 1 "[tracked-runtime-data]"
fi
rm -rf "$SV"


echo
if [ "$FAILS" -eq 0 ]; then echo "SEMUA LOLOS"; else echo "$FAILS GAGAL"; exit 1; fi
