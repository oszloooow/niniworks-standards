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

SECRET="s3cr3t-PLANTED-Zq9"
SCRIPTS="$D/deploy.sh $D/rollback.sh $D/lib.sh $S/backup.sh $S/restore.sh $S/server-audit.sh"

# ---------- shim generik ----------
mkshims() {
  local b="$1"; mkdir -p "$b"
  cat >"$b/fake" <<'EOF'
#!/usr/bin/env bash
n="$(basename "$0")"
echo "$n $*" >>"${FAKE_LOG:-/dev/null}"
case "$n" in
  git)
    [ "${1:-}" = "-C" ] && shift 2
    case "$*" in
      "rev-parse --is-inside-work-tree") echo true ;;
      "rev-parse --abbrev-ref HEAD") echo "${FAKE_BRANCH:-feature/x}" ;;
      "rev-parse --short HEAD") echo abc1234 ;;
      "status --porcelain") [ -n "${FAKE_DIRTY:-}" ] && echo " M file.ts"; exit 0 ;;
      archive*) tar -c -C "$FAKE_SRC" . ;;
      *) exit 0 ;;
    esac ;;
  npm)
    case "$*" in
      "ci"*) mkdir -p node_modules ;;
      "run build"*) mkdir -p .next ;;
      "run db:migrate"*) exit "${FAKE_MIGRATE_RC:-0}" ;;
    esac ;;
  curl)
    if [ "${FAKE_CURL:-ok}" = ok ]; then echo '{"ok":true}'; else exit 22; fi ;;
  pg_dump)
    f=""; while [ $# -gt 0 ]; do [ "$1" = "-f" ] && f="$2"; shift; done
    [ -n "${PGDATABASE:-}" ] && echo "pg_dump PGDATABASE=set" >>"$FAKE_LOG"
    [ -n "${FAKE_PGDUMP_FAIL:-}" ] && exit 1
    echo PGDMP-fake >"$f" ;;
  pg_restore)
    if [ "${1:-}" = "--list" ]; then head -c5 "$2" | grep -q PGDMP || exit 1; echo "; archive list"; else echo "-- sql"; fi ;;
  psql) cat >/dev/null ;;
  sudo) exit 99 ;;
  sleep) exit 0 ;;
  nginx) echo "nginx: configuration file test is successful" >&2 ;;
  pm2) case "$*" in "jlist") echo '[{"name":"app","pm2_env":{"status":"online"}}]' ;; "status"|"ls") echo "app online" ;; esac ;;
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
  mkdir -p "$T/home" "$T/src/drizzle" "$T/app/shared" "$T/app/releases/20240101000000-old" "$T/app/backups"
  echo '{}' >"$T/src/package.json"
  echo "CREATE TABLE a (id int);" >"$T/src/drizzle/0001.sql"
  printf 'DATABASE_URL=postgresql://u:%s@127.0.0.1:5432/app_prod\nBETTER_AUTH_SECRET=%s-auth\nPORT=3100\n' "$SECRET" "$SECRET" >"$T/app/shared/.env"
  chmod 600 "$T/app/shared/.env"
  ln -s releases/20240101000000-old "$T/app/current"
  : >"$T/calls.log"
  unset FAKE_BRANCH FAKE_DIRTY FAKE_CURL FAKE_PGDUMP_FAIL FAKE_MIGRATE_RC NINI_BACKUP_HOOK
  IN=""
}
run() {
  (cd "$T" && printf '%s' "$IN" | env PATH="$T/bin:$PATH" HOME="$T/home" FAKE_LOG="$T/calls.log" FAKE_SRC="$T/src" \
    HEALTH_RETRIES=2 HEALTH_DELAY=0 "$@") >"$T/out" 2>&1
  RC=$?
}
cur() { readlink "$T/app/current"; }
called() { grep -q "$1" "$T/calls.log"; }
lineno() { grep -n "$1" "$T/calls.log" | head -1 | cut -d: -f1; }
out_has() { local a="$1"; [ "$a" = "-i" ] && { shift; a="$1"; }; grep -qi -- "$a" "$T/out"; }
dep() { run bash "$D/deploy.sh" "$T/app" --source "$T/src" "$@"; }

# ---------- 1. sintaks dan shellcheck ----------
for f in $SCRIPTS; do
  if [ ! -f "$f" ]; then bad "ada: $f"; continue; fi
  assert "bash -n $(basename "$f")" bash -n "$f"
  if command -v shellcheck >/dev/null 2>&1; then
    assert "shellcheck $(basename "$f")" shellcheck -x "$f"
  fi
  assert_not "$(basename "$f"): tanpa eval" grep -nE '(^|[;&|[:space:]])eval[[:space:]]' "$f"
  assert_not "$(basename "$f"): tanpa curl|sh" grep -nE '(curl|wget).*\|[[:space:]]*(ba)?sh' "$f"
  assert_not "$(basename "$f"): tanpa sudo dijalankan" grep -nE '^[[:space:]]*(sudo|if sudo|.*\$\(sudo)[[:space:]]' "$f"
  assert "$(basename "$f"): set -euo pipefail" grep -q 'set -euo pipefail' "$f"
  assert_not "$(basename "$f"): tanpa git push" grep -nE '^[^#]*git[^#]* push' "$f"
done
[ -f "$D/deploy.sh" ] || { echo; echo "$FAILS GAGAL (skrip belum ada)"; exit 1; }

# ---------- 2. deploy: dry-run ----------
setup; dep
assert "deploy dry-run keluar 0" test "$RC" -eq 0
assert "deploy dry-run menyebut DRY-RUN" out_has "DRY-RUN"
assert "deploy dry-run: current tidak berubah" test "$(cur)" = "releases/20240101000000-old"
assert "deploy dry-run: tidak ada rilis baru" test "$(ls "$T/app/releases" | wc -l | tr -d ' ')" = "1"
assert_not "deploy dry-run: tidak memanggil pm2, npm, pg_dump, curl" grep -qE '^(pm2|npm|pg_dump|curl) ' "$T/calls.log"

# ---------- 3. deploy: penolakan ----------
setup; export FAKE_DIRTY=1; IN="deploy
"; dep --yes
assert "deploy menolak pohon kotor" test "$RC" -ne 0
assert "deploy kotor: current tetap" test "$(cur)" = "releases/20240101000000-old"
setup; export FAKE_BRANCH=main; IN="deploy
"; dep --yes
assert "deploy menolak branch main" test "$RC" -ne 0
assert "deploy main: current tetap" test "$(cur)" = "releases/20240101000000-old"
setup; export FAKE_BRANCH=main; IN="deploy
"; dep --yes --allow-main
assert "deploy main dengan --allow-main jalan dan memberi peringatan" bash -c "[ $RC -eq 0 ] && grep -qi 'PERINGATAN' '$T/out'"
setup; export FAKE_DIRTY=1; IN="deploy
"; dep --yes --allow-dirty
assert "deploy kotor dengan --allow-dirty jalan dan memberi peringatan" bash -c "[ $RC -eq 0 ] && grep -qi 'PERINGATAN' '$T/out'"
setup; chmod 644 "$T/app/shared/.env"; IN="deploy
"; dep --yes
assert "deploy menolak .env dengan izin longgar" test "$RC" -ne 0
assert "deploy .env longgar: tidak ada perubahan" test "$(cur)" = "releases/20240101000000-old"

# ---------- 4. deploy: konfirmasi ----------
setup; IN=""; dep --yes
assert "deploy --yes tanpa ketikan konfirmasi ditolak" test "$RC" -ne 0
assert "deploy tanpa konfirmasi: tidak ada rilis baru" test "$(ls "$T/app/releases" | wc -l | tr -d ' ')" = "1"
setup; IN="ya
"; dep --yes
assert "deploy dengan konfirmasi salah ditolak" test "$RC" -ne 0
setup; IN="deploy
"; run bash "$D/deploy.sh" "$T/app" --source "$T/src"
assert "deploy tanpa --yes tidak menanyakan apa pun dan tidak mengubah" test "$(cur)" = "releases/20240101000000-old"

# ---------- 5. deploy: sukses ----------
setup; IN="deploy
"; dep --yes
assert "deploy sukses keluar 0" test "$RC" -eq 0
assert "deploy: current menunjuk rilis baru" bash -c "[ \"\$(readlink '$T/app/current')\" != 'releases/20240101000000-old' ]"
assert "deploy: rilis lama tetap ada" test -d "$T/app/releases/20240101000000-old"
assert "deploy: cadangan dibuat di backups" bash -c "ls '$T/app/backups'/*.dump"
B="$(lineno '^pg_dump')"; M="$(lineno 'npm run db:migrate')"
assert "deploy: pg_dump sebelum migrasi" bash -c "[ -n '$B' ] && [ -n '$M' ] && [ '$B' -lt '$M' ]"
assert "deploy: pm2 dimuat ulang" called '^pm2 .*\(reload\|startOrReload\)'
assert "deploy: health check dipanggil" called '^curl .*api/health'
assert "deploy: mencetak jalur restore" out_has "restore.sh"
assert "deploy: tidak pernah git push" bash -c "! grep -q 'push' '$T/calls.log'"

# ---------- 6. deploy: health gagal -> rollback otomatis ----------
setup; export FAKE_CURL=fail; IN="deploy
"; dep --yes
assert "health gagal: keluar 1" test "$RC" -eq 1
assert "health gagal: current kembali ke rilis lama" test "$(cur)" = "releases/20240101000000-old"
assert "health gagal: menyebut rollback" out_has -i "rollback\|dikembalikan"
assert "health gagal: pm2 dimuat ulang lagi setelah rollback" test "$(grep -c '^pm2 .*\(reload\|startOrReload\)' "$T/calls.log")" -ge 2
assert "health gagal: cadangan tetap ada" bash -c "ls '$T/app/backups'/*.dump"

# ---------- 7. deploy: cadangan gagal -> berhenti sebelum migrasi ----------
setup; export FAKE_PGDUMP_FAIL=1; IN="deploy
"; dep --yes
assert "cadangan gagal: keluar tidak 0" test "$RC" -ne 0
assert "cadangan gagal: tidak ada migrasi" bash -c "! grep -q 'db:migrate' '$T/calls.log'"
assert "cadangan gagal: tidak ada pm2" bash -c "! grep -q '^pm2' '$T/calls.log'"
assert "cadangan gagal: current tetap" test "$(cur)" = "releases/20240101000000-old"

# ---------- 8. deploy: migrasi gagal, migrasi merusak ----------
setup; export FAKE_MIGRATE_RC=1; IN="deploy
"; dep --yes
assert "migrasi gagal: current tetap dan keluar tidak 0" bash -c "[ $RC -ne 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/20240101000000-old' ]"
assert "migrasi gagal: menyebut cadangan untuk restore" out_has "restore.sh"
setup; echo "DROP TABLE users;" >"$T/src/drizzle/0002.sql"; IN="deploy
"; dep --yes
assert "migrasi DROP ditolak tanpa persetujuan terpisah" bash -c "[ $RC -ne 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/20240101000000-old' ]"
setup; echo "DROP TABLE users;" >"$T/src/drizzle/0002.sql"; IN="deploy
"; dep --yes --approve-destructive-migration
assert "migrasi DROP jalan dengan persetujuan terpisah" test "$RC" -eq 0

# ---------- 9. deploy: simpan 3 rilis ----------
setup; for i in 1 2 3 4; do mkdir -p "$T/app/releases/2023010${i}000000-r$i"; done
IN="deploy
"; dep --yes
assert "deploy menyimpan paling banyak 3 rilis" test "$(ls "$T/app/releases" | wc -l | tr -d ' ')" -le 3
assert "deploy tidak menghapus rilis current" test -d "$T/app/releases/$(basename "$(cur)")"

# ---------- 10. rahasia dan sudo ----------
setup; IN="deploy
"; dep --yes
assert "rahasia tidak tercetak oleh deploy" bash -c "! grep -q PLANTED '$T/out'"
assert "rahasia tidak ada di argumen perintah" bash -c "! grep -q PLANTED '$T/calls.log'"
assert "pg_dump menerima URL lewat lingkungan" called 'pg_dump PGDATABASE=set'
assert "sudo tidak pernah dipanggil" bash -c "! grep -q '^sudo' '$T/calls.log'"
setup; export FAKE_CURL=fail; IN="deploy
"; dep --yes
assert "rahasia tidak tercetak saat gagal" bash -c "! grep -q PLANTED '$T/out'"

# ---------- 11. rollback.sh ----------
setup; mkdir -p "$T/app/releases/20240202000000-new"; ln -sfn releases/20240202000000-new "$T/app/current"
run bash "$D/rollback.sh" "$T/app"
assert "rollback dry-run: tidak mengubah" bash -c "[ $RC -eq 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/20240202000000-new' ] && grep -q DRY-RUN '$T/out'"
IN=""; run bash "$D/rollback.sh" "$T/app" --yes
assert "rollback --yes tanpa konfirmasi ditolak" bash -c "[ $RC -ne 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/20240202000000-new' ]"
IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --yes
assert "rollback: current kembali ke rilis sebelumnya" bash -c "[ $RC -eq 0 ] && [ \"\$(readlink '$T/app/current')\" = 'releases/20240101000000-old' ]"
assert "rollback: pm2 dimuat ulang dan health dicek" bash -c "grep -q '^pm2' '$T/calls.log' && grep -q 'api/health' '$T/calls.log'"
assert "rollback: tidak menyentuh database" bash -c "! grep -qE '^(pg_restore|psql|pg_dump)' '$T/calls.log'"
assert "rollback: mengingatkan soal migrasi" out_has -i "migrasi"
setup; mkdir -p "$T/app/releases/20240202000000-new"; ln -sfn releases/20240202000000-new "$T/app/current"; export FAKE_CURL=fail; IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --yes
assert "rollback dengan health gagal: keluar 1 dan melapor" bash -c "[ $RC -eq 1 ] && grep -qi 'gagal' '$T/out'"
setup; rmdir "$T/app/releases/20240101000000-old"; IN="rollback
"; run bash "$D/rollback.sh" "$T/app" --yes
assert "rollback tanpa rilis sebelumnya ditolak" test "$RC" -ne 0

# ---------- 12. backup.sh ----------
BK() { run bash "$S/backup.sh" --env-file "$T/app/shared/.env" --dir "$T/bk" "$@"; }
setup; mkdir -p "$T/bk"; touch -t 202001010000 "$T/bk/db-20200101-000000.dump"
BK
assert "backup dry-run: tidak membuat apa pun" bash -c "[ $RC -eq 0 ] && grep -q DRY-RUN '$T/out' && [ \$(ls '$T/bk' | wc -l) -eq 1 ] && ! grep -q '^pg_dump' '$T/calls.log'"
BK --yes
assert "backup --yes membuat berkas dan memverifikasi dengan pg_restore --list" bash -c "[ $RC -eq 0 ] && grep -q '^pg_restore --list' '$T/calls.log' && ls '$T/bk'/db-2*.dump | grep -vq 2020"
assert "backup: berkas tua (30 hari) dihapus setelah yang baru terverifikasi" test ! -e "$T/bk/db-20200101-000000.dump"
assert "backup: berkas izin 600" bash -c "for f in '$T'/bk/*.dump; do [ \"\$(ls -l \"\$f\" | cut -c1-10)\" = '-rw-------' ] || exit 1; done"
assert "backup: tidak mencetak rahasia" bash -c "! grep -q PLANTED '$T/out' && ! grep -q PLANTED '$T/calls.log'"
setup; mkdir -p "$T/bk"; touch -t 202001010000 "$T/bk/db-20200101-000000.dump"; export FAKE_PGDUMP_FAIL=1
BK --yes
assert "backup gagal: keluar tidak 0 dan cadangan lama tidak dihapus" bash -c "[ $RC -ne 0 ] && [ -e '$T/bk/db-20200101-000000.dump' ]"
assert "backup gagal: tidak meninggalkan berkas setengah jadi" bash -c "[ \$(ls '$T/bk' | wc -l) -eq 1 ]"
setup; mkdir -p "$T/bk"; printf '#!/bin/sh\necho "$1" >> "%s/hook.log"\n' "$T" >"$T/hook.sh"; chmod +x "$T/hook.sh"; export NINI_BACKUP_HOOK="$T/hook.sh"
BK --yes
assert "backup memanggil kait salinan luar server dengan jalur berkas" bash -c "[ $RC -eq 0 ] && grep -q '\\.dump' '$T/hook.log'"
setup; chmod 644 "$T/app/shared/.env"; BK --yes
assert "backup menolak .env izin longgar" test "$RC" -ne 0

# ---------- 13. restore.sh ----------
RS() { run bash "$S/restore.sh" --env-file "$T/app/shared/.env" --file "$T/bk/db-20240101-000000.dump" --dir "$T/bk" "$@"; }
setup; mkdir -p "$T/bk"; echo PGDMP-fake >"$T/bk/db-20240101-000000.dump"
RS
assert "restore dry-run: tidak mengubah, mencetak rencana" bash -c "[ $RC -eq 0 ] && grep -q DRY-RUN '$T/out' && ! grep -q '^psql' '$T/calls.log'"
IN=""; RS --yes
assert "restore --yes tanpa konfirmasi ditolak" bash -c "[ $RC -ne 0 ] && ! grep -q '^psql' '$T/calls.log'"
IN="restore
"; RS --yes
P="$(lineno '^pg_dump')"; R="$(lineno '^psql')"
assert "restore: snapshot kondisi sekarang sebelum memulihkan" bash -c "[ $RC -eq 0 ] && [ -n '$P' ] && [ -n '$R' ] && [ '$P' -lt '$R' ] && ls '$T'/bk/pre-restore-*.dump"
assert "restore: mencetak jalur snapshot untuk kembali" out_has "pre-restore"
assert "restore: tidak mencetak rahasia" bash -c "! grep -q PLANTED '$T/out' && ! grep -q PLANTED '$T/calls.log'"
setup; mkdir -p "$T/bk"; echo PGDMP-fake >"$T/bk/db-20240101-000000.dump"; export FAKE_PGDUMP_FAIL=1; IN="restore
"; RS --yes
assert "restore: snapshot gagal membatalkan restore" bash -c "[ $RC -ne 0 ] && ! grep -q '^psql' '$T/calls.log'"
setup; mkdir -p "$T/bk"; echo garbage >"$T/bk/db-20240101-000000.dump"; IN="restore
"; RS --yes
assert "restore: berkas rusak ditolak sebelum menyentuh apa pun" bash -c "[ $RC -ne 0 ] && ! grep -q '^psql' '$T/calls.log' && ! grep -q '^pg_dump' '$T/calls.log'"

# ---------- 14. server-audit.sh ----------
setup; printf 'Jan 1 sshd: Failed password for root\nJan 1 sshd: Failed password for admin\nJan 1 sshd: Accepted publickey\n' >"$T/auth.log"
run env AUDIT_AUTH_LOG="$T/auth.log" AUDIT_CERT="$T/none.pem" bash "$S/server-audit.sh"
assert "server-audit keluar 0" test "$RC" -eq 0
for k in disk memori pm2 nginx port ufw fail2ban pembaruan sertifikat "login gagal"; do
  assert "server-audit memeriksa: $k" out_has -i "$k"
done
assert "server-audit menghitung login gagal (2)" out_has "login gagal.*2"
assert "server-audit: tidak ada perintah yang mengubah" bash -c "! grep -qE '^(pm2 (restart|reload|delete|stop|start)|ufw (enable|allow|deny|delete)|apt(-get)? (install|upgrade|remove)|sudo)' '$T/calls.log'"
assert "server-audit: tidak mencetak rahasia" bash -c "! grep -q PLANTED '$T/out'"
assert_not "server-audit: tidak ada redirect penulisan ke /etc" grep -nE '>[[:space:]]*/etc' "$S/server-audit.sh"

# ---------- 15. templat ----------
E="$DT/ecosystem.config.js"; N="$DT/nginx.conf"; CF="$DT/cloudflare-rate-limit.md"
assert "ecosystem.config.js ada" test -f "$E"
if command -v node >/dev/null 2>&1; then assert "ecosystem.config.js sintaks valid (node --check)" node --check "$E"; fi
for p in '127.0.0.1' 'cwd' 'current' 'max_memory_restart' 'autorestart' 'max_restarts' 'pm2-logrotate' '\.env'; do
  assert "ecosystem memuat: $p" grep -q -- "$p" "$E"
done
assert_not "ecosystem: tidak bind 0.0.0.0" grep -q '0\.0\.0\.0' "$E"
assert "nginx.conf ada" test -f "$N"
for p in 'limit_req_zone' 'limit_req zone=' '/api/auth' 'proxy_pass http://127.0.0.1' 'client_max_body_size' 'gzip on' 'server_tokens off' 'Strict-Transport-Security' 'X-Content-Type-Options' 'X-Frame-Options' 'Referrer-Policy' 'ssl_certificate' 'certbot' 'Cloudflare' 'location ~ /\.'; do
  assert "nginx memuat: $p" grep -qF -- "$p" "$N"
done
assert "nginx: dotfile ditolak (deny all)" grep -q 'deny all' "$N"
assert "nginx: kurung kurawal seimbang" bash -c "[ \$(tr -cd '{' <'$N' | wc -c) -eq \$(tr -cd '}' <'$N' | wc -c) ]"
assert "cloudflare-rate-limit.md ada dan menyebut /api/auth" grep -q '/api/auth' "$CF"

echo; [ "$FAILS" -eq 0 ] && echo "SKRIP: SEMUA LULUS" || { echo "SKRIP: $FAILS GAGAL"; exit 1; }
