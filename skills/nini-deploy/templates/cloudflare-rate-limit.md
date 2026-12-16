# Aturan batas permintaan Cloudflare (langkah dasbor, tanpa API)

Pelengkap `limit_req` di Nginx untuk jalur auth. Dikerjakan pemilik di dasbor; tidak ada token API yang dibutuhkan atau disimpan. Mengubah aturan produksi minta izin eksplisit.

1. Buka dasbor Cloudflare, pilih domain aplikasi, lalu **Security** > **WAF** > **Rate limiting rules** > **Create rule**.
2. Nama: `auth-per-ip`.
3. **If incoming requests match** (Edit expression), tempel:
   `(http.request.uri.path wildcard "/api/auth/sign-in*") or (http.request.uri.path wildcard "/api/auth/sign-up*") or (http.request.uri.path wildcard "/api/auth/email-otp*") or (http.request.uri.path wildcard "/api/auth/forget-password*") or (http.request.uri.path wildcard "/api/auth/reset-password*") or (http.request.uri.path in {"/login" "/register" "/lupa-password" "/buat-password" "/reset-password"})`

   Sengaja tidak mencakup `/api/auth/get-session` (dipanggil tiap halaman).
4. **With the same characteristics**: `IP`.
5. **When rate exceeds**: 10 permintaan per 1 menit (paket gratis membatasi pilihan periode; pakai yang terdekat).
6. **Then take action**: `Block`, durasi 10 menit (atau `Managed Challenge` bila ada pengguna sah di satu IP bersama, misalnya kantor).
7. **Deploy**. Uji dari terminal sendiri dengan 15 permintaan cepat ke `/api/auth/...`; setelah ambang terlewati harus muncul 429 atau halaman blok. Jangan menguji dengan password sungguhan.
8. Catat aturan dan tanggalnya di `~/.config/niniworks/server.md`.

Pasangannya di server: `limit_req_zone` di `nginx-zones.conf` dan `limit_req` di `nginx.conf` (5 per menit, burst 10). Cloudflare menahan sebelum lalu lintas sampai server; Nginx tetap dipasang sebagai lapis kedua bila Cloudflare dilewati.

## Rekomendasi: Authenticated Origin Pulls
Agar origin hanya melayani Cloudflare: di dasbor, **SSL/TLS** > **Origin Server** > aktifkan **Authenticated Origin Pulls**, unduh CA yang ditunjuk dokumentasi Cloudflare ke `/etc/ssl/cloudflare/origin-pull-ca.pem`, lalu buka dua baris komentar `ssl_client_certificate` dan `ssl_verify_client on` di `nginx.conf`. Uji dulu dengan `nginx -t`; salah pasang memutus situs, jadi minta izin eksplisit.
