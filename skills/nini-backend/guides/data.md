# Data

- Drizzle + PostgreSQL. Nama DB `<app>_prod`. Migrasi lewat `drizzle-kit`; migrasi yang menghapus data butuh persetujuan terpisah dari pemilik.
- Rupiah `bigint`; kuantitas dan persen numerik desimal.
- `audit_log`: `userId`, `entity`, `entityId`, `action`, `before`, `after`, `createdAt`. Append-only. Wajib untuk uang, stok, peran, akun.
- Master data (kategori, satuan, lokasi, akun kas, peran): tabel dengan `is_active` (nonaktifkan, jangan hapus) dan tambah cepat di tempat.
- Hapus yang bisa dipulihkan ditandai, bukan dibuang; transaksi dibatalkan (void) dan jejaknya tetap.
- Masukan lewat `zod`. Email dinormalkan (pangkas, huruf kecil) sebelum disimpan dan dicari; HP disimpan `62...`.
- Seed dan fixture berlabel peran, tanpa nama orang fiktif, tanpa nama "Dina".
- `GET /api/health` menjalankan `SELECT 1`.
