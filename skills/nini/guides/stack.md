# Stack standar

| Lapisan | Pilihan | Menyimpang bila |
|---|---|---|
| Framework | Next.js App Router, TypeScript, React | Pemilik minta lain |
| Gaya | Tailwind v4, `lucide-react`, Plus Jakarta Sans | Tanpa pustaka komponen berat |
| Data | PostgreSQL + Drizzle (`drizzle-orm`, `drizzle-kit`) | SQLite WAL hanya untuk aplikasi satu toko yang sangat ringan |
| Validasi | `zod` di setiap masukan server | Tidak ada |
| Auth | Better Auth (^1.7.30) | Tidak ada. Jangan menulis login atau sesi sendiri (bukan argon2 buatan sendiri) |
| Email | SMTP lewat `nodemailer`, penyedia diatur di `.env` | Tidak ada |
| Grafik | Recharts | Tidak ada |
| Excel | `exceljs`; cetak lewat `@media print` | Tidak ada |
| Test | Vitest (unit), Playwright (end-to-end) | Tidak ada |
| Produksi | VPS + PM2 + Nginx + Cloudflare | Lihat nini-deploy |

## Komponen siap pasang
Dari `https://template.niniworks.com/r/<item>.json` lewat `npx shadcn@latest add`.
Item: `niniworks-base`, `form-kit`, `app-shell`, `feedback`, `data-table`, `auth`, `auth-server`, `email`, `pages`, `chart`, `report`, `niniworks-all`.
Semua sekaligus: `npx shadcn@latest add https://template.niniworks.com/r/niniworks-all.json`.
`npm run test:install` di repo `niniworks-ui` menguji pemasangan ke aplikasi baru.

## Aturan uang dan lokal
- Rupiah disimpan bilangan bulat (`bigint`), tidak pernah float.
- Tampil `id-ID`, awalan `Rp`, tanggal `15 Des 2026`, zona WIB, `tabular-nums` rata kanan di tabel.
- Next di aplikasi baru berbeda dari yang umum: baca `node_modules/next/dist/docs/` sebelum menulis kode Next.
- Next 16 dengan `cacheComponents`: komponen klien tidak boleh memanggil `new Date()` saat render. Ambil tanggal sesudah mount (`useEffect`).
