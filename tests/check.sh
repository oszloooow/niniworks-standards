#!/usr/bin/env bash
# Uji paket skill Niniworks. Jalankan: bash tests/check.sh
set -u
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FAILS=0
ok() { echo "OK   $1"; }
bad() { echo "FAIL $1"; FAILS=$((FAILS+1)); }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

SKILLS="nini nini-ui nini-backend nini-qa nini-deploy nini-server"
GUIDES_nini="pembagian-kerja stack arsitektur cara-membuat-app demo"
GUIDES_nini_ui="dashboard-laporan layout navigasi tabel form-input modal-notifikasi perilaku-layar identitas-teks"
GUIDES_nini_backend="data izin auth email"
GUIDES_nini_qa="test keamanan"
GUIDES_nini_deploy="deploy rollback"
GUIDES_nini_server="pantau backup-restore insiden"

# (a)(b)(c)(d) install.sh dengan HOME sementara
H="$(mktemp -d)"
trap 'rm -rf "$H"' EXIT
mkdir -p "$H/.claude/skills"
ln -s /nonexistent/niniworks-app-blueprint "$H/.claude/skills/niniworks-app-blueprint"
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

echo; [ $FAILS -eq 0 ] && echo "SEMUA LULUS" || { echo "$FAILS GAGAL"; exit 1; }
