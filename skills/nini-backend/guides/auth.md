# Auth

## Pendaftaran
- Undangan (default): admin membuat akun; pengguna menerima link sekali pakai, berlaku 24 jam, bisa dikirim ulang. Admin pertama dibuat oleh aplikasi sendiri lewat skrip seed (bukan bagian kit), memakai `createAccount` yang tidak memeriksa pelaku. Jalankan sekali, jangan diekspor sebagai server action. Kirim link undangan ke admin hanya lewat kanal pribadi (chat langsung atau email), dan jangan simpan di log, riwayat shell, atau output CI:
```ts
// scripts/seed-admin.ts (jalankan manual di server)
import { createAccount } from "@/ui/niniworks/auth/server/flows";
import { auth } from "@/lib/nini-auth"; // instans Better Auth aplikasi
const { inviteUrl } = await createAccount(auth, { name: "Owner", email: process.env.FIRST_ADMIN_EMAIL!, role: "admin" });
// Link sekali pakai berisi token: jangan dicetak ke log atau output CI. Cetak hanya di terminal yang Anda pantau langsung.
console.log(inviteUrl);
```

- Register publik (dinyalakan per aplikasi): nama, email, password, konfirmasi, persetujuan syarat; aktif setelah OTP email. Peran awal terendah. Email yang sudah terdaftar tidak diberi tahu di layar; pemiliknya dikirimi email. `register` menjawab OK walau SMTP gagal (anti-enumerasi).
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
- Pembatas percobaan bawaan hanya di memori. WAJIB pasang batas per IP di Nginx atau Cloudflare untuk `/login`, `/register`, `/lupa-password`, `/api/auth`, dan server action.
- Google login opsional, tidak membuat akun baru.
