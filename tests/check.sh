#!/usr/bin/env bash
# Uji paket skill Niniworks. Jalankan: bash tests/check.sh
set -u
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FAILS=0
ok() { echo "OK   $1"; }
bad() { echo "FAIL $1"; FAILS=$((FAILS+1)); }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

SKILLS="nini nini-ui nini-backend nini-qa nini-deploy nini-server"
GUIDES_nini="pembagian-kerja stack arsitektur cara-membuat-app demo adopsi-app-lama serah-terima"
GUIDES_nini_ui="dashboard-laporan layout navigasi tabel form-input modal-notifikasi perilaku-layar identitas-teks"
GUIDES_nini_backend="data izin auth email"
GUIDES_nini_qa="test keamanan"
GUIDES_nini_deploy="deploy rollback"
GUIDES_nini_server="pantau backup-restore insiden"

# (a)(b)(c)(d) install.sh dengan HOME sementara
H="$(mktemp -d)"
trap 'rm -rf "$H"' EXIT
mkdir -p "$H/.claude/skills"
ln -s /nonexistent/niniworks-standards/skills/niniworks-app-blueprint "$H/.claude/skills/niniworks-app-blueprint"
HOME="$H" bash "$REPO/install.sh" >/dev/null 2>&1; rc=$?
check "install.sh pertama sukses" "[ $rc -eq 0 ]"
for d in .claude/skills .agents/skills .gemini/config/skills; do
  for s in $SKILLS; do
    check "symlink $d/$s" "[ -L '$H/$d/$s' ] && [ -f '$H/$d/$s/SKILL.md' ]"
  done
done
check "symlink lama niniworks-app-blueprint dibuang" "[ ! -e '$H/.claude/skills/niniworks-app-blueprint' ] && [ ! -L '$H/.claude/skills/niniworks-app-blueprint' ]"
HOME="$H" bash "$REPO/install.sh" >/dev/null 2>&1; rc=$?
check "install.sh kedua sukses" "[ $rc -eq 0 ]"
H2="$(mktemp -d)"
mkdir -p "$H2/.claude/skills/nini-ui"; echo mine > "$H2/.claude/skills/nini-ui/own.txt"
HOME="$H2" bash "$REPO/install.sh" >/dev/null 2>&1; rc=$?
check "folder asli tidak ditimpa, skrip error" "[ $rc -ne 0 ] && [ -f '$H2/.claude/skills/nini-ui/own.txt' ] && [ ! -L '$H2/.claude/skills/nini-ui' ]"
rm -rf "$H2"
check "install.sh tanpa sudo" "! grep -q 'sudo' '$REPO/install.sh'"

# (e) panduan dan panjang SKILL.md
for s in $SKILLS; do
  var="GUIDES_${s//-/_}"
  f="$REPO/skills/$s/SKILL.md"
  check "$s/SKILL.md ada" "[ -f '$f' ]"
  [ -f "$f" ] || continue
  check "$s/SKILL.md < 120 baris" "[ \$(wc -l < '$f') -lt 120 ]"
  check "$s punya frontmatter name+description" "head -5 '$f' | grep -q '^name: $s\$' && head -5 '$f' | grep -q '^description: '"
  for g in ${!var}; do
    check "$s/guides/$g.md ada" "[ -s '$REPO/skills/$s/guides/$g.md' ]"
    check "$s/SKILL.md merujuk guides/$g.md" "grep -q 'guides/$g.md' '$f'"
  done
done
check "aset logo pindah ke nini-ui/assets" "[ -f '$REPO/skills/nini-ui/assets/niniworks-logo.png' ] && [ ! -e '$REPO/skills/niniworks-app-blueprint' ]"

# (f) tidak ada IPv4 selain 127.0.0.1 dan 0.0.0.0
IPS="$(cd "$REPO" && grep -rEnI '\b[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\b' --exclude-dir=.git --exclude-dir=node_modules . | grep -vE '127\.0\.0\.1|0\.0\.0\.0' | grep -v 'tests/check.sh')"
check "tidak ada alamat IPv4 lain" "[ -z \"\$IPS\" ]"
[ -z "$IPS" ] || echo "$IPS" | head

# (g) nini menyebut kelima skill peran dan kapan dipanggil
for s in nini-ui nini-backend nini-qa nini-deploy nini-server; do
  check "nini menyebut $s beserta kapan dipanggil" "grep -E '$s' '$REPO/skills/nini/SKILL.md' | grep -qiE 'bila|kalau|saat|setelah'"
done
check "nini fallback baca ../<nama>/SKILL.md" "grep -q '\.\./' '$REPO/skills/nini/SKILL.md'"
check "tanpa em dash" "! grep -rIl '—' '$REPO/skills' '$REPO/install.sh' '$REPO/AGENTS.md' '$REPO/README.md' | grep -q ."
check "tanpa kata template aplikasi" "! grep -rIiE 'template (application|aplikasi)' '$REPO/skills' '$REPO/AGENTS.md' '$REPO/README.md' | grep -q ."

# --- Putaran 1 ulasan ---
# (e) install.sh: symlink milik jalur lain
H3="$(mktemp -d)"; mkdir -p "$H3/.claude/skills" "$H3/other"
ln -s "$H3/other" "$H3/.claude/skills/nini-qa"
HOME="$H3" bash "$REPO/install.sh" >/dev/null 2>&1; rc=$?
check "symlink nini* ke tempat lain ditolak, tidak dialihkan" "[ $rc -ne 0 ] && [ \"\$(readlink '$H3/.claude/skills/nini-qa')\" = '$H3/other' ]"
rm -rf "$H3"
H4="$(mktemp -d)"; mkdir -p "$H4/.claude/skills" "$H4/lain"
ln -s "$H4/lain" "$H4/.claude/skills/niniworks-app-blueprint"
HOME="$H4" bash "$REPO/install.sh" >/dev/null 2>&1; rc=$?
check "blueprint milik tempat lain tidak dibuang" "[ -L '$H4/.claude/skills/niniworks-app-blueprint' ]"
rm -rf "$H4"
H5="$(mktemp -d)"; mkdir -p "$H5/.claude/skills"
ln -s "$H5/x/niniworks-standards/skills/niniworks-app-blueprint" "$H5/.claude/skills/niniworks-app-blueprint"
HOME="$H5" bash "$REPO/install.sh" >/dev/null 2>&1
check "blueprint milik niniworks-standards dibuang" "[ ! -L '$H5/.claude/skills/niniworks-app-blueprint' ]"
rm -rf "$H5"
check "install.sh tanpa komentar '..' nyasar" "! grep -q '\.\.\$' '$REPO/install.sh'"
# (d) nama pribadi tidak ada di repo
check "tidak ada nama pribadi terlarang di repo" "! grep -rIiw 'd[i]na' '$REPO' --exclude-dir=.git | grep -q ."
# (a) pemeriksa jujur
check "nini-qa menyebut scripts/nini-check dengan pemakaian nyata" "grep -q 'scripts/nini-check' '$REPO/skills/nini-qa/SKILL.md' && grep -q 'nini-ignore: alasan' '$REPO/skills/nini-qa/guides/test.md' && [ -x '$REPO/scripts/nini-check' ]"
check "tidak ada sisa kata interim pemeriksa" "! grep -rq 'Sampai skrip ada\|daftar periksa manual\|Tugas 12' '$REPO/skills' '$REPO/docs/superpowers/specs' '$REPO/AGENTS.md' '$REPO/README.md'"
check "uji pemeriksa (tests/nini-check.sh)" "bash '$REPO/tests/nini-check.sh' >/dev/null 2>&1"
# (b) health route
check "nini-backend punya potongan /api/health" "grep -rq 'SELECT 1' '$REPO/skills/nini-backend/guides' && grep -rq '503' '$REPO/skills/nini-backend/guides'"
check "deploy.md menyebut asal route health" "grep -q 'nini-backend' '$REPO/skills/nini-deploy/guides/deploy.md' && grep -q 'api/health' '$REPO/skills/nini-deploy/guides/deploy.md'"
# (c) panduan menunjuk skrip nyata
check "panduan menunjuk skrip nyata (nama berkas persis, dan berkasnya ada)" "for f in deploy.sh rollback.sh lib.sh; do [ -f '$REPO/skills/nini-deploy/scripts/'\$f ] || exit 1; done; for f in backup.sh restore.sh server-audit.sh common.sh; do [ -f '$REPO/skills/nini-server/scripts/'\$f ] || exit 1; done; for f in ecosystem.config.js nginx.conf nginx-zones.conf cloudflare-rate-limit.md; do [ -f '$REPO/skills/nini-deploy/templates/'\$f ] || exit 1; done; grep -q 'scripts/deploy.sh' '$REPO/skills/nini-deploy/guides/deploy.md' && grep -q 'templates/nginx-zones.conf' '$REPO/skills/nini-deploy/guides/deploy.md' && grep -q 'scripts/server-audit.sh' '$REPO/skills/nini-server/guides/pantau.md' && grep -q 'scripts/backup.sh' '$REPO/skills/nini-server/guides/backup-restore.md' && grep -q 'scripts/restore.sh' '$REPO/skills/nini-server/guides/backup-restore.md' && grep -q 'scripts/rollback.sh' '$REPO/skills/nini-deploy/guides/rollback.md'"
check "data.md mendefinisikan skrip db:migrate" "grep -q 'db:migrate' '$REPO/skills/nini-backend/guides/data.md' && grep -q 'drizzle-kit migrate' '$REPO/skills/nini-backend/guides/data.md'"
check "nini-server punya panduan hardening [usulan]" "grep -q 'usulan' '$REPO/skills/nini-server/guides/hardening.md' && grep -q 'guides/hardening.md' '$REPO/skills/nini-server/SKILL.md'"
# minor
check "nini-backend tidak menyebut ulang email di pasang" "! grep -q 'dan \`email\`' '$REPO/skills/nini-backend/SKILL.md'"
check "contoh seed admin pertama via createAccount" "grep -q 'createAccount' '$REPO/skills/nini-backend/guides/auth.md'"

# --- Putaran 2 ulasan ---
check "tidak ada --include=* tanpa kutip di skill" "! grep -rnE -e '--include=[*]' '$REPO/skills' | grep -q ."
check "hardening: konfirmasi login kunci di sesi KEDUA" "grep -q 'sesi kedua yang tetap terbuka' '$REPO/skills/nini-server/guides/hardening.md'"
check "hardening: izinkan port SSH sebelum ufw enable" "grep -q 'izinkan port SSH di ufw SEBELUM ufw enable' '$REPO/skills/nini-server/guides/hardening.md'"
check "hardening: urutan bernomor" "grep -q '^1\\. ' '$REPO/skills/nini-server/guides/hardening.md' && grep -q '^5\\. ' '$REPO/skills/nini-server/guides/hardening.md'"
check "contoh seed: kanal pribadi, tidak di log atau CI" "grep -q 'kanal pribadi' '$REPO/skills/nini-backend/guides/auth.md' && grep -q 'CI' '$REPO/skills/nini-backend/guides/auth.md'"
check "potongan health memuat sql select 1" "grep -rqF 'sql\`select 1\`' '$REPO/skills/nini-backend/guides/data.md'"

# --- Skrip deploy dan server (Tugas 13) ---
bash "$REPO/tests/scripts.sh" >"$H/scripts.out" 2>&1; rc=$?
check "tests/scripts.sh lulus (skrip deploy dan server)" "[ $rc -eq 0 ]"
[ $rc -eq 0 ] || grep '^FAIL' "$H/scripts.out" | head
check "tidak ada 'Tugas 13' tersisa di panduan" "! grep -rq 'Tugas 13' '$REPO/skills'"
check "tidak ada 'garis besar' tersisa di panduan deploy dan server" "! grep -rqi 'garis besar' '$REPO/skills/nini-deploy' '$REPO/skills/nini-server'"

# --- Ulasan akhir ---
for k in APP_URL BETTER_AUTH_SECRET DATABASE_URL PORT SMTP_HOST SMTP_PORT SMTP_USER SMTP_PASS SMTP_FROM_NAME; do
  check "data.md: daftar env lengkap memuat $k" "grep -q '^| \`$k\`' '$REPO/skills/nini-backend/guides/data.md'"
done
check "deploy.md menyebut APP_URL dan bahwa deploy.sh menolak bila hilang" "grep -q 'APP_URL' '$REPO/skills/nini-deploy/guides/deploy.md' && grep -q 'menolak.*APP_URL\|APP_URL.*menolak\|APP_URL.*ditolak' '$REPO/skills/nini-deploy/guides/deploy.md'"
check "deploy.md: klon seluruh repo standar" "grep -q 'klon seluruh repo' '$REPO/skills/nini-deploy/guides/deploy.md'"
check "deploy.md: tidak lagi menyuruh ganti APP_NAME" "! grep -q 'ganti \`APP_NAME\`' '$REPO/skills/nini-deploy/guides/deploy.md'"
check "deploy.md: nama folder = nama PM2" "grep -q 'nama folder' '$REPO/skills/nini-deploy/guides/deploy.md'"
check "data.md: drizzle.config memuat skema auth dan out" "grep -q 'src/ui/niniworks/auth/server/schema.ts' '$REPO/skills/nini-backend/guides/data.md' && grep -q 'out: \"./drizzle\"' '$REPO/skills/nini-backend/guides/data.md' && grep -q 'defineConfig' '$REPO/skills/nini-backend/guides/data.md'"
check "data.md: skrip db:migrate dan db:generate" "grep -qF '\"db:migrate\": \"drizzle-kit migrate\"' '$REPO/skills/nini-backend/guides/data.md' && grep -qF '\"db:generate\": \"drizzle-kit generate\"' '$REPO/skills/nini-backend/guides/data.md'"
check "data.md: health mengimpor @/lib/db (sama dengan templat)" "grep -qF 'from \"@/lib/db\"' '$REPO/skills/nini-backend/guides/data.md' && ! grep -qF 'from \"@/db\"' '$REPO/skills/nini-backend/guides/data.md'"
for r in /login /lupa-password /buat-password /register '#token='; do
  check "kontrak rute auth: $r di auth.md dan nini-ui" "grep -qF -- '$r' '$REPO/skills/nini-backend/guides/auth.md' && grep -qF -- '$r' '$REPO/skills/nini-ui/SKILL.md'"
done
check "kontrak rute menunjuk berkas demo yang disalin" "grep -q 'src/app/buat-password' '$REPO/skills/nini-backend/guides/auth.md' && grep -q 'src/app/buat-password' '$REPO/skills/nini-ui/SKILL.md'"
check "seed: templat dan perintah jalan persis" "grep -q 'seed-admin.template.ts' '$REPO/skills/nini-backend/guides/auth.md' && grep -qF 'npx tsx --env-file=.env scripts/seed-admin.ts' '$REPO/skills/nini-backend/guides/auth.md'"
check "seed: tidak mengimpor nini-auth (server-only) dan tanpa top-level await" "! grep -q '^const .* = await createAccount' '$REPO/skills/nini-backend/guides/auth.md' && grep -q 'buildAuth' '$REPO/skills/nini-backend/guides/auth.md'"
check "auth.md: logout dan penjaga halaman (requireUser, safeNext)" "grep -q 'logout' '$REPO/skills/nini-backend/guides/auth.md' && grep -q 'requireUser' '$REPO/skills/nini-backend/guides/auth.md' && grep -q 'safeNext' '$REPO/skills/nini-backend/guides/auth.md'"
check "auth.md: peran register = ROLE_RANK[0]" "grep -qF 'ROLE_RANK[0]' '$REPO/skills/nini-backend/guides/auth.md'"
check "jalur nini-check lewat folder skill" "grep -qF '../../scripts/nini-check' '$REPO/skills/nini-qa/SKILL.md' && grep -qF '../../scripts/nini-check' '$REPO/skills/nini-qa/guides/test.md' && grep -qF '../../scripts/nini-check' '$REPO/AGENTS.md'"
check "jalur nini-check benar-benar ada dari folder skill" "[ -x '$REPO/skills/nini-qa/../../scripts/nini-check' ]"
HQ="$(mktemp -d)"; mkdir -p "$HQ/.claude/skills"; HOME="$HQ" bash "$REPO/install.sh" >/dev/null 2>&1
check "jalur nini-check terbuka lewat symlink skill terpasang" "'$HQ/.claude/skills/nini-qa/../../scripts/nini-check' --version | grep -q 'nini-check'"
rm -rf "$HQ"
check "email.md: register tetap OK walau SMTP gagal" "! grep -q 'OTP register gagal kirim: pengguna diberi tahu' '$REPO/skills/nini-backend/guides/email.md' && grep -q 'register.*OK\|OK.*register' '$REPO/skills/nini-backend/guides/email.md'"
check "spesifikasi: register tetap OK walau SMTP gagal, token #token=" "! grep -q 'OTP register: pengguna diberi tahu gagal' '$REPO/docs/superpowers/specs/2026-12-15-niniworks-standards-v2-design.md' && grep -qF '#token=' '$REPO/docs/superpowers/specs/2026-12-15-niniworks-standards-v2-design.md' && ! grep -qF '?token=' '$REPO/docs/superpowers/specs/2026-12-15-niniworks-standards-v2-design.md'"
check "nini/SKILL.md: QA memuat nini-check" "grep -q 'nini-check' '$REPO/skills/nini/SKILL.md'"
check "batas server action (semua POST halaman) disebut di panduan auth dan deploy" "grep -q 'setiap POST ke halaman' '$REPO/skills/nini-backend/guides/auth.md' && grep -q 'setiap POST ke halaman' '$REPO/skills/nini-deploy/guides/deploy.md'"
check "seed: link undangan hanya dicetak bila email tidak terkirim" "grep -q 'if (emailSent)' '$REPO/skills/nini-backend/guides/auth.md'"

# --- scripts/nini-init-agents (koeksistensi dengan blok Next.js 16) ---
IA="$H/init-agents"; mkdir -p "$IA/empty" "$IA/next16"
printf '<!-- BEGIN:nextjs-agent-rules -->\n## Next rules\n<!-- END:nextjs-agent-rules -->\n' > "$IA/next16/AGENTS.md"
bash "$REPO/scripts/nini-init-agents" "$IA/empty" >/dev/null 2>&1
check "nini-init-agents membuat AGENTS.md baru" "[ -f '$IA/empty/AGENTS.md' ] && grep -q 'BEGIN:niniworks-standards' '$IA/empty/AGENTS.md'"
bash "$REPO/scripts/nini-init-agents" "$IA/next16" >/dev/null 2>&1
check "nini-init-agents mempertahankan blok Next.js 16" "grep -q 'BEGIN:nextjs-agent-rules' '$IA/next16/AGENTS.md' && grep -q 'BEGIN:niniworks-standards' '$IA/next16/AGENTS.md'"
cp "$IA/next16/AGENTS.md" "$IA/next16.before"
bash "$REPO/scripts/nini-init-agents" "$IA/next16" >/dev/null 2>&1
check "nini-init-agents idempoten pada pemanggilan kedua" "cmp -s '$IA/next16.before' '$IA/next16/AGENTS.md' && [ \"\$(grep -c 'BEGIN:niniworks-standards' '$IA/next16/AGENTS.md')\" = 1 ]"

# --- scripts/nini-create (bootstrap baru dan --adopt anti-hilang data) ---
NC="$H/nc-fresh"; mkdir -p "$NC/src/ui/niniworks/auth/server" "$NC/src/ui/niniworks/auth/templates"
echo '{"name":"nc-fresh","scripts":{}}' > "$NC/package.json"
echo '{}' > "$NC/tsconfig.json"
echo ':root {}' > "$NC/src/ui/niniworks/tokens.css"
echo 'export const NINI_KIT_VERSION = "2.1.0";' > "$NC/src/ui/niniworks/kit-version.ts"
for t in db auth-core nini-auth session actions drizzle.config seed-admin; do echo "// tpl $t" > "$NC/src/ui/niniworks/auth/server/$t.template.ts"; done
echo "// tpl auth-client" > "$NC/src/ui/niniworks/auth/templates/auth-client.template.ts"
for p in login lupa-password buat-password register; do echo "// tpl $p" > "$NC/src/ui/niniworks/auth/templates/$p-page.template.tsx"; done
bash "$REPO/scripts/nini-create" "$NC" --gaya fun --profile web --app-name "Nini Uji" >/dev/null 2>&1; rc=$?
check "nini-create menolak folder berisi package.json tanpa --adopt" "[ $rc -ne 0 ]"
bash "$REPO/scripts/nini-create" "$NC" --gaya fun --profile web --app-name "Nini Uji" --adopt --skip-install >/dev/null 2>&1; rc=$?
check "nini-create --adopt --skip-install sukses dan membuat berkas wajib" "[ $rc -eq 0 ] && [ -f '$NC/nini.json' ] && [ -f '$NC/src/app/api/health/route.ts' ] && [ -f '$NC/src/app/buat-password/page.tsx' ] && grep -q 'db:migrate' '$NC/package.json' && grep -q '/storage' '$NC/.gitignore'"
bash "$REPO/scripts/nini-check" "$NC" >/dev/null 2>&1; rc=$?
check "hasil nini-create --adopt lolos nini-check" "[ $rc -eq 0 ]"

NA="$H/nc-adopt"; mkdir -p "$NA/data" "$NA/uploads" "$NA/src/lib" "$NA/src/app"
echo '{"name":"nc-adopt","scripts":{}}' > "$NA/package.json"
echo 'PORT=3000' > "$NA/.env"
echo 'data-lama-db' > "$NA/data/lama.db"
echo 'foto-lama' > "$NA/uploads/bukti.jpg"
echo '// custom db' > "$NA/src/lib/db.ts"
echo '// custom layout' > "$NA/src/app/layout.tsx"
ck_before="$(cd "$NA" && cksum .env data/lama.db uploads/bukti.jpg src/lib/db.ts src/app/layout.tsx)"
bash "$REPO/scripts/nini-create" "$NA" --gaya pro --profile web --adopt --skip-install >/dev/null 2>&1; rc=$?
ck_after="$(cd "$NA" && cksum .env data/lama.db uploads/bukti.jpg src/lib/db.ts src/app/layout.tsx)"
check "nini-create --adopt tidak pernah menimpa .env, data, uploads, atau kode lama" "[ $rc -eq 0 ] && [ \"$ck_before\" = \"$ck_after\" ]"

echo; [ $FAILS -eq 0 ] && echo "SEMUA LULUS" || { echo "$FAILS GAGAL"; exit 1; }
