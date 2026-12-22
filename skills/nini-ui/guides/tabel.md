# Tabel

- Pakai `DataTable`: cari multi-kolom, urut `asc`/`desc`, filter, halaman, kepadatan `nyaman` dan `rapat`.
- Di layar sempit baris jadi kartu, kolom sekunder masuk akordion Detail. Tanpa scroll horizontal.
- Uang dan angka rata kanan dengan `tabular-nums`. Rupiah lewat `formatRupiah`, tanggal lewat `formatTanggal` (`15 Des 2026`, WIB).
- Tiga keadaan: memuat (`Skeleton`), kosong (`EmptyState` menyebut langkah berikutnya), gagal (`ErrorState` + "Coba lagi").
- Status pakai `Badge`.
- Aksi per baris di kolom `AKSI`: pakai `<ActionGroup>` berisi `<ActionButton label="..." tone="..." icon={...} />` dari kit Niniworks (tombol ikon kotak-membulat berlatar lembut sejajar horizontal dengan tooltip instan saat hover/fokus lewat portal agar tidak terpotong `overflow`):
  - **Lihat / Detail / Cetak:** `tone="neutral"` (`bg-soft text-ink`).
  - **Verifikasi / Lunas / Cairkan / Bayar:** `tone="success"` (`bg-success-soft text-success`).
  - **Setujui / Info:** `tone="info"` (`bg-info-soft text-info`).
  - **Edit / Ubah / Aksi utama khusus:** `tone="accent"` (`bg-accent-soft text-accent-strong`).
  - **Peringatan / Tunda:** `tone="warning"` (`bg-warning-soft text-warning`).
  - **Hapus / Tolak / Batalkan:** `tone="danger"` (`bg-danger-soft text-danger`), wajib membuka `ConfirmDialog` yang menyebut nama datanya.
  - Prop `label` wajib diisi (dipakai untuk `aria-label` sekaligus teks tooltip). Ukuran otomatis `36×36px` di desktop dan `44×44px` di HP. Jangan menumpuk tombol teks panjang di kolom `AKSI`.
- Logika murni tersedia untuk uji: `filterRows`, `sortRows`, `paginate`.
