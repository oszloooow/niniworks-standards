# Landing page

Untuk halaman publik yang memperkenalkan produk. Mereknya sama dengan aplikasi, tata letaknya bebas. Aturan sidebar, tabel, form, dan modal tidak berlaku.

## Dikunci
- HTML statis: muat `https://template.niniworks.com/tokens.css` dan pasang `data-gaya="fun"` atau `"pro"` di `<html>`.
- Logo Nini, Plus Jakarta Sans, warna dari token.
- Tombol `.nw-btn`, garis tinta, sudut kecil, tanpa bayangan lembut.
- Teks ikut kamus di `identitas-teks.md`.
- SEO mode publik (`seo.md`): canonical, OG, `robots.txt`, sitemap.
- Lebar layar di `layout.md`, tanpa scroll horizontal. Hormati `prefers-reduced-motion`.

## Bebas
- Komposisi hero dan urutan bagian.
- Ukuran judul, blok warna penuh, kemiringan, dekorasi.
- Bingkai screenshot, ilustrasi, animasi ringan.

## Isi minimum
- Tampilan produk yang asli (screenshot), bukan ikon saja.
- Satu aksi utama per bagian dan cara menghubungi.
- Angka, testimoni, dan harga hanya kalau benar ada.

## Sebelum deploy
Tunjukkan perbandingan lama dan baru ke pemilik, lalu tunggu pilihan.

## Banyak app
- Maksimal 3 app unggulan (baris besar selang-seling); sisanya kartu kecil di "Lainnya".
- Daftar app disimpan sebagai data (di niniworks.com: `apps.json` + `build.py`), bukan diedit langsung di HTML.
- Filter kategori baru ditambahkan kalau app sudah belasan.
