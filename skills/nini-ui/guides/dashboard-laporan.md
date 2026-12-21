# Dashboard dan laporan

## Dashboard (`chart`)
Kartu angka dan grafik. Pengguna mengganti periode dan jenis grafik per kartu; pilihan diingat per pengguna. Susunan kartu tidak bisa digeser atau ditambah.

| Data | Pilihan grafik |
|---|---|
| Tren waktu | Garis, batang |
| Perbandingan antar kategori | Batang tegak, batang mendatar |
| Bagian dari total | Donat, pie, batang mendatar |

- Pie dan donat: maksimal 5 irisan termasuk "Lainnya" (`foldSlices`); tidak dipakai bila ada nilai negatif (`allowedKinds`, `resolveKind`).
- Tiap grafik bisa dilihat sebagai tabel, punya tooltip, legenda bila lebih dari satu seri. Tanpa sumbu ganda.
- Warna seri berurutan tetap (`seriesColor`), lolos uji buta warna; warna mengikuti datanya, bukan peringkat.
- Grafik kosong, memuat, gagal punya tampilan sendiri. Pustaka: Recharts.

## Laporan (`report`)
Satu pola: periode, filter, angka ringkasan, grafik, tabel rinci, export Excel, cetak.
- Export dan cetak memakai filter aktif, memuat semua baris (bukan satu halaman), menyebut periode dan nama usaha.
- Export Excel menetralkan sel berawalan rumus (`neutralizeCell`), membatasi 10.000 baris (`ExportTooLargeError`).
- Cetak tanpa sidebar, tombol, dan kredit Niniworks; impor `report/print.css`. Export tidak memuat kredit Niniworks.
- `periodRange(period, now)`: ambil `now` sesudah mount (`useEffect`).

## Dokumen resmi (`DocumentSheet`)
Invoice, nota, kwitansi, surat jalan, dan berita acara memakai `DocumentSheet` dari item `report` (di atas kertas putih dengan tinta hitam saat dicetak). Tanpa sidebar, tombol, dan kredit Niniworks.
