# Identitas dan teks

## Identitas
- Niniworks (`niniworks.com`): web app dan eksperimen digital dari Nini. Vibe: "Fun tools. Gets the job done." Santai, langsung beres, tanpa jargon korporat.
- Produk sendiri bernama `Nini` + fungsi (`NiniCafe`, `NiniShop`, `NiniKitchen`).
- Logo, favicon, ikon Apple, gambar pratinjau ikut terpasang sebagai rute; pakai `ninimetadata()` di `metadata`. Bila ada berkas atau rute dengan URL sama, hapus rute bawaan yang bentrok.
- Aplikasi klien memakai nama atau logo klien sebagai gambar pratinjau, bukan gambar Nini: ganti gambar bawaan `ninimetadata()` (mis. lewat `app/opengraph-image.tsx` dan hapus `openGraph.images` serta `twitter.images`).
- Kredit "Developed by Niniworks" hanya di sidebar dan login (`BrandFooter`), hilang di domain klien, tidak pernah di cetak atau export.
- Aset logo: `../assets/`.

## Kamus teks (`copy`)
- "Simpan", "Batal". "Hapus" = data hilang. "Batalkan" = transaksi di-void, jejak tetap ada.
- Error: apa yang salah + cara memperbaiki.
- Teks kosong menyebut langkah berikutnya: `Belum ada X. Tambah X pertama lewat tombol Tambah.`

## Halaman wajib (`pages`)
Pengguna dan peran (`UsersScreen`), profil (`ProfileScreen`), pengaturan usaha (`SettingsScreen`: nama, logo, alamat), riwayat aktivitas (`AuditScreen`), 403, 404, error.

## Versi standar
`nini.json` mencatat `standard`. Pemeriksa `scripts/nini-check` memberi peringatan bila `standard` lebih lama dari versi terkini (`scripts/nini-check --version`) dan menggagalkan bila `nini.json` tidak ada; lihat `nini-qa/guides/test.md`.
