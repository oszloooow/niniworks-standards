# Auth

## Pasang di aplikasi
Templat ada di `src/ui/niniworks/auth/server/` (item `auth-server`); urutan dan isi lengkap di kepala `actions.template.ts`. Ringkas: `db` ke `src/lib/db.ts`, `auth-core` ke `src/lib/auth-core.ts` (`ROLE_RANK`, `ALLOW_REGISTER`, `buildAuth()`, tanpa `server-only`), `nini-auth` ke `src/lib/nini-auth.ts` (`server-only` + `nextCookies`), `actions` ke `src/app/auth-actions.ts`, `session` ke `src/lib/session.ts`, `drizzle.config` ke `drizzle.config.ts`, `seed-admin` ke `scripts/seed-admin.ts`. Env: lihat `data.md`, bagian "Env aplikasi".

## Kontrak rute (halaman yang wajib dibuat aplikasi)
| Rute | Isi | Contoh siap salin (repo niniworks-ui) |
|---|---|---|
| `/login` | `LoginScreen`; sesudah masuk `router.push(safeNext(next))` | `src/app/login/page.tsx` |
| `/lupa-password` | `ForgotPasswordScreen` (OTP) | `src/app/lupa-password/page.tsx` |
| `/buat-password` | `SetPasswordScreen`; token dibaca dari fragmen `#token=` (`location.hash`), TIDAK PERNAH dari query; fragmen dibuang dari alamat sesudah dibaca | `src/app/buat-password/page.tsx` |
| `/register` | `RegisterScreen`, hanya bila `ALLOW_REGISTER` | `src/app/register/page.tsx` |

Salin berkas itu apa adanya, lalu ganti `demoAuth` (dan `demoGoogle`, `demoOtp`, `demoRoles`) dengan `authClient` dari `src/lib/auth-client.ts`. Link undangan dan reset dari server selalu berbentuk `${APP_URL}/buat-password#token=...`; mengganti nama rute berarti link di email rusak.

## Sesi, penjaga halaman, dan keluar
- Halaman yang butuh login memanggil `requireUser("/alamat-halaman")` dari `src/lib/session.ts` di komponen server (di dalam `<Suspense>` karena `cacheComponents`). Tanpa sesi, pengguna pindah ke `/login?next=/alamat-halaman`; sesudah masuk, halaman login kembali ke `safeNext(next)` (alamat luar ditolak, jatuh ke `/`). Contoh lengkap di kepala `session.template.ts`.
- Keluar: server action `logout` di `auth-actions.ts` (hapus sesi dan cookie, lalu ke `/login`). Pakai `<form action={logout}>` di menu akun.
- Penjaga halaman hanya merapikan alur; setiap server action tetap mengecek sesi dan izin.

## Pendaftaran
- Undangan (default): admin membuat akun; pengguna menerima link sekali pakai, berlaku 24 jam, bisa dikirim ulang. Admin pertama dibuat lewat skrip seed dari templat `seed-admin.template.ts` (salin ke `scripts/seed-admin.ts`), memakai `createAccount` yang tidak memeriksa pelaku. Jangan diekspor sebagai server action. Jalankan sekali dari root aplikasi (di server: `<app-dir>/current`, tempat `.env` di-symlink):
```bash
FIRST_ADMIN_EMAIL=owner@toko.id npx tsx --env-file=.env scripts/seed-admin.ts
```
  Skrip membuat auth sendiri lewat `buildAuth()` dari `src/lib/auth-core.ts`, tidak mengimpor `src/lib/nini-auth.ts` (`server-only` dan `better-auth/next-js` tidak bisa dimuat `tsx`), memuat env lewat `--env-file`, dan membungkus semuanya di `main()` (tanpa top-level await). Isi intinya:
```ts
import { buildAuth, ROLE_RANK } from "@/lib/auth-core";
import { pool } from "@/lib/db";
import { createAccount } from "@/ui/niniworks/auth/server/flows";

async function main() {
  const email = process.env.FIRST_ADMIN_EMAIL?.trim();
  if (!email) throw new Error("Isi FIRST_ADMIN_EMAIL");
  const auth = buildAuth();
  const { inviteUrl, emailSent } = await createAccount(auth, { name: "Owner", email, role: ROLE_RANK[ROLE_RANK.length - 1] });
  await auth.nini.idle(); // tunggu email undangan
  if (emailSent) console.log("Undangan terkirim ke email admin.");
  else console.log(inviteUrl);
}
main().catch((e) => { console.error("Seed gagal:", e); process.exitCode = 1; }).finally(() => pool.end());
```
  Link hanya dicetak bila email tidak terkirim. Link berisi token: cetak hanya di terminal yang Anda pantau langsung, kirim ke admin lewat kanal pribadi (chat langsung atau email), jangan simpan di log, riwayat shell, atau output CI.

- Register publik (dinyalakan per aplikasi): nama, email, password, konfirmasi, persetujuan syarat; aktif setelah OTP email. Peran awal terendah: `defaultRole: ROLE_RANK[0]` di `auth-core.ts` (`createNiniAuth` menolak `allowRegister` tanpa `defaultRole`). Email yang sudah terdaftar tidak diberi tahu di layar; pemiliknya dikirimi email. `register` menjawab OK walau SMTP gagal (anti-enumerasi).
- Akun tanpa email (kasir): admin membuat link reset sekali pakai.

## Login
- Email atau username + password. Pesan gagal selalu `Username/email atau password salah.`
- 5 gagal dalam 15 menit ditahan, dengan sisa waktu. Kunci memakai email yang sudah dinormalkan (` Owner@Toko.ID ` = `owner@toko.id`).
- Akun nonaktif: beri tahu hubungi admin, hanya setelah password benar.
- Sesi 7 hari, diperpanjang saat dipakai. Cookie `httpOnly` dan `Secure`.
- Setelah masuk kembali ke tujuan, hanya alamat di aplikasi sendiri (`safeNext`).

## Lupa dan reset password
1. Isi email atau username. Jawaban selalu `Kalau akunnya terdaftar, kode sudah dikirim.` (juga bila akun tidak ada atau SMTP gagal).
2. Isi OTP. 3. Password baru + konfirmasi (minimal 8 karakter, tanpa kewajiban simbol). Sesudahnya semua sesi lama keluar, email pemberitahuan terkirim, diarahkan ke login.
- Ganti password dari menu akun meminta password lama.

## OTP
6 angka, 15 menit, 5 percobaan, sekali pakai, disimpan ter-hash. Kirim ulang setelah 60 detik, maksimal 3 per 15 menit. Kode baru membatalkan yang lama.

## Token dan rahasia
- Link undangan atau reset: 24 jam, sekali pakai. Token di fragmen URL (`#token=`), tidak pernah di query.
- `BETTER_AUTH_SECRET`: acak 32+ karakter, hanya di `.env`. Mengganti nilainya membatalkan semua OTP tertunda (pengguna minta kode baru).
- Pembatas percobaan bawaan hanya di memori. WAJIB pasang batas per IP di Nginx atau Cloudflare untuk `/login`, `/register`, `/lupa-password`, `/api/auth`, dan setiap POST ke halaman mana pun di luar `/api/` serta POST ber-header `Next-Action` atau `multipart/form-data` di `/api/` (Next menerima server action yang dikirim ke halaman lain, juga sebagai `multipart/form-data` tanpa header `Next-Action`, jadi batas jalur atau header saja bisa dilewati). Templat: `action_zone` di `nini-deploy/templates/nginx.conf` dan aturan `action-per-ip` di `cloudflare-rate-limit.md`.
- Google login opsional, tidak membuat akun baru.
