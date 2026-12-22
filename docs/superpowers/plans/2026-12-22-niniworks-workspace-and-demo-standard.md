# Niniworks Workspace Reorganization & Demo Standardization Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Merapikan 7 repo ekosistem `niniworks.com` ke dalam `/Users/oslo/Documents/Project/Niniworks /` (tanpa rename folder saat ini), memisahkan `ninicafe-demo` dari `Pager` menjadi repo mandiri, relink seluruh skill Niniworks, dan memperbarui standar app demo di `niniworks-standards`.

**Architecture:** Reorganisasi lokal berbasis `mv` agar history Git dan uncommitted changes di tiap repo tetap utuh, pemisahan `ninicafe-demo` menggunakan `rsync` berfilter dari `Pager` ke repo Git baru yang bersih, relink skill lewat `niniworks-standards/install.sh`, lalu pembaruan aturan di `skills/nini/guides/demo.md`.

**Tech Stack:** Bash/macOS filesystem, Git, GitHub CLI (`gh`), Node.js/npm/Vitest (`ninicafe-demo`), `niniworks-standards` test scripts.

**Spec:** `docs/superpowers/specs/2026-12-22-niniworks-workspace-and-demo-standard-design.md`

## Global Constraints

- Semua 7 folder ekosistem `niniworks.com` masuk ke `/Users/oslo/Documents/Project/Niniworks /` (nama folder sementara tetap tanpa rename).
- Aplikasi klien live (`Pager`, `Rinjani`, `EMY`, `MHC`, `MHC-v2`, `Pos Furniture`) dan folder `VPS/` tetap di luar `Niniworks/` dan tidak dimodifikasi.
- Tidak ada deploy atau perubahan proses/Nginx/VPS produksi.
- Repo `ninicafe-demo` dibuat bersih tanpa `.env`, `wa-auth/`, database/data klien, `node_modules/`, `dist/`, atau `.git` lama.
- Tidak boleh menghilangkan uncommitted changes yang sudah ada di `niniworks-landing`, `ninitarot`, atau `niniworks-standards`.

## Review Focus

1. **Trailing space pada folder lama (`Niniworks `):** perintah `mv` wajib mengutip path lama dengan tepat dan memverifikasi tidak ada folder `Niniworks ` tersisa setelah rename.
2. **Symlink skill putus setelah pindah `niniworks-standards`:** seluruh 6 symlink di `~/.gemini/config/skills`, `~/.claude/skills`, dan `~/.agents/skills` wajib diverifikasi menunjuk ke file `SKILL.md` yang eksis setelah `install.sh` dijalankan.
3. **Kebocoran data/rahasia klien ke `ninicafe-demo`:** sebelum `git init`, wajib scan hasil copy untuk memastikan nol file `.env` (selain `.env.example`), nol `wa-auth`, dan nol file `*.db`/`*.sqlite`.
4. **Uncommitted changes milik repo lain ikut ter-commit atau hilang:** Task 1 memverifikasi `git status` sebelum & sesudah `mv`; Task 3 hanya men-stage file yang memang diubah oleh task ini.
5. **Repo asli `Pager` tidak tersentuh:** setelah Task 2 selesai, `git -C /Users/oslo/Documents/Project/Pager status -sb` harus identik dengan kondisi awal.

---

### Task 1: Pindahkan 5 Repo Ekosistem ke `Niniworks ` & Relink Skills

**Files:**
- Move: `/Users/oslo/Documents/Project/VPS/niniworks-landing` → `/Users/oslo/Documents/Project/Niniworks /niniworks-landing`
- Move: `/Users/oslo/Documents/Project/VPS/ninicoffee-landing` → `/Users/oslo/Documents/Project/Niniworks /ninicoffee-landing`
- Move: `/Users/oslo/Documents/Project/ninioffice-demo` → `/Users/oslo/Documents/Project/Niniworks /ninioffice-demo`
- Move: `/Users/oslo/Documents/Project/niniworks-ui` → `/Users/oslo/Documents/Project/Niniworks /niniworks-ui`
- Move: `/Users/oslo/Documents/Project/niniworks-standards` → `/Users/oslo/Documents/Project/Niniworks /niniworks-standards`
- Relink: `~/.gemini/config/skills/nini*`, `~/.claude/skills/nini*`, `~/.agents/skills/nini*` via `install.sh`

**Interfaces:**
- Produces: Direktori `/Users/oslo/Documents/Project/Niniworks /` yang berisi 6 repo (`ninitarot`, `niniworks-landing`, `ninicoffee-landing`, `ninioffice-demo`, `niniworks-ui`, `niniworks-standards`) dan symlink skill aktif yang valid.

- [ ] **Step 1: Pindahkan 5 repo ekosistem ke dalam `/Users/oslo/Documents/Project/Niniworks /`**

Run:
```bash
DEST="/Users/oslo/Documents/Project/Niniworks "
mv /Users/oslo/Documents/Project/VPS/niniworks-landing "$DEST/"
mv /Users/oslo/Documents/Project/VPS/ninicoffee-landing "$DEST/"
mv /Users/oslo/Documents/Project/ninioffice-demo "$DEST/"
mv /Users/oslo/Documents/Project/niniworks-ui "$DEST/"
mv /Users/oslo/Documents/Project/niniworks-standards "$DEST/"
ls -1 "$DEST"
```
Expected: menampilkan 6 folder (`ninicoffee-landing`, `ninioffice-demo`, `ninitarot`, `niniworks-landing`, `niniworks-standards`, `niniworks-ui`).

- [ ] **Step 2: Jalankan `install.sh` untuk relink seluruh skill Niniworks dan verifikasi tidak ada symlink putus**

Run:
```bash
bash "/Users/oslo/Documents/Project/Niniworks /niniworks-standards/install.sh"
for dir in "$HOME/.gemini/config/skills" "$HOME/.claude/skills" "$HOME/.agents/skills"; do
  for s in nini nini-ui nini-backend nini-qa nini-deploy nini-server; do
    test -f "$dir/$s/SKILL.md" || { echo "BROKEN: $dir/$s"; exit 1; }
  done
done
echo "OK: semua 18 symlink skill valid"
```
Expected: `OK: semua 18 symlink skill valid`

- [ ] **Step 3: Verifikasi `git status` semua repo yang dipindah tetap utuh**

Run:
```bash
for d in ninitarot niniworks-landing ninicoffee-landing ninioffice-demo niniworks-ui niniworks-standards; do
  echo "=== $d ==="
  git -C "/Users/oslo/Documents/Project/Niniworks /$d" status -sb
done
```
Expected: seluruh 6 repo terbaca valid oleh Git dengan status dan uncommitted changes yang utuh.

---

### Task 2: Buat Repo Mandiri `ninicafe-demo` dari Snapshot Bersih `Pager`

**Files:**
- Create: `/Users/oslo/Documents/Project/Niniworks /ninicafe-demo/` (snapshot bersih dari `/Users/oslo/Documents/Project/Pager/`)
- Modify: `/Users/oslo/Documents/Project/Niniworks /ninicafe-demo/package.json` (`"name": "ninicafe-demo"`)
- Verify untouched: `/Users/oslo/Documents/Project/Pager/`

**Interfaces:**
- Consumes: `/Users/oslo/Documents/Project/Niniworks /` dari Task 1.
- Produces: Repo lokal `/Users/oslo/Documents/Project/Niniworks /ninicafe-demo` yang lulus `typecheck`, `test`, dan `build`, dengan commit awal bersih (dan repo GitHub private `oszloooow/ninicafe-demo` setelah konfirmasi push).

- [ ] **Step 1: Salin snapshot bersih `Pager` ke `Niniworks/ninicafe-demo` dengan `rsync` berfilter**

Run:
```bash
rsync -av \
  --exclude='.git' \
  --exclude='node_modules' \
  --exclude='dist' \
  --exclude='data' \
  --exclude='wa-auth' \
  --exclude='.env' \
  --exclude='.env.*' \
  --include='.env.example' \
  --exclude='.superpowers' \
  --exclude='.worktrees' \
  --exclude='worktrees' \
  --exclude='*.log' \
  --exclude='.DS_Store' \
  --exclude='* 2.md' \
  /Users/oslo/Documents/Project/Pager/ \
  "/Users/oslo/Documents/Project/Niniworks /ninicafe-demo/"
```
Expected: semua source file tersalin tanpa folder/file yang di-exclude.

- [ ] **Step 2: Audit kebersihan snapshot (nol rahasia, nol data klien, nol file DB)**

Run:
```bash
cd "/Users/oslo/Documents/Project/Niniworks /ninicafe-demo"
FOUND=$(find . -maxdepth 4 \( -name '.env' -o -name '.env.local' -o -name '.env.production' -o -name 'wa-auth' -o -name '*.db' -o -name '*.sqlite' -o -name '*.sqlite3' \) | wc -l | tr -d ' ')
echo "Sensitive/data files found: $FOUND"
test "$FOUND" -eq 0
```
Expected: `Sensitive/data files found: 0` dan exit code 0.

- [ ] **Step 3: Perbarui nama paket di `ninicafe-demo/package.json` menjadi `"ninicafe-demo"`**

Edit `/Users/oslo/Documents/Project/Niniworks/ninicafe-demo/package.json`: ganti `"name": "cafe-whatsapp-pager"` menjadi `"name": "ninicafe-demo"`.

- [ ] **Step 4: Install dependency dan jalankan verifikasi `typecheck`, `test`, dan `build`**

Run:
```bash
cd /Users/oslo/Documents/Project/Niniworks/ninicafe-demo
npm ci && npm run typecheck && npm test && npm run build
```
Expected: `npm ci`, `typecheck`, seluruh test Vitest, dan `build` (pos + admin + server) lulus dengan exit code 0.

- [ ] **Step 5: Inisialisasi repo Git baru, commit snapshot awal, dan verifikasi `Pager` tidak tersentuh**

Run:
```bash
cd /Users/oslo/Documents/Project/Niniworks/ninicafe-demo
git init -b main
git add -A
git commit -m "chore: initial standalone ninicafe-demo snapshot"
git -C /Users/oslo/Documents/Project/Pager status -sb
```
Expected: commit awal tercipta di `ninicafe-demo` (branch `main`), dan `Pager` tetap pada status awal.

- [ ] **Step 6: Buat repo GitHub private `oszloooow/ninicafe-demo` dan push initial commit**

Run:
```bash
cd /Users/oslo/Documents/Project/Niniworks/ninicafe-demo
gh repo create oszloooow/ninicafe-demo --private --source=. --remote=origin --push
```
Expected: repo `oszloooow/ninicafe-demo` terbuat dan branch `main` ter-push sebagai initial commit.

---

### Task 3: Perbarui Standar App Demo di `niniworks-standards`

**Files:**
- Modify: `/Users/oslo/Documents/Project/Niniworks /niniworks-standards/skills/nini/guides/demo.md`
- Test: `/Users/oslo/Documents/Project/Niniworks /niniworks-standards/tests/check.sh` dan `tests/nini-check.sh`

**Interfaces:**
- Consumes: `Niniworks/niniworks-standards` dari Task 1 dan repo `ninicafe-demo` dari Task 2.
- Produces: Panduan resmi `skills/nini/guides/demo.md` yang menetapkan standar kemandirian repo demo dan standar visual/UX Niniworks.

- [ ] **Step 1: Perbarui `skills/nini/guides/demo.md`**

Perubahan yang diterapkan pada `/Users/oslo/Documents/Project/Niniworks/niniworks-standards/skills/nini/guides/demo.md`:
- Perbarui paragraf pembuka: hapus keterangan bahwa `NiniCafe` berbagi kode di `Pager`, ganti menjadi repo mandiri `ninicafe-demo` (`cafe.niniworks.com`) di bawah folder `Niniworks/`.
- Tambahkan seksi **0. Prinsip Kemandirian & Standar Visual Demo**:
  - **Wajib repo terpisah dari aplikasi klien**: setiap demo memiliki repo sendiri dengan pola nama `<produk>-demo` (mis. `ninicafe-demo`, `ninioffice-demo`) di dalam `Niniworks/`. Demo tidak perlu terhubung atau disinkronkan ke aplikasi klien lama yang visualnya berbeda.
  - **App demo = acuan standar tampilan untuk klien baru**: setiap demo wajib mengikuti standar penuh Niniworks (`nini.json`, design tokens & komponen `niniworks-ui` / `template.niniworks.com`, `gaya` `fun` atau `pro`, `profile` `web` atau `kiosk`), menampilkan layar dan alur operasional interaktif asli (bukan mockup statis), serta lolos pemeriksaan QA (`nini-check`, `tsc`, test, build).
- Sesuaikan Checklist Developer pada poin 1 & 6 agar merujuk ke repo demo mandiri.

- [ ] **Step 2: Jalankan suite pengujian `niniworks-standards`**

Run:
```bash
cd /Users/oslo/Documents/Project/Niniworks/niniworks-standards
bash tests/check.sh
```
Expected: seluruh pemeriksaan `tests/check.sh` lulus (exit code 0).

- [ ] **Step 3: Commit hanya file terkait spec, plan, dan `demo.md` (jangan ikutkan uncommitted changes lain)**

Run:
```bash
cd /Users/oslo/Documents/Project/Niniworks/niniworks-standards
git add \
  skills/nini/guides/demo.md \
  docs/superpowers/specs/2026-12-22-niniworks-workspace-and-demo-standard-design.md \
  docs/superpowers/plans/2026-12-22-niniworks-workspace-and-demo-standard.md
git commit -m "docs: standardize standalone demo repos and visual parity in demo guide"
git status -sb
```
Expected: commit tersimpan bersih di `niniworks-standards` dan perubahan lokal lain yang sudah ada sebelumnya tetap tidak tersentuh.
