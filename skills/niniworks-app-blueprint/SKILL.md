---
name: niniworks-app-blueprint
description: Use when designing, scaffolding, or preparing to deploy any new Niniworks business web app or major module, especially alongside brainstorming and using-superpowers
---

# Niniworks App Blueprint

## Overview
Standard technical, branding, and VPS production blueprint for all Niniworks web apps (`*.niniworks.com`). Pairs with `superpowers:brainstorming` (which governs discovery and design review) and global rules (`app-building-standards.md`, `confirm-before-deploy.md`, `critical-pushback.md`, `dummy-data-blacklist.md`) without duplicating them.

## 0. Niniworks Identity & Voice
- **What is Niniworks:** Web app & eksperimen digital dari Nini (`niniworks.com`).
- **Tagline / Vibe:** *"Fun tools. Gets the job done."* — santai, langsung ke inti, ramah dipakai harian, **nol jargon korporat / cringe** (hindari kalimat kaku seperti "solusi transformasi digital terintegrasi" atau "divisi teknologi").
- **Visual Signature:** Plus Jakarta Sans, lembut & lega, aksen default oranye Nini (`#ff6a00` dekorasi, `#c2410c` tombol utama demi kontras ≥ 4,5:1), favicon logo Nini oranye, dan watermark `<BrandFooter />` mungil yang otomatis hilang di domain custom klien (*beli putus*).
- **Product Naming (Demo / Internal Suite):** Pendek, ceria, pakai awalan `Nini` + fungsi jelas (contoh: `NiniCafe`, `NiniShop`, `NiniBuild`, `NiniKitchen`, `NiniCash`).
- **Ecosystem Links:** `niniworks.com` (portal utama) · `template.niniworks.com` (UI kit & shadcn registry).

## When to Use
- Starting a new client or internal business web app (e.g., POS, finance, proyek, katering, inventory, HR/absensi)
- Adding a major module, auth/RBAC layer, export/print flow, or VPS deployment config to an existing Niniworks app
- Invoked alongside `/using-superpowers` and `/brainstorming` so design docs inherit Niniworks defaults automatically

**Do NOT use for:** Quick one-line bugfixes, pure static landing pages, or non-web CLI scripts.

## 1. Default Tech Stack (Do Not Drift)

| Layer | Standard Choice | When to Deviate |
|---|---|---|
| Framework | Next.js (App Router) + React + TypeScript | Only if user explicitly requests another framework |
| Styling & Icons | Tailwind CSS v4 + `lucide-react` | Avoid heavy component libraries unless requested |
| Database & ORM | **PostgreSQL + `drizzle-orm` + `drizzle-kit`** | Use **SQLite + `better-sqlite3` (WAL mode)** only for single-node ultra-light/kiosk apps (e.g., `cafe-pager`) |
| Validation | `zod` on every Server Action / API route | — |
| Auth & RBAC | `@node-rs/argon2` + DB-backed `httpOnly` session cookie + server-enforced `can(user, action, ctx)` | Never rely on client-only route guards |
| Audit Trail | Append-only `audit_log` (`userId`, `entity`, `entityId`, `action`, `before`, `after`, `createdAt`) | Required for financial, stock, role, and master-data mutations |
| Testing | **Vitest** (`npm test`) | Mandatory for business logic, math, and RBAC checks |
| Export & Print | `exceljs` for Excel, dedicated `@media print` view for PDF/nota/laporan | — |
| Optional WA Notif | Fonnte API (token in `.env`, graceful fallback if unset) | Only when app requires WhatsApp notifications |

**Money & Locale Rules:**
- Store Rupiah amounts as integer `bigint` (never floating point).
- Format UI in Indonesian operational language (`id-ID` numbers, `Rp`, WIB dates) with `tabular-nums`.
- Follow `app-building-standards.md` for anti-ribet UX, dynamic Master Data (`is_active` + inline quick-add), universal table search/sort/pagination, and role-only demo naming.

## 1b. Niniworks Visual Design System (`template.niniworks.com`)

Install the shared UI kit directly into every new Next.js (Tailwind v4) app so components are copied cleanly (zero private package lock-in for *beli putus* clients):
```bash
npx shadcn@latest add https://template.niniworks.com/r/niniworks-all.json
```
- **Font & Tone:** Plus Jakarta Sans (`jakarta.variable`), soft & spacious (`radius-card: 20px`, `radius-modal: 24px`), light mode first with semantic tokens ready for dark mode.
- **2-Layer Accent:** Default Niniworks orange (`--nw-accent: #ff6a00`, primary buttons auto-darkened via `color-mix` for ≥ 4.5:1 contrast). Override per client with a single CSS variable (`--nw-accent`).
- **Responsive Without Horizontal Scroll:**
  - Desktop (`>=1024px`): collapsible left sidebar (`264px` ↔ `76px` cookie-persisted).
  - Tablet (`768–1023px`): `76px` icon rail with expandable left drawer.
  - Mobile (`<768px`): 4-item bottom bar + "Lainnya" drawer; `DataTable` turns rows into cards with secondary columns in a collapsible Detail accordion.
  - `DataTable` ships with multi-field search, `asc`/`desc` sort, pagination, and `nyaman` (default) / `rapat` density toggle.

### Tombol: Ukuran Konsisten & Tidak Boleh Overflow
Berlaku di semua tombol, termasuk kolom **Aksi** tabel, kartu HP, header, footer modal, dan Simpan/Batal.

- **Satu tinggi: 44px** (`min-h-11`) di semua layar, untuk tombol, chip filter, tab, select, dan pagination. `size="sm"` tidak boleh lebih pendek di desktop.
- **Label satu baris** (`whitespace-nowrap`, ikon `shrink-0`). Yang turun baris adalah wadahnya (`flex max-w-full flex-wrap gap-2`), bukan teks di dalam tombol.
- **Aksi per baris data sama lebar:** dua kolom penuh di kartu (sisa ganjil melebar), ditumpuk selebar label terpanjang di tabel.
- **Layout data mengikuti lebar wadah, bukan lebar layar** (`@container`), karena sidebar memakan ruang: kartu bila wadah < 672px, tabel bila >= 672px.
- Jangan pakai `truncate` di sel tabel: teks itu tidak bisa menyusut dan mendorong kolom Aksi keluar. Pakai `break-words`.
- `overflow-hidden` bukan perbaikan: tombol yang terpotong tetap dihitung overflow.
- Dropdown di toolbar diberi `min-w-0 max-w-full`, supaya opsi terpanjang tidak melebarkannya.

```tsx
<div className="grid w-full grid-cols-2 gap-2 @max-2xl:[&>:last-child:nth-child(odd)]:col-span-2 @2xl:ml-auto @2xl:w-max @2xl:grid-cols-1">
  <Button size="sm" variant="secondary">Cetak A4</Button>
  <Button size="sm">Lunas</Button>
</div>
```

**Cek ukuran:** 320, 360, 390, 600, 768, 820, 1024, 1280, 1920, 2560px, plus HP mendatar (667×375, 844×390), dengan semua role.

## 2. Subtle Niniworks Branding Footer (`*.niniworks.com`)

Every Niniworks app includes a tiny, non-distracting credit footer that **automatically hides** when a client buys out (*beli putus*) and moves to their own custom domain.

- **Master logo assets:**
  - Browser tab favicon (orange): Copy `assets/icon.png` → `src/app/icon.png` (and remove default `src/app/favicon.ico`) so every Niniworks app displays the orange Nini logo in browser tabs; copy `assets/niniworks-logo-orange.png` → `public/brand/` for app header/OG card.
  - WhatsApp / social link preview (`openGraph.images`): Include `metadataBase` and a `1200×630` `og-image.png` in `src/app/layout.tsx` (`openGraph.images` + `twitter.images`) so shared links in WhatsApp show a clean preview card.
  - Footer credit watermark: Copy `assets/niniworks-logo.png` (high-contrast black, transparent PNG, for light UI) and/or `assets/niniworks-logo-white.png` (white, transparent PNG, for dark sidebars) to `public/brand/`.
- **Placement (ONLY 2 places):** Bottom of sidebar and bottom of Login page.
- **Styling:** Small & muted (`text-[11px] text-slate-400`, logo height `14px`–`16px`, subtle opacity).
- **Mandatory `print:hidden`:** NEVER render on printed PDFs, invoices, receipts, BA, or client reports.
- **Visibility rule (`NEXT_PUBLIC_BRAND_FOOTER`):**
  - `auto` (default): Show only when `hostname` ends with `.niniworks.com` (or `localhost` / `127.0.0.1` in dev). Automatically hidden on custom client domains.
  - `never`: Force hide (white-label on `*.niniworks.com`).
  - `always`: Force show.

```tsx
'use client';
import { useEffect, useState } from 'react';

export function BrandFooter({ variant = 'light' }: { variant?: 'light' | 'dark' }) {
  const [visible, setVisible] = useState(false);

  useEffect(() => {
    const mode = process.env.NEXT_PUBLIC_BRAND_FOOTER ?? 'auto';
    if (mode === 'never') return;
    if (mode === 'always') { setVisible(true); return; }
    const host = window.location.hostname;
    if (host === 'localhost' || host === '127.0.0.1' || host.endsWith('.niniworks.com') || host === 'niniworks.com') {
      setVisible(true);
    }
  }, []);

  if (!visible) return null;

  const logoSrc = variant === 'dark' ? '/brand/niniworks-logo-white.png' : '/brand/niniworks-logo.png';

  return (
    <div className="print:hidden flex items-center justify-center gap-1.5 py-2 text-[11px] text-slate-400/80 select-none">
      <img src={logoSrc} alt="Niniworks" className="h-3.5 w-auto opacity-75" />
      <span>Developed by Niniworks</span>
    </div>
  );
}
```

## 3. Production VPS Standards (Sumopod VPS — alamat IP & akses ada di runbook lokal privat, jangan ditulis di sini)

1. **Mandatory Health Endpoint (`src/app/api/health/route.ts`):**
   Every app MUST expose `GET /api/health` running a lightweight DB check (`SELECT 1`), returning HTTP `200` (`{ ok: true, db: 'up' }`) or `503` on failure. Used by external uptime monitoring (UptimeRobot).
2. **PM2 Without `npm start` Wrapper:**
   Never run `pm2 start npm -- start` (wastes ~75 MB RAM per app). Always ship an `ecosystem.config.cjs` invoking Next.js directly:
   ```js
   module.exports = {
     apps: [{
       name: '<app-slug>',
       script: 'node_modules/.bin/next',
       args: 'start -p <PORT> -H 127.0.0.1',
       env: { NODE_ENV: 'production' },
       max_memory_restart: '500M',
     }],
   };
   ```
3. **Network & Domain:**
   - Bind to `127.0.0.1:<PORT>` (UFW blocks raw ports externally; Nginx proxies `https://<client>.niniworks.com` → `127.0.0.1:<PORT>`).
   - Cloudflare Free DNS + Origin Wildcard SSL (`*.niniworks.com`) handles HTTPS.
4. **Automatic Daily Backups:**
   - PostgreSQL databases named `<app>_prod` are automatically picked up by `/usr/local/bin/pg-backup.sh` at `02:00` daily (30-day retention).
   - If using SQLite, add its `.db` path to `/usr/local/bin/pg-backup.sh` using Python `sqlite3.Connection.backup()` (safe for WAL mode).

## 4. Pre-Deploy Verification Checklist
Before asking the user for deploy confirmation (per `confirm-before-deploy.md`):
- [ ] `npx tsc --noEmit` passes with zero errors
- [ ] `npm test` (Vitest) passes with zero failures
- [ ] `npm run build` succeeds cleanly
- [ ] `GET /api/health` verified locally (and post-deploy on `https://<client>.niniworks.com/api/health`)
- [ ] Tombol dicek di 320–2560px termasuk HP mendatar: tinggi 44px, tidak keluar wadah, tidak terpotong
- [ ] `<BrandFooter />` verified: subtle on sidebar/login, absent on print views (`print:hidden`)

## Common Mistakes
- **Using Prisma or `npm start` under PM2** → Stick to Drizzle ORM and direct `node_modules/.bin/next start` to keep VPS RAM lean.
- **Showing Niniworks watermark on client PDFs/receipts** → Always apply `print:hidden` and keep it strictly in sidebar + login.
- **Forgetting `/api/health` or binding `0.0.0.0`** → Always add `/api/health` and bind `127.0.0.1:<PORT>`.
