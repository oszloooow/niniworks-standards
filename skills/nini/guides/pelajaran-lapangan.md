# Pelajaran lapangan

Dari pengerjaan landing kedai dan halaman self-order (Desember 2026). Baca sebelum membuat landing, animasi, atau mengubah aplikasi yang sedang dipakai.

## Teks dan tata letak
- Landing usaha kecil jangan terasa buatan AI: tanpa running text, stiker melayang, atau kartu bernomor.
- Jangan ulang tulisan yang sudah ada di gambar. Kalau plang sudah memuat nama, judul di atasnya tidak perlu (tetap sediakan `h1` tersembunyi untuk mesin pencari dan pembaca layar).
- Label tombol sependek mungkin: "Order", bukan "Order online".
- Nama cabang ditulis sebagai bagian nama ("<Nama> <Cabang>"), bukan kalimat pengumuman.
- Tombol di header adalah aksi utama (order lewat web). WhatsApp cukup di footer.
- Penunjuk atau tombol menempel dekat objek yang dimaksud, tidak menutupi karakter atau tulisan penting. "Panah menunjuk pintu" berbeda dengan "panah masuk ke pintu".

## Animasi
- Pindah adegan (luar ke dalam) selalu dengan fade, dipicu tombol maupun gulir. Jangan pakai zoom yang mengikuti scroll, tapi gulir jangan sampai melewatkan adegannya.
- Lambaian karakter: titik putar di sendi, pergelangan sedikit menyusul, tempo pelan, 3 kali lalu jeda 10 sampai 15 detik.
- Selalu cek `prefers-reduced-motion` dan tampilan tanpa JavaScript.

## Cara kerja
- Buka semua lampiran pemilik. Gambar baru bisa jadi pengganti gambar lama, bukan contoh.
- Ubah lokal, tunjukkan tangkapan layar HP dan desktop, baru minta izin deploy. Satu izin untuk satu deploy.
- Ejaan nama menu berasal dari database. Data live hanya diubah setelah pemilik setuju dengan ejaannya.

## Teknis
- Aset statis di belakang Cloudflare: tambahkan `?v=<hash>` di URL, kalau tidak gambar lama masih tersaji.
- Memberi gaya pada satu halaman di aplikasi yang sedang dipakai: pasang class di `<html>` saat halaman itu tampil, timpa token di bawah class tersebut, lalu pastikan layar lain tidak berubah.
- Sebelum deploy front-end aplikasi live: build dari `HEAD` tanpa perubahan dan cocokkan nama bundle dengan yang live. Kalau sama, deploy hanya membawa perubahanmu.
- Cadangkan `dist/` dulu, salin aset baru sebelum `index.html`, biarkan aset lama untuk tab yang masih terbuka.
- Test gagal setelah perubahan kecil: jalankan juga tanpa perubahan. `NODE_MODULE_VERSION` berarti modul native dibuat untuk versi Node lain.
- Pratinjau tanpa backend: build ke folder sementara, sajikan lewat Playwright `page.route`, isi menu dari API publik. Jangan jalankan server lokal yang memegang sesi WhatsApp asli. Proxy dev Vite `'/api'` ikut menangkap berkas `api.ts`.
