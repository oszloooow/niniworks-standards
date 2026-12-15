# Data

- Drizzle + PostgreSQL. Nama DB `<app>_prod`. Migrasi lewat `drizzle-kit`; migrasi yang menghapus data butuh persetujuan terpisah dari pemilik.
- Rupiah `bigint`; kuantitas dan persen numerik desimal.
- `audit_log`: `userId`, `entity`, `entityId`, `action`, `before`, `after`, `createdAt`. Append-only. Wajib untuk uang, stok, peran, akun.
- Master data (kategori, satuan, lokasi, akun kas, peran): tabel dengan `is_active` (nonaktifkan, jangan hapus) dan tambah cepat di tempat.
- Hapus yang bisa dipulihkan ditandai, bukan dibuang; transaksi dibatalkan (void) dan jejaknya tetap.
- Masukan lewat `zod`. Email dinormalkan (pangkas, huruf kecil) sebelum disimpan dan dicari; HP disimpan `62...`.
- Seed dan fixture berlabel peran, tanpa nama orang, nyata atau fiktif.
- `GET /api/health` menjalankan `SELECT 1`.

## Route health
`src/app/api/health/route.ts` (ditulis oleh `nini-backend`, dipakai `nini-deploy`):
```ts
import { sql } from "drizzle-orm";
import { db } from "@/db"; // sesuaikan dengan lokasi klien Drizzle aplikasi
export const dynamic = "force-dynamic";
export async function GET() {
  try { await db.execute(sql`select 1`); return Response.json({ ok: true }); }
  catch { return Response.json({ ok: false }, { status: 503 }); }
}
```
Jangan menampilkan pesan galat atau detail koneksi di jawabannya.
