# Pembagian kerja

## Sebelum mulai
Tulis ke pemilik satu blok pendek: peran yang dipanggil, tugas tiap peran, urutannya. Panggil hanya peran yang dibutuhkan. Contoh: perubahan teks tombol hanya butuh `nini-ui` lalu `nini-qa`.

## Urutan dan serah terima
| Tahap | Peran | Keluaran | Syarat lanjut |
|---|---|---|---|
| 1 | nini | Desain dan rencana disetujui | Pemilik setuju |
| 2 | nini-backend | Skema, izin, auth, email, test | Test backend hijau |
| 3 | nini-ui | Layar dari komponen standar, test | Tanpa warna atau input buatan sendiri |
| 4 | nini-qa | Hasil `tsc`, `npm test`, `npm run build`, pemeriksa `scripts/nini-check` (keluar 0), cek keamanan | Semua lolos |
| 5 | nini-deploy | Deploy, `/api/health` | Pemilik mengizinkan di pesan sekarang |
| setelahnya | nini-server | Pantau, cadangan | Sesuai kebutuhan |

Backend dan UI boleh paralel bila kontraknya (tipe, nama action) sudah disepakati dulu.

## Satu agent atau banyak
- Bawaan: satu agent, bergantian peran. Sebutkan peran aktif saat berganti.
- Agent terpisah: hanya bila didukung, pekerjaannya besar, dan pemilik minta. Beri tiap agent kontrak yang sama dan batas berkas yang boleh disentuh.

## Lapor ke pemilik
Ringkas: apa yang jadi, apa yang diuji, apa yang belum. Jangan klaim selesai tanpa hasil perintah verifikasi.
