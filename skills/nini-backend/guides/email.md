# Email

Satu template (`renderEmail`): logo, judul, isi, satu tombol atau kode, kaki berisi nama aplikasi. Ada versi teks biasa. Bahasa Indonesia. Kirim lewat `email/send.ts` (nodemailer, server-only), penyedia di `.env`.

| Email | Kapan |
|---|---|
| Undangan akun | Admin membuat akun |
| OTP verifikasi email | Register |
| OTP lupa password | Langkah 1 lupa password |
| Password berubah | Ganti atau reset |
| Akun dinonaktifkan / diaktifkan | Admin mengubah status |
| Notifikasi bisnis | Kerangka umum; isi per aplikasi |

- Gagal kirim tidak membatalkan data yang sudah tersimpan; dicatat dan bisa dikirim ulang.
- OTP register gagal kirim: `register` tetap menjawab OK (layar sama seperti berhasil, supaya email terdaftar tidak bisa ditebak); kegagalan dicatat (`email_failed`) dan pengguna memakai "kirim ulang" di layar verifikasi. OTP lupa password gagal kirim: jawaban di layar juga tetap sama, kegagalan hanya dicatat.
- SMTP belum diatur: di lokal kode muncul di log; di produksi aplikasi menampilkan bahwa email belum aktif.
- Kode, password, dan token tidak pernah masuk log produksi.
- Email untuk produk milik Niniworks memakai header & footer brand **Niniworks** (`Niniworks · <Nama App>`, link `https://niniworks.com`, dan kontak `hello@niniworks.com`). Untuk domain klien tetap pakai nama/brand klien tanpa kredit Niniworks.
- **Konfigurasi Brevo bersama (`niniworks.com`):**
  - Domain utama `niniworks.com` memakai DNS Brevo (`brevo-code` TXT, `brevo1._domainkey` & `brevo2._domainkey` CNAME, plus branded link subdomain `mail.niniworks.com` / `r.mail` / `img.mail`, semua `DNS only`).
  - `email/send.ts` mendukung `SMTP_FROM_EMAIL` (mis. `noreply@niniworks.com`) dan `SMTP_REPLY_TO` (mis. `hello@niniworks.com`) terpisah dari `SMTP_USER` login (`@smtp-brevo.com`).
  - Pastikan IP VPS tercantum di **Brevo → Security → Authorised IPs** agar tidak terkena `525 Unauthorized IP address`.
  - Email **masuk** ke `@niniworks.com` diarahkan lewat **Cloudflare Email Routing** ke inbox Gmail admin (jangan biarkan `MX .` aktif kalau perlu menerima email balasan).
