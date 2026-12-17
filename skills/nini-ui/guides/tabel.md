# Tabel

- Pakai `DataTable`: cari multi-kolom, urut `asc`/`desc`, filter, halaman, kepadatan `nyaman` dan `rapat`.
- Di layar sempit baris jadi kartu, kolom sekunder masuk akordion Detail. Tanpa scroll horizontal.
- Uang dan angka rata kanan dengan `tabular-nums`. Rupiah lewat `formatRupiah`, tanggal lewat `formatTanggal` (`15 Des 2026`, WIB).
- Tiga keadaan: memuat (`Skeleton`), kosong (`EmptyState` menyebut langkah berikutnya), gagal (`ErrorState` + "Coba lagi").
- Status pakai `Badge`.
- Aksi per baris sama lebar (`ActionGroup`). Hapus atau batalkan memakai `ConfirmDialog` yang menyebut nama datanya.
- Logika murni tersedia untuk uji: `filterRows`, `sortRows`, `paginate`.
