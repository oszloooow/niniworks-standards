# Niniworks Standards

Repo portabel berisi skill `niniworks-app-blueprint` dan `AGENTS.md` agar standar pembuatan aplikasi Niniworks bisa langsung dipakai di mesin, model, atau coding IDE mana pun.

> **Catatan Keamanan:** Repo ini sengaja **tidak** menyimpan password, token API, IP VPS, nama database klien, atau file `.env`.

## Cara Pakai di Mesin / IDE Baru

```bash
git clone <url-repo-ini> niniworks-standards
bash niniworks-standards/install.sh
```

Perintah di atas memasang symlink `niniworks-app-blueprint` ke:
- `~/.gemini/config/skills/` (Antigravity / Gemini CLI)
- `~/.agents/skills/` (Codex / lintas-agent)
- `~/.claude/skills/` (Claude Code)

Untuk IDE lain (Cursor, Windsurf, Copilot), salin `AGENTS.md` ke root proyek aplikasi.

## UI Kit (`niniworks-ui`)
Komponen UI publik berada di repo `niniworks-ui` (`https://template.niniworks.com`):
```bash
npx shadcn@latest add https://template.niniworks.com/r/niniworks-all.json
```
