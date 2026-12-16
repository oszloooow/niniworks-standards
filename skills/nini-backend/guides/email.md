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
- Email tidak berisi kredit Niniworks selain kaki nama aplikasi.
