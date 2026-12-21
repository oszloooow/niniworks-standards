#!/usr/bin/env bash
# Uji skrip deploy dan server dengan shim pm2, nginx, pg_dump, curl, git di PATH.
# Tidak menyentuh server, jaringan, repo ini, atau HOME asli. Jalankan: bash tests/scripts.sh
set -u
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
D="$REPO/skills/nini-deploy/scripts"
S="$REPO/skills/nini-server/scripts"
DT="$REPO/skills/nini-deploy/templates"
FAILS=0
ROOT="$(mktemp -d)"
trap 'rm -rf "$ROOT"' EXIT
ok() { echo "OK   $1"; }
bad() { echo "FAIL $1"; FAILS=$((FAILS+1)); }
assert() { local d="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$d"; else bad "$d"; fi; }
assert_not() { local d="$1"; shift; if "$@" >/dev/null 2>&1; then bad "$d"; else ok "$d"; fi; }

# Sandi di .env di-encode (%3A = ':', %40 = '@'); sandi aslinya: s3:cr3t@PLANTED-Zq9
SECRET="s3%3Acr3t%40PLANTED-Zq9"
PGPASS_LINE='*:*:*:dbuser:s3\:cr3t@PLANTED-Zq9'
REL0="20240101000000-old"
SCRIPTS="$D/deploy.sh $D/rollback.sh $D/adopt-existing.sh $D/lib.sh $S/common.sh $S/backup.sh $S/restore.sh $S/server-audit.sh"

# ---------- shim generik ----------
mkshims() {
  local b="$1"; mkdir -p "$b"
  cat >"$b/fake" <<'EOF'
#!/usr/bin/env bash
n="$(basename "$0")"
echo "$n $*" >>"${FAKE_LOG:-/dev/null}"
pgenv() {
  echo "pgenv: PGHOST=${PGHOST:-} PGPORT=${PGPORT:-} PGUSER=${PGUSER:-} PGDATABASE=${PGDATABASE:-} PGSSLMODE=${PGSSLMODE:-}" >>"$FAKE_LOG"
  case "${PGDATABASE:-}" in *://*) echo "pgenv: BADDB" >>"$FAKE_LOG" ;; esac
  [ -n "${PGPASSWORD:-}" ] && echo "pgenv: PGPASSWORD_SET" >>"$FAKE_LOG"
  if [ -n "${PGPASSFILE:-}" ] && [ -f "$PGPASSFILE" ]; then
    m="$(stat -c %a "$PGPASSFILE" 2>/dev/null || stat -f %Lp "$PGPASSFILE")"
    echo "pgenv: PASSFILE_MODE=$m" >>"$FAKE_LOG"
    [ "$(cat "$PGPASSFILE")" = "${FAKE_PGPASS_LINE:-}" ] && echo "pgenv: PASSFILE_OK" >>"$FAKE_LOG"
    echo "$PGPASSFILE" >"$FAKE_LOG.passfile"
  fi
}
case "$n" in
  git)
    [ "${1:-}" = "-C" ] && shift 2
    case "$*" in
      "rev-parse --is-inside-work-tree") echo true ;;
      "rev-parse --abbrev-ref HEAD") echo "${FAKE_BRANCH:-feature/x}" ;;
      "rev-parse --short HEAD") echo abc1234 ;;
      "status --porcelain") [ -n "${FAKE_DIRTY:-}" ] && echo " M file.ts"; exit 0 ;;
      "ls-tree -r --name-only HEAD -- storage") [ -n "${FAKE_TRACKED_STORAGE:-}" ] && echo "storage/foto.jpg"; exit 0 ;;
      archive*) tar -c -C "$FAKE_SRC" . ;;
      *) exit 0 ;;
    esac ;;
  npm)
    case "$*" in
      "ci"*) mkdir -p node_modules ;;
      "run build"*) echo "node_opts=${NODE_OPTIONS:-}" >>"${FAKE_LOG:-/dev/null}"; while [ -e "${FAKE_HOLD:-/nonexistent}" ]; do /bin/sleep 0.1; done; mkdir -p .next ;;
      "run db:migrate"*) exit "${FAKE_MIGRATE_RC:-0}" ;;
    esac ;;
  curl)
    # tunggu (maks. 10 dtk) sampai pembaca stdout menutup pipa, supaya uji pipa putus deterministik
    if [ -n "${FAKE_CURL_WAIT:-}" ]; then for _ in $(seq 1 100); do [ -e "$FAKE_CURL_WAIT" ] && break; /bin/sleep 0.1; done; fi
    if [ "${FAKE_CURL:-ok}" = ok ]; then echo '{"ok":true}'; else exit 22; fi ;;
  pg_dump)
    f=""; while [ $# -gt 0 ]; do [ "$1" = "-f" ] && f="$2"; shift; done
    pgenv
    [ -n "${FAKE_PGDUMP_FAIL:-}" ] && exit 1
    echo PGDMP-fake >"$f" ;;
  pg_restore)
    if [ "${1:-}" = "--list" ]; then head -c5 "$2" | grep -q PGDMP || exit 1; echo "; archive list"
    else
      pgenv
      if [ -n "${FAKE_PGRESTORE_FAIL:-}" ]; then echo "pg_restore: error: boom" >&2; exit 1; fi
      echo "-- sql"
    fi ;;
  psql) pgenv; cat >/dev/null ;;
  sudo) exit 99 ;;
  sleep) exit 0 ;;
  nginx) echo "nginx: configuration file test is successful" >&2 ;;
  pm2)
    case "$*" in
      jlist) echo '[{"name":"app","pm2_env":{"status":"online"}}]' ;;
      status|ls) echo "app online" ;;
      *reload*|*startOrReload*)
        if [ -n "${FAKE_PM2_SIGNAL:-}" ] && [ ! -e "$FAKE_LOG.sig" ]; then : >"$FAKE_LOG.sig"; kill -"$FAKE_PM2_SIGNAL" "$PPID"; fi
        if [ -n "${FAKE_PM2_FAIL:-}" ]; then
          c="$FAKE_LOG.pm2n"; k=$(( $(cat "$c" 2>/dev/null || echo 0) + 1 )); echo "$k" >"$c"
          if [ "$FAKE_PM2_FAIL" = always ] || [ "$k" -le 1 ]; then exit 1; fi
        fi ;;
    esac ;;
  ufw) echo "Status: active" ;;
  fail2ban-client) echo "Number of jail: 1" ;;
  ss) echo "LISTEN 0 511 127.0.0.1:3100 0.0.0.0:*" ;;
  apt|apt-get) echo "libfoo/stable-security 1.2 amd64 [upgradable from: 1.1]" ;;
  openssl) echo "notAfter=Jan  1 00:00:00 2030 GMT"; exit 0 ;;
esac
exit 0
EOF
  chmod +x "$b/fake"
  local x
  for x in git npm curl pg_dump pg_restore psql sudo sleep nginx pm2 ufw fail2ban-client ss apt apt-get openssl; do
    ln -sf fake "$b/$x"
  done
}

setup() {
  T="$(mktemp -d "$ROOT/t.XXXXXX")"
  mkshims "$T/bin"
  mkdir -p "$T/home" "$T/src/drizzle" "$T/app/shared" "$T/app/releases/$REL0/.next" "$T/app/releases/$REL0/drizzle" "$T/app/backups"
  echo '{"scripts":{"db:migrate":"drizzle-kit migrate"}}' >"$T/src/package.json"
  echo "CREATE TABLE a (id int);" | tee "$T/src/drizzle/0001.sql" >"$T/app/releases/$REL0/drizzle/0001.sql"
  printf 'DATABASE_URL=postgresql://dbuser:%s@127.0.0.1:5432/app_prod?sslmode=require\nBETTER_AUTH_SECRET=%s-auth\nAPP_URL=https://app.test\nPORT=3100\n' "$SECRET" "$SECRET" >"$T/app/shared/.env"
  chmod 600 "$T/app/shared/.env"
  ln -s "releases/$REL0" "$T/app/current"
  : >"$T/calls.log"
  unset FAKE_PM2_SIGNAL FAKE_BRANCH FAKE_DIRTY FAKE_TRACKED_STORAGE FAKE_CURL FAKE_PGDUMP_FAIL FAKE_MIGRATE_RC FAKE_PM2_FAIL FAKE_PGRESTORE_FAIL FAKE_HOLD FAKE_CURL_WAIT NINI_BACKUP_HOOK HEALTH_URL
  IN=""
}
run() {
  local -a pre=()
  command -v perl >/dev/null 2>&1 && pre=(perl -e '$SIG{HUP}="DEFAULT"; exec @ARGV' --)
  (cd "$T" && printf '%s' "$IN" | env PATH="$T/bin:$PATH" HOME="$T/home" FAKE_LOG="$T/calls.log" FAKE_SRC="$T/src" FAKE_PGPASS_LINE="$PGPASS_LINE" \
    HEALTH_RETRIES=2 HEALTH_DELAY=0 "${pre[@]}" "$@") >"$T/out" 2>&1
  RC=$?
}
cur() { readlink "$T/app/current"; }
called() { grep -q "$1" "$T/calls.log"; }
ncalls() { grep -c "$1" "$T/calls.log" || true; }
lineno() { grep -n "$1" "$T/calls.log" | head -1 | cut -d: -f1; }
out_has() { local a="$1"; [ "$a" = "-i" ] && { shift; a="$1"; }; grep -qi -- "$a" "$T/out"; }
dep() { run bash "$D/deploy.sh" "$T/app" --source "$T/src" "$@"; }
rel_n() { ls "$T/app/releases" | wc -l | tr -d ' '; }
no_secret() { ! grep -q PLANTED "$T/out" && ! grep -q PLANTED "$T/calls.log"; }
YD="deploy
"

# ---------- 1. sintaks, shellcheck, larangan ----------
if command -v shellcheck >/dev/null 2>&1; then HAVE_SC=1; else HAVE_SC=0; echo "SKIP shellcheck tidak terpasang: pemeriksaan shellcheck dilewati (pasang shellcheck untuk cakupan penuh)"; fi
for f in $SCRIPTS; do
  if [ ! -f "$f" ]; then bad "ada: $f"; continue; fi
  assert "bash -n $(basename "$f")" bash -n "$f"
  [ "$HAVE_SC" -eq 1 ] && assert "shellcheck $(basename "$f")" shellcheck -x "$f"
  assert_not "$(basename "$f"): tanpa eval" grep -nE '(^|[;&|[:space:]])eval[[:space:]]' "$f"
  assert_not "$(basename "$f"): tanpa curl|sh" grep -nE '(curl|wget).*\|[[:space:]]*(ba)?sh' "$f"
  assert_not "$(basename "$f"): tanpa sudo dijalankan" grep -nE '^[[:space:]]*(sudo|if sudo|.*\$\(sudo)[[:space:]]' "$f"
  assert "$(basename "$f"): set -euo pipefail" grep -q 'set -euo pipefail' "$f"
  assert_not "$(basename "$f"): tanpa git push" grep -nE '^[^#]*git[^#]* push' "$f"
  assert_not "$(basename "$f"): tanpa PGPASSWORD" grep -nE '^[^#]*PGPASSWORD=' "$f"
done
[ -f "$D/deploy.sh" ] && [ -f "$S/common.sh" ] || { echo; echo "$FAILS GAGAL (skrip belum ada)"; exit 1; }
for f in deploy.sh rollback.sh adopt-existing.sh; do assert "$f: set +x (tracing mati)" grep -q '^set +x' "$D/$f"; done
for f in backup.sh restore.sh; do assert "$f: set +x (tracing mati)" grep -q '^set +x' "$S/$f"; done

# ---------- 2. deploy: dry-run ----------
setup; dep
assert "deploy dry-run keluar 0" test "$RC" -eq 0
assert "deploy dry-run menyebut DRY-RUN" out_has "DRY-RUN"
assert "deploy dry-run: current tidak berubah" test "$(cur)" = "releases/$REL0"
assert "deploy dry-run: tidak ada rilis baru" test "$(rel_n)" = "1"
assert_not "deploy dry-run: tidak memanggil pm2, npm, pg_dump, curl" grep -qE '^(pm2|npm|pg_dump|curl) ' "$T/calls.log"
assert "deploy dry-run: tanpa kunci tertinggal" test ! -e "$T/app/shared/.nini.lock"
assert "deploy dry-run: rencana menjelaskan deploy pertama (pm2 stop, bukan symlink)" bash -c "grep -qi 'pm2 stop' '$T/out'"
setup; dep --dry-run
assert "deploy --dry-run diterima (tanpa efek)" bash -c "[ $RC -eq 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ]"
setup; IN="$YD"; dep --dry-run --yes
assert "deploy --dry-run bersama --yes ditolak" test "$RC" -ne 0

# ---------- 3. deploy: penolakan ----------
setup; export FAKE_DIRTY=1; IN="$YD"; dep --yes
assert "deploy menolak pohon kotor" test "$RC" -ne 0
assert "deploy kotor: current tetap" test "$(cur)" = "releases/$REL0"
setup; export FAKE_BRANCH=main; IN="$YD"; dep --yes
assert "deploy menolak branch main" test "$RC" -ne 0
assert "deploy main: current tetap" test "$(cur)" = "releases/$REL0"
setup; export FAKE_BRANCH=main; IN="$YD"; dep --yes --allow-main
assert "deploy main dengan --allow-main jalan dan memberi peringatan" bash -c "[ $RC -eq 0 ] && grep -qi 'PERINGATAN' '$T/out'"
setup; export FAKE_DIRTY=1; IN="$YD"; dep --yes --allow-dirty
assert "deploy kotor dengan --allow-dirty jalan dan memberi peringatan" bash -c "[ $RC -eq 0 ] && grep -qi 'PERINGATAN' '$T/out'"
setup; export FAKE_BRANCH=HEAD; IN="$YD"; dep --yes
assert "deploy menolak detached HEAD" bash -c "[ $RC -ne 0 ] && grep -qi 'detached' '$T/out' && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ]"
setup; chmod 644 "$T/app/shared/.env"; IN="$YD"; dep --yes
assert "deploy menolak .env dengan izin longgar" test "$RC" -ne 0
assert "deploy .env longgar: tidak ada perubahan" test "$(cur)" = "releases/$REL0"
setup; rm "$T/app/current"; mkdir "$T/app/current"; IN="$YD"; dep --yes
assert "deploy menolak current yang berupa folder asli" bash -c "[ $RC -ne 0 ] && [ -d '$T/app/current' ] && [ ! -L '$T/app/current' ]"
setup; echo '{"scripts":{}}' >"$T/src/package.json"; IN="$YD"; dep
assert "deploy menolak bila skrip db:migrate tidak ada, dengan pesan jelas" bash -c "[ $RC -ne 0 ] && grep -q 'db:migrate' '$T/out' && grep -q 'drizzle-kit migrate' '$T/out'"
setup; sed -i.bak '/^PORT=/d' "$T/app/shared/.env"; rm -f "$T/app/shared/.env.bak"; IN="$YD"; dep --yes
assert "deploy menolak bila PORT tidak ada di .env (tanpa bawaan)" bash -c "[ $RC -ne 0 ] && grep -q 'PORT' '$T/out' && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ]"

# ---------- 4. deploy: konfirmasi ----------
setup; IN=""; dep --yes
assert "deploy --yes tanpa ketikan konfirmasi ditolak" test "$RC" -ne 0
assert "deploy tanpa konfirmasi: tidak ada rilis baru" test "$(rel_n)" = "1"
setup; IN="ya
"; dep --yes
assert "deploy dengan konfirmasi salah ditolak" test "$RC" -ne 0
setup; IN="$YD"; dep
assert "deploy tanpa --yes tidak mengubah" test "$(cur)" = "releases/$REL0"

# ---------- 5. deploy: sukses ----------
setup; IN="$YD"; dep --yes
assert "deploy sukses keluar 0" test "$RC" -eq 0
assert "deploy: current menunjuk rilis baru" bash -c "[ \"\$(readlink '$T/app/current')\" != 'releases/$REL0' ]"
assert "deploy: rilis lama tetap ada" test -d "$T/app/releases/$REL0"
assert "deploy: cadangan dibuat di backups" bash -c "ls '$T/app/backups'/*.dump"
B="$(lineno '^pg_dump')"; M="$(lineno 'npm run db:migrate')"
assert "deploy: pg_dump sebelum migrasi" bash -c "[ -n '$B' ] && [ -n '$M' ] && [ '$B' -lt '$M' ]"
assert "deploy: pm2 dimuat ulang" called '^pm2 .*\(reload\|startOrReload\)'
assert "deploy: curl health memakai --max-time" called '^curl .*--max-time .*api/health'
assert "deploy: health memakai PORT dari .env" called 'curl .*127.0.0.1:3100/api/health'
assert "deploy: mencetak jalur restore" out_has "restore.sh"
assert "deploy: tidak pernah git push" bash -c "! grep -q 'push' '$T/calls.log'"
assert "deploy: .last-good dicatat setelah health lolos" bash -c "[ \"\$(cat '$T/app/shared/.last-good')\" = \"\$(basename \"\$(readlink '$T/app/current')\")\" ]"
assert "deploy: kunci dilepas setelah selesai" test ! -e "$T/app/shared/.nini.lock"
assert "deploy: tanpa link sementara tertinggal" bash -c "[ -z \"\$(ls -a '$T/app' | grep '^\\.current\\.new')\" ]"

# ---------- 5b. C1: URL database dipecah, sandi lewat PGPASSFILE ----------
assert "pg_dump menerima PGHOST/PGPORT/PGUSER/PGDATABASE/PGSSLMODE terpisah" called 'pgenv: PGHOST=127.0.0.1 PGPORT=5432 PGUSER=dbuser PGDATABASE=app_prod PGSSLMODE=require'
assert "PGDATABASE bukan URI" bash -c "! grep -q 'BADDB' '$T/calls.log'"
assert "sandi di PGPASSFILE izin 600 dengan isi benar (didecode, ':' di-escape)" bash -c "grep -q 'PASSFILE_MODE=600' '$T/calls.log' && grep -q 'PASSFILE_OK' '$T/calls.log'"
assert "PGPASSWORD tidak dipakai" bash -c "! grep -q PGPASSWORD_SET '$T/calls.log'"
assert "PGPASSFILE dihapus setelah selesai" bash -c "f=\$(cat '$T/calls.log.passfile'); [ -n \"\$f\" ] && [ ! -e \"\$f\" ]"
assert "sandi tidak ada di keluaran maupun argumen" no_secret
setup; { echo 'DATABASE_URL=postgresql://u2:p%40ss@/dbsock?host=/var/run/postgresql'; echo PORT=3100; } >"$T/app/shared/.env"; chmod 600 "$T/app/shared/.env"
run bash "$S/backup.sh" --env-file "$T/app/shared/.env" --dir "$T/bk" --yes
assert "URL soket unix (?host=) dipecah ke PGHOST" bash -c "[ $RC -eq 0 ] && grep -q 'PGHOST=/var/run/postgresql PGPORT= PGUSER=u2 PGDATABASE=dbsock' '$T/calls.log'"
setup; printf 'DATABASE_URL=postgres://u3@[::1]:6543/d3\n' >"$T/app/shared/.env"; chmod 600 "$T/app/shared/.env"
run bash "$S/backup.sh" --env-file "$T/app/shared/.env" --dir "$T/bk" --yes
assert "URL tanpa sandi dan host IPv6 diparse, tanpa PASSFILE" bash -c "[ $RC -eq 0 ] && grep -q 'PGHOST=::1 PGPORT=6543 PGUSER=u3 PGDATABASE=d3' '$T/calls.log' && ! grep -q PASSFILE '$T/calls.log'"
setup; { echo 'DATABASE_URL=postgresql://u2@/db?host=/sock&port=5433'; echo PORT=3100; } >"$T/app/shared/.env"; chmod 600 "$T/app/shared/.env"
run bash "$S/backup.sh" --env-file "$T/app/shared/.env" --dir "$T/bk" --yes
assert "query port= dipakai (tidak jatuh ke klaster bawaan)" bash -c "[ $RC -eq 0 ] && grep -q 'PGHOST=/sock PGPORT=5433 PGUSER=u2 PGDATABASE=db' '$T/calls.log'"
setup; { echo 'DATABASE_URL=postgresql://x@h1/d1?user=u9&dbname=d9&password=q%40w&sslmode=disable'; echo PORT=3100; } >"$T/app/shared/.env"; chmod 600 "$T/app/shared/.env"
run bash "$S/backup.sh" --env-file "$T/app/shared/.env" --dir "$T/bk" --yes
assert "query user=, dbname=, password=, sslmode= didukung" bash -c "[ $RC -eq 0 ] && grep -q 'PGHOST=h1 PGPORT= PGUSER=u9 PGDATABASE=d9 PGSSLMODE=disable' '$T/calls.log' && grep -q PASSFILE_MODE=600 '$T/calls.log'"
assert "password di query tidak tercetak" bash -c "! grep -q 'q@w\|q%40w' '$T/out' && ! grep -q 'q@w\|q%40w' '$T/calls.log'"
setup; { echo 'DATABASE_URL=postgresql://u@h/d?schema=public'; echo PORT=3100; } >"$T/app/shared/.env"; chmod 600 "$T/app/shared/.env"
run bash "$S/backup.sh" --env-file "$T/app/shared/.env" --dir "$T/bk" --yes
assert "kunci query tak dikenal ditolak dengan menyebut nama kuncinya" bash -c "[ $RC -ne 0 ] && grep -q 'schema' '$T/out' && ! grep -q '^pg_dump' '$T/calls.log'"
setup; run bash -x "$S/backup.sh" --env-file "$T/app/shared/.env" --dir "$T/bk" --yes
assert "bash -x tidak membocorkan sandi" no_secret

# ---------- 6. deploy: health gagal -> rollback otomatis ----------
setup; export FAKE_CURL=fail; IN="$YD"; dep --yes
assert "health gagal: keluar 1" test "$RC" -eq 1
assert "health gagal: current kembali ke rilis lama" test "$(cur)" = "releases/$REL0"
assert "health gagal: menyebut rollback" out_has -i "rollback\|dikembalikan"
assert "health gagal: pm2 dimuat ulang lagi" test "$(ncalls '^pm2 .*\(reload\|startOrReload\)')" -ge 2
assert "health gagal: health dicek ulang setelah rollback" test "$(ncalls '^curl')" -ge 3
assert "health gagal: rilis baru ditandai .failed" bash -c "ls '$T/app/releases'/*/.failed"
assert "health gagal: .last-good tidak diubah" test ! -e "$T/app/shared/.last-good"
assert "health gagal: cadangan tetap ada" bash -c "ls '$T/app/backups'/*.dump"
assert "health gagal: rahasia tidak tercetak" no_secret

# ---------- 6b. I1: pm2 gagal setelah ganti symlink ----------
setup; export FAKE_PM2_FAIL=once; IN="$YD"; dep --yes
assert "pm2 gagal sekali setelah swap: rollback ke rilis lama, keluar 1, rilis ditandai gagal" bash -c "[ $RC -eq 1 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ] && ls '$T/app/releases'/*/.failed"
assert "pm2 gagal: dilaporkan jelas" out_has -i "pm2.*gagal"
setup; export FAKE_PM2_FAIL=always; IN="$YD"; dep --yes
assert "pm2 selalu gagal: tetap rollback dan keluar 1" bash -c "[ $RC -eq 1 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ]"
setup; rm "$T/app/current"; rm -rf "$T/app/releases/$REL0"; export FAKE_CURL=fail; IN="$YD"; dep --yes
assert "deploy pertama gagal: menyebut tidak ada rilis sebelumnya dan menghentikan proses" bash -c "[ $RC -eq 1 ] && grep -qi 'tidak ada rilis sebelumnya' '$T/out' && grep -q '^pm2 stop' '$T/calls.log'"
assert "deploy pertama gagal: current tidak menunjuk kode belum terverifikasi" test ! -e "$T/app/current"
setup; rm "$T/app/current"; rm -rf "$T/app/releases/$REL0"; IN="$YD"; dep --yes
assert "deploy pertama sukses" bash -c "[ $RC -eq 0 ] && [ -L '$T/app/current' ]"
setup; ln -sfn releases/hilang "$T/app/current"; export FAKE_CURL=fail; IN="$YD"; dep --yes
assert "rilis sebelumnya menggantung: tidak swap balik ke yang hilang, proses dihentikan" bash -c "[ $RC -eq 1 ] && grep -q '^pm2 stop' '$T/calls.log' && [ ! -e '$T/app/current' ]"

# ---------- 7. deploy: cadangan gagal / kait luar server gagal ----------
setup; export FAKE_PGDUMP_FAIL=1; IN="$YD"; dep --yes
assert "cadangan gagal: keluar tidak 0" test "$RC" -ne 0
assert "cadangan gagal: tidak ada migrasi" bash -c "! grep -q 'db:migrate' '$T/calls.log'"
assert "cadangan gagal: tidak ada pm2" bash -c "! grep -q '^pm2' '$T/calls.log'"
assert "cadangan gagal: current tetap" test "$(cur)" = "releases/$REL0"
setup; printf '#!/bin/sh\nexit 1\n' >"$T/hookfail.sh"; chmod +x "$T/hookfail.sh"; export NINI_BACKUP_HOOK="$T/hookfail.sh"; IN="$YD"; dep --yes
assert "kait luar server gagal (exit 2): deploy lanjut dengan peringatan keras" bash -c "[ $RC -eq 0 ] && grep -q 'PERINGATAN' '$T/out' && grep -qi 'luar server' '$T/out' && grep -q 'db:migrate' '$T/calls.log'"

# ---------- 8. migrasi ----------
setup; export FAKE_MIGRATE_RC=1; IN="$YD"; dep --yes
assert "migrasi gagal: current tetap dan keluar tidak 0" bash -c "[ $RC -ne 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ]"
assert "migrasi gagal: menyebut cadangan untuk restore" out_has "restore.sh"
setup; echo "DROP TABLE users;" >"$T/src/drizzle/0002.sql"; IN="$YD"; dep --yes
assert "migrasi baru dengan DROP ditolak tanpa persetujuan terpisah" bash -c "[ $RC -ne 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ]"
setup; echo "DROP TABLE users;" >"$T/src/drizzle/0002.sql"; IN="$YD"; dep --yes --approve-destructive-migration
assert "migrasi DROP jalan dengan persetujuan terpisah" test "$RC" -eq 0
setup; echo "ALTER TABLE a DROP COLUMN x;" | tee "$T/src/drizzle/0002.sql" >"$T/app/releases/$REL0/drizzle/0002.sql"; IN="$YD"; dep --yes
assert "DROP COLUMN lama (sudah ada di rilis sebelumnya) tidak memblokir" test "$RC" -eq 0
setup; echo "ALTER TABLE a DROP COLUMN x;" >"$T/src/drizzle/0002.sql"; IN="$YD"; dep
assert "DROP COLUMN baru memblokir (juga di dry-run)" test "$RC" -ne 0
setup; printf -- '-- DROP TABLE users;\n/* DELETE FROM users;\nTRUNCATE x; */\nALTER TABLE a ADD COLUMN y int;\n' >"$T/src/drizzle/0002.sql"; IN="$YD"; dep --yes
assert "DROP/DELETE hanya di komentar SQL tidak memblokir" test "$RC" -eq 0
setup; echo "TRUNCATE a;" >"$T/src/drizzle/0002.sql"; rm -rf "$T/app/releases/$REL0/drizzle"; IN="$YD"; dep
assert "tanpa drizzle di rilis sebelumnya: semua migrasi dipindai" test "$RC" -ne 0

# 8b. pemindaian migrasi: bypass komentar/string harus tetap terblokir
mig() { setup; printf '%b' "$1" >"$T/src/drizzle/0002.sql"; IN="$YD"; dep; }
mig "INSERT INTO t VALUES ('a--b'); DROP TABLE users;\n"
assert "bypass: '--' di dalam string lalu DROP" test "$RC" -ne 0
mig "INSERT INTO t VALUES ('/*');\nDROP TABLE users;\n"
assert "bypass: '/*' di dalam string lalu DROP di baris berikut" test "$RC" -ne 0
mig "DROP\nTABLE users;\n"
assert "bypass: DROP dan TABLE beda baris" test "$RC" -ne 0
mig "DROP/**/TABLE users;\n"
assert "bypass: DROP/**/TABLE" test "$RC" -ne 0
mig "SELECT 'belum selesai;\nDROP TABLE x;\n"
assert "string tak tertutup dianggap merusak" test "$RC" -ne 0
mig "SELECT 1; /* komentar tak tertutup\n"
assert "komentar tak tertutup dianggap merusak" test "$RC" -ne 0
mig "DO \$\$ BEGIN DROP TABLE x; END \$\$;\n"
assert "DROP di dalam badan dollar-quoted terdeteksi" test "$RC" -ne 0
mig "DELETE FROM users;\n"
assert "DELETE FROM tanpa WHERE memblokir" test "$RC" -ne 0
mig "ALTER TABLE a ALTER COLUMN x TYPE bigint;\n"
assert "ALTER COLUMN TYPE memblokir" test "$RC" -ne 0
mig "ALTER TABLE a ALTER COLUMN x SET DATA TYPE text;\n"
assert "ALTER COLUMN SET DATA TYPE memblokir" test "$RC" -ne 0
mig "ALTER TABLE a RENAME COLUMN x TO y;\n"
assert "RENAME COLUMN memblokir" test "$RC" -ne 0
mig "ALTER TABLE a RENAME TO b;\n"
assert "RENAME TO (tabel) memblokir" test "$RC" -ne 0
mig "DROP DATABASE x;\n"
assert "DROP DATABASE memblokir" test "$RC" -ne 0
mig "-- DROP TABLE a;\n/* TRUNCATE b;\n DELETE FROM c; */\nINSERT INTO t (note) VALUES ('DROP TABLE x; -- bukan');\nALTER TABLE a ADD COLUMN y int;\nCREATE TABLE b (id int);\n--> statement-breakpoint\nCREATE INDEX i ON b (id);\n"
assert "berkas jinak (komentar, string, ADD COLUMN) lolos" test "$RC" -eq 0
setup; echo 'export default defineConfig({ out: "./db/migrations" })' >"$T/src/drizzle.config.ts"; mkdir -p "$T/src/db/migrations"; echo "DROP TABLE users;" >"$T/src/db/migrations/0002.sql"; IN="$YD"; dep
assert "folder migrasi dibaca dari drizzle.config (out)" test "$RC" -ne 0
setup; echo 'export default defineConfig({ out: "./db/migrations" })' >"$T/src/drizzle.config.ts"; IN="$YD"; dep
assert "drizzle.config ada tetapi folder migrasi tidak ada di commit: gagal keras dan jelas" bash -c "[ $RC -ne 0 ] && grep -q 'db/migrations' '$T/out'"
setup; echo 'export default defineConfig({ out: "../../etc" })' >"$T/src/drizzle.config.ts"; IN="$YD"; dep
assert "out di drizzle.config yang keluar dari repo ditolak" test "$RC" -ne 0

# 8c. daftar izin (fail closed): hanya bentuk aditif yang dikenal lolos tanpa persetujuan
sq() { printf '%s\n' "$1" >"$ROOT/q.sql"; bash -c ". '$D/lib.sh'; sql_is_destructive <'$ROOT/q.sql'" >"$ROOT/q.out" 2>&1; }
blk() { if sq "$2"; then ok "butuh persetujuan: $1"; else bad "butuh persetujuan: $1"; fi; }
pss() { if sq "$2"; then bad "aman: $1 ($(head -1 "$ROOT/q.out"))"; else ok "aman: $1"; fi; }
blk dashstr "INSERT INTO t VALUES ('a--b'); DROP TABLE t;"
blk blkstr $'INSERT INTO t VALUES (\'/*\');\nDROP TABLE t;'
blk split $'DROP\nTABLE t;'
blk cmt "DROP/**/TABLE t;"
blk do 'DO $$ BEGIN DROP TABLE t; END $$;'
blk fn 'CREATE FUNCTION f() RETURNS void AS $body$ BEGIN EXECUTE '"'"'TRUNCATE t'"'"'; END $body$ LANGUAGE plpgsql;'
blk qid1 "CREATE TABLE \"a'b\" (x int); DROP TABLE t;"
blk qid2 "CREATE TABLE \"--x\" (x int); DROP TABLE t;"
blk nest "/* a /* b */ still comment */ DROP TABLE t;"
blk select-only "/* a /* b */ DROP TABLE t; */ SELECT 1;"
blk estr "SELECT E'\\''; DROP TABLE t; --';"
blk estr-insert "INSERT INTO t VALUES (E'\\''); DROP TABLE t; --');"
blk estr2 "SELECT E'a\\'b'; DROP TABLE t;"
blk unterm_s "SELECT 'abc"
blk unterm_c "/* abc"
blk unterm_c_after "CREATE TABLE a (x int); /* abc"
blk unterm_d 'INSERT INTO t VALUES ($$abc'
blk dtag_digit "INSERT INTO t VALUES (\$a1\$ ' \$a1\$); DROP TABLE t; -- ';"
blk ident_dollar "CREATE TABLE a\$\$ (x int); DROP TABLE t;"
blk droptbl_q 'DROP TABLE"users";'
blk trunc_q 'TRUNCATE"users";'
blk delete_q 'DELETE FROM"users";'
blk deletewhere 'DELETE FROM t WHERE id = 1;'
blk update 'UPDATE t SET a = 1;'
blk altdrop 'ALTER TABLE "t" DROP "c";'
blk altdrop2 'ALTER TABLE "t" DROP COLUMN "c";'
blk altmulti 'ALTER TABLE "t" ADD COLUMN "a" int, DROP COLUMN "c";'
blk alttype 'ALTER TABLE "t" ALTER "c" TYPE text;'
blk alttype2 'ALTER TABLE "t" ALTER COLUMN "c" SET DATA TYPE text;'
blk setnotnull 'ALTER TABLE "t" ALTER COLUMN "c" SET NOT NULL;'
blk rename 'ALTER TABLE "t" RENAME "a" TO "b";'
blk rename2 'ALTER TABLE "t" RENAME COLUMN "a" TO "b";'
blk droptype 'DROP TYPE "status" CASCADE;'
blk dropview 'DROP MATERIALIZED VIEW mv;'
blk dropindex 'DROP INDEX "i";'
blk ustr "SELECT U&'d\\0061t\\+000061'; DROP TABLE t;"
blk tab $'DROP\tTABLE t;'
blk crlf $'DROP\r\nTABLE t;'
blk do_exec "DO \$\$ BEGIN EXECUTE 'DROP TABLE t'; END \$\$;"
blk do_nested 'DO $$BEGIN EXECUTE $q$DROP TABLE t$q$; END$$;'
blk do_paren 'DO $$BEGIN PERFORM 1;DROP TABLE t; END$$;'
blk do_tag_in_string 'DO $$ BEGIN ALTER TABLE a ADD CONSTRAINT c CHECK (x <> '"'"'$$; DROP TABLE t; --'"'"'); EXCEPTION WHEN duplicate_object THEN null; END $$;'
blk do_extra 'DO $$ BEGIN ALTER TABLE a ADD CONSTRAINT c UNIQUE (x); EXCEPTION WHEN others THEN null; END $$;'
blk do_dropinside 'DO $$ BEGIN ALTER TABLE a DROP COLUMN x; EXCEPTION WHEN duplicate_object THEN null; END $$;'
blk with_delete 'WITH x AS (DELETE FROM t RETURNING 1) SELECT 1;'
blk ctas 'CREATE TABLE y AS WITH d AS (DELETE FROM t RETURNING *) SELECT * FROM d;'
blk insert_cte 'INSERT INTO y WITH d AS (DELETE FROM t RETURNING *) SELECT * FROM d;'
blk upsert 'INSERT INTO t (a) VALUES (1) ON CONFLICT (a) DO UPDATE SET a = 2;'
blk or_replace 'CREATE OR REPLACE VIEW v AS SELECT 1;'
blk trigger 'CREATE TRIGGER x BEFORE INSERT ON t EXECUTE FUNCTION f();'
blk semi_nospace 'SELECT 1;DROP TABLE t;'
blk lower 'drop table t;'
blk bp_in_comment $'/* x --> statement-breakpoint\nDROP TABLE t; --> statement-breakpoint\n*/'
blk bp_in_string $'INSERT INTO t VALUES (\'--> statement-breakpoint DROP TABLE t; --> statement-breakpoint\');'
blk bp_split 'CREATE TABLE a (x int)--> statement-breakpoint DROP TABLE t'
pss create 'CREATE TABLE "x" ("id" serial PRIMARY KEY, "note" text DEFAULT '"'"'DROP TABLE y'"'"');'
pss drizzlebp $'CREATE TABLE "a" ("id" int);\n--> statement-breakpoint\nCREATE INDEX "i" ON "a" ("id");'
pss comments $'-- DROP TABLE a;\n/* TRUNCATE b; */\n'
pss dropnotnull 'ALTER TABLE "t" ALTER COLUMN "c" DROP NOT NULL, ALTER "d" SET DEFAULT '"'"'x'"'"', ADD "e" text[] DEFAULT ARRAY['"'"'a'"'"','"'"'b'"'"'], ALTER "f" DROP DEFAULT;'
pss comment_on 'COMMENT ON COLUMN t.c IS '"'"'drop table x'"'"';'
pss insert 'INSERT INTO "roles" ("name") VALUES ('"'"'admin'"'"') ON CONFLICT DO NOTHING;'
pss others 'CREATE SCHEMA IF NOT EXISTS s; CREATE SEQUENCE s.q; ALTER TYPE "public"."st" ADD VALUE IF NOT EXISTS '"'"'x'"'"' BEFORE '"'"'y'"'"';'
# CR mengakhiri komentar -- di PostgreSQL
blk cr_stray $'ALTER TABLE "a" ADD COLUMN "b" text; -- add b\rTRUNCATE "users";'
blk cr_only $'-- komentar\rDROP TABLE users;\r'
blk cr_after_bp $'CREATE TABLE a (x int);--> statement-breakpoint\r-- c\rDELETE FROM users;'
blk cr_in_do $'DO $$ BEGIN -- c\rTRUNCATE t;\r ALTER TABLE a ADD CONSTRAINT c UNIQUE (x); EXCEPTION WHEN duplicate_object THEN null; END $$;'
pss crlf_benign $'-- buat\r\nCREATE TABLE a (x int);\r\n--> statement-breakpoint\r\nALTER TABLE a ADD COLUMN y int; -- ok\r\n'
# panggilan fungsi di pernyataan data
blk ins_fn "INSERT INTO t (a) VALUES (pg_terminate_backend(1));"
blk ins_fn_nested "INSERT INTO t (a) VALUES (1), ((SELECT wipe()));"
blk ins_fn_qualified "INSERT INTO t (a) VALUES (evil.now());"
blk ins_fn_quoted 'INSERT INTO t (a) VALUES ("wipe"());'
blk ins_select "INSERT INTO t (a) SELECT a FROM u;"
blk ins_nocols "INSERT INTO t VALUES (1);"
blk ins_returning "INSERT INTO t (a) VALUES (1) RETURNING wipe();"
pss ins_ok "INSERT INTO \"public\".\"t\" (\"id\", a, b, c) VALUES (gen_random_uuid(), now(), CURRENT_TIMESTAMP, 'x'::varchar(3)), ('2', -1, NULL, true) ON CONFLICT (\"id\") DO NOTHING;"
blk add_default_fn "ALTER TABLE t ADD COLUMN a int DEFAULT wipe();"
blk add_default_fn2 "ALTER TABLE t ADD a int NOT NULL DEFAULT (1 + nextval('s'));"
blk add_generated_fn "ALTER TABLE t ADD COLUMN a int GENERATED ALWAYS AS (wipe(b)) STORED;"
pss add_default_ok "ALTER TABLE t ADD COLUMN a timestamp(3) DEFAULT now() NOT NULL, ADD COLUMN b uuid DEFAULT gen_random_uuid(), ADD COLUMN c varchar(20) DEFAULT 'x'::character varying(20), ADD COLUMN d numeric(10,2) DEFAULT (0) REFERENCES u(id);"
blk extension "CREATE EXTENSION IF NOT EXISTS pgcrypto;"
# daftar kolom INSERT harus nama polos
blk ins_cols_subscript "INSERT INTO t (a[lo_unlink(1)]) VALUES (1);"
blk ins_cols_field "INSERT INTO t (a.b) VALUES (1);"
blk ins_cols_expr "INSERT INTO t (a, (b)) VALUES (1, 2);"
blk ins_cols_trailing "INSERT INTO t (a,) VALUES (1);"
blk ins_cols_empty "INSERT INTO t () VALUES (1);"
# ekspresi CHECK dijalankan atas baris yang sudah ada
blk check_col_fn "ALTER TABLE t ADD COLUMN a int CHECK (lo_unlink(blob) > 0);"
blk check_constraint_fn "ALTER TABLE t ADD CONSTRAINT c CHECK (lo_unlink(blob) > 0);"
blk check_bare_fn "ALTER TABLE t ADD CHECK (a > 0 AND wipe(b));"
blk check_nested_fn "ALTER TABLE t ADD CONSTRAINT c CHECK (a IN (1, wipe()));"
blk check_qualified "ALTER TABLE t ADD CHECK (evil.length(a) > 0);"
blk check_quoted 'ALTER TABLE t ADD CHECK ("lo_unlink"(a) > 0);'
blk check_do_fn 'DO $$ BEGIN ALTER TABLE t ADD CONSTRAINT c CHECK (lo_unlink(blob) > 0); EXCEPTION WHEN duplicate_object THEN null; END $$;'
blk exclude "ALTER TABLE t ADD CONSTRAINT c EXCLUDE USING gist (wipe(a) WITH =);"
# CREATE INDEX: ekspresi dan WHERE parsial dijalankan atas baris yang ada, panggilan dibatasi seperti CHECK
blk index_expr_fn 'CREATE INDEX "i" ON "t" USING btree (wipe("a"));'
blk index_expr_nested 'CREATE UNIQUE INDEX i ON t ((lower(a) || evil(b)));'
blk index_where_fn 'CREATE INDEX "i" ON "t" ("a") WHERE lo_unlink("b") > 0;'
blk index_where_qualified 'CREATE INDEX i ON public.t (a) WHERE evil.length(b) > 0;'
blk index_include_fn 'CREATE INDEX i ON t (a) INCLUDE (b) WHERE wipe(c);'
blk index_quoted_fn 'CREATE INDEX IF NOT EXISTS i ON ONLY t ("wipe"(a));'
pss index_plain 'CREATE INDEX IF NOT EXISTS "i" ON "public"."t" USING btree ("a" DESC NULLS LAST,"b" text_pattern_ops) INCLUDE ("c") WITH (fillfactor = 70) WHERE "t"."deleted_at" IS NULL AND "t"."n" IN (1, 2);'
pss index_allowed_fn 'CREATE UNIQUE INDEX CONCURRENTLY "u" ON "t" USING btree (lower("email"), upper(code), coalesce("x", 0), ("a"::text)) WHERE length(trim("name")) > 0;'
pss index_noname 'CREATE INDEX ON t(a);'
pss check_ok 'ALTER TABLE "t" ADD CONSTRAINT "c" CHECK ("t"."price" > 0 AND ("t"."qty" BETWEEN 1 AND 10 OR "t"."status" IN ('"'"'a'"'"', '"'"'b'"'"')) AND NOT ("t"."x" IS NULL)), ADD CHECK (char_length(trim(name)) > 0 AND length(lower(code)) = length(upper(code)) AND coalesce(a, 0) >= 0), ADD COLUMN z varchar(10) CHECK (z = ANY (ARRAY['"'"'p'"'"'::character varying(10)]));'
pss check_do_ok 'DO $$ BEGIN ALTER TABLE "t" ADD CONSTRAINT "c" CHECK (length("t"."name") <= 50); EXCEPTION WHEN duplicate_object THEN null; END $$;'
# byte NUL
printf 'CREATE TABLE a (x int);\000DROP TABLE t;\n' >"$ROOT/q.sql"
if bash -c ". '$D/lib.sh'; sql_is_destructive <'$ROOT/q.sql'" >/dev/null 2>&1; then ok "butuh persetujuan: byte NUL"; else bad "butuh persetujuan: byte NUL"; fi
printf 'CREATE TABLE a (x int);\000\n' >"$ROOT/q.sql"
if bash -c ". '$D/lib.sh'; sql_is_destructive <'$ROOT/q.sql'" >/dev/null 2>&1; then ok "butuh persetujuan: byte NUL saja"; else bad "butuh persetujuan: byte NUL saja"; fi
# identitas gaya drizzle-kit
pss add_identity 'ALTER TABLE "t" ADD COLUMN "id" integer PRIMARY KEY NOT NULL GENERATED ALWAYS AS IDENTITY (sequence name "t_id_seq" INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START WITH 1 CACHE 1), ADD COLUMN "n" bigint GENERATED BY DEFAULT AS IDENTITY (sequence name "public"."t_n_seq" INCREMENT BY -1 MINVALUE -9223372036854775808 MAXVALUE -1 START WITH -1 CACHE 1);'
blk add_identity_fn 'ALTER TABLE "t" ADD COLUMN "id" integer GENERATED ALWAYS AS IDENTITY (START WITH wipe());'
printf 'ALTER TABLE a ADD COLUMN y int; -- c\rTRUNCATE users;\r' >"$ROOT/cr.sql"
setup; cp "$ROOT/cr.sql" "$T/src/drizzle/0002.sql"; IN="$YD"; dep
assert "deploy memblokir migrasi dengan CR tersembunyi" bash -c "[ $RC -ne 0 ] && grep -q '0002.sql: TRUNCATE users' '$T/out'"

cat >"$ROOT/drizzle.sql" <<'SQL'
CREATE TYPE "public"."status" AS ENUM('open', 'paid');--> statement-breakpoint
CREATE TABLE "users" (
	"id" text PRIMARY KEY NOT NULL,
	"email" text NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	CONSTRAINT "users_email_unique" UNIQUE("email")
);
--> statement-breakpoint
CREATE TABLE IF NOT EXISTS "orders" (
	"id" serial PRIMARY KEY NOT NULL,
	"user_id" text NOT NULL,
	"total" bigint DEFAULT 0 NOT NULL,
	"status" "status" DEFAULT 'open' NOT NULL,
	CONSTRAINT "orders_total_check" CHECK ("orders"."total" >= 0)
);
--> statement-breakpoint
CREATE TABLE "items" (
	"id" integer PRIMARY KEY GENERATED ALWAYS AS IDENTITY (sequence name "items_id_seq" INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START WITH 1 CACHE 1),
	"name" varchar(100) NOT NULL
);
--> statement-breakpoint
INSERT INTO "items" ("id", "name") VALUES (1, 'a') ON CONFLICT DO NOTHING;--> statement-breakpoint
ALTER TABLE "orders" ADD COLUMN "seq" integer GENERATED ALWAYS AS IDENTITY (sequence name "orders_seq_seq" INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START WITH 1 CACHE 1);--> statement-breakpoint
ALTER TABLE "orders" ADD CONSTRAINT "orders_seq_check" CHECK ("orders"."seq" > 0);
--> statement-breakpoint
ALTER TABLE "orders" ADD CONSTRAINT "orders_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
DO $$ BEGIN
 ALTER TABLE "orders" ADD CONSTRAINT "orders_user_fk2" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE no action ON UPDATE no action;
EXCEPTION
 WHEN duplicate_object THEN null;
END $$;
--> statement-breakpoint
CREATE UNIQUE INDEX "orders_u" ON "orders" USING btree ("user_id","status") WHERE "orders"."total" > 0;--> statement-breakpoint
ALTER TABLE "users" ADD COLUMN "active" boolean DEFAULT true NOT NULL;
SQL
assert_not "migrasi drizzle-kit yang realistis lolos" bash -c ". '$D/lib.sh'; sql_is_destructive <'$ROOT/drizzle.sql'"
setup; cp "$ROOT/drizzle.sql" "$T/src/drizzle/0002.sql"; IN="$YD"; dep --yes
assert "deploy dengan migrasi drizzle-kit realistis jalan tanpa persetujuan" test "$RC" -eq 0
setup; printf 'CREATE TABLE ok (x int);\nUPDATE users SET role = 1 WHERE id = 9;\n' >"$T/src/drizzle/0002.sql"; IN="$YD"; dep
assert "pesan menyebut berkas dan awal pernyataan yang bermasalah" bash -c "[ $RC -ne 0 ] && grep -q '0002.sql: UPDATE users SET role = 1' '$T/out' && ! grep -q 'CREATE TABLE ok' '$T/out'"
awk 'BEGIN{for(i=0;i<9000;i++) printf "CREATE TABLE t%d (id int, note text DEFAULT \047xxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\047, at timestamp);\n", i}' >"$ROOT/big.sql"
awk 'BEGIN{printf "INSERT INTO t (id) VALUES (1)"; for(i=0;i<100000;i++) printf ",(%d)", i; print ";"}' >>"$ROOT/big.sql"
t0=$SECONDS; bash -c ". '$D/lib.sh'; sql_is_destructive <'$ROOT/big.sql'" >/dev/null 2>&1; brc=$?; t1=$SECONDS
assert "berkas migrasi >1 MB dipindai dalam waktu wajar (< 60 dtk) dan lolos" bash -c "[ $brc -eq 1 ] && [ $((t1-t0)) -lt 60 ] && [ \$(wc -c <'$ROOT/big.sql') -gt 1000000 ]"

# 8d. drizzle.config out
cfg() { setup; printf '%b' "$1" >"$T/src/drizzle.config.ts"; mkdir -p "$T/src/db/m"; echo "DROP TABLE u;" >"$T/src/db/m/0002.sql"; IN="$YD"; dep; }
cfg '// out: "./salah"\n/* out: "x" */\nexport default { layout: "nope", dbCredentials: { url: "postgres://h/d" }, out: "./db/m" }\n'
assert "out: komentar dan 'layout' diabaikan, out asli dipakai" bash -c "[ $RC -ne 0 ] && grep -q '0002.sql' '$T/out'"
cfg 'export default { layout: "x" }\n'
assert "tanpa out: bawaan drizzle dipakai (bukan nilai layout)" test "$RC" -eq 0
for c in 'export default { ["out"]: "./db/m" }' 'export default { out: process.env.OUT }' 'export default { out }' 'export default { out: dir + "/m" }' 'export default { out: `./db/${x}` }'; do
  cfg "$c\n"
  assert "out bukan string polos ditolak jelas: $c" bash -c "[ $RC -ne 0 ] && grep -qi 'string polos' '$T/out'"
done

# 8e. kunci restore = kunci deploy walau shared/.env adalah symlink ke luar aplikasi
setup; mkdir -p "$T/secret" "$T/bk"; mv "$T/app/shared/.env" "$T/secret/app.env"; ln -s "$T/secret/app.env" "$T/app/shared/.env"; echo PGDMP-fake >"$T/bk/db-20240101-000000.dump"
mkdir -p "$T/app/shared/.nini.lock"; echo $$ >"$T/app/shared/.nini.lock/pid"
RSA() { IN="restore
"; run bash "$S/restore.sh" --file "$T/bk/db-20240101-000000.dump" --dir "$T/bk" --yes "$@"; }
RSA --env-file "$T/app/shared/.env"
assert "restore: .env symlink ke luar tetap memakai kunci aplikasi" bash -c "[ $RC -ne 0 ] && grep -qi 'sedang berjalan' '$T/out'"
RSA --env-file "$T/secret/app.env"
assert "restore: folder aplikasi tidak bisa ditentukan dari env-file berarti wajib --app" bash -c "[ $RC -ne 0 ] && grep -q -- '--app' '$T/out' && ! grep -q '^pg_restore --single' '$T/calls.log'"
RSA --env-file "$T/secret/app.env" --app "$T/app"
assert "restore --app memakai kunci aplikasi itu" bash -c "[ $RC -ne 0 ] && grep -qi 'sedang berjalan' '$T/out'"
rm -rf "$T/app/shared/.nini.lock"; RSA --env-file "$T/secret/app.env" --app "$T/app"
assert "restore --app jalan bila kunci bebas" test "$RC" -eq 0

# 8f. minor: nama database, query tanpa '=', PID milik pengguna lain
for u in 'postgresql://u@h/a%3Db' 'postgresql://u@h/d?dbname=postgres://x/y' 'postgresql://u@h/d?sslmode'; do
  setup; { echo "DATABASE_URL=$u"; echo PORT=3100; } >"$T/app/shared/.env"; chmod 600 "$T/app/shared/.env"
  run bash "$S/backup.sh" --env-file "$T/app/shared/.env" --dir "$T/bk" --yes
  assert "DATABASE_URL ditolak: $u" bash -c "[ $RC -ne 0 ] && ! grep -q '^pg_dump' '$T/calls.log'"
done
if [ "$(id -u)" -ne 0 ]; then
  setup; mkdir -p "$T/app/shared/.nini.lock"; echo 1 >"$T/app/shared/.nini.lock/pid"; IN="$YD"; dep --yes
  assert "kunci milik proses pengguna lain (kill -0 EPERM) dianggap hidup" bash -c "[ $RC -ne 0 ] && grep -qi 'sedang berjalan' '$T/out'"
fi
assert "pengambilalihan kunci basi memakai rename atomik" grep -q 'mv "$dir" "$dir.stale' "$S/common.sh"

# ---------- 9. pemangkasan rilis ----------
setup; for i in 1 2 3 4; do mkdir -p "$T/app/releases/2023010${i}000000-r$i"; done
mkdir -p "$T/app/releases/20230105000000-with space"
IN="$YD"; dep --yes
assert "deploy menyimpan paling banyak 3 rilis bernama baku" test "$(ls "$T/app/releases" | grep -c '^[0-9]\{14\}-[A-Za-z0-9._-]*$')" -le 3
assert "deploy tidak menghapus rilis current" test -d "$T/app/releases/$(basename "$(cur)")"
assert "deploy tidak menghapus nama aneh (berspasi) dan tidak error karenanya" bash -c "[ $RC -eq 0 ] && [ -d '$T/app/releases/20230105000000-with space' ]"
setup; echo "$REL0" >"$T/app/shared/.last-good"; for i in 1 2 3 4; do mkdir -p "$T/app/releases/2025010${i}000000-r$i"; done
IN="$YD"; dep --yes
assert "pemangkasan tidak menghapus rilis sebelumnya (current lama)" test -d "$T/app/releases/$REL0"

# ---------- 10. rahasia dan sudo ----------
setup; IN="$YD"; dep --yes
assert "rahasia tidak tercetak oleh deploy" no_secret
assert "sudo tidak pernah dipanggil" bash -c "! grep -q '^sudo' '$T/calls.log'"

# ---------- 10b. I2: kunci ----------
setup; touch "$T/hold"; mkdir -p "$T/app/releases/20230101000000-older/.next"
( cd "$T" && printf '%s' "$YD" | env PATH="$T/bin:$PATH" HOME="$T/home" FAKE_LOG="$T/calls.log" FAKE_SRC="$T/src" FAKE_HOLD="$T/hold" FAKE_PGPASS_LINE="$PGPASS_LINE" HEALTH_RETRIES=2 HEALTH_DELAY=0 bash "$D/deploy.sh" "$T/app" --source "$T/src" --yes ) >"$T/outA" 2>&1 &
APID=$!
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30; do [ -d "$T/app/shared/.nini.lock" ] && break; /bin/sleep 0.2; done
IN="$YD"; dep --yes
assert "deploy kedua serentak ditolak karena kunci" bash -c "[ $RC -ne 0 ] && grep -qi 'sedang berjalan' '$T/out'"
IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --yes
assert "rollback serentak dengan deploy ditolak" bash -c "[ $RC -ne 0 ] && grep -qi 'sedang berjalan' '$T/out'"
mkdir -p "$T/bk"; echo PGDMP-fake >"$T/bk/db-20240101-000000.dump"; IN="restore
"; run bash "$S/restore.sh" --env-file "$T/app/shared/.env" --file "$T/bk/db-20240101-000000.dump" --dir "$T/bk" --yes
assert "restore serentak dengan deploy ditolak" bash -c "[ $RC -ne 0 ] && grep -qi 'sedang berjalan' '$T/out' && ! grep -q '^pg_restore --single' '$T/calls.log'"
ln -s "$T/app/shared/.env" "$T/link.env"; IN="restore
"; run bash "$S/restore.sh" --env-file "$T/link.env" --file "$T/bk/db-20240101-000000.dump" --dir "$T/bk" --yes
assert "restore lewat symlink --env-file tetap terblokir kunci deploy (lock di folder aplikasi)" bash -c "[ $RC -ne 0 ] && grep -qi 'sedang berjalan' '$T/out' && ! grep -q '^pg_restore --single' '$T/calls.log'"
rm -f "$T/hold"; wait "$APID"; ARC=$?
assert "deploy pertama tetap selesai sukses" test "$ARC" -eq 0
assert "hanya satu rilis baru dibuat (3 = lama + older + baru)" test "$(rel_n)" = "3"
setup; mkdir -p "$T/app/shared/.nini.lock"; echo 999999 >"$T/app/shared/.nini.lock/pid"; IN="$YD"; dep --yes
assert "kunci basi (PID mati) diambil alih dengan peringatan" bash -c "[ $RC -eq 0 ] && grep -qi 'kedaluwarsa' '$T/out'"

setup; mkdir -p "$T/app/shared/.nini.lock"; IN="$YD"; dep --yes
assert "kunci baru tanpa pid (baru dibuat) dianggap hidup, bukan basi" bash -c "[ $RC -ne 0 ] && grep -qi 'sedang berjalan' '$T/out' && [ -d '$T/app/shared/.nini.lock' ]"
assert "pesan penolakan kunci menjelaskan cara menghapus dengan aman" bash -c "grep -q 'rm -rf' '$T/out' && grep -qi 'ps -p' '$T/out'"
setup; mkdir -p "$T/app/shared/.nini.lock"; touch -t 202001010000 "$T/app/shared/.nini.lock"; IN="$YD"; dep --yes
assert "kunci lama tanpa pid dianggap basi dan diambil alih" bash -c "[ $RC -eq 0 ] && grep -qi 'kedaluwarsa' '$T/out'"
assert "deploy: analisis PREV dan pemindaian migrasi diulang SETELAH kunci diambil" bash -c "awk '/acquire_lock/{a=NR} /^analyze_release$/{n++; if (a && NR>a) after=1} END{exit !(n>=2 && after)}' '$D/deploy.sh'"

# ---------- 11. rollback.sh dan I3 ----------
mkrel() { mkdir -p "$T/app/releases/$1/.next"; }
setup; mkrel 20240202000000-new; ln -sfn releases/20240202000000-new "$T/app/current"; echo "$REL0" >"$T/app/shared/.last-good"
run bash "$D/rollback.sh" "$T/app"
assert "rollback dry-run: tidak mengubah" bash -c "[ $RC -eq 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/20240202000000-new' ] && grep -q DRY-RUN '$T/out'"
IN=""; run bash "$D/rollback.sh" "$T/app" --yes
assert "rollback --yes tanpa konfirmasi ditolak" bash -c "[ $RC -ne 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/20240202000000-new' ]"
IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --yes
assert "rollback: kembali ke last-good" bash -c "[ $RC -eq 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ]"
assert "rollback: pm2 dimuat ulang dan health dicek dengan --max-time" bash -c "grep -q '^pm2' '$T/calls.log' && grep -q 'curl .*--max-time.*api/health' '$T/calls.log'"
assert "rollback: tidak menyentuh database" bash -c "! grep -qE '^(pg_restore|psql|pg_dump)' '$T/calls.log'"
assert "rollback: mengingatkan soal migrasi" out_has -i "migrasi"
assert "rollback: last-good diperbarui ke tujuan yang sehat" test "$(cat "$T/app/shared/.last-good")" = "$REL0"
setup; mkrel 20240202000000-new; ln -sfn releases/20240202000000-new "$T/app/current"; export FAKE_CURL=fail; IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --yes
assert "rollback dengan health gagal: keluar 1 dan melapor" bash -c "[ $RC -eq 1 ] && grep -qi 'gagal' '$T/out'"
setup; rm -rf "$T/app/releases/$REL0"; mkrel 20240202000000-new; ln -sfn releases/20240202000000-new "$T/app/current"; IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --yes
assert "rollback tanpa rilis valid sebelumnya ditolak" test "$RC" -ne 0
# R1 gagal, R2 ok: rollback dari R2 harus ke rilis lama sehat, bukan R1
setup; export FAKE_CURL=fail; IN="$YD"; dep --yes; unset FAKE_CURL
/bin/sleep 1
IN="$YD"; dep --yes
assert "R1 gagal lalu R2 sukses: deploy R2 keluar 0" test "$RC" -eq 0
IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --yes
assert "rollback dari R2 melewati R1 yang ditandai gagal" bash -c "[ $RC -eq 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ]"
setup; mkrel 20240202000000-new; ln -sfn releases/20240202000000-new "$T/app/current"
for bad_to in . .. "../x" "a/b" "has space" ""; do
  IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --to "$bad_to" --yes
  assert "rollback --to '$bad_to' ditolak" bash -c "[ $RC -ne 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/20240202000000-new' ]"
done
mkdir -p "$T/app/releases/20240101000001-nobuild"
IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --to 20240101000001-nobuild --yes
assert "rollback --to rilis tanpa build .next ditolak" bash -c "[ $RC -ne 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/20240202000000-new' ]"
mkrel 20240101000002-bad; touch "$T/app/releases/20240101000002-bad/.failed"
IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --to 20240101000002-bad --yes
assert "rollback --to rilis bertanda .failed ditolak" bash -c "[ $RC -ne 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/20240202000000-new' ]"
IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --to "$REL0" --yes
assert "rollback --to rilis valid berhasil" bash -c "[ $RC -eq 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ]"
setup; mkrel 20240202000000-new; ln -sfn releases/20240202000000-new "$T/app/current"; echo "../../etc" >"$T/app/shared/.last-good"
run bash "$D/rollback.sh" "$T/app"
assert "rollback mengabaikan .last-good yang bukan nama rilis valid" bash -c "[ $RC -eq 0 ] && grep -q 'ke       : $REL0' '$T/out'"
export HEALTH_URL="http://127.0.0.1:3000/api/health"; IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --yes
assert "rollback menolak HEALTH_URL dengan port beda dari .env" bash -c "[ $RC -ne 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/20240202000000-new' ]"
unset HEALTH_URL
setup; mkrel 20240202000000-new; ln -sfn releases/20240202000000-new "$T/app/current"; run bash "$D/rollback.sh" "$T/app" --dry-run
assert "rollback --dry-run diterima" test "$RC" -eq 0

# ---------- 11b. I4: satu sumber PORT ----------
setup; export HEALTH_URL="http://127.0.0.1:3000/api/health"; IN="$YD"; dep --yes
assert "HEALTH_URL dengan port beda dari .env ditolak" bash -c "[ $RC -ne 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ]"
unset HEALTH_URL
setup; printf 'module.exports = { apps: [{ name: "x", args: "start -p 3000" }] }\nconst PORT = 3000\n' >"$T/app/ecosystem.config.js"; IN="$YD"; dep --yes
assert "ecosystem.config.js dengan PORT hard-coded beda dari .env ditolak" bash -c "[ $RC -ne 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ]"
setup; cp "$DT/ecosystem.config.js" "$T/app/ecosystem.config.js"; IN="$YD"; dep --yes
assert "templat ecosystem (PORT dari .env) lolos deploy" test "$RC" -eq 0
if command -v node >/dev/null 2>&1; then
  setup; cp "$DT/ecosystem.config.js" "$T/app/ecosystem.config.js"
  J="$(cd "$T/app" && node -e 'console.log(JSON.stringify(require("./ecosystem.config.js")))' 2>&1)"
  assert "ecosystem: PORT 3100 dari .env masuk args dan env" bash -c "echo '$J' | grep -q 'start -p 3100 -H 127.0.0.1' && echo '$J' | grep -q '\"PORT\":\"3100\"'"
  assert "ecosystem: rahasia .env tidak masuk env PM2" bash -c "! echo '$J' | grep -q 'PLANTED'"
  sed -i.bak '/^PORT=/d' "$T/app/shared/.env"; rm -f "$T/app/shared/.env.bak"
  assert_not "ecosystem: PORT tidak ada berarti galat, bukan bawaan" bash -c "cd '$T/app' && env -u PORT node -e 'require(\"./ecosystem.config.js\")'"
fi

# ---------- 11c. I12: mv -T dan fallback ----------
setup; mkdir -p "$T/mvbin"
cat >"$T/mvbin/mv" <<'EOF'
#!/usr/bin/env bash
echo "mv $*" >>"$FAKE_LOG"
if [ "$1" = "-T" ]; then
  [ -n "${FAKE_MV_NO_T:-}" ] && exit 1
  tgt="$(readlink "$2")"; rm -f "$3"; ln -s "$tgt" "$3"; rm -f "$2"; exit 0
fi
exec /bin/mv "$@"
EOF
chmod +x "$T/mvbin/mv"; mkdir -p "$T/app/releases/r2"
(cd "$T" && env PATH="$T/mvbin:$PATH" FAKE_LOG="$T/calls.log" bash -c ". '$D/lib.sh'; swap_link '$T/app' releases/r2")
assert "swap_link memakai mv -T bila didukung" bash -c "grep -q '^mv -T' '$T/calls.log' && [ \"\$(readlink '$T/app/current')\" = 'releases/r2' ]"
(cd "$T" && env PATH="$T/mvbin:$PATH" FAKE_LOG="$T/calls.log" FAKE_MV_NO_T=1 bash -c ". '$D/lib.sh'; swap_link '$T/app' releases/$REL0")
assert "swap_link fallback saat mv -T tidak didukung" test "$(cur)" = "releases/$REL0"
assert "swap_link tidak meninggalkan link sementara" bash -c "[ -z \"\$(ls -a '$T/app' | grep '^\\.current\\.new')\" ]"

# ---------- 12. backup.sh ----------
BK() { run bash "$S/backup.sh" --env-file "$T/app/shared/.env" --dir "$T/bk" "$@"; }
setup; mkdir -p "$T/bk"; touch -t 202001010000 "$T/bk/db-20200101-000000.dump"
BK
assert "backup dry-run: tidak membuat apa pun" bash -c "[ $RC -eq 0 ] && grep -q DRY-RUN '$T/out' && [ \$(ls '$T/bk' | wc -l) -eq 1 ] && ! grep -q '^pg_dump' '$T/calls.log'"
BK --dry-run
assert "backup --dry-run diterima" test "$RC" -eq 0
BK --yes
assert "backup --yes membuat berkas dan memverifikasi dengan pg_restore --list" bash -c "[ $RC -eq 0 ] && grep -q '^pg_restore --list' '$T/calls.log' && ls '$T/bk'/db-2*.dump | grep -vq 2020"
assert "backup: berkas tua (30 hari) dihapus setelah yang baru terverifikasi" test ! -e "$T/bk/db-20200101-000000.dump"
assert "backup: berkas izin 600" bash -c "for f in '$T'/bk/*.dump; do [ \"\$(ls -l \"\$f\" | cut -c1-10)\" = '-rw-------' ] || exit 1; done"
assert "backup: tidak mencetak rahasia" no_secret
setup; mkdir -p "$T/bk"; touch -t 202001010000 "$T/bk/db-20200101-000000.dump"; export FAKE_PGDUMP_FAIL=1
BK --yes
assert "backup gagal: keluar 1 dan cadangan lama tidak dihapus" bash -c "[ $RC -eq 1 ] && [ -e '$T/bk/db-20200101-000000.dump' ]"
assert "backup gagal: tidak meninggalkan berkas setengah jadi" bash -c "[ \$(ls -A '$T/bk' | wc -l) -eq 1 ]"
setup; mkdir -p "$T/bk"; printf '#!/bin/sh\necho "$1" >> "%s/hook.log"\n' "$T" >"$T/hook.sh"; chmod +x "$T/hook.sh"; export NINI_BACKUP_HOOK="$T/hook.sh"
BK --yes
assert "backup memanggil kait salinan luar server dengan jalur berkas" bash -c "[ $RC -eq 0 ] && grep -q '\\.dump' '$T/hook.log'"
setup; printf '#!/bin/sh\nexit 1\n' >"$T/hookfail.sh"; chmod +x "$T/hookfail.sh"; export NINI_BACKUP_HOOK="$T/hookfail.sh"
BK --yes
assert "backup: kait gagal berarti exit 2 dan cadangan lokal tetap ada" bash -c "[ $RC -eq 2 ] && ls '$T/bk'/db-2*.dump"
setup; chmod 644 "$T/app/shared/.env"; BK --yes
assert "backup menolak .env izin longgar" test "$RC" -ne 0

# ---------- 13. restore.sh (C1, I7) ----------
RS() { run bash "$S/restore.sh" --env-file "$T/app/shared/.env" --file "$T/bk/db-20240101-000000.dump" --dir "$T/bk" "$@"; }
setup; mkdir -p "$T/bk"; echo PGDMP-fake >"$T/bk/db-20240101-000000.dump"
RS
assert "restore dry-run: tidak mengubah, mencetak rencana" bash -c "[ $RC -eq 0 ] && grep -q DRY-RUN '$T/out' && ! grep -q '^pg_restore --single' '$T/calls.log'"
assert "restore: mencetak host dan nama database yang akan ditimpa, tanpa sandi" bash -c "grep -q '127.0.0.1' '$T/out' && grep -q 'app_prod' '$T/out' && ! grep -q PLANTED '$T/out'"
RS --dry-run
assert "restore --dry-run diterima" test "$RC" -eq 0
IN=""; RS --yes
assert "restore --yes tanpa konfirmasi ditolak" bash -c "[ $RC -ne 0 ] && ! grep -q '^pg_restore --single' '$T/calls.log'"
IN="restore
"; RS --yes
P="$(lineno '^pg_dump')"; R="$(lineno '^pg_restore --single')"
assert "restore: snapshot kondisi sekarang sebelum memulihkan" bash -c "[ $RC -eq 0 ] && [ -n '$P' ] && [ -n '$R' ] && [ '$P' -lt '$R' ] && ls '$T'/bk/pre-restore-*.dump"
assert "restore: pg_restore --single-transaction --exit-on-error --clean --if-exists --no-owner -d <db>" called '^pg_restore --single-transaction --exit-on-error --clean --if-exists --no-owner -d app_prod '
assert "restore: tidak memakai psql sama sekali" bash -c "! grep -q '^psql' '$T/calls.log'"
assert_not "restore.sh: tanpa pipe ke psql" grep -nE '^[^#]*\|[[:space:]]*psql' "$S/restore.sh"
assert "restore: pg_restore menerima variabel PG* terpisah (juga untuk snapshot)" test "$(ncalls 'pgenv: PGHOST=127.0.0.1 PGPORT=5432 PGUSER=dbuser PGDATABASE=app_prod')" -ge 2
assert "restore: PASSFILE benar" called 'PASSFILE_OK'
assert "restore: mencetak jalur snapshot untuk kembali" out_has "pre-restore"
assert "restore: tidak mencetak rahasia" no_secret
setup; mkdir -p "$T/bk"; echo PGDMP-fake >"$T/bk/db-20240101-000000.dump"; export FAKE_PGRESTORE_FAIL=1; IN="restore
"; RS --yes
assert "restore: pg_restore gagal keluar non-nol dengan pesan menunjuk snapshot pre-restore" bash -c "[ $RC -ne 0 ] && grep -q 'pre-restore-' '$T/out' && grep -qi 'snapshot' '$T/out' && ! grep -qi 'restore selesai' '$T/out'"
assert "restore: pg_restore gagal tidak mencetak rahasia" no_secret
setup; mkdir -p "$T/bk"; echo PGDMP-fake >"$T/bk/db-20240101-000000.dump"; export FAKE_PGDUMP_FAIL=1; IN="restore
"; RS --yes
assert "restore: snapshot gagal membatalkan restore" bash -c "[ $RC -ne 0 ] && ! grep -q '^pg_restore --single' '$T/calls.log'"
setup; mkdir -p "$T/bk"; echo PGDMP-fake >"$T/bk/db-20240101-000000.dump"; printf '#!/bin/sh\nexit 1\n' >"$T/hookfail.sh"; chmod +x "$T/hookfail.sh"; export NINI_BACKUP_HOOK="$T/hookfail.sh"; IN="restore
"; RS --yes
assert "restore: kait luar server gagal (exit 2) tidak membatalkan, tapi memperingatkan" bash -c "[ $RC -eq 0 ] && grep -q 'PERINGATAN' '$T/out' && grep -q '^pg_restore --single' '$T/calls.log'"
setup; mkdir -p "$T/bk"; echo garbage >"$T/bk/db-20240101-000000.dump"; IN="restore
"; RS --yes
assert "restore: berkas rusak ditolak sebelum menyentuh apa pun" bash -c "[ $RC -ne 0 ] && ! grep -q '^pg_restore --single' '$T/calls.log' && ! grep -q '^pg_dump' '$T/calls.log'"

# ---------- 14. server-audit.sh (I10) ----------
AUD() { run env AUDIT_AUTH_LOG="$T/auth.log" AUDIT_CERT="$T/none.pem" "$@" bash "$S/server-audit.sh"; }
setup; printf 'Jan 1 sshd: Failed password for root\nJan 1 sshd: Failed password for admin\nJan 1 sshd: Accepted publickey\n' >"$T/auth.log"
AUD
assert "server-audit keluar 0" test "$RC" -eq 0
for k in disk memori pm2 nginx port ufw fail2ban pembaruan sertifikat "login gagal" "cadangan" "log"; do
  assert "server-audit memeriksa: $k" out_has -i "$k"
done
assert "server-audit menghitung login gagal (2)" out_has "login gagal.*2"
assert "server-audit: tanpa daemon PM2 tidak memanggil pm2 dan melapor tidak aktif" bash -c "grep -qi 'daemon tidak aktif' '$T/out' && ! grep -q '^pm2' '$T/calls.log'"
setup; mkdir -p "$T/home/.pm2"; touch "$T/home/.pm2/rpc.sock"; echo 999999 >"$T/home/.pm2/pm2.pid"; AUD
assert "server-audit: rpc.sock basi (pid mati) diabaikan, pm2 tidak dipanggil" bash -c "grep -qi 'daemon tidak aktif' '$T/out' && ! grep -q '^pm2' '$T/calls.log'"
setup; mkdir -p "$T/certs"; : >"$T/certs/a-origin-pull-ca.pem"; : >"$T/certs/site.pem"; AUD AUDIT_CERT= AUDIT_CERT_GLOBS="$T/certs/*.pem"
assert "server-audit: memilih sertifikat situs, bukan CA origin-pull" bash -c "grep -q 'openssl .*site.pem' '$T/calls.log' && ! grep -q 'openssl .*origin-pull' '$T/calls.log'"
setup; mkdir -p "$T/home/.pm2"; touch "$T/home/.pm2/rpc.sock"; echo $$ >"$T/home/.pm2/pm2.pid"; AUD
assert "server-audit: daemon PM2 hidup memanggil pm2 status (baca saja)" bash -c "grep -q '^pm2 status' '$T/calls.log' && ! grep -qE '^pm2 (restart|reload|delete|stop|start|kill|resurrect|save)' '$T/calls.log'"
setup; mkdir -p "$T/bkp"; touch -t 202001010000 "$T/bkp/db-20200101-000000.dump"; AUD AUDIT_BACKUP_DIR="$T/bkp"
assert "server-audit: cadangan terbaru lebih dari 26 jam diperingatkan" out_has "PERHATIAN.*cadangan"
setup; mkdir -p "$T/bkp"; : >"$T/bkp/db-fresh.dump"; AUD AUDIT_BACKUP_DIR="$T/bkp"
assert "server-audit: cadangan segar dilaporkan wajar" bash -c "grep -qi 'cadangan terbaru' '$T/out' && ! grep -qi 'PERHATIAN.*cadangan' '$T/out'"
setup; mkdir -p "$T/lg"; dd if=/dev/zero of="$T/lg/big.log" bs=1024 count=2048 2>/dev/null; AUD AUDIT_LOG_DIR="$T/lg" AUDIT_LOG_WARN_MB=1
assert "server-audit: log besar diperingatkan" out_has "PERHATIAN.*log"
assert "server-audit: tidak ada perintah yang mengubah" bash -c "! grep -qE '^(pm2 (restart|reload|delete|stop|start|kill)|ufw (enable|allow|deny|delete)|apt(-get)? (install|upgrade|remove)|sudo)' '$T/calls.log'"
assert "server-audit: tidak mencetak rahasia" no_secret
assert_not "server-audit: tidak ada redirect penulisan ke /etc" grep -nE '>[[:space:]]*/etc' "$S/server-audit.sh"
assert_not "server-audit: tidak memanggil pm2 ls/jlist tanpa cek daemon" grep -nE '^[[:space:]]*pm2 (ls|jlist|list)' "$S/server-audit.sh"

# ---------- 15. templat ----------
E="$DT/ecosystem.config.js"; N="$DT/nginx.conf"; NZ="$DT/nginx-zones.conf"; CF="$DT/cloudflare-rate-limit.md"
assert "ecosystem.config.js ada" test -f "$E"
if command -v node >/dev/null 2>&1; then assert "ecosystem.config.js sintaks valid (node --check)" node --check "$E"; else echo "SKIP node tidak ada: node --check dilewati"; fi
for p in '127.0.0.1' 'cwd' 'current' 'max_memory_restart' 'autorestart' 'max_restarts' 'pm2-logrotate' 'shared'; do
  assert "ecosystem memuat: $p" grep -q -- "$p" "$E"
done
assert_not "ecosystem: tidak bind 0.0.0.0" grep -q '0\.0\.0\.0' "$E"
assert_not "ecosystem: tanpa PORT hard-coded" grep -nE 'PORT[[:space:]]*=[[:space:]]*[0-9]+|PORT:[[:space:]]*[0-9]+' "$E"
assert "nginx.conf ada" test -f "$N"
assert "nginx-zones.conf ada" test -f "$NZ"
for p in 'limit_req zone=auth_zone' 'proxy_pass http://127.0.0.1' 'client_max_body_size' 'gzip on' 'server_tokens off' 'Strict-Transport-Security' 'X-Content-Type-Options' 'X-Frame-Options' 'Referrer-Policy' 'ssl_certificate' 'certbot' 'Cloudflare' 'location ~ /\.' 'Content-Security-Policy' 'origin pull' 'sign-in' 'email-otp' 'reset-password' 'buat-password' 'lupa-password' 'register'; do
  assert "nginx memuat: $p" grep -qiF -- "$p" "$N"
done
assert "nginx: dotfile ditolak (deny all)" grep -q 'deny all' "$N"
assert "nginx: X-Forwarded-For diisi \$remote_addr (IP asli lewat real_ip), bukan ditambah dari klien" grep -q '^[[:space:]]*proxy_set_header X-Forwarded-For \$remote_addr;' "$N"
assert_not "nginx: tanpa proxy_add_x_forwarded_for aktif" grep -nE '^[[:space:]]*proxy_set_header[^#]*proxy_add_x_forwarded_for' "$N"
assert_not "nginx: komentar baris awal tidak lagi menyebut limit_req_zone boleh di sini" grep -n 'limit_req_zone boleh' "$N"
assert_not "nginx: tidak membatasi seluruh /api/auth (get-session bebas)" grep -nE 'location[[:space:]]+(\^~[[:space:]]+)?/api/auth[[:space:]]*\{' "$N"
assert_not "nginx: limit_req_zone tidak di berkas per-aplikasi" grep -n '^[[:space:]]*limit_req_zone' "$N"
assert "zones: limit_req_zone dan limit_req_status" bash -c "grep -q '^limit_req_zone' '$NZ' && grep -q '^limit_req_status' '$NZ'"
assert "zones: real_ip_header CF-Connecting-IP dan rentang Cloudflare" bash -c "grep -q '^real_ip_header CF-Connecting-IP' '$NZ' && grep -q 'cloudflare-realip' '$NZ' && grep -qi 'ips-v4' '$NZ'"
assert_not "nginx: http2 aktif tanpa komentar" grep -nE '^[^#]*(http2 on|ssl http2)' "$N"
assert "nginx: listen 443 ssl; bawaan kompatibel 1.18" grep -qE '^[[:space:]]*listen 443 ssl;' "$N"
assert "nginx: kurung kurawal seimbang" bash -c "[ \$(tr -cd '{' <'$N' | wc -c) -eq \$(tr -cd '}' <'$N' | wc -c) ]"
assert "cloudflare-rate-limit.md memuat jalur auth dan authenticated origin pulls" bash -c "grep -q 'sign-in' '$CF' && grep -qi 'authenticated origin pull' '$CF'"
assert_not "cloudflare-rate-limit.md: tanpa rate-limit get-session" grep -n 'starts_with(http.request.uri.path, "/api/auth")' "$CF"
if command -v nginx >/dev/null 2>&1 && command -v openssl >/dev/null 2>&1; then
  NT="$ROOT/nginxtest"; mkdir -p "$NT/conf.d" "$NT/ssl" "$NT/logs"
  openssl req -x509 -nodes -newkey rsa:2048 -days 1 -subj "/CN=app.test" -keyout "$NT/ssl/app.key" -out "$NT/ssl/app.pem" >/dev/null 2>&1
  : >"$NT/cloudflare-realip.conf"
  sed -e "s#/etc/ssl/cloudflare/APP_DOMAIN#$NT/ssl/app#g" -e 's#APP_DOMAIN#app.test#g' -e 's#PORT#3100#g' "$N" >"$NT/conf.d/app.conf"
  sed -e "s#/etc/nginx/snippets/cloudflare-realip.conf#$NT/cloudflare-realip.conf#" "$NZ" >"$NT/conf.d/00-zones.conf"
  printf 'pid %s/nginx.pid;\nerror_log %s/logs/e.log;\nevents {}\nhttp {\n access_log off;\n include %s/conf.d/*.conf;\n}\n' "$NT" "$NT" "$NT" >"$NT/nginx.conf"
  assert "nginx -t lolos pada konfigurasi minimal dengan templat" nginx -t -p "$NT" -c "$NT/nginx.conf"
else
  echo "SKIP nginx atau openssl tidak ada: nginx -t dilewati, templat hanya diperiksa lewat grep"
fi

# ---------- 16. ulasan akhir: env wajib, satu nama aplikasi, batas server action ----------
for k in APP_URL BETTER_AUTH_SECRET; do
  setup; sed -i.bak "/^$k=/d" "$T/app/shared/.env"; rm -f "$T/app/shared/.env.bak"; IN="$YD"; dep --yes
  assert "deploy menolak bila $k tidak ada di shared/.env" bash -c "[ $RC -ne 0 ] && grep -q '$k' '$T/out' && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ] && [ \$(ls '$T/app/releases' | wc -l) -eq 1 ]"
  setup; sed -i.bak "s/^$k=.*/$k=/" "$T/app/shared/.env"; rm -f "$T/app/shared/.env.bak"; IN="$YD"; dep --yes
  assert "deploy menolak bila $k kosong" bash -c "[ $RC -ne 0 ] && grep -q '$k' '$T/out'"
done
setup; dep --dry-run
assert "deploy dry-run dengan APP_URL dan BETTER_AUTH_SECRET lolos tanpa membocorkan nilainya" bash -c "[ $RC -eq 0 ] && ! grep -q PLANTED '$T/out'"
assert_not "ecosystem: APP_NAME tidak ditulis tangan (nama folder aplikasi)" grep -nE "^const APP_NAME = '" "$E"
assert "ecosystem: APP_NAME = nama folder aplikasi" grep -q 'path.basename(APP_DIR)' "$E"
if command -v node >/dev/null 2>&1; then
  setup; cp "$E" "$T/app/ecosystem.config.js"
  J="$(cd "$T/app" && node -e 'console.log(require("./ecosystem.config.js").apps[0].name)' 2>&1)"
  assert "ecosystem: nama PM2 = nama folder <app-dir>" test "$J" = "app"
fi
setup; cp "$E" "$T/app/ecosystem.config.js"; IN="$YD"; PM2_APP=lain dep --yes
assert "deploy menolak PM2_APP yang beda dari nama folder bila ecosystem dipakai" bash -c "[ $RC -ne 0 ] && grep -q 'PM2_APP' '$T/out' && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ]"
setup; printf "const APP_NAME = 'lain'\n" >"$T/app/ecosystem.config.js"; IN="$YD"; dep --yes
assert "deploy menolak ecosystem dengan APP_NAME tertulis beda dari nama folder" bash -c "[ $RC -ne 0 ] && grep -q 'APP_NAME' '$T/out'"
assert "zones: kunci batas server action dari map \$request_method" grep -q '^map \$request_method \$nini_action_key' "$NZ"
assert "zones: hanya POST yang dihitung, termasuk multipart tanpa Next-Action" bash -c "B=\$(awk '/^map \\\$request_method/,/^}/' '$NZ'); echo \"\$B\" | grep -qE 'default[[:space:]]+\"\";' && echo \"\$B\" | grep -qE 'POST[[:space:]]+\\\$binary_remote_addr;'"
assert "zones: limit_req_zone action_zone memakai kunci map" grep -qE '^limit_req_zone \$nini_action_key zone=action_zone:10m rate=60r/m;' "$NZ"
assert "nginx: /api/ (webhook) tidak kena batas POST, hanya yang ber-header Next-Action" bash -c "B=\$(awk '/location \/api\/ \{/,/\}/' '$N'); echo \"\$B\" | grep -q 'zone=api_action_zone' && ! echo \"\$B\" | grep -q 'zone=action_zone'"
assert "zones: api_action_zone berkunci Next-Action ATAU POST multipart" bash -c "grep -q '^map \$http_next_action \$nini_next_action' '$NZ' && grep -qF 'map \"\$nini_next_action:\$request_method:\$content_type\" \$nini_api_action_key' '$NZ' && grep -q '^limit_req_zone \$nini_api_action_key zone=api_action_zone' '$NZ'"
# Tiru pencocokan map nginx (regex berurutan, ~* tanpa beda huruf) untuk kunci /api/.
apikey() { # string-sumber -> 0 bila dihitung
  awk '/^map "\$nini_next_action/,/^}/' "$NZ" | perl -e '
    my $s = shift; while (<STDIN>) { if (/^\s*"(~\*?)(.*)"\s+\$binary_remote_addr;/) { my ($m, $re) = ($1, $2);
      if ($m eq "~*" ? $s =~ /$re/i : $s =~ /$re/) { exit 0 } } } exit 1' "$1"
}
if command -v perl >/dev/null 2>&1; then
  assert "map /api/: POST ber-header Next-Action dihitung" apikey 'A:POST:application/json'
  assert "map /api/: POST multipart tanpa header dihitung" apikey ':POST:multipart/form-data; boundary=x'
  assert "map /api/: POST Multipart (huruf besar) dihitung" apikey ':POST:Multipart/Form-Data; boundary=x'
  assert_not "map /api/: webhook JSON tidak dihitung" apikey ':POST:application/json'
  assert_not "map /api/: webhook form-urlencoded tidak dihitung" apikey ':POST:application/x-www-form-urlencoded'
  assert_not "map /api/: GET multipart tidak dihitung" apikey ':GET:multipart/form-data'
  assert_not "map /api/: content-type berisi titik dua tidak menipu" apikey ':POST:text/plain:A:'
else
  echo "SKIP perl tidak ada: tiruan map /api/ dilewati"
fi
assert "nginx: location / dibatasi zona action_zone" bash -c "awk '/location \/ \{/,/\}/' '$N' | grep -q 'limit_req zone=action_zone'"
assert "nginx: halaman auth tetap memakai auth_zone dan juga action_zone" bash -c "grep -A3 'location ~ \^/(login' '$N' | grep -q 'zone=action_zone'"
assert "cloudflare: aturan POST di luar /api/" grep -qF 'not starts_with(http.request.uri.path, "/api/")' "$CF"
assert "cloudflare: POST multipart atau ber-header next-action di /api/ juga dihitung" bash -c "grep -F 'action-per-ip' -A4 '$CF' | grep -F 'multipart/form-data' | grep -qF '\"next-action\"'"
assert "cloudflare dan nginx menyebut alasan angka batas server action" bash -c "grep -qi 'simpan' '$CF' && grep -qi 'simpan' '$NZ'"

# ---------- 16. minor tertunda Task 13: sinyal setelah swap, kunci, penanda rollback, glob audit ----------
for sig in HUP TERM INT; do
  setup; export FAKE_PM2_SIGNAL=$sig; IN="$YD"; dep --yes; unset FAKE_PM2_SIGNAL
  assert "sinyal $sig setelah swap: rollback ke rilis lama, keluar bukan 0" bash -c "[ $RC -ne 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ]"
  assert "sinyal $sig setelah swap: rilis baru ditandai .failed, .last-good tidak diubah" bash -c "ls '$T/app/releases'/*/.failed && [ ! -e '$T/app/shared/.last-good' ]"
  assert "sinyal $sig setelah swap: health rilis lama dicek ulang dan kunci dilepas" bash -c "[ \$(grep -c '^curl' '$T/calls.log') -ge 1 ] && [ ! -e '$T/app/shared/.nini.lock' ]"
done
setup; export FAKE_PM2_SIGNAL=HUP; IN="$YD"; dep --yes; unset FAKE_PM2_SIGNAL
assert "sinyal HUP: catatan pemulihan ada di shared/deploy-recover.log" bash -c "grep -qi 'rollback' '$T/app/shared/deploy-recover.log'"
setup; rm "$T/app/current"; rm -rf "$T/app/releases/$REL0"; export FAKE_PM2_SIGNAL=TERM; IN="$YD"; dep --yes; unset FAKE_PM2_SIGNAL
assert "sinyal setelah swap pada deploy pertama: pm2 stop dan current dilepas" bash -c "[ $RC -ne 0 ] && grep -q '^pm2 stop' '$T/calls.log' && [ ! -e '$T/app/current' ]"
setup; touch "$T/hold"
( cd "$T" && printf '%s' "$YD" | env PATH="$T/bin:$PATH" HOME="$T/home" FAKE_LOG="$T/calls.log" FAKE_SRC="$T/src" FAKE_HOLD="$T/hold" FAKE_PGPASS_LINE="$PGPASS_LINE" HEALTH_RETRIES=2 HEALTH_DELAY=0 bash "$D/deploy.sh" "$T/app" --source "$T/src" --yes ) >"$T/outA" 2>&1 &
APID=$!
for _ in $(seq 1 50); do grep -q '^npm run build' "$T/calls.log" 2>/dev/null && break; /bin/sleep 0.1; done
DPID="$(cat "$T/app/shared/.nini.lock/pid" 2>/dev/null || true)"
[ -n "$DPID" ] && kill -TERM "$DPID" 2>/dev/null; rm -f "$T/hold"; wait "$APID"; ARC=$?
assert "sinyal sebelum swap (saat build): current tetap, keluar bukan 0, kunci dilepas" bash -c "[ -n '$DPID' ] && [ $ARC -ne 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ] && [ ! -e '$T/app/shared/.nini.lock' ] && ! grep -q '^pm2' '$T/calls.log'"
# kunci: release_lock hanya menghapus kunci miliknya sendiri
setup; L="$T/app/shared/.nini.lock"
bash -c ". '$S/common.sh'; acquire_lock '$L'; echo 424242 >'$L/pid'; release_lock" >/dev/null 2>&1
assert "release_lock tidak menghapus kunci yang sudah diambil alih proses lain" bash -c "[ -d '$L' ] && [ \"\$(cat '$L/pid')\" = 424242 ]"
rm -rf "$L"; bash -c ". '$S/common.sh'; acquire_lock '$L'; release_lock" >/dev/null 2>&1
assert "release_lock menghapus kunci milik sendiri" test ! -e "$L"
# rollback: tujuan yang gagal ditandai, rilis yang ditinggalkan tidak dipilih otomatis lagi
setup; mkrel 20240202000000-new; ln -sfn releases/20240202000000-new "$T/app/current"; echo 20240202000000-new >"$T/app/shared/.last-good"; mkrel 20230101000000-older
export FAKE_CURL=fail; IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --to "$REL0" --yes; unset FAKE_CURL
assert "rollback health gagal: tujuan ditandai .rollback-failed" bash -c "[ $RC -eq 1 ] && [ -e '$T/app/releases/$REL0/.rollback-failed' ] && [ ! -e '$T/app/releases/$REL0/.failed' ]"
IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --yes
assert "rollback berikutnya tidak kembali ke rilis yang ditinggalkan (last-good) melainkan rilis sehat lebih lama" bash -c "[ $RC -eq 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/20230101000000-older' ]"
IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --to 20240202000000-new --yes
assert "rollback --to eksplisit ke rilis yang ditinggalkan tetap boleh dan penandanya dihapus" bash -c "[ $RC -eq 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/20240202000000-new' ] && [ ! -e '$T/app/releases/20240202000000-new/.rolled-back' ]"
setup; mkrel 20240202000000-new; ln -sfn releases/20240202000000-new "$T/app/current"; export FAKE_PM2_FAIL=always; IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --yes; unset FAKE_PM2_FAIL
assert "rollback pm2 gagal: tujuan ditandai .rollback-failed" bash -c "[ $RC -eq 1 ] && [ -e '$T/app/releases/$REL0/.rollback-failed' ] && [ ! -e '$T/app/releases/$REL0/.failed' ]"
setup; mkrel 20240202000000-new; ln -sfn releases/20240202000000-new "$T/app/current"; export FAKE_PM2_SIGNAL=HUP; IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --yes; unset FAKE_PM2_SIGNAL
assert "rollback: sinyal setelah swap tetap memeriksa health dan mencatat hasilnya" bash -c "[ $RC -ne 0 ] && [ \"\$(cat '$T/app/shared/.last-good' 2>/dev/null)\" = '$REL0' ] && [ ! -e '$T/app/shared/.nini.lock' ]"
# gangguan DB: dua rollback gagal tidak boleh mengunci rilis baik
G=20240102000000-good; B=20240103000000-bad
setup; mkrel $G; mkrel $B; ln -sfn releases/$B "$T/app/current"; echo $B >"$T/app/shared/.last-good"
export FAKE_CURL=fail
for _ in 1 2; do IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --yes; done
unset FAKE_CURL
assert "gangguan DB: dua rollback gagal, tidak ada penanda .failed" bash -c "[ -e '$T/app/releases/$G/.rollback-failed' ] && [ -e '$T/app/releases/$REL0/.rollback-failed' ] && ! ls '$T/app/releases'/*/.failed"
run bash "$D/rollback.sh" "$T/app"
assert "gangguan DB: pilihan otomatis melewati .rollback-failed" bash -c "[ $RC -ne 0 ] && grep -q 'tidak ada rilis sehat' '$T/out'"
IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --to $G --yes
assert "gangguan DB: --to menerima .rollback-failed, sukses menghapusnya" bash -c "[ $RC -eq 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/$G' ] && [ ! -e '$T/app/releases/$G/.rollback-failed' ]"

# pipa stdout putus setelah swap (SSH tanpa TTY, "| tee" mati): pemulihan tetap selesai
# piped <skrip> <arg...>: pembaca menutup pipa begitu health pertama dipanggil, curl menunggu sampai itu.
piped() {
  (cd "$T" && printf '%s' "$IN" | env PATH="$T/bin:$PATH" HOME="$T/home" FAKE_LOG="$T/calls.log" FAKE_SRC="$T/src" FAKE_CURL_WAIT="$T/closed" \
    HEALTH_RETRIES=2 HEALTH_DELAY=0 bash "$@" 2>&1) | {
    for _ in $(seq 1 100); do grep -q '^curl' "$T/calls.log" && break; /bin/sleep 0.1; done
    exec 0<&-; : >"$T/closed"; }
  RC=${PIPESTATUS[0]}
}
setup; export FAKE_CURL=fail; IN="$YD"; piped "$D/deploy.sh" "$T/app" --source "$T/src" --yes
assert "pipa putus saat deploy: current kembali ke rilis lama, keluar 141" bash -c "[ $RC -eq 141 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ]"
assert "pipa putus saat deploy: rilis baru .failed, kunci dilepas" bash -c "ls '$T/app/releases'/*/.failed && [ ! -e '$T/app/shared/.nini.lock' ]"
assert "pipa putus saat deploy: catatan di shared/deploy-recover.log" grep -qi 'rollback otomatis' "$T/app/shared/deploy-recover.log"
setup; mkrel 20240202000000-new; ln -sfn releases/20240202000000-new "$T/app/current"; export FAKE_CURL=fail; IN="rollback
"; piped "$D/rollback.sh" "$T/app" --yes
assert "pipa putus saat rollback: tujuan .rollback-failed, kunci dilepas, keluar 141" bash -c "[ $RC -eq 141 ] && [ -e '$T/app/releases/$REL0/.rollback-failed' ] && [ ! -e '$T/app/shared/.nini.lock' ]"
assert "pipa putus saat rollback: catatan di shared/deploy-recover.log" grep -q 'TIDAK sehat' "$T/app/shared/deploy-recover.log"

# audit: semua sertifikat situs diperiksa, glob sekali (nama berspasi utuh)
setup; mkdir -p "$T/certs"; : >"$T/certs/a-origin-pull-ca.pem"; : >"$T/certs/site one.pem"; : >"$T/certs/site2.pem"; AUD AUDIT_CERT= AUDIT_CERT_GLOBS="$T/certs/*.pem $T/nothing/*.pem"
assert "server-audit: semua sertifikat situs diperiksa, nama berspasi utuh" bash -c "grep -q 'openssl .*site one.pem' '$T/calls.log' && grep -q 'openssl .*site2.pem' '$T/calls.log' && ! grep -q 'openssl .*origin-pull' '$T/calls.log' && ! grep -q 'nothing' '$T/calls.log'"
assert "server-audit: tiap sertifikat disebut jalurnya" bash -c "grep -q 'site one.pem' '$T/out' && grep -q 'site2.pem' '$T/out'"

# ---------- 17. shared/storage, batas RAM build, backup/restore storage, adopt-existing.sh ----------
setup; mkdir -p "$T/app/shared/storage"; echo "upload-lama" >"$T/app/shared/storage/bukti.txt"; IN="$YD"; dep --yes
assert "deploy: shared/storage dibuat (700) dan ditautkan ke rilis baru" bash -c "[ $RC -eq 0 ] && [ -L '$T/app/current/storage' ] && [ \"\$(readlink '$T/app/current/storage')\" = '$T/app/shared/storage' ] && [ \"\$(cat '$T/app/current/storage/bukti.txt')\" = 'upload-lama' ]"
assert "deploy: batas RAM build NODE_OPTIONS dipasang (1024MB)" grep -q 'node_opts=.*--max-old-space-size=1024' "$T/calls.log"
/bin/sleep 1
for i in 1 2 3 4; do mkdir -p "$T/app/releases/2023010${i}000000-r$i"; done
IN="$YD"; dep --yes
assert "deploy kedua + pemangkasan rilis: unggahan di shared/storage tetap utuh" bash -c "[ $RC -eq 0 ] && [ \"\$(cat '$T/app/current/storage/bukti.txt')\" = 'upload-lama' ]"
setup; export FAKE_TRACKED_STORAGE=1; IN="$YD"; dep --yes; unset FAKE_TRACKED_STORAGE
assert "deploy menolak berkas di dalam storage/ yang dilacak git" bash -c "[ $RC -ne 0 ] && grep -qi 'storage' '$T/out' && [ \"\$(readlink '$T/app/current')\" = 'releases/$REL0' ]"

# backup & restore dengan shared/storage
setup; mkdir -p "$T/app/shared/storage" "$T/bk"; echo "foto-1" >"$T/app/shared/storage/a.txt"
BK --yes
assert "backup: membuat arsip .storage.tar.gz izin 600 bila shared/storage tidak kosong" bash -c "[ $RC -eq 0 ] && f=\$(ls '$T/bk'/db-*.storage.tar.gz | head -1) && [ -f \"\$f\" ] && [ \"\$(ls -l \"\$f\" | cut -c1-10)\" = '-rw-------' ]"
SDUMP="$(ls "$T/bk"/db-*.dump | head -1)"
SARCH="$(ls "$T/bk"/db-*.storage.tar.gz | head -1)"
echo "foto-baru" >"$T/app/shared/storage/a.txt"
IN="restore
"; run bash "$S/restore.sh" --env-file "$T/app/shared/.env" --file "$SDUMP" --dir "$T/bk" --yes
assert "restore DB saja: tidak menimpa shared/storage" bash -c "[ $RC -eq 0 ] && [ \"\$(cat '$T/app/shared/storage/a.txt')\" = 'foto-baru' ]"
IN="restore
"; run bash "$S/restore.sh" --env-file "$T/app/shared/.env" --file "$SDUMP" --storage-file "$SARCH" --dir "$T/bk" --yes
assert "restore --storage-file: snapshot storage dulu lalu pulihkan storage" bash -c "[ $RC -eq 0 ] && [ \"\$(cat '$T/app/shared/storage/a.txt')\" = 'foto-1' ] && ls '$T/bk'/pre-restore-*.storage.tar.gz"
# arsip berbahaya dengan path traversal ditolak sebelum menyentuh apa pun
mkdir -p "$T/evil"; echo bad >"$T/evil/x"; (cd "$T/evil" && tar -czf "$T/evil.tar.gz" --transform='s|^|../|' x 2>/dev/null || python3 -c "import tarfile; t=tarfile.open('$T/evil.tar.gz','w:gz'); t.add('x','../evil-x'); t.close()")
IN="restore
"; run bash "$S/restore.sh" --env-file "$T/app/shared/.env" --file "$SDUMP" --storage-file "$T/evil.tar.gz" --dir "$T/bk" --yes
assert "restore: menolak arsip storage berisi jalur ../" bash -c "[ $RC -ne 0 ] && grep -qi 'tidak aman' '$T/out'"

# adopt-existing.sh
setup; LEG="$T/legacy-app"; NEWAPP="$T/adopted-app"
mkdir -p "$LEG/data" "$LEG/uploads" "$LEG/.next"
printf 'PORT=3200\nDATABASE_URL=sqlite://data/pager.db\nBETTER_AUTH_SECRET=PLANTED-ADOPT-SECRET\n' >"$LEG/.env"
echo "sqlite-bytes" >"$LEG/data/pager.db"
echo "jpg-bytes" >"$LEG/uploads/bukti.jpg"
echo "app-code" >"$LEG/index.js"
run bash "$D/adopt-existing.sh" "$LEG" --to "$NEWAPP"
assert "adopt-existing dry-run: keluar 0, tidak membuat tujuan, tanpa membocorkan rahasia" bash -c "[ $RC -eq 0 ] && grep -q DRY-RUN '$T/out' && [ ! -e '$NEWAPP/current' ] && ! grep -q 'PLANTED-ADOPT-SECRET' '$T/out'"
IN="adopt
"; run bash "$D/adopt-existing.sh" "$LEG" --to "$NEWAPP" --yes
assert "adopt-existing --yes: memindahkan tata letak, .env 600, data & uploads tetap utuh lewat symlink" bash -c "[ $RC -eq 0 ] && [ -L '$NEWAPP/current' ] && [ \"\$(ls -l '$NEWAPP/shared/.env' | cut -c1-10)\" = '-rw-------' ] && [ \"\$(cat '$NEWAPP/current/data/pager.db')\" = 'sqlite-bytes' ] && [ \"\$(cat '$NEWAPP/current/uploads/bukti.jpg')\" = 'jpg-bytes' ] && [ -L '$NEWAPP/current/data' ] && [ -L '$NEWAPP/current/uploads' ]"
assert "adopt-existing: folder lama tetap utuh" bash -c "[ \"\$(cat '$LEG/data/pager.db')\" = 'sqlite-bytes' ] && [ \"\$(cat '$LEG/uploads/bukti.jpg')\" = 'jpg-bytes' ]"
IN="adopt
"; run bash "$D/adopt-existing.sh" "$LEG" --to "$NEWAPP" --yes
assert "adopt-existing: menolak menimpa app-dir yang sudah aktif" test "$RC" -ne 0

echo; [ "$FAILS" -eq 0 ] && echo "SKRIP: SEMUA LULUS" || { echo "SKRIP: $FAILS GAGAL"; exit 1; }
