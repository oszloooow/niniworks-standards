# Keamanan

- Izin dan masukan dicek di server (`zod`); UI bukan penjaga.
- Rahasia hanya di `.env` yang tidak masuk git. Tidak ada rahasia di log, URL, atau repo (tidak ada IP server atau kredensial).
- Token undangan atau reset di fragmen URL, bukan query.
- Cookie `httpOnly` dan `Secure`. Header keamanan terpasang.
- Upload dicek jenis dan ukurannya.
- `npm audit` sebelum deploy; temuan tinggi dibahas dengan pemilik.
- Query lewat Drizzle, tanpa string SQL rakitan.
- Excel export menetralkan sel berawalan `=`, `+`, `-`, `@` (`neutralizeCell`).
- Laporan dan export tidak memuat kredit Niniworks.
- Batas per IP untuk jalur auth ada di Nginx atau Cloudflare.
- Kode OTP dan password tidak dicatat; aksi destruktif minta konfirmasi.
- Uji data antar pengguna tidak bocor.
- Berkas server-only tidak ikut bundel klien (cari impor `auth/server` dan `email/send` dari `"use client"`).
