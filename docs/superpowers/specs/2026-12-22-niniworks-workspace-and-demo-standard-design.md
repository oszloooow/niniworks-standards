# Desain: Struktur Folder `Niniworks/` & Standarisasi App Demo

**Tanggal:** 2026-12-22
**Status:** Menunggu persetujuan pemilik
**Ukuran pekerjaan:** Kecil-menengah (reorganisasi folder lokal, pemisahan 1 repo demo, pembaruan standar `demo.md`)

---

## 1. Tujuan & Alasan (Why)

Saat ini aset ekosistem `niniworks.com` tersebar di beberapa folder berbeda (`Project/Niniworks ` dengan spasi di belakang, `Project/ninioffice-demo`, `Project/VPS/ninicoffee-landing`, `Project/VPS/niniworks-landing`, `Project/niniworks-ui`, `Project/niniworks-standards`), sementara kode demo **NiniCafe** (`cafe.niniworks.com`) masih menumpang di repo real app klien (`Project/Pager`).

Targetnya ada dua:
1. **Satu rumah rapi** di `/Users/oslo/Documents/Project/Niniworks/` untuk semua aset ekosistem `niniworks.com` (landing, produk publik, semua app demo, UI, dan standards/skills), terpisah dari folder aplikasi klien live.
2. **Standarisasi app demo yang tegas**: demo wajib beda repo dan tidak terikat ke app klien lama (yang banyak visualnya belum mengikuti standar Niniworks). Justru **app demo menjadi acuan visual & pengalaman standar Niniworks** untuk klien baru (*what you demo is what the new client gets*).

---

## 2. Goals, Non-Goals, & Anti-Goals

### Goals
1. Menghapus spasi belakang pada nama folder workspace: `Project/Niniworks ` → `Project/Niniworks`.
2. Mengumpulkan 7 folder ekosistem `niniworks.com` di dalam `Project/Niniworks/`:
   - `niniworks-landing/` (dari `VPS/niniworks-landing`, `niniworks.com`)
   - `ninicoffee-landing/` (dari `VPS/ninicoffee-landing`, `ninicoffee.niniworks.com`)
   - `ninitarot/` (sudah ada, `tarot.niniworks.com`)
   - `ninioffice-demo/` (dari `Project/ninioffice-demo`, `office.niniworks.com`)
   - `ninicafe-demo/` (repo baru hasil pemisahan dari `Pager`, `cafe.niniworks.com`)
   - `niniworks-ui/` (dari `Project/niniworks-ui`, `template.niniworks.com`)
   - `niniworks-standards/` (dari `Project/niniworks-standards`, skills & `nini-check`)
3. Menjalankan `niniworks-standards/install.sh` setelah pemindahan agar semua symlink skill (`~/.gemini/config/skills`, `~/.claude/skills`, `~/.agents/skills`) langsung menunjuk ke lokasi baru.
4. Memisahkan `ninicafe-demo` dari `Pager` menjadi repo mandiri (`oszloooow/ninicafe-demo`) dengan snapshot bersih tanpa rahasia/data klien.
5. Memperbarui standar demo di `niniworks-standards/skills/nini/guides/demo.md` agar mencakup:
   - **Mandiri & wajib repo terpisah** dari aplikasi klien, dengan konvensi nama `<produk>-demo` di dalam `Niniworks/`. Demo tidak perlu terhubung atau disinkronkan dengan app klien lama yang visualnya berbeda.
   - **App demo sebagai acuan standar produk untuk klien baru**: wajib memakai `nini.json`, design tokens & komponen `niniworks-ui` (`template.niniworks.com`), `gaya` (`fun`/`pro`) dan `profile` (`web`/`kiosk`) sesuai standar Niniworks, layar & alur operasional interaktif (bukan mockup statis), serta lolos pemeriksaan `nini-check` yang sama dengan aplikasi baru.
   - Mempertahankan seluruh aturan demo yang sudah ada (Demo Hub `/` tanpa login wall, isolasi data/sesi per pengunjung, seed realistis berlabel peran tanpa nama pribadi, gateway WA/payment/email mock, bar switcher + tombol Reset, `noindex, nofollow`, deploy terpisah).

### Non-Goals
- Tidak memindahkan aplikasi klien live (`Pager`, `Rinjani`, `EMY`, `MHC`, `MHC-v2`, `Pos Furniture`) atau folder `VPS/` ke dalam `Niniworks/`.
- Tidak menyentuh atau men-deploy ulang proses/Nginx/VPS produksi dalam pekerjaan ini (terpisah dan butuh konfirmasi deploy sendiri).
- Tidak menulis ulang `ninicafe-demo` menjadi static Next.js app.

### Anti-Goals
- Symlink skill di `~/.gemini/config/skills/nini*` (atau Claude/Codex) tidak boleh putus setelah `niniworks-standards` dipindah.
- File `.env`, `wa-auth/`, database SQLite produksi, atau data/nama klien tidak boleh ikut terbawa ke repo `ninicafe-demo`.
- Perubahan lokal yang belum di-commit di `niniworks-landing`, `ninitarot`, dan `niniworks-standards` tidak boleh hilang saat folder dipindah.

---

## 3. Pendekatan yang Dipertimbangkan (Approaches)

Untuk pemisahan `ninicafe-demo` dari `Pager`:

1. **Opsi A (Dipilih): Snapshot bersih dari kode `Pager` saat ini ke repo baru `ninicafe-demo`**
   - Menyalin source code `Pager` yang sudah mendukung `DEMO_MODE=true` + SQLite `:memory:` ke `Niniworks/ninicafe-demo` sebagai titik awal, inisialisasi Git baru yang bersih, buat repo GitHub `oszloooow/ninicafe-demo`, dan biarkan `Pager` tetap sebagai real app klien yang terpisah total.
   - *Tradeoff:* Cepat, langsung cocok dengan `cafe.niniworks.com` yang sudah live, dan bebas dipoles mengikuti standar UI Niniworks ke depannya tanpa menyentuh atau menunggu sinkronisasi dengan `Pager`.
2. **Opsi B (Ditolak): Bangun ulang `ninicafe-demo` sebagai Next.js static demo seperti `ninioffice-demo`**
   - *Tradeoff:* Seragam secara stack dan tanpa PM2 di VPS, tetapi memakan waktu besar untuk menulis ulang seluruh flow self-order, kasir PWA, antrean pager, dan admin.

---

## 4. Batasan & Risiko Teknis (Constraints)

- **Workspace IDE aktif:** Karena folder yang sedang dibuka adalah `/Users/oslo/Documents/Project/Niniworks `, menghapus spasi belakang (`Niniworks ` → `Niniworks`) membuat jendela IDE perlu dibuka ulang ke path `/Users/oslo/Documents/Project/Niniworks` setelah pemindahan selesai.
- **Repo GitHub `ninicafe-demo`:** Dibuat sebagai repo private atau public (disamakan dengan `ninioffice-demo` yang `public`, atau `private` sesuai preferensi pemilik; default usulan: `private` dulu agar aman kalau ada aset internal, bisa dibuka ke public kapan saja).

---

## 5. Yang Sudah Diputuskan vs Diserahkan ke Builder

### Diputuskan pemilik
- Semua demo, produk publik `niniworks.com`, UI, dan skills/standards masuk ke dalam folder `Niniworks/`.
- Demo dan real app wajib beda repo; `ninicafe-demo` pakai Opsi A.
- Standar app demo bersifat mandiri (tidak perlu link/sync ke app klien lama) dan menjadi acuan visual & pengalaman standar Niniworks untuk aplikasi klien baru.

### Detail pelaksanaan oleh builder
- Memastikan seluruh file `.env*`, `wa-auth/`, `data/`, `node_modules/`, `dist/`, `.git` lama tidak ikut tersalin saat membuat snapshot `ninicafe-demo`.
- Memverifikasi `ninicafe-demo` bisa build/test lokal (`DEMO_MODE=true`) setelah dipisah.
- Memverifikasi seluruh symlink skill (`ls -la ~/.gemini/config/skills/nini*`) valid setelah `install.sh` dijalankan.
- Menjalankan test `niniworks-standards` (`tests/nini-check.sh`) setelah pembaruan `demo.md`.
