# Hardening server **[usulan]**

Catatan, bukan skrip: tidak ada skrip yang mengubah SSH atau firewall. Perintahnya dijalankan pemilik server sendiri, satu per satu. Setiap perubahan minta izin eksplisit. Setelahnya jalankan `scripts/server-audit.sh` untuk memeriksa hasilnya.

- fail2ban: tahan IP yang berulang gagal SSH.
- Pembaruan keamanan otomatis aktif, sertifikat diperbarui otomatis.
- Aplikasi hanya bind `127.0.0.1`. Batas per IP untuk jalur auth di Nginx (`limit_req`) atau Cloudflare.

## Urutan SSH dan firewall (jangan dibalik)
1. Pasang kunci SSH dan uji login dengan kunci dari sesi baru.
2. Biarkan sesi lama terbuka; konfirmasi login kunci berhasil di sesi kedua yang tetap terbuka sebelum mematikan login password atau login root langsung.
3. Matikan login password dan login root langsung di konfigurasi SSH, muat ulang layanan SSH, lalu uji lagi dari sesi ketiga.
4. Di ufw: izinkan port SSH di ufw SEBELUM ufw enable, lalu izinkan 80 dan 443, tolak sisanya.
5. Jalankan `ufw enable`, lalu cek sesi SSH yang terbuka masih hidup dan buka sesi baru untuk memastikan.

Jangan menutup satu-satunya jalan masuk sebelum jalan baru terbukti jalan.
