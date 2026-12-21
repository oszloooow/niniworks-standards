# Identitas dan teks

## Identitas
- Niniworks (`niniworks.com`): web app dan eksperimen digital dari Nini. Vibe: "Fun tools. Gets the job done." Santai, langsung beres, tanpa jargon korporat.
- Produk sendiri bernama `Nini` + fungsi (`NiniCafe`, `NiniShop`, `NiniKitchen`).
- Logo, favicon, ikon Apple, gambar pratinjau ikut terpasang sebagai rute; pakai `ninimetadata()` di `metadata`. Bila ada berkas atau rute dengan URL sama, hapus rute bawaan yang bentrok.
- **Wajib hapus `src/app/favicon.ico` bawaan `create-next-app` / Next.js** supaya tab browser selalu memakai logo Nini (`src/app/icon.png` & `src/app/apple-icon.png`, bukan ikon segitiga Next.js default). Tambahkan juga `icons` di `metadata` bila perlu agar semua browser membaca ikon Nini.
- **Gambar share WhatsApp / sosial (`opengraph-image.tsx`) wajib menampilkan logo resmi Nini** (`ICON_PNG` dari `@/ui/niniworks/brand/assets` untuk produk sendiri) serta komposisi visual khas aplikasi. Hapus `openGraph.images` dan `twitter.images` bawaan `ninimetadata()` di `layout.tsx` agar Next.js benar-benar memakai `opengraph-image.tsx` (bukan gambar generik lama).
- Aplikasi klien memakai nama atau logo klien sebagai gambar pratinjau, bukan gambar Nini: ganti gambar bawaan `ninimetadata()` (mis. lewat `app/opengraph-image.tsx` dan hapus `openGraph.images` serta `twitter.images`).
- Kredit "Developed by Niniworks" hanya di sidebar dan login (`BrandFooter`), hilang di domain klien, tidak pernah di cetak atau export.
- Aset logo: `../assets/`.

## Kamus teks (`copy`)
- Humanize semua teks UI & landing (mengacu ke prinsip `https://github.com/blader/humanizer`):
  - Tulis langsung dan jelas. Hindari pola AI seperti "bukan cuma X, tapi Y", klaim bombastis, pembuka dramatis ("Yuk selami..."), penutup sok dalam ("Di situlah inti sebenarnya"), triad paksa, dan em dash.
  - Bahasa Indonesia harus terdengar natural seperti orang asli nulis, bukan hasil translate kaku. Pakai subtle marketing (jelas soal manfaat, tidak maksa, tidak cringe).
  - Jaga nada tetap tenang dan lugas di seluruh aplikasi (bukan cuma landing): hindari bahasa terlalu gaul/slang (`nggak`, `aja`, `buat`, `beneran`, `yuk`, `kebuka`, `ngikutin`) maupun bahasa dramatis/tanda seru berlebihan.
  - Tidak perlu memaksa menerjemahkan semua istilah Inggris yang sudah akrab di produk atau komunitas (contoh di tarot: `spread`, `reading`, `reversed`, `upright`, `clarifier`, `deep analysis`, `voucher`, `coins`). Campur secara natural.
- "Simpan", "Batal". "Hapus" = data hilang. "Batalkan" = transaksi di-void, jejak tetap ada.
- Error: apa yang salah + cara memperbaiki.
- Teks kosong menyebut langkah berikutnya: `Belum ada X. Tambah X pertama lewat tombol Tambah.`

## Halaman wajib (`pages`)
Pengguna dan peran (`UsersScreen`), profil (`ProfileScreen`), pengaturan usaha (`SettingsScreen`: nama, logo, alamat), riwayat aktivitas (`AuditScreen`), 403, 404, error.

## Versi standar
`nini.json` mencatat `standard`. Pemeriksa `scripts/nini-check` memberi peringatan bila `standard` lebih lama dari versi terkini (`scripts/nini-check --version`) dan menggagalkan bila `nini.json` tidak ada; lihat `nini-qa/guides/test.md`.
