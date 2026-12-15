#!/usr/bin/env bash
set -euo pipefail

# Pasang symlink skill Niniworks ke agent/IDE umum..
# Tidak menimpa berkas atau folder asli: bila ada yang bentrok, skrip berhenti dengan error.
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS=(nini nini-ui nini-backend nini-qa nini-deploy nini-server)

# Claude Code, Codex dan agent lintas-agent, Gemini/Antigravity.
# Cursor dan agent lain yang membaca ~/.agents/skills ikut terlayani; IDE tanpa skill memakai AGENTS.md.
TARGETS=(
  "$HOME/.claude/skills"
  "$HOME/.agents/skills"
  "$HOME/.gemini/config/skills"
)

# Periksa dulu semua bentrokan supaya tidak ada pemasangan separuh jalan.
conflicts=0
for dir in "${TARGETS[@]}"; do
  for s in "${SKILLS[@]}"; do
    dest="$dir/$s"
    if [ -e "$dest" ] || [ -L "$dest" ]; then
      if [ -L "$dest" ]; then continue; fi
      echo "GAGAL: $dest sudah ada dan bukan symlink. Pindahkan atau ganti namanya dulu." >&2
      conflicts=1
    fi
  done
done
[ "$conflicts" -eq 0 ] || exit 1

for dir in "${TARGETS[@]}"; do
  mkdir -p "$dir"
  # Buang symlink v1 yang sudah tidak ada gantinya.
  old="$dir/niniworks-app-blueprint"
  if [ -L "$old" ]; then rm "$old"; echo "Dibuang: $old (skill lama)"; fi
  for s in "${SKILLS[@]}"; do
    ln -sfn "$REPO_DIR/skills/$s" "$dir/$s"
    echo "OK: $dir/$s"
  done
done

echo ""
echo "Selesai. Enam skill Nini aktif: ${SKILLS[*]}"
echo "Mulai dari skill 'nini'. IDE tanpa skill (Cursor, Windsurf, Copilot): salin AGENTS.md ke root proyek."
