---
name: nini-backend
description: "Use when building or changing Niniworks server code, PostgreSQL Drizzle schema, RBAC permissions, Better Auth login, OTP, invites, password reset, SMTP email, server actions, or audit logs. Pakai untuk semua pekerjaan sisi server."
---

# nini-backend

## Aturan inti (bisa dicek)
- PostgreSQL + Drizzle; query hanya lewat Drizzle. Uang bilangan bulat (`bigint`).
- `zod` di setiap masukan server (server action dan route handler).
- Izin dicek di server, setiap action. Menyembunyikan tombol di UI bukan keamanan. Pakai `assertCanDeactivate` dan `assertCanAssignRole`; bungkus lewat `createAdminActions`. Jangan mengekspor `createAccount` dan `setActive` langsung sebagai server action.
- Auth: Better Auth. Jangan menulis login atau sesi sendiri.
- `audit_log` append-only untuk uang, stok, peran, dan akun.
- Rahasia hanya di `.env` (tidak masuk git). Kode, password, dan token tidak pernah masuk log produksi atau URL.
- Berkas server-only (`email/send.ts`, semua `auth/server/`) tidak diimpor dari klien.
- Master data dinamis dengan `is_active`, bukan hardcode.

## Pasang
Item registry `auth-server` (ikut memasang `auth`, `niniworks-base`, `form-kit`, serta `pg`, `drizzle-kit`, `tsx`). Templat di `src/ui/niniworks/auth/server/*.template.ts` (db, auth-core, nini-auth, actions, session, drizzle.config, seed-admin): salin ke lokasinya, urutan di kepala `actions.template.ts` dan `guides/auth.md`. Env lengkap di `guides/data.md`; halaman auth wajib (`/login`, `/lupa-password`, `/buat-password`, `/register`) di `guides/auth.md`. Tambahkan `"**/*.template.ts"` ke `exclude` di `tsconfig.json` (atau hapus contoh setelah disalin), kalau tidak `tsc` gagal.

## Panduan (muat bila perlu)
- `guides/data.md`: skema, migrasi, audit, master data
- `guides/izin.md`: peran, `can`, wajib dicek di server
- `guides/auth.md`: undangan, register, login, OTP, reset, sesi
- `guides/email.md`: jenis email, SMTP, kegagalan kirim
