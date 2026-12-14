#!/usr/bin/env bash
set -euo pipefail

# Pasang symlink skill Niniworks ke semua coding agent/IDE yang umum dipakai.
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_SRC="$REPO_DIR/skills/niniworks-app-blueprint"

TARGETS=(
  "$HOME/.gemini/config/skills"
  "$HOME/.agents/skills"
  "$HOME/.claude/skills"
)

for dir in "${TARGETS[@]}"; do
  mkdir -p "$dir"
  ln -sfn "$SKILL_SRC" "$dir/niniworks-app-blueprint"
  echo "OK: $dir/niniworks-app-blueprint -> $SKILL_SRC"
done

echo ""
echo "Selesai! Skill niniworks-app-blueprint kini aktif lintas agent."
echo "Untuk IDE berbasis repo (Cursor/Windsurf/Copilot), salin AGENTS.md ke root proyek."
