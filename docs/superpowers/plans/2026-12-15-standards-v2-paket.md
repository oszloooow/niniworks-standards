# Niniworks Standards v2 (Paket Standar) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Komponen, auth, email, dan skill Niniworks yang bisa dipasang ke aplikasi Next.js baru dan dipanggil dari agent atau IDE apa pun.

**Architecture:** Kode ada di `niniworks-ui` (registry shadcn): layar auth bersifat presentasional dan menerima adapter `AuthClient`, sehingga bisa diuji di situs demo statis; logika server (Better Auth, OTP, email) ada di berkas terpisah yang diuji dengan memory adapter. Skill, panduan, dan pemasang ada di `niniworks-standards`.

**Tech Stack:** Next.js 16, React 19, Tailwind v4, Better Auth ^1.7.30, Drizzle (PostgreSQL), nodemailer, zod, Vitest, Playwright.

**Spec:** `niniworks-standards/docs/superpowers/specs/2026-12-15-niniworks-standards-v2-design.md`

Ini rencana tahap 1 dari spec §12. Mode demo, demo cafe (termasuk PIN kasir), dan demo mebel dikerjakan di percakapan terpisah. Tidak ada template aplikasi.

## Global Constraints

- Path `UI:` relatif ke `/Users/oslo/Documents/Project/niniworks-ui`; `STD:` relatif ke `/Users/oslo/Documents/Project/niniworks-standards`. Kedua repo dikerjakan di branch `standards-v2`, bukan `main`.
- Tidak boleh push atau deploy (`template.niniworks.com`) tanpa konfirmasi eksplisit. Aplikasi lain tidak disentuh.
- Next.js di `UI:` berbeda dari versi yang umum: baca `node_modules/next/dist/docs/` sebelum menulis kode Next.
- Aksen `#ff6a00`, tombol utama `#c2410c`, latar `#fbf8f3`, tinta `#1f1a14`, Plus Jakarta Sans, mode terang saja, warna lewat variabel. Dua gaya `pro` dan `fun` (spec §5); setiap komponen harus benar di keduanya.
- Semua teks Bahasa Indonesia. Kontrol tinggi 44px, label tombol satu baris, tanpa scroll horizontal di 320–2560px.
- Password minimal 8 karakter, tanpa kewajiban simbol.
- OTP 6 angka, 15 menit, 5 percobaan, sekali pakai, disimpan ter-hash; kirim ulang setelah 60 detik, maksimal 3 per 15 menit; kode baru membatalkan yang lama.
- Login: 5 gagal dalam 15 menit ditahan; pesan gagal `Username/email atau password salah.`
- Sesi 7 hari, diperpanjang saat dipakai. Link undangan/reset: 24 jam, sekali pakai.
- Lupa password selalu menjawab `Kalau akunnya terdaftar, kode sudah dikirim.`
- Kode, password, dan token tidak pernah masuk log produksi.

## Review Focus

1. Menempel `1.500.000,00` dari Excel/mutasi bank harus jadi 1500000, bukan 150000000 (Task 1).
2. Tombol submit diketuk dua kali: hanya satu permintaan (Task 4).
3. ` Owner@Toko.ID ` dan `owner@toko.id` adalah akun yang sama, termasuk untuk batas percobaan (Task 6).
4. SMTP gagal saat lupa password: jawaban di layar tetap sama (Task 6).
5. Kode kedaluwarsa saat pengguna sedang mengetik password baru: muncul pesan dan tombol kirim ulang, password yang sudah diketik tidak hilang (Task 4).

## File Structure

| Berkas | Tanggung jawab |
|---|---|
| `UI: src/ui/niniworks/input-rules.ts` | Aturan murni: rupiah, desimal, HP, email, OTP |
| `UI: src/ui/niniworks/form.tsx` | `MoneyInput`, `DecimalInput` |
| `UI: src/ui/niniworks/secret-input.tsx` | `PasswordInput`, `OtpInput` |
| `UI: src/ui/niniworks/app-shell.tsx`, `nav-logic.ts`, `topbar-menus.tsx` | Sidebar, topbar, notifikasi, menu akun |
| `UI: src/ui/niniworks/states.tsx`, `confirm-dialog.tsx` | Gagal/coba lagi, konfirmasi |
| `UI: src/ui/niniworks/auth/{rules,client}.ts`, `auth/*-screen.tsx` | Layar auth |
| `UI: src/ui/niniworks/email/{templates,send}.ts` | Email |
| `UI: src/ui/niniworks/{form-overlay,breadcrumbs}.tsx`, `url-state.ts`, `pages/*` | Perilaku layar dan halaman wajib |
| `UI: src/ui/niniworks/auth/server/{auth,flows,links,limiter,schema}.ts` | Server auth |
| `STD: skills/nini*/` | Enam skill, panduan, skrip deploy dan server |

---

### Task 0: Tema dan dua gaya

Dikerjakan sesudah branch dibuat, sebelum Task 1.

**Files:** Modify `UI: src/ui/niniworks/{tokens.css,button.tsx,badge.tsx,tabs.tsx,card.tsx,app-shell.tsx}`; Create `UI: src/ui/niniworks/gaya.ts`, `UI: tests/gaya.test.ts`, `UI: e2e/gaya.spec.ts`

**Interfaces:**
- Produces: `type Gaya = "pro" | "fun"`; `readGaya(config: unknown): Gaya` (dari `nini.json`; nilai tak dikenal → `"pro"`); atribut `data-gaya` di `<html>` yang membedakan tampilan lewat CSS saja. Komponen dan props sama untuk kedua gaya.

- [ ] **Step 1:** Buat branch `standards-v2` di kedua repo bila belum ada.
- [ ] **Step 2: Test gagal** — `readGaya({ gaya: "fun" })` → `"fun"`; `{}`, `null`, `{ gaya: "x" }` → `"pro"`. E2E untuk kedua gaya: menu aktif, tab aktif, status, dan tombol utama sesuai tabel spec §5 (cek computed style); status `box-shadow: none`; kontras teks ≥ 4,5:1.
- [ ] **Step 3:** `npm test && npm run test:ui` → FAIL.
- [ ] **Step 4:** Terapkan nilai dari spec §5 dan `specs/assets/dua-gaya.html`.
- [ ] **Step 5:** Jalankan lagi; periksa beda screenshot, lalu `npm run test:ui:update`. Commit `feat: nini visual base with pro and fun styles`.

### Task 1: Aturan input rupiah dan desimal

**Files:** Create `UI: src/ui/niniworks/input-rules.ts`, `UI: tests/input-rules.test.ts`; Modify `UI: src/ui/niniworks/form.tsx`, `index.ts`, `UI: src/app/form/page.tsx`

**Interfaces:**
- Produces: `parseMoney(raw: string, opts?: { allowNegative?: boolean }): number | null` (bulat); `parseDecimal(raw: string): number | null`; `MoneyInput` (props lama + `allowNegative?: boolean`); `DecimalInput` (`value: number | null; onValueChange(v: number | null): void` + `label/hint/error`).

- [ ] **Step 1: Test gagal**

```ts
expect(parseMoney("Rp 1.500.000")).toBe(1500000);
expect(parseMoney("1500000")).toBe(1500000);
expect(parseMoney("1.500.000,00")).toBe(1500000);
expect(parseMoney("")).toBeNull();
expect(parseMoney("0")).toBe(0);
expect(parseMoney("-5000")).toBe(5000);
expect(parseMoney("-5000", { allowNegative: true })).toBe(-5000);
expect(parseDecimal("1.234,5")).toBe(1234.5);
expect(parseDecimal(",5")).toBe(0.5);
```

- [ ] **Step 2:** `npm test` → FAIL (modul belum ada).
- [ ] **Step 3:** Implementasikan. `parseMoney` membuang semua yang sesudah koma pertama, lalu titik. `MoneyInput` dan `DecimalInput`: saat fokus tampil angka polos, saat blur diformat `id-ID`; `inputMode` `numeric` / `decimal`; awalan `Rp` tetap; `0` tampil `0`, `null` tampil kosong.
- [ ] **Step 4:** `npm test` → PASS. Commit `feat: rupiah and decimal input rules`.

### Task 2: Password, OTP, dan normalisasi

**Files:** Create `UI: src/ui/niniworks/secret-input.tsx`; Modify `input-rules.ts`, `index.ts`, tests

**Interfaces:**
- Produces: `normalizeEmail(s): string`; `normalizePhone(s): string | null` (`62...`); `sanitizeOtp(s): string`; `PasswordInput` (props `Input` tanpa `type`); `OtpInput({ value, onChange, error, disabled })`.

- [ ] **Step 1: Test gagal**

```ts
expect(normalizeEmail("  Owner@Toko.ID ")).toBe("owner@toko.id");
expect(normalizePhone("0812-3456-789")).toBe("628123456789");
expect(normalizePhone("+62 812 3456 789")).toBe("628123456789");
expect(normalizePhone("123")).toBeNull();
expect(sanitizeOtp("12 34-56")).toBe("123456");
expect(sanitizeOtp("1234567")).toBe("123456");
```

- [ ] **Step 2:** `npm test` → FAIL.
- [ ] **Step 3:** Implementasikan. Tombol mata: `type="button"`, default tersembunyi, `aria-label` `Tampilkan password` / `Sembunyikan password`, state per isian, area 44px. `OtpInput`: satu `<input>` dengan `inputMode="numeric"`, `autoComplete="one-time-code"`, tanpa `maxLength` supaya tempelan berspasi tetap masuk.
- [ ] **Step 4:** `npm test` → PASS. Commit `feat: password and otp inputs`.

### Task 3: Sidebar, topbar, keadaan daftar, konfirmasi

**Files:** Create `nav-logic.ts`, `topbar-menus.tsx`, `confirm-dialog.tsx`, `UI: tests/nav-logic.test.ts`; Modify `app-shell.tsx`, `states.tsx`, `index.ts`, `UI: src/components/DemoShell.tsx`

**Interfaces:**
- Produces: `NavItem` lama + `group?: string; badge?: number; permission?: string`; `visibleNav(items: NavItem[], can: (p: string) => boolean): NavItem[]`; `groupNav(items): { label: string | null; items: NavItem[] }[]`; `AppShell` + `pageTitle?: string; can?: (p: string) => boolean; notifications?: { id: string; title: string; href?: string; read: boolean }[]; account?: { name: string; role: string; onProfile?(): void; onChangePassword(): void; onLogout(): void }`; `ErrorState({ message, onRetry })`; `ConfirmDialog({ open, title, itemName, confirmLabel, onConfirm: () => Promise<void> | void, onClose })`.

- [ ] **Step 1: Test gagal** — `visibleNav` menyembunyikan item yang `permission`-nya ditolak dan tetap menampilkan item tanpa `permission`; `groupNav` mempertahankan urutan kemunculan grup, item tanpa grup berlabel `null`.

```ts
const items = [{ key: "a", group: "Ops" }, { key: "b", permission: "x" }, { key: "c", group: "Ops" }] as NavItem[];
expect(visibleNav(items, () => false).map(i => i.key)).toEqual(["a", "c"]);
expect(groupNav(items).map(g => [g.label, g.items.length])).toEqual([["Ops", 2], [null, 1]]);
```

- [ ] **Step 2:** `npm test` → FAIL.
- [ ] **Step 3:** Implementasikan sesuai spec §5: topbar judul kiri, lonceng (dengan jumlah belum dibaca) dan menu akun kanan; kredit Niniworks di bawah sidebar; `ConfirmDialog` menonaktifkan tombol selama `onConfirm` berjalan.
- [ ] **Step 4:** `npm test && npm run build` → PASS. `npm run test:ui` akan beda di screenshot: periksa tiap beda, baru `npm run test:ui:update`. Commit `feat: grouped sidebar, topbar menus, confirm and error states`.

### Task 4: Layar auth

**Files:** Create `auth/rules.ts`, `auth/client.ts`, `auth/auth-layout.tsx`, `auth/{login,register,forgot-password,set-password}-screen.tsx`, `auth/change-password-form.tsx`, `UI: src/app/{register,lupa-password,buat-password}/page.tsx`, `UI: tests/auth-rules.test.ts`, `UI: e2e/auth.spec.ts`; Modify `UI: src/app/login/page.tsx`, `index.ts`

**Interfaces:**
- Consumes: `PasswordInput`, `OtpInput` (Task 2).
- Produces (di `auth/client.ts`, dipakai Task 6):

```ts
export type AuthResult = { ok: true } | { ok: false; code: "INVALID" | "LOCKED" | "INACTIVE" | "EXPIRED" | "UNVERIFIED" | "ERROR"; message: string; retryAfterSec?: number };
export interface AuthClient {
  login(identifier: string, password: string): Promise<AuthResult>;
  register(data: { name: string; email: string; password: string }): Promise<AuthResult>;
  verifyEmail(email: string, otp: string): Promise<AuthResult>;
  resendVerification(email: string): Promise<AuthResult>;
  requestReset(identifier: string): Promise<AuthResult>;
  checkResetOtp(identifier: string, otp: string): Promise<AuthResult>;
  resetPassword(identifier: string, otp: string, password: string): Promise<AuthResult>;
  setPasswordByToken(token: string, password: string): Promise<AuthResult>;
  changePassword(current: string, next: string): Promise<AuthResult>;
}
```

`passwordError(password: string, confirm?: string): string | null`; `safeNext(next: string | null): string`; tiap layar menerima `{ client: AuthClient; appName: string; onSuccess(): void }` plus `allowRegister?`, `demoRoles?: { label: string; onClick(): void }[]`, `demoOtp?: string`; `LoginScreen` juga `onGoogle?(): void` (tombol Google hanya tampil bila diisi); `SetPasswordScreen` menerima `token`.

- [ ] **Step 1: Test unit gagal**

```ts
expect(passwordError("1234567")).toBe("Password minimal 8 karakter.");
expect(passwordError("12345678", "12345679")).toBe("Konfirmasi password tidak sama.");
expect(passwordError("12345678", "12345678")).toBeNull();
expect(safeNext("/pesanan")).toBe("/pesanan");
for (const bad of ["//jahat.id", "https://jahat.id", "/\\jahat.id", null]) expect(safeNext(bad)).toBe("/");
```

- [ ] **Step 2: Test e2e gagal** di `e2e/auth.spec.ts`, memakai adapter palsu di halaman demo (menghitung panggilan di `window.__calls`):
  - `klik ganda Masuk hanya memanggil login sekali`
  - `Enter mengirim form`
  - `lupa password: identifier → OTP → password baru`
  - `kode kedaluwarsa di langkah 3 menampilkan Kirim ulang dan isian password tetap ada`
  - `isian email tetap ada setelah gagal`
  - `tiap isian password punya tombol mata sendiri`
- [ ] **Step 3:** `npm test && npm run test:ui` → FAIL.
- [ ] **Step 4:** Implementasikan. Dua panel (identitas kiri, form kanan), satu kolom di bawah 768px. Register mewajibkan centang syarat lalu pindah ke langkah OTP. Kirim ulang punya hitung mundur 60 detik. `demoOtp` tampil dengan label `Mode demo`.
- [ ] **Step 5:** Jalankan lagi → PASS. Commit `feat: auth screens`.

### Task 5: Email

**Files:** Create `email/templates.ts`, `email/send.ts`, `UI: tests/email.test.ts`; `npm i -D nodemailer @types/nodemailer`

**Interfaces:**
- Produces:

```ts
export type EmailKind = "invite" | "verify-otp" | "reset-otp" | "password-changed" | "already-registered" | "account-disabled" | "account-enabled" | "notice";
export interface EmailData { appName: string; name?: string; otp?: string; url?: string; title?: string; body?: string; logoUrl?: string }
export function renderEmail(kind: EmailKind, data: EmailData): { subject: string; html: string; text: string };
export type Mailer = (to: string, mail: ReturnType<typeof renderEmail>) => Promise<{ sent: boolean; error?: string }>;
export function createMailer(env?: Record<string, string | undefined>): Mailer;
```

- [ ] **Step 1: Test gagal** — `reset-otp` memuat kode di `html` dan `text`, menyebut `15 menit`; `name: "<img src=x>"` muncul ter-escape; `url` berskema `javascript:` tidak dirender; tanpa `SMTP_USER`: di `NODE_ENV=production` hasilnya `{ sent: false, error: "Email belum aktif." }` dan `console.log` tidak dipanggil, di lokal kode tercetak di log.
- [ ] **Step 2:** `npm test` → FAIL.
- [ ] **Step 3:** Implementasikan. Env: `SMTP_HOST`, `SMTP_PORT` (default 465), `SMTP_USER`, `SMTP_PASS`, `SMTP_FROM_NAME`. `createMailer` tidak pernah melempar error.
- [ ] **Step 4:** `npm test` → PASS. Commit `feat: email templates and smtp sender`.

### Task 6: Server auth

**Files:** Create `auth/server/{auth,flows,links,limiter,schema}.ts`, `auth/server/actions.template.ts`, `UI: tests/auth-server.test.ts`; `npm i -D better-auth@^1.7.30 drizzle-orm zod`

**Interfaces:**
- Consumes: `Mailer`, `renderEmail` (Task 5); `AuthResult`, `AuthClient`, `passwordError` (Task 4).
- Produces:

```ts
createNiniAuth(opts: { database: BetterAuthOptions["database"]; secret: string; baseURL: string; appName: string; mailer: Mailer; allowRegister?: boolean; google?: { clientId: string; clientSecret: string }; onEvent?: (e: { type: string; userId?: string }) => void; now?: () => number }): NiniAuth
createFlows(auth: NiniAuth): AuthClient-like server functions (tiap fungsi menerima `headers: Headers` sebagai argumen terakhir)
createAccount(auth, data: { name: string; username?: string; email?: string; role: string }): Promise<{ userId: string; inviteUrl: string }>
createPasswordLink(auth, userId: string): Promise<{ url: string; expiresAt: Date }>
setActive(auth, userId: string, active: boolean): Promise<void>
createLimiter(opts: { max: number; windowMs: number; now?: () => number }): { take(key: string): { ok: boolean; retryAfterSec: number }; reset(key: string): void }
```

Memakai plugin `username` dan `emailOTP` dengan `otpLength: 6, expiresIn: 900, allowedAttempts: 5, storeOTP: "hashed"`; `minPasswordLength: 8`; sesi `expiresIn: 604800, updateAge: 86400`. Endpoint HTTP sign-in, sign-up, dan reset bawaan dimasukkan ke `disabledPaths` supaya batas percobaan tidak bisa dilewati. Akun tanpa email disimpan dengan email `<username>@internal.invalid` yang tidak pernah dikirimi. Pembatas disimpan di memori (cukup untuk satu proses PM2). `google` memakai `disableSignUp: true`.

- [ ] **Step 1: Test gagal** dengan `memoryAdapter` dari `better-auth/adapters/memory`, mailer palsu, dan `now` yang bisa dimajukan:
  - limiter: percobaan ke-6 dalam 15 menit `ok: false`, sesudah 15 menit `ok: true`
  - login salah password dan akun tak ada menghasilkan `code` dan `message` identik
  - ` Owner@Toko.ID ` dan `owner@toko.id` berbagi hitungan batas login
  - akun nonaktif: password salah → `INVALID`, password benar → `INACTIVE`
  - `requestReset` untuk akun ada, tak ada, tanpa email, dan saat mailer mengembalikan `sent:false` memberi hasil identik
  - kirim ulang sebelum 60 detik tidak mengirim; maksimal 3 per 15 menit
  - OTP: salah 5 kali lalu kode benar ditolak; kode lama ditolak sesudah kirim ulang; tidak bisa dipakai dua kali
  - sesudah reset: sesi lama tidak valid dan email `password-changed` terkirim
  - link password: berhasil sekali; kedua kali dan sesudah 24 jam → `EXPIRED`
  - `allowRegister: false` menolak register; email terdaftar memberi hasil yang sama dengan email baru dan mengirim `already-registered`
- [ ] **Step 2:** `npm test` → FAIL.
- [ ] **Step 3:** Implementasikan. `schema.ts`: tabel Drizzle PostgreSQL untuk Better Auth plus kolom `role`, `active`. `actions.template.ts`: server action Next yang membungkus `createFlows` menjadi `AuthClient`, memakai plugin `nextCookies`.
- [ ] **Step 4:** `npm test && npx tsc --noEmit` → PASS. Commit `feat: better auth server kit`.

### Task 7: Perilaku layar

**Files:** Create `UI: src/ui/niniworks/{form-overlay,breadcrumbs}.tsx`, `url-state.ts`, `UI: tests/url-state.test.ts`, `UI: e2e/behavior.spec.ts`, demo page `UI: src/app/perilaku/page.tsx`; Modify `toast.tsx`, `overlay.tsx`, `data-table.tsx`, `app-shell.tsx`, `index.ts`

**Interfaces:**
- Produces: `formSurface(fieldCount: number, hasLineItems: boolean): "modal" | "drawer" | "page"`; `FormOverlay({ open, variant: "modal" | "drawer", title, dirty, onClose, onSubmit: () => Promise<void>, children })`; `Breadcrumbs({ items: { label: string; href?: string }[] })`; `readListState(q: URLSearchParams): { search: string; sort: string | null; dir: "asc" | "desc"; page: number; filters: Record<string, string> }`; `writeListState(state): string`; `toast` + `action?: { label: string; onClick(): void }`; `AppShell` + `breadcrumbs?`, `profile?: "web" | "kiosk"`.

- [ ] **Step 1: Test gagal**

```ts
expect([formSurface(5, false), formSurface(6, false), formSurface(13, false), formSurface(2, true)]).toEqual(["modal", "drawer", "page", "page"]);
const s = { search: "kopi susu", sort: "total", dir: "desc", page: 3, filters: { status: "lunas" } } as const;
expect(readListState(new URLSearchParams(writeListState(s)))).toEqual(s);
expect(readListState(new URLSearchParams("page=-2&dir=xyz"))).toMatchObject({ page: 1, dir: "asc" });
```

  E2E: form yang sudah diubah minta konfirmasi saat Esc, klik luar, dan Back; toast gagal tetap ada sesudah 5 detik dan punya tombol tutup; toast terlihat di atas modal terbuka; maksimal 3 toast; refresh mempertahankan filter; profil `kiosk` tidak menampilkan breadcrumb dan Back menutup panel.
- [ ] **Step 2:** `npm test && npm run test:ui` → FAIL.
- [ ] **Step 3:** Implementasikan sesuai spec §9. `<dialog showModal>` menutupi elemen lain, jadi wadah toast harus ikut naik ke top layer (`popover="manual"`).
- [ ] **Step 4:** Jalankan lagi → PASS. Commit `feat: form overlays, toasts, breadcrumbs, url state`.

### Task 8: Halaman wajib

**Files:** Create `UI: src/ui/niniworks/pages/{users,profile,settings,audit,system}-screen.tsx`, `permissions.ts`, halaman demo untuk masing-masing, `UI: tests/permissions.test.ts`

**Interfaces:**
- Consumes: `createAccount`, `createPasswordLink`, `setActive` (Task 6), `DataTable`, `FormOverlay` (Task 7).
- Produces: `can(roles: Record<string, string[]>, role: string, permission: string): boolean`; `UsersScreen`, `ProfileScreen`, `SettingsScreen` (nama, logo, alamat), `AuditScreen`, `ForbiddenScreen`, `NotFoundScreen`, `ErrorScreen`; semuanya menerima data dan aksi lewat props.

- [ ] **Step 1: Test gagal** — `can` menolak peran dan izin tak dikenal; `"*"` mengizinkan semua; admin tidak bisa menonaktifkan akunnya sendiri atau admin aktif terakhir (`canDeactivate(users, actorId, targetId)`).
- [ ] **Step 2:** `npm test` → FAIL.
- [ ] **Step 3:** Implementasikan.
- [ ] **Step 4:** `npm test && npm run build` → PASS. Commit `feat: standard app pages`.

### Task 9: Identitas dan kamus teks

**Files:** Create `UI: src/ui/niniworks/copy.ts`, `identity.ts`, `UI: tests/identity.test.ts`; Modify `brand-footer.tsx`

**Interfaces:**
- Produces: `copy` (objek teks: `save`, `cancel`, `delete`, `void`, `retry`, `empty(noun)`, `deleteConfirm(name)`); `ninimetadata({ appName, baseUrl }): Metadata` (judul, favicon oranye, `openGraph` 1200×630).

- [ ] **Step 1: Test gagal** — `copy.deleteConfirm("Kopi Susu")` memuat nama itu; `shouldShowBrandFooter` `true` untuk `toko.niniworks.com`, `false` untuk `klien.co.id` dan `niniworks.com.jahat.id`.
- [ ] **Step 2:** `npm test` → FAIL.
- [ ] **Step 3:** Implementasikan; layar Task 4, 7, 8 memakai `copy`.
- [ ] **Step 4:** `npm test && npm run build` → PASS. Commit `feat: nini identity and copy`.

---

### Task 10: Registry dan uji pasang

**Files:** Modify `UI: registry.json`, `index.ts`, `README.md`

**Interfaces:**
- Produces: item `auth-ui`, `email-kit`, `auth-server`; semua masuk `niniworks-all`; `target` sama dengan `path`.

- [ ] **Step 1:** Daftarkan berkas baru dan dependensinya (`better-auth`, `drizzle-orm`, `nodemailer`, `zod`).
- [ ] **Step 2:** `npm run registry:build && npm test && npm run build` → PASS.
- [ ] **Step 3:** Di folder sementara: `create-next-app`, sajikan `public/r` secara lokal (ganti URL `registryDependencies` ke alamat lokal hanya di salinan sementara), `shadcn add .../niniworks-all.json`, lalu `npx tsc --noEmit && npm run build` → PASS.
- [ ] **Step 4:** Commit `feat: publish auth and email registry items`.

### Task 11: Skill dan pemasang

**Files:** Create `STD: skills/{nini,nini-ui,nini-backend,nini-qa,nini-deploy,nini-server}/SKILL.md` dengan `guides/`; Modify `AGENTS.md`, `README.md`, `install.sh`; Delete `skills/niniworks-app-blueprint` (asetnya pindah ke `nini-ui/assets`); Create `STD: tests/check.sh`

**Interfaces:**
- Consumes: nama item registry dan komponen dari Task 1–10.
- Produces: enam skill. Panduan: `nini` (pembagian-kerja, stack, arsitektur, cara-membuat-app, demo), `nini-ui` (dashboard-laporan, layout, navigasi, tabel, form-input, modal-notifikasi, perilaku-layar, identitas-teks), `nini-backend` (data, izin, auth, email), `nini-qa` (test, keamanan), `nini-deploy` (deploy, rollback), `nini-server` (pantau, backup-restore, insiden).

- [ ] **Step 1: Test gagal** — `tests/check.sh`: (a) `install.sh` dengan `HOME` sementara membuat keenam symlink di `.claude/skills`, `.agents/skills`, `.gemini/config/skills`; (b) dua kali jalan tetap sukses; (c) folder asli bernama sama tidak ditimpa, skrip keluar error; (d) symlink lama `niniworks-app-blueprint` dibuang; (e) tiap panduan ada dan dirujuk `SKILL.md`-nya, tiap `SKILL.md` di bawah 120 baris; (f) tidak ada alamat IPv4 selain `127.0.0.1` dan `0.0.0.0` di repo; (g) `nini/SKILL.md` menyebut kelima skill peran beserta kapan masing-masing dipanggil.
- [ ] **Step 2:** `bash tests/check.sh` → FAIL.
- [ ] **Step 3:** `nini/SKILL.md` mengikuti "Cara PM membagi kerja" di spec §4; ia memanggil skill peran dengan nama, dan bila agent tidak punya alat pemanggil skill, membaca `../<nama>/SKILL.md`. Tulis dari spec §3–§11, §16, dan §17, tiap aturan berupa butir yang bisa dicek. `description` tiap skill menyebut kapan dipanggil. Aturan argon2 + sesi sendiri diganti Better Auth. Aturan di `~/.gemini/config/rules/` (konfirmasi deploy, standar aplikasi, data dummy) disalin ringkas supaya berlaku di semua agent. `cara-membuat-app.md`: desain → rencana → test → periksa → izin deploy.
- [ ] **Step 4:** `bash tests/check.sh` → PASS.
- [ ] **Step 5:** `bash install.sh` di mesin ini. Uji pemakaian dilakukan pemilik di percakapan baru (mode demo).
- [ ] **Step 6:** Commit `feat: nini skills` (spec dan rencana ikut).

### Task 12: Pemeriksa dan versi standar

**Files:** Create `UI: src/ui/niniworks/check/nini-check.mjs`, `UI: tests/nini-check.test.ts`; Modify `UI: registry.json`, `STD: skills/nini-qa/SKILL.md`

**Interfaces:**
- Produces: `checkSource(path: string, code: string): { line: number; rule: "raw-color" | "raw-money-input" | "raw-password-input" | "raw-button" }[]`; `node nini-check.mjs [dir]` keluar 1 bila ada temuan; `nini.json` di aplikasi: `{ "standard": "2.0.0", "profile": "web", "gaya": "pro" }`.

- [ ] **Step 1: Test gagal** — tiap aturan menangkap satu contoh; berkas di `ui/niniworks/` dilewati; baris dengan `// nini-ignore: alasan` dilewati; `standard` lebih lama dari versi skrip memberi peringatan, bukan gagal.
- [ ] **Step 2:** `npm test` → FAIL.
- [ ] **Step 3:** Implementasikan tanpa dependensi; `SKILL.md` mewajibkan menjalankannya sebelum menyatakan selesai.
- [ ] **Step 4:** `npm test` → PASS. Commit `feat: standard checker`.

### Task 13: Skrip deploy dan server

**Files:** Create `STD: skills/nini-deploy/scripts/deploy.sh`, `STD: skills/nini-server/scripts/{status,backup}.sh`, `STD: tests/deploy.sh`

**Interfaces:**
- Produces: `deploy.sh <app-dir> [--dry-run]` (rilis per folder dengan symlink `current`, simpan 3 rilis); `status.sh` (hanya membaca: PM2, disk, RAM, umur cadangan); `backup.sh <database-url> <dir>` (`pg_dump`, diverifikasi `pg_restore --list`, simpan 30 hari).

- [ ] **Step 1: Test gagal** dengan `pm2`, `pg_dump`, `curl` tiruan di `PATH`: `--dry-run` tidak mengubah apa pun; cadangan gagal → berhenti sebelum restart; health gagal → `current` kembali ke rilis lama dan keluar 1; cadangan lama tidak dihapus bila yang baru gagal.
- [ ] **Step 2:** `bash tests/deploy.sh` → FAIL.
- [ ] **Step 3:** Implementasikan; `backup.sh` mengikuti `Pos Furniture/full-app/scripts/backup.sh`. Skrip tidak dijalankan ke server sungguhan.
- [ ] **Step 4:** Jalankan → PASS. Commit `feat: deploy and server scripts`.

### Task 14: Grafik dan dashboard

Dikerjakan sesudah Task 9, sebelum Task 10.

**Files:** Create `UI: src/ui/niniworks/chart/{chart-rules.ts,chart-card.tsx,dashboard.tsx}`, `UI: tests/chart-rules.test.ts`, demo page `UI: src/app/dashboard/page.tsx`; `npm i recharts`

**Interfaces:**
- Produces: `type ChartKind = "line" | "bar" | "hbar" | "donut" | "pie"`; `type DataShape = "trend" | "compare" | "share"`; `allowedKinds(shape: DataShape, values: number[]): ChartKind[]`; `foldSlices(rows: { label: string; value: number }[], max?: number)`; `ChartCard({ id, title, shape, rows, state: "ready" | "loading" | "error", onRetry })`; pilihan disimpan di `localStorage` kunci `nini:chart:<userId>:<id>`; `PeriodPicker`.

- [ ] **Step 1: Test gagal** — `allowedKinds("trend", [1])` → `["line","bar"]`; `("share", [1,2])` → `["donut","pie","hbar"]`; `("share", [1,-2])` → `["hbar"]`; `foldSlices` atas 8 baris menghasilkan 5 dengan baris terakhir `Lainnya` dan total tetap sama; pilihan tersimpan yang tidak lagi diizinkan diganti pilihan pertama.
- [ ] **Step 2:** `npm test` → FAIL.
- [ ] **Step 3:** Implementasikan memakai skill `dataviz`; jalankan `validate_palette.js` pada urutan warna seri di kedua gaya sampai tanpa FAIL.
- [ ] **Step 4:** `npm test && npm run build` → PASS; lihat tiap jenis grafik di 360 dan 1280px. Commit `feat: chart cards and dashboard`.

### Task 15: Laporan, export, cetak

Dikerjakan sesudah Task 14, sebelum Task 10.

**Files:** Create `UI: src/ui/niniworks/report/{report-screen.tsx,excel.ts,print.css}`, `UI: tests/excel.test.ts`, demo page `UI: src/app/laporan/page.tsx`; `npm i exceljs`

**Interfaces:**
- Consumes: `ChartCard`, `PeriodPicker` (Task 14), `DataTable`, `readListState` (Task 7).
- Produces: `buildWorkbook({ title, business, period: { from: string; to: string }, columns: { header: string; key: string; kind: "text" | "money" | "number" | "date" }[], rows }): Promise<ArrayBuffer>`; `ReportScreen`.

- [ ] **Step 1: Test gagal** — baca ulang hasilnya: nama usaha dan periode ada; kolom `money` berupa angka (bukan teks) berformat ribuan; 250 baris masuk semua; teks yang diawali `=`, `+`, `-`, `@` tidak menjadi rumus; periode tanpa data menghasilkan berkas berisi judul kolom.
- [ ] **Step 2:** `npm test` → FAIL.
- [ ] **Step 3:** Implementasikan sesuai spec §17.
- [ ] **Step 4:** `npm test && npm run build` → PASS; pratinjau cetak A4 tanpa sidebar dan tombol. Commit `feat: reports with excel export and print`.

