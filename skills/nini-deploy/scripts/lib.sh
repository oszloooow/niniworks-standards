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

# Satu nama aplikasi: nama folder <app-dir> = nama PM2 = APP_NAME di ecosystem.config.js
# (templat membacanya dari nama folder). Hanya membaca.
check_app_name() {
  local app="$1" name="$2" base lit
  base="$(basename "$app")"
  [ -f "$app/ecosystem.config.js" ] || return 0
  [ "$name" = "$base" ] || die "PM2_APP=$name beda dari nama folder $base. ecosystem.config.js memakai nama folder; hapus PM2_APP atau samakan."
  lit="$(grep -oE "^const APP_NAME = ['\"][^'\"]*['\"]" "$app/ecosystem.config.js" | sed -E "s/^const APP_NAME = ['\"]//; s/['\"]$//" || true)"
  [ -z "$lit" ] || [ "$lit" = "$base" ] || die "APP_NAME '$lit' di ecosystem.config.js beda dari nama folder $base. Pakai templat terbaru (APP_NAME dari nama folder)."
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
# Pilihan OTOMATIS juga melewati rilis yang pernah ditinggalkan lewat rollback (.rolled-back) atau yang
# gagal sebagai tujuan rollback (.rollback-failed, bisa karena gangguan luar seperti DB mati);
# --to tetap boleh memilihnya secara sengaja.
auto_release_ok() { release_ok "$1" "$2" && [ ! -e "$1/releases/$2/.rolled-back" ] && [ ! -e "$1/releases/$2/.rollback-failed" ]; }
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
  if [ -n "$lg" ] && [ "$lg" != "$cur" ] && auto_release_ok "$app" "$lg"; then
    printf '%s' "$lg"; return 0
  fi
  while IFS= read -r r; do
    if [ "$r" \< "$cur" ] && auto_release_ok "$app" "$r"; then printf '%s' "$r"; return 0; fi
  done < <(releases_desc "$app")
  return 1
}

# Pemindai migrasi, DAFTAR IZIN (fail closed): hanya bentuk aditif yang dikenal yang lolos tanpa persetujuan.
# Semua yang lain (termasuk yang tidak bisa dipahami) butuh --approve-destructive-migration.
# Berkas dipecah dulu di penanda "--> statement-breakpoint" (persis seperti drizzle-kit), lalu tiap potongan
# di-tokenisasi: komentar dibuang, isi string dan nama berkutip diganti penanda, dollar-quote dikenali.
sql_scan() {
  # PostgreSQL mengakhiri komentar -- juga pada CR sendirian, sedangkan awk hanya memecah baris di LF:
  # semua CR (termasuk CRLF) dijadikan LF sebelum dipindai. Byte NUL dijadikan \001 agar awk tidak
  # memotong baris; berkas yang memuat \001 (jadi juga NUL) selalu butuh persetujuan.
  LC_ALL=C tr '\r\000' '\n\001' | LC_ALL=C awk '
  function isid(c) { return c ~ /[A-Za-z_]/ || c > "\177" }
  function isidc(c) { return c ~ /[A-Za-z0-9_$]/ || c > "\177" }
  function tok(v) { T[++nt] = v }
  function snip(s) {
    if (sl >= 60) return
    if (s ~ /^[ \t\r\f]+$/) { if (sl == 0 || last == " ") return; s = " " }
    last = substr(s, length(s), 1); buf = buf s; sl += length(s)
  }
  function at(i, s,   k, m) { m = length(s); for (k = 1; k <= m; k++) if (ch[i + k - 1] != substr(s, k, 1)) return 0; return 1 }
  function dtag(i,   j, s) {
    j = i + 1
    if (ch[j] == "$") return "$$"
    if (!isid(ch[j])) return ""
    s = "$"
    while (j <= n && (isid(ch[j]) || ch[j] ~ /[0-9]/)) { s = s ch[j]; j++ }
    return ch[j] == "$" ? s "$" : ""
  }
  function word(k) { return k <= nt && (T[k] == "\"" || T[k] ~ /^[A-Z_]/ || T[k] > "\177") }
  function name(k) { if (!word(k)) return 0; k++; while (T[k] == "." && word(k + 1)) k += 2; return k }
  function close_at(k,   d) {
    if (T[k] != "(") return 0
    d = 0
    for (; k <= nt; k++) { if (T[k] == "(") d++; else if (T[k] == ")") { d--; if (d == 0) return k } }
    return 0
  }
  # Panggilan fungsi: nama diikuti "(". Hanya now() dan gen_random_uuid() (tanpa skema) yang diizinkan;
  # CURRENT_TIMESTAMP(n), nama tipe, dan tipe setelah "::" bukan panggilan. Di dalam CHECK (ext=1) juga
  # fungsi bawaan tanpa efek samping yang lazim dan kata kunci yang diikuti "(" (IN, AND, OR, NOT, ...).
  function is_call(k, ext) {
    if (T[k + 1] != "(" || !word(k)) return 0
    if (T[k - 1] == ":") return 0
    if (T[k] ~ /^(CHARACTER|VARYING|VARCHAR|CHAR|NUMERIC|DECIMAL|TIMESTAMP|TIME|BIT|INTERVAL)$/) return 0
    if (T[k - 1] == ".") return 1
    if (T[k] == "NOW" || T[k] == "GEN_RANDOM_UUID" || T[k] == "CURRENT_TIMESTAMP") return 0
    if (ext && T[k] ~ /^(LENGTH|CHAR_LENGTH|LOWER|UPPER|TRIM|COALESCE|IN|AND|OR|NOT|BETWEEN|IS|ANY|ALL|WHEN|THEN|ELSE)$/) return 0
    return 1
  }
  # Ekspresi CHECK dijalankan atas baris yang sudah ada: panggilan fungsi di dalamnya dibatasi.
  function check_ok(s, f,   k, e, j) {
    for (k = s; k <= f; k++) {
      if (T[k] != "CHECK") continue
      e = close_at(k + 1); if (!e || e > f) return 0
      for (j = k + 2; j < e; j++) if (is_call(j, 1)) return 0
      k = e
    }
    return 1
  }
  # Ekspresi DEFAULT atau GENERATED pada ADD kolom dijalankan atas baris yang sudah ada.
  function default_calls(s, f,   k, on, d, e, j) {
    on = 0; d = 0
    for (k = s; k <= f; k++) {
      if (T[k] == "(") d++
      else if (T[k] == ")") d--
      if (d == 0 && T[k] ~ /^(REFERENCES|CHECK|CONSTRAINT|UNIQUE|PRIMARY|COLLATE)$/) on = 0
      if (T[k] == "DEFAULT" || T[k] == "GENERATED") { on = 1; continue }
      # IDENTITY (sequence name "x" INCREMENT BY 1 ...): hanya nama, angka, "-" dan "." di dalamnya.
      if (on && T[k] == "IDENTITY" && T[k + 1] == "(") {
        e = close_at(k + 1); if (!e || e > f) return 1
        for (j = k + 2; j < e; j++) if (!(word(j) || T[j] == "N" || T[j] == "-" || T[j] == ".") || T[j + 1] == "(") return 1
        k = e; on = 0; continue
      }
      if (on && T[k] != "AS" && T[k] != "ALWAYS" && is_call(k)) return 1
    }
    return 0
  }
  function action(s, f, only_constraint) {
    if (only_constraint) return T[s] == "ADD" && T[s + 1] == "CONSTRAINT" && f > s + 1 && T[s + 3] != "EXCLUDE" && check_ok(s, f)
    if (T[s] == "ADD") {
      if (T[s + 1] == "CONSTRAINT" && T[s + 3] == "EXCLUDE") return 0
      if (T[s + 1] ~ /^(CONSTRAINT|PRIMARY|UNIQUE|FOREIGN|CHECK)$/) return f > s && check_ok(s, f)
      return f > s && !default_calls(s, f) && check_ok(s, f)
    }
    if (T[s] != "ALTER") return 0
    s++; if (T[s] == "COLUMN") s++
    if (!word(s)) return 0
    s++
    if (T[s] == "SET" && T[s + 1] == "DEFAULT") return f > s + 1
    if (T[s] == "DROP" && T[s + 1] == "DEFAULT") return f == s + 1
    if (T[s] == "DROP" && T[s + 1] == "NOT" && T[s + 2] == "NULL") return f == s + 2
    return 0
  }
  function alter_table(k, e, only_constraint,   s, d, count) {
    if (T[k] != "ALTER" || T[k + 1] != "TABLE") return 0
    k += 2
    if (T[k] == "IF" && T[k + 1] == "EXISTS") k += 2
    if (T[k] == "ONLY") k++
    k = name(k); if (!k) return 0
    if (T[k] == "*") k++
    if (k > e) return 0
    s = k; d = 0; count = 0
    for (; k <= e; k++) {
      if (T[k] == "(" || T[k] == "[") d++
      else if (T[k] == ")" || T[k] == "]") { d--; if (d < 0) return 0 }
      else if (T[k] == "," && d == 0) { if (!action(s, k - 1, only_constraint)) return 0; s = k + 1; count++ }
    }
    if (d != 0 || !action(s, e, only_constraint)) return 0
    if (only_constraint && count > 0) return 0
    return 1
  }
  function do_block(   k) {
    if (T[2] != "{" || T[3] != "BEGIN") return 0
    for (k = 4; k <= nt && T[k] != ";"; k++) ;
    if (k > nt || !alter_table(4, k - 1, 1)) return 0
    if (!(T[k+1] == "EXCEPTION" && T[k+2] == "WHEN" && T[k+3] == "DUPLICATE_OBJECT" && T[k+4] == "THEN" && T[k+5] == "NULL" && T[k+6] == ";" && T[k+7] == "END")) return 0
    k += 8
    if (T[k] == ";") k++
    if (T[k] != "}") return 0
    k++
    if (T[k] == "LANGUAGE" && T[k+1] == "PLPGSQL") k += 2
    return k > nt
  }
  # CREATE INDEX: ekspresi indeks dan WHERE parsial dihitung atas baris yang sudah ada, jadi panggilan
  # dibatasi sama seperti di CHECK (lower, upper, coalesce, length, trim, ... boleh). Nama tabel setelah ON,
  # metode setelah USING, serta INCLUDE ( dan WITH ( bukan panggilan.
  function create_index(k) {
    for (; k <= nt; k++) {
      if (T[k] == "ON") { k++; if (T[k] == "ONLY") k++; k = name(k); if (!k) return 0; k--; continue }
      if (T[k] == "USING") { if (!word(k + 1)) return 0; k++; continue }
      if (T[k] == "INCLUDE" || T[k] == "WITH") continue
      if (is_call(k, 1)) return 0
    }
    return 1
  }
  function create(   k) {
    k = 2
    if ((T[k] == "TEMP" || T[k] == "TEMPORARY" || T[k] == "UNLOGGED") && T[k+1] == "TABLE") k++
    if (T[k] == "TABLE") {
      k++
      if (T[k] == "IF" && T[k+1] == "NOT" && T[k+2] == "EXISTS") k += 3
      k = name(k); if (!k) return 0
      k = close_at(k); if (!k) return 0
      k++
      if (T[k] == "PARTITION" && T[k+1] == "BY") { k = close_at(k + 3); if (!k) return 0; k++ }
      if (T[k] == "WITH") { k = close_at(k + 1); if (!k) return 0; k++ }
      return k > nt
    }
    if (T[2] == "INDEX") return create_index(3)
    if (T[2] == "UNIQUE" && T[3] == "INDEX") return create_index(4)
    return T[2] == "TYPE" || T[2] == "SEQUENCE" || T[2] == "SCHEMA"
  }
  # Hanya INSERT INTO t (kolom, ...) VALUES (...)[, (...)] [ON CONFLICT ... DO NOTHING], tanpa panggilan
  # fungsi. Daftar kolom harus nama polos (boleh berkutip) dipisah koma.
  function insert_values(   k, e, j) {
    k = name(3); if (!k) return 0
    e = close_at(k); if (!e) return 0
    for (j = k + 1; j < e; j += 2) if (!word(j) || (j + 1 < e && T[j + 1] != ",")) return 0
    if (j != e + 1) return 0
    k = e
    if (T[k + 1] != "VALUES") return 0
    k += 2
    while (1) {
      e = close_at(k); if (!e) return 0
      for (j = k + 1; j < e; j++) {
        if (T[j] ~ /^(SELECT|WITH|DELETE|UPDATE|TRUNCATE|DROP|ALTER)$/) return 0
        if (is_call(j)) return 0
      }
      k = e + 1
      if (T[k] != ",") break
      k++
    }
    if (k > nt) return 1
    if (T[k] != "ON" || T[k + 1] != "CONFLICT") return 0
    k += 2
    if (T[k] == "(") { k = close_at(k); if (!k) return 0; k++ }
    else if (T[k] == "ON" && T[k + 1] == "CONSTRAINT") k = name(k + 2)
    return k && T[k] == "DO" && T[k + 1] == "NOTHING" && k + 1 == nt
  }
  function safe(   k) {
    if (bad) return 0
    if (T[1] == "CREATE") return create()
    if (T[1] == "ALTER" && T[2] == "TABLE") return alter_table(1, nt, 0)
    if (T[1] == "ALTER" && T[2] == "TYPE") { k = name(3); return k && T[k] == "ADD" && T[k+1] == "VALUE" }
    if (T[1] == "COMMENT" && T[2] == "ON") return 1
    if (T[1] == "INSERT" && T[2] == "INTO") return insert_values()
    if (T[1] == "DO") return do_block()
    return 0
  }
  function report(s) { found = 1; print s }
  function end_stmt() {
    if (nt > 0 && !safe()) { sub(/ +$/, "", buf); report(buf) }
    split("", T); nt = 0; bad = 0; buf = ""; sl = 0; last = ""
  }
  function end_chunk() {
    if (st != 0 || indo) { report("(string, komentar, atau blok tidak tertutup) " buf); bad = 1; split("", T); nt = 0 }
    st = 0; indo = 0
    end_stmt()
  }
  function lex(text,   i, start, c, d, t, j, w, incomment) {
    n = split(text, ch, "")
    i = 1
    while (i <= n) {
      start = i; c = ch[i]; d = ch[i + 1]; incomment = 0
      if (st == 0) {
        if (indo && c == "$" && at(i, dotag)) { tok("}"); indo = 0; i += length(dotag) }
        else if (c == "-" && d == "-") { if (indo && index(substr(text, i), dotag)) bad = 1; break }
        else if (c == "/" && d == "*") { st = 2; depth = 1; i += 2; incomment = 1; snip(" ") }
        else if (c == " " || c == "\t" || c == "\r" || c == "\f") i++
        else if (c == "\047") { st = 1; esc = 0; tok("\047"); i++ }
        else if (c == "\"") { st = 4; tok("\""); i++ }
        else if (c == "$") {
          t = dtag(i)
          if (t == "") { tok("$"); i++ }
          else if (nt == 1 && T[1] == "DO" && !indo) { indo = 1; dotag = t; tok("{"); i += length(t) }
          else { st = 3; tag = t; tok("$$"); i += length(t) }
        }
        else if (isid(c)) {
          j = i; while (j <= n && isidc(ch[j])) j++
          w = toupper(substr(text, i, j - i)); i = j
          if (w == "E" && ch[i] == "\047") { st = 1; esc = 1; tok("\047"); i++ } else tok(w)
        }
        else if (c ~ /[0-9]/) { while (i <= n && ch[i] ~ /[A-Za-z0-9_.]/) i++; tok("N") }
        else if (c == ";") { if (indo) tok(";"); else { i++; snip(";"); end_stmt(); continue } i++ }
        else { tok(c); i++ }
      } else if (st == 2) {
        incomment = 1
        if (indo && c == "$" && at(i, dotag)) bad = 1
        if (c == "/" && d == "*") { depth++; i += 2 }
        else if (c == "*" && d == "/") { depth--; i += 2; if (depth == 0) st = 0 }
        else i++
      } else if (st == 3) {
        if (c == "$" && at(i, tag)) { st = 0; i += length(tag) } else i++
      } else {
        if (indo && c == "$" && at(i, dotag)) bad = 1
        if (st == 1 && esc && c == "\\") i += 2
        else if ((st == 1 && c == "\047") || (st == 4 && c == "\"")) { if (d == c) i += 2; else { st = 0; i++ } }
        else i++
      }
      if (!incomment && sl < 60) snip(substr(text, start, i - start > 60 ? 60 : i - start))
    }
    if (sl < 60) snip(" ")
  }
  {
    if (NR == 1) sub(/^\357\273\277/, "")
    if (index($0, "\001") && !nul) { nul = 1; report("(berkas memuat byte NUL)") }
    np = split($0, part, "--> statement-breakpoint")
    if (np == 0) lex("")
    for (p = 1; p <= np; p++) { lex(part[p]); if (p < np) end_chunk() }
  }
  END { end_chunk(); exit (found ? 3 : 0) }
  '
}

# Membaca SQL dari stdin. Keluar 0 (benar) bila butuh persetujuan dan mencetak awal tiap pernyataannya.
sql_is_destructive() {
  local rc=0
  sql_scan || rc=$?
  case "$rc" in
    0) return 1 ;;
    3) return 0 ;;
    *) echo "(pemindaian gagal, dianggap perlu persetujuan)"; return 0 ;;
  esac
}

# Pindai migrasi baru (belum ada atau berbeda dari rilis sebelumnya) di folder migrasi $3 (bawaan drizzle).
# Mencetak "berkas: awal pernyataan" untuk tiap temuan; mengembalikan 0 bila ada temuan.
scan_destructive() {
  local newdir="$1" olddir="$2" outdir="${3:-drizzle}" f old found=1 out line
  for f in "$newdir/$outdir"/*.sql; do
    [ -f "$f" ] || continue
    old="$olddir/$outdir/$(basename "$f")"
    if [ -n "$olddir" ] && [ -f "$old" ] && cmp -s "$f" "$old"; then continue; fi
    if out="$(sql_is_destructive <"$f")"; then
      found=0
      while IFS= read -r line; do printf '  %s: %s\n' "$(basename "$f")" "$line"; done <<<"$out"
    fi
  done
  return "$found"
}

# Buang komentar JavaScript tanpa merusak string (mis. "postgres://..."), lalu gabungkan baris.
js_strip_comments() {
  LC_ALL=C awk '
  { n = split($0, ch, ""); i = 1
    while (i <= n) {
      c = ch[i]; d = ch[i + 1]
      if (st == "c") { if (c == "*" && d == "/") { st = ""; i += 2; printf " " } else i++; continue }
      if (st != "") { printf "%s", c; if (c == "\\") { printf "%s", d; i += 2; continue } if (c == st) st = ""; i++; continue }
      if (c == "/" && d == "/") break
      if (c == "/" && d == "*") { st = "c"; i += 2; continue }
      if (c == "\"" || c == "\047" || c == "`") st = c
      printf "%s", c; i++
    }
    if (st != "c" && st != "`") st = ""
    printf " "
  }' "$1"
}

# Folder keluaran migrasi dari drizzle.config.* (bawaan drizzle). Bila kunci out ada tetapi bukan string
# polos, berhenti dengan pesan jelas (tidak diam-diam memakai bawaan). Menolak jalur absolut atau keluar repo.
drizzle_out_dir() {
  local dir="$1" cfg out="drizzle" flat keys vals nk nv uniq
  local key="(^|[^A-Za-z0-9_\$.])out[\"']?[[:space:]]*:"
  local lit="(\"[^\"\\]*\"|'[^'\\]*'|\`[^\`\$\\]*\`)"
  for cfg in "$dir"/drizzle.config.ts "$dir"/drizzle.config.js "$dir"/drizzle.config.mjs "$dir"/drizzle.config.cjs "$dir"/drizzle.config.json; do
    [ -f "$cfg" ] || continue
    flat="$(js_strip_comments "$cfg")"
    if printf '%s\n' "$flat" | grep -qE "\[[[:space:]]*[\"'\`]out[\"'\`][[:space:]]*\]"; then
      die "out di $(basename "$cfg") ditulis sebagai kunci terhitung; harus out: berupa string polos."
    fi
    keys="$(printf '%s\n' "$flat" | grep -oE "$key" || true)"
    vals="$(printf '%s\n' "$flat" | grep -oE "$key[[:space:]]*$lit[[:space:]]*([,}]|\$)" || true)"
    nk="$(printf '%s' "$keys" | grep -c . || true)"
    nv="$(printf '%s' "$vals" | grep -c . || true)"
    if printf '%s\n' "$flat" | grep -qE '[{,][[:space:]]*out[[:space:]]*[,}]' || [ "$nk" != "$nv" ]; then
      die "out di $(basename "$cfg") harus berupa string polos (contoh out: \"./drizzle\"), bukan variabel atau ekspresi."
    fi
    if [ "$nv" -gt 0 ]; then
      uniq="$(printf '%s\n' "$vals" | sed -E "s/^[^:]*:[[:space:]]*.//; s/.[[:space:]]*[,}]?\$//" | sort -u)"
      [ "$(printf '%s\n' "$uniq" | grep -c .)" = "1" ] || die "out di $(basename "$cfg") muncul lebih dari sekali dengan nilai berbeda; harus satu string polos."
      out="$uniq"
    fi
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
