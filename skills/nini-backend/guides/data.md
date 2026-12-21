# Data

- Drizzle + PostgreSQL. Nama DB `<app>_prod`. Migrasi lewat `drizzle-kit`; migrasi yang menghapus data butuh persetujuan terpisah dari pemilik.
- Rupiah `bigint`; kuantitas dan persen numerik desimal.
- `audit_log`: `userId`, `entity`, `entityId`, `action`, `before`, `after`, `createdAt`. Append-only. Wajib untuk uang, stok, peran, akun.
- Master data (kategori, satuan, lokasi, akun kas, peran): tabel dengan `is_active` (nonaktifkan, jangan hapus) dan tambah cepat di tempat.
- Hapus yang bisa dipulihkan ditandai, bukan dibuang; transaksi dibatalkan (void) dan jejaknya tetap.
- Masukan lewat `zod`. Email dinormalkan (pangkas, huruf kecil) sebelum disimpan dan dicari; HP disimpan `62...`.
- Seed dan fixture berlabel peran, tanpa nama orang, nyata atau fiktif.
- `GET /api/health` menjalankan `SELECT 1`.

## Env aplikasi (daftar lengkap)
Satu daftar, persis seperti dibaca kode kit. Lokal di `.env` (tidak masuk git); produksi di `<app-dir>/shared/.env` (izin 600). `deploy.sh` menolak deploy bila `APP_URL`, `BETTER_AUTH_SECRET`, `DATABASE_URL`, atau `PORT` tidak ada.

| Nama | Wajib | Dibaca oleh | Isi |
|---|---|---|---|
| `APP_URL` | ya | `auth-core.ts` (`baseURL` Better Auth, link undangan dan reset) | `https://toko.niniworks.com`, tanpa `/` di akhir |
| `BETTER_AUTH_SECRET` | ya | `auth-core.ts` (sesi, hash OTP) | acak 32+ karakter; mengganti nilainya membatalkan OTP tertunda |
| `DATABASE_URL` | ya | `db.ts`, `drizzle.config.ts`, `backup.sh` | `postgresql://user:sandi@127.0.0.1:5432/<app>_prod` |
| `PORT` | ya (server) | `ecosystem.config.js`, `deploy.sh`, Nginx | angka, satu sumber untuk PM2, Nginx, dan health check |
| `SMTP_HOST` | untuk email | `email/send.ts` | host SMTP; kosong berarti "Email belum aktif." |
| `SMTP_PORT` | tidak | `email/send.ts` | bawaan 465 |
| `SMTP_USER` | untuk email | `email/send.ts` | alamat email lengkap, juga dipakai sebagai pengirim (From) |
| `SMTP_PASS` | untuk email | `email/send.ts` | sandi SMTP |
| `SMTP_FROM_NAME` | tidak | `email/send.ts` | nama pengirim, mis. nama aplikasi |

Opsional di sisi tampilan: `NEXT_PUBLIC_BRAND_FOOTER` (`auto`, `always`, `never`). Skrip seed membaca `FIRST_ADMIN_EMAIL` dari perintahnya sendiri, tidak disimpan di `.env`.

## Klien Drizzle dan konfigurasi
Templat dari item `auth-server` (di `src/ui/niniworks/auth/server/`): `db.template.ts` disalin ke `src/lib/db.ts` (satu klien untuk aplikasi, health, auth, dan skrip; tanpa `server-only`), `drizzle.config.template.ts` ke `drizzle.config.ts` di root. `schema` WAJIB memuat skema auth `src/ui/niniworks/auth/server/schema.ts`, kalau tidak tabel `user`, `session`, `account`, `verification` tidak pernah dibuat. `out` menentukan folder migrasi yang di-commit dan yang diperiksa `deploy.sh`.

`drizzle.config.ts` lengkap:
```ts
import { defineConfig } from "drizzle-kit";

if (!process.env.DATABASE_URL) {
  try {
    process.loadEnvFile(".env");
  } catch {
    // tidak ada .env: DATABASE_URL harus datang dari lingkungan
  }
}

export default defineConfig({
  dialect: "postgresql",
  schema: [
    "./src/ui/niniworks/auth/server/schema.ts",
    // "./src/db/schema.ts",  // tabel aplikasi
  ],
  out: "./drizzle",
  dbCredentials: { url: process.env.DATABASE_URL ?? "" },
  strict: true,
  verbose: true,
});
```

## Skrip migrasi
`package.json`:
```json
"scripts": {
  "db:generate": "drizzle-kit generate",
  "db:migrate": "drizzle-kit migrate"
}
```
Buat migrasi dengan `npm run db:generate` setelah skema berubah, baca SQL-nya, commit `drizzle/*.sql`. `deploy.sh` memanggil `npm run db:migrate` setelah cadangan (mengisi `DATABASE_URL` dari `shared/.env`) dan menolak deploy bila skrip ini tidak ada. Migrasi yang menghapus data (DROP/TRUNCATE/DELETE) butuh persetujuan terpisah. `drizzle-kit`, `pg`, `@types/pg`, dan `tsx` ikut dipasang item `auth-server`.

## Route health
`src/app/api/health/route.ts` (ditulis oleh `nini-backend`, dipakai `nini-deploy`):
```ts
import { sql } from "drizzle-orm";
import { db } from "@/lib/db"; // src/lib/db.ts dari db.template.ts
export const dynamic = "force-dynamic";
export async function GET() {
  try { await db.execute(sql`select 1`); return Response.json({ ok: true }); }
  catch { return Response.json({ ok: false }, { status: 503 }); }
}
```
Jangan menampilkan pesan galat atau detail koneksi di jawabannya.

## Unggahan berkas (shared/storage)
- Simpan unggahan pengguna di folder `./storage` (di VPS otomatis di-symlink oleh `deploy.sh` ke `<app-dir>/shared/storage` agar tidak hilang saat rilis baru dipasang atau rilis lama dipangkas) atau di penyimpanan objek seperti Cloudflare R2.
- Jangan menulis unggahan pengguna ke `public/uploads/` atau melacak folder `storage/` di git (tambahkan `/storage` ke `.gitignore`).
- Sajikan berkas lewat route handler yang mengecek sesi dan izin, sanitasi nama berkas (`path.basename`), dan validasi jenis MIME serta ukuran maksimum.
- `backup.sh` otomatis mengarsipkan `shared/storage` ke `*.storage.tar.gz` bila ada isinya.
