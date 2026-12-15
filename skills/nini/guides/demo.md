# Versi demo

- Salinan terpisah dengan data contoh. Aplikasi asli tidak disentuh.
- Tombol "Masuk sebagai" per peran. Label peran saja, tanpa nama orang fiktif (dan jangan pakai nama "Dina").
- Tidak mengirim email, WhatsApp, atau pembayaran sungguhan. OTP ditampilkan di layar dengan label demo.
- Data bisa di-reset.
- Mode demo tidak bisa menyala di database produksi: tolak start bila `DATABASE_URL` menunjuk basis produksi (nama berakhir `_prod`).
- Demo cafe memakai PIN kasir (perangkat didaftarkan lewat login biasa, lalu PIN 4 sampai 8 angka dengan batas percobaan sama). Detail dikerjakan di percakapan demo.
