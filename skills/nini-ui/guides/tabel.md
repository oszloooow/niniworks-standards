# Tabel

- Pakai `DataTable`: cari multi-kolom, urut `asc`/`desc`, filter, halaman, kepadatan `nyaman` dan `rapat`.
- Di layar sempit baris jadi kartu, kolom sekunder masuk akordion Detail. Tanpa scroll horizontal.
- Uang dan angka rata kanan dengan `tabular-nums`. Rupiah lewat `formatRupiah`, tanggal lewat `formatTanggal` (`15 Des 2026`, WIB).
- Tiga keadaan: memuat (`Skeleton`), kosong (`EmptyState` menyebut langkah berikutnya), gagal (`ErrorState` + "Coba lagi").
- Status pakai `Badge`.
- Aksi per baris di kolom `AKSI`: pakai **tombol ikon kotak-membulat berlatar lembut** (seperti pola `MHC-v2`), sejajar rapat dalam satu baris:
  - **Lihat / Detail:** netral (`bg-soft text-ink` / `border-line`).
  - **Verifikasi / Dokumen / Setujui:** hijau lembut (`bg-success-soft text-success`).
  - **Edit / Ubah:** aksen lembut (`bg-accent-soft text-accent-strong`).
  - **Hapus / Batalkan:** merah lembut (`bg-danger-soft text-danger`), wajib membuka `ConfirmDialog` yang menyebut nama datanya.
  - Setiap tombol ikon wajib punya `title` dan `aria-label` jelas (area sentuh nyaman di layar sentuh). Di layar sempit/kartu HP, tombol berlabel lewat `ActionGroup` tetap boleh dipakai.
- Logika murni tersedia untuk uji: `filterRows`, `sortRows`, `paginate`.
