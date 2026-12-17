# Perilaku layar

- Setiap daftar atau halaman data: memuat, kosong, gagal (dengan "Coba lagi").
- Submit ganda: satu permintaan saja. Isian tetap bila gagal.
- Form kotor: menutup minta konfirmasi.
- Kode OTP kedaluwarsa saat pengguna mengetik password baru: tampilkan pesan dan tombol kirim ulang, password yang sudah diketik tidak hilang.
- Kirim ulang OTP aktif setelah 60 detik.
- Akun nonaktif: diberi tahu untuk menghubungi admin, hanya setelah password benar.
- Token undangan atau reset ada di fragmen URL (`#token=`), tidak pernah di query. Jangan menaruhnya di log atau analitik.
- Tidak ada scroll horizontal; cek 320 sampai 2560px.
- Komponen klien tidak memanggil `new Date()` saat render (Next 16 `cacheComponents`); ambil sesudah mount.
