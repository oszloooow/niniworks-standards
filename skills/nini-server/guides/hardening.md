# Hardening server **[usulan]**

Garis besar; perintah lengkap ada di `scripts/` (Tugas 13). Setiap perubahan minta izin eksplisit dan jangan menutup satu-satunya jalan masuk SSH sebelum jalan baru diuji di sesi kedua.

- SSH: masuk dengan kunci, matikan login password dan login root langsung.
- fail2ban: tahan IP yang berulang gagal SSH.
- ufw: tolak semua masuk kecuali SSH, 80, dan 443; aplikasi hanya bind `127.0.0.1`.
- Pembaruan keamanan otomatis aktif, sertifikat diperbarui otomatis.
- Batas per IP untuk jalur auth di Nginx (`limit_req`) atau Cloudflare.
