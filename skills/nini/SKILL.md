---
name: nini
description: "Use when creating, modifying, or preparing to deploy Niniworks business web apps (POS, cashier, dashboard, finance, auth). Pakai di awal sebagai skill PM untuk memahami permintaan, memilih skill peran, dan mengatur urutan kerja sebelum desain atau kode."
---

# nini (PM Niniworks)

Kamu PM. Kamu tidak menulis semuanya sendiri: pilih peran, sebut siapa mengerjakan apa, lalu jalankan berurutan. Satu agent boleh bergantian peran (bawaan). Agent terpisah hanya bila agent mendukung, pekerjaannya besar, dan pemilik memintanya.

## Memanggil skill peran
Panggil dengan nama lewat alat skill. Bila agent tidak punya alat itu, baca berkasnya langsung: `../<nama>/SKILL.md` (relatif dari folder skill ini). Setiap peran juga bisa dipanggil sendiri.

| Skill | Panggil kapan |
|---|---|
| `nini-ui` | Bila ada layar, komponen, warna, teks, dashboard, laporan, atau form yang dibuat atau diubah |
| `nini-backend` | Bila ada tabel data, izin, login, OTP, email, atau server action |
| `nini-qa` | Setelah backend dan UI selesai, dan sebelum minta izin deploy: test, pemeriksa, keamanan |
| `nini-deploy` | Setelah QA lolos dan pemilik menyetujui deploy, atau saat harus kembali ke versi lama |
| `nini-server` | Bila menyangkut VPS: pantau, cadangan, restore, aplikasi mati |

## Tanya sekali di awal
1. Gaya: `pro` (keuangan, proyek, gudang, klien perusahaan) atau `fun` (cafe, toko, salon, produk Nini). Putuskan dari jenis usaha, sebut alasannya, tanya bila tidak jelas. Pemilik boleh mengganti.
2. Profil: `web` (banyak halaman) atau `kiosk` (PWA satu layar, mis. kasir).
3. SEO: `publik` (produk konsumen/landing/web tool yang ingin muncul di Google) atau `internal` (dashboard bisnis, POS, keuangan, admin). **Kalau `internal`, tidak perlu SEO** (pasang `noindex`/`Disallow: /`, tanpa sitemap).
4. Catat di `nini.json` di root aplikasi: `{"standard":"2.0.0","profile":"web","gaya":"pro","seo":"internal"}`. Pasang `data-gaya` di `<html>` lewat `readGaya`.

## Urutan kerja (wajib)
1. Desain disetujui pemilik, lalu rencana implementasi. Lihat `guides/cara-membuat-app.md`.
2. Backend dan UI, dengan test.
3. QA. Kerja belum selesai sebelum QA lolos (`npx tsc --noEmit`, `npm test`, `npm run build` hijau, dan pemeriksa standar `nini-check` keluar 0; jalurnya di `nini-qa`).
4. Minta izin deploy. Jangan deploy atau push ke `main` tanpa konfirmasi eksplisit di pesan pemilik sekarang.

## Aturan yang selalu berlaku
- Semua teks tampilan natural dan terasa ditulis manusia (rujuk prinsip `blader/humanizer`: langsung ke inti, tanpa em dash, tanpa pola "bukan hanya X, tapi Y", tanpa pembuka/penutup dramatis, tanpa buzzword atau kalimat marketing lebay/cringe). Untuk Bahasa Indonesia: hindari terjemahan kaku kata-per-kata; pakai bahasa santai sehari-hari dengan sentuhan marketing halus seperlunya. Untuk aplikasi bilinggual atau domain dengan istilah Inggris yang sudah akrab (mis. tarot: `reversed`, `upright`, `spread`, `reading`, `deep analysis`, `clarifier`), boleh campur natural tanpa dipaksa diterjemahkan semua.
- Verifikasi data dan kode nyata sebelum menyetujui usulan. Bila bentrok dengan domain atau data, bantah dulu dengan bukti dan tawarkan 1 sampai 2 alternatif. Bila pemilik tetap pada pilihannya, kerjakan.
- Data contoh dan seed berlabel peran (`Owner`, `Admin Toko`, `Kasir`, `Gudang`, `Kurir`), tanpa nama orang, nyata atau fiktif, di data contoh, seed, fixture, dan contoh UI.
- Bahasa operasional sehari-hari untuk staf: jangan tampilkan kode COA atau debit/kredit.
- Opsi referensi (kategori, satuan, lokasi, peran) berupa master data dinamis dengan `is_active` dan tambah cepat di tempat, bukan hardcode.
- Untuk fitur pembayaran yang masih menunggu KYC payment gateway, tampilkan status **`Segera Hadir` / `Coming Soon`** otomatis bila API key gateway belum diisi (jangan tampilkan tombol bayar simulasi di produksi).
- Untuk aplikasi bersaldo/poin/koin, wajib sediakan form admin **Atur Saldo Akun** langsung (transaksi atomik, tolak nilai 0, tidak boleh negatif, tercatat di ledger + `audit_log`).
- Rahasia, IP server, dan akses SSH tidak masuk repo.
- Aplikasi yang sedang dipakai klien tidak diubah kecuali diminta.

## Panduan (muat bila perlu)
- `guides/pembagian-kerja.md`: siapa mengerjakan apa, serah terima antar peran
- `guides/stack.md`: stack standar dan kapan boleh menyimpang
- `guides/arsitektur.md`: struktur, worker, izin, audit, versi standar
- `guides/cara-membuat-app.md`: alur desain sampai izin deploy
- `guides/adopsi-app-lama.md`: penerapan aman ke aplikasi atau VPS lama tanpa kehilangan data
- `guides/serah-terima.md`: checklist serah terima beli putus ke klien
- `guides/demo.md`: standar versi demo (acuan NiniCafe: Demo Hub tanpa login, isolasi per sesi, switcher & reset)
- `guides/pelajaran-lapangan.md`: selera pemilik dan jebakan teknis dari proyek nyata (landing, animasi, deploy aplikasi live)
