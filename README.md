# Niniworks Standards

Enam skill dan `AGENTS.md` supaya standar aplikasi Niniworks berlaku di agent atau IDE mana pun.

| Skill | Peran |
|---|---|
| `nini` | PM: memilih peran, urutan kerja, stack, arsitektur |
| `nini-ui` | Layar, komponen, gaya, teks, dashboard, laporan |
| `nini-backend` | Data, izin, auth, OTP, email |
| `nini-qa` | Test dan keamanan |
| `nini-deploy` | Deploy dan rollback (selalu minta izin) |
| `nini-server` | Pantau, cadangan, aplikasi mati |

> **Keamanan:** repo ini tidak menyimpan password, token, IP server, atau `.env`.

## Pasang

```bash
git clone <url-repo-ini> niniworks-standards
bash niniworks-standards/install.sh
```

Skrip membuat symlink keenam skill ke `~/.claude/skills/` (Claude Code), `~/.agents/skills/` (Codex dan agent lintas-agent), dan `~/.gemini/config/skills/` (Gemini/Antigravity). Skrip tidak memakai sudo, membuang symlink lama `niniworks-app-blueprint`, dan berhenti dengan error bila ada folder asli bernama sama (tidak menimpa).

IDE tanpa skill (Cursor, Windsurf, Copilot): jalankan helper agar blok Next.js 16 di `AGENTS.md` tidak tertimpa:
```bash
bash niniworks-standards/scripts/nini-init-agents <folder-proyek>
```

## Komponen
Registry shadcn di repo `niniworks-ui` (`https://template.niniworks.com`):
```bash
npx shadcn@latest add https://template.niniworks.com/r/niniworks-all.json
```

## Uji
`bash tests/check.sh`
