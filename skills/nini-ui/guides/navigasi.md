# Navigasi

- Tiap layar punya alamat sendiri, kebab-case Bahasa Indonesia (`/pengaturan/pengguna`).
- Cari, filter, urutan, dan nomor halaman disimpan di alamat (`readListState`, `writeListState`): bisa dibagikan dan bertahan saat refresh.
- Belum login: ke login lalu kembali ke tujuan (hanya alamat di aplikasi sendiri, `safeNext`). Tidak berhak: `ForbiddenScreen` (403). Tidak ada: `NotFoundScreen` (404). Galat: `ErrorScreen`.
- Breadcrumb (`Breadcrumbs`) hanya untuk kedalaman dua atau lebih. Item terakhir bukan link. Di HP diganti tombol kembali.
- Menu: `visibleNav` menyembunyikan yang tak diizinkan; ini kosmetik, server tetap mengecek.

## Profil kiosk (PWA satu layar)
Dinyatakan sejak awal di `nini.json` (`"profile":"kiosk"`). Tanpa breadcrumb dan perpindahan alamat. Tombol Back menutup panel yang terbuka (`backCloses` default aktif untuk kiosk), tidak keluar aplikasi. Bisa dipasang di perangkat. Mode offline tidak termasuk.
