#!/usr/bin/env bash
set -euo pipefail

# Pasang symlink skill Niniworks ke agent/IDE umum.
# Tidak menimpa berkas atau folder asli, dan tidak mengalihkan symlink milik jalur lain:
# bila ada yang bentrok, skrip berhenti dengan error sebelum mengubah apa pun.
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS=(nini nini-ui nini-backend nini-qa nini-deploy nini-server)

# Claude Code, Codex dan agent lintas-agent, Gemini/Antigravity.
# Cursor dan agent lain yang membaca ~/.agents/skills ikut terlayani; IDE tanpa skill memakai AGENTS.md.
TARGETS=(
  "$HOME/.claude/skills"
  "$HOME/.agents/skills"
  "$HOME/.gemini/config/skills"
)

# True bila symlink menunjuk ke dalam folder bernama niniworks-standards.
is_ours() {
  local t
  t="$(readlink "$1")"
  case "$t" in "$REPO_DIR"/*|*/niniworks-standards/*) return 0 ;; *) return 1 ;; esac
}

# Periksa dulu semua bentrokan supaya tidak ada pemasangan separuh jalan.
conflicts=0
for dir in "${TARGETS[@]}"; do
  for s in "${SKILLS[@]}"; do
    dest="$dir/$s"
    if [ -L "$dest" ]; then
      if ! is_ours "$dest"; then
        echo "GAGAL: $dest adalah symlink ke tempat lain ($(readlink "$dest")). Hapus sendiri bila memang ingin diganti." >&2
        conflicts=1
      fi
    elif [ -e "$dest" ]; then
      echo "GAGAL: $dest sudah ada dan bukan symlink. Pindahkan atau ganti namanya dulu." >&2
      conflicts=1
    fi
  done
done
[ "$conflicts" -eq 0 ] || exit 1

for dir in "${TARGETS[@]}"; do
  mkdir -p "$dir"
  # Buang symlink v1 hanya bila milik repo ini.
  old="$dir/niniworks-app-blueprint"
  if [ -L "$old" ]; then
    if is_ours "$old"; then
      rm "$old"; echo "Dibuang: $old (skill lama)"
    else
      echo "Dilewati: $old menunjuk ke tempat lain, tidak disentuh."
    fi
  fi
  for s in "${SKILLS[@]}"; do
    ln -sfn "$REPO_DIR/skills/$s" "$dir/$s"
    echo "OK: $dir/$s"
  done
done

echo ""
echo "Selesai. Enam skill Nini aktif: ${SKILLS[*]}"
echo "Mulai dari skill 'nini'. IDE tanpa skill (Cursor, Windsurf, Copilot): salin AGENTS.md ke root proyek."
