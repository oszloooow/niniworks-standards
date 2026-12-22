---
name: nini-ui
description: "Use when building or editing Niniworks app screens, UI/UX, layouts, sidebars, tables, comboboxes, forms, modals, toasts, dashboards, reports, print documents, login, colors, or copy. Pakai komponen standar dari template.niniworks.com, bukan membuat sendiri."
---

# nini-ui (frontend dan desain)

Pakai komponen standar. Jangan menulis tombol, input uang, input password, pilihan cari, tabel, atau modal sendiri. Baca `src/ui/niniworks/README.md` di aplikasi sebelum memakai komponen.

## Pasang
`npx shadcn@latest add https://template.niniworks.com/r/niniworks-all.json` (atau item satuan: `niniworks-base`, `form-kit`, `app-shell`, `feedback`, `data-table`, `auth`, `pages`, `chart`, `report`). Impor `tokens.css` setelah `@import "tailwindcss"`, pasang `jakarta.variable` dan `ToastProvider`, dan `data-gaya="pro"|"fun"` di `<html>` (`readGaya(nini)`; `nini.json` mencatat `gaya`). Tanpa `data-gaya` token gaya tidak berlaku.

## Aturan inti (bisa dicek)
- Warna lewat variabel token. Aksen `#ff6a00`, tombol utama `#c2410c`, latar `#fbf8f3`, tinta `#1f1a14`. Mode terang saja. Tanpa hex mentah di komponen.
- Plus Jakarta Sans. Semua teks Bahasa Indonesia.
- Kontrol tinggi 44px, label tombol satu baris, tanpa scroll horizontal di 320 sampai 2560px dan HP mendatar.
- Uang pakai `MoneyInput`, desimal pakai `DecimalInput`, password pakai `PasswordInput`, OTP pakai `OtpInput`, pilihan cari dengan tambah cepat pakai `Combobox` (`SearchableSelect`), kartu yang bisa diklik pakai `InteractiveCard`, dan aksi per baris tabel pakai `ActionGroup` + `ActionButton` (ikon ringkas bertone lembut + tooltip instan saat hover/fokus). Bukan `<input>` atau `<button>` biasa.
- Warna untuk konteks non-CSS (`opengraph-image.tsx`, `manifest.ts`, canvas) pakai `nwTokens`. Dokumen cetak resmi (invoice, nota, kwitansi, surat jalan) pakai `DocumentSheet`.
- Tombol simpan tidak bisa diklik dua kali; isian tidak hilang saat gagal; error di bawah field.
- Setiap daftar punya tampilan memuat, kosong (`EmptyState`), dan gagal (`ErrorState` dengan "Coba lagi").
- Izin: menyembunyikan menu atau tombol hanya merapikan tampilan. Server wajib mengecek lagi (lihat `nini-backend`).
- Kredit Niniworks hanya di sidebar dan login (`BrandFooter`), tidak pernah di hasil cetak atau export.
- Hasil kerja dicek di kedua gaya (`pro` dan `fun`).

## Halaman auth (kontrak rute)
Wajib ada: `/login`, `/lupa-password`, `/buat-password` (token dari fragmen `#token=` lewat `location.hash`, tidak pernah dari query), dan `/register` hanya bila register dibuka. Salin `src/app/login`, `src/app/lupa-password`, `src/app/buat-password`, `src/app/register` dari repo niniworks-ui, lalu ganti `demoAuth` dengan `authClient` aplikasi. Link undangan dan reset menunjuk ke `/buat-password#token=...`, jadi nama rute tidak boleh diganti. Rincian sisi server: `nini-backend/guides/auth.md`.

## Kontrak overlay (sering salah)
- Pindah halaman setelah simpan dilakukan di dalam `onClose`, bukan di `onSubmit`.
- `backCloses` default hanya untuk profil `kiosk`; profil `web` menyalakannya sendiri.
- `Badge` punya `dot` default `true`; matikan dengan `dot={false}`.

## Panduan (muat bila perlu)
- `guides/dashboard-laporan.md`: kartu angka, grafik, laporan, export, cetak
- `guides/landing.md`: landing page dan halaman promosi
- `guides/layout.md`: dua gaya, sidebar, topbar, HP dan tablet, tombol
- `guides/navigasi.md`: routing, breadcrumb, URL state, 403 dan 404, kiosk
- `guides/tabel.md`: DataTable, pencarian, urut, kartu di HP
- `guides/form-input.md`: rupiah, desimal, HP, email, password, OTP
- `guides/modal-notifikasi.md`: pop-up atau drawer atau halaman, toast, konfirmasi
- `guides/perilaku-layar.md`: keadaan layar, form kotor, submit ganda
- `guides/identitas-teks.md`: logo, favicon, nama produk, kamus teks, halaman wajib

Aset logo ada di `assets/`.
