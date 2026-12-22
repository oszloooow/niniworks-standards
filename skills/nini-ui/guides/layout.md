# Layout dan dua gaya

Dasar sama di kedua gaya: latar `#fbf8f3`, tinta `#1f1a14`, teks redup `#736a5e`, garis tegas 1,5px warna tinta, sudut 4px (menu, tab, tombol aktif 8px), tanpa bayangan lembut.

| | `pro` | `fun` |
|---|---|---|
| Menu aktif | Blok tinta, teks putih, tetes oranye | Latar `#ffe6d2`, garis tinta 2px, bayangan bawah 3px |
| Tab aktif | Garis bawah oranye 3px + tetes | Seperti menu aktif |
| Status | Tanpa garis, latar warna 10%, titik tetes | Garis tinta 2px, latar warna 18% |
| Tombol utama | Tanpa bayangan | Bayangan geser 4px oranye |
| Untuk | Keuangan, proyek, gudang, klien perusahaan | Cafe, toko, salon, produk Nini |

Status bersudut 6px dan tidak pernah berbayangan. Komponen dan props sama; beda hanya CSS lewat `data-gaya`.

## Susunan
- Sidebar (desktop): logo di atas, menu per grup, badge angka, menu tak diizinkan disembunyikan (`visibleNav`), bisa diciutkan dan diingat. Kredit di bawah.
- Sidebar desktop default **minimize** (rail ikon `76px`), tombol expand/collapse (`<` / `>`) **selalu tetap di atas** (header, bukan pindah ke bawah saat minimize), dan setiap ikon wajib menampilkan **tooltip instan saat hover/focus** (`fixed` di luar `overflow-y-auto` agar tidak terpotong).
- Sidebar harus muat tanpa digulir di 1024x768 dengan 12 menu; tautan logo dan semua tombolnya tetap 44px. Jangan memangkas tinggi tombol, rapatkan jarak antarmenu.
- Topbar: judul halaman di kiri; `NotificationMenu` dan `AccountMenu` (profil, ganti password, keluar) di kanan.
- Footer harus selalu menempel di bawah layar (sticky-bottom via layout `flex min-h-dvh flex-col` dengan `main` ber-`flex flex-1 flex-col` dan footer `mt-auto`). Bila konten lebih pendek dari 1 tinggi layar, footer tidak boleh ikut naik menggantung di tengah.
- HP: 4 menu utama di bawah + "Lainnya". Tablet: sidebar ikon. Pakai `AppShell` (Next.js).
- Aplikasi non-Next (Vite SPA, mis. kasir PWA): pakai `AppShellCore` dengan `activeKey` dan `onNavigate` (tanpa `next/link`). Profil `kiosk` memulai sidebar sebagai rail ikon.
- Filter dan pengalih pilihan tunggal (kategori menu, sumber pesanan, metode bayar): `FilterChips`, bukan `Tabs` dan bukan deretan `Button` buatan sendiri. `Tabs` hanya untuk konten berpanel.
- Login: dua panel (identitas kiri, form kanan); HP satu kolom (`AuthLayout`).

## Tombol
- Satu tinggi 44px. Label satu baris (`whitespace-nowrap`, ikon `shrink-0`); wadahnya yang turun baris (`flex max-w-full flex-wrap gap-2`).
- Aksi per baris tabel/kartu: pakai `ActionGroup` (sejajar horizontal) berisi `ActionButton` (tombol ikon ringkas dengan warna lembut per makna: `neutral`, `accent`, `success`, `warning`, `danger`, `info` + tooltip instan saat hover/fokus lewat portal agar tidak terpotong `overflow`). Jangan menumpuk tombol teks panjang di kolom Aksi tabel.
- Kartu yang bisa dipilih atau diklik (mis. katalog kasir): pakai `InteractiveCard` (atau `cardButtonClass`) berbasis `<button type="button">`, bukan `Button` aksi satu baris atau `<div onClick>`.
- Konteks non-CSS (`opengraph-image.tsx`, `manifest.ts`, canvas): pakai `nwTokens` dari `niniworks-base`.
- Halaman HTML statis non-Next.js (mis. landing page `niniworks.com`): muat `https://template.niniworks.com/tokens.css` dan pasang `data-gaya="fun"` atau `data-gaya="pro"` pada `<html>`.
- Layout data mengikuti lebar wadah (`@container`): kartu bila wadah < 672px, tabel bila lebih.
- Tanpa `truncate` di sel tabel (pakai `break-words`). `overflow-hidden` bukan perbaikan.
- Cek lebar: 320, 360, 390, 600, 768, 820, 1024, 1280, 1920, 2560px, plus 667x375 dan 844x390, untuk semua peran.

## Cookie Consent & Zoom HP
- Bila aplikasi memakai cookie consent, pakai **blocking centered modal** (`role="dialog" aria-modal="true"`, kunci scroll `body`, tidak bisa ditutup sebelum memilih **Terima Semua**, **Esensial Saja**, atau menyimpan lewat **Atur**). Konten SSR tetap dirender di balik modal agar tetap terbaca crawler.
- Untuk mencegah zoom tidak sengaja di HP: export `viewport` dengan `maximumScale: 1, userScalable: false` dan pasang `touch-manipulation` pada `<body>`. (Catatan: Safari iOS modern tetap membolehkan pinch-zoom 2 jari demi aksesibilitas, tetapi auto-zoom input dan double-tap zoom terkunci.)

## Anti-Overflow HP (iOS Safari & 320px–390px)
- Semua `<input>` terutama **`type="date"`** wajib memakai `min-w-0 w-full max-w-full box-border` dan `appearance-none` untuk `type="date"` (karena iOS Safari punya lebar minimum bawaan yang bisa mendorong input keluar batas kartu).
- Tombol di topbar HP (`EN/ID`, `Masuk`, badge saldo) wajib ringkas (`shrink-0 flex-nowrap`, padding/tinggi kecil di `<sm`) supaya tidak menabrak atau meluap ke kanan.
- Teks tombol CTA di dalam kartu jangan terlalu panjang; bila memang perlu teks agak panjang, tambahkan `w-full max-w-full whitespace-normal text-center sm:w-auto`.
- Kalkulator/form interaktif (seperti Destiny Matrix) wajib **mulai dalam keadaan kosong** kecuali user sudah menyimpan nilainya di profil — jangan hardcode tanggal/data contoh yang membuat form tampak sudah terisi.
