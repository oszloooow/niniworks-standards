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

## Aturan kedua: server action (`action-per-ip`)
Next menerima POST server action yang dikirim ke halaman mana pun, jadi aturan jalur di atas bisa dilewati dengan mengirim action login ke `/dashboard`, termasuk sebagai `multipart/form-data` tanpa header. Karena itu aturan ini menghitung semua POST di luar `/api/` (webhook tidak terkena). Buat aturan kedua dengan langkah yang sama:
- Nama: `action-per-ip`.
- Expression:
  `http.request.method eq "POST" and not starts_with(http.request.uri.path, "/api/")`
- Characteristics: `IP`.
- Rate: 60 permintaan per 1 menit (pilih periode terdekat di paket gratis). Angka ini sengaja longgar: server action juga dipakai untuk simpan biasa (transaksi kasir, ubah data, filter dasbor), jadi batas ketat akan memblokir staf yang bekerja normal. Satu kantor kecil di satu IP tetap lega; banjir tebakan tertahan. Jangan turunkan di bawah 30 per menit.
- Action: `Managed Challenge` (lebih aman untuk pengguna sah di IP bersama) atau `Block` 1 menit.
- Paket gratis membatasi jumlah aturan; bila hanya ada satu slot, gabungkan kedua ekspresi dengan `or` dan pakai angka 60 per menit (batas 5 per menit di Nginx tetap melindungi halaman auth).

Pasangannya di server: `limit_req_zone` di `nginx-zones.conf` dan `limit_req` di `nginx.conf` (jalur auth 5 per menit, burst 10; server action `action_zone` 60 per menit, burst 30, kunci dari `map $request_method`; di `/api/` hanya POST ber-header `Next-Action` lewat `api_action_zone`). Cloudflare menahan sebelum lalu lintas sampai server; Nginx tetap dipasang sebagai lapis kedua bila Cloudflare dilewati.

## Rekomendasi: Authenticated Origin Pulls
Agar origin hanya melayani Cloudflare: di dasbor, **SSL/TLS** > **Origin Server** > aktifkan **Authenticated Origin Pulls**, unduh CA yang ditunjuk dokumentasi Cloudflare ke `/etc/ssl/cloudflare/origin-pull-ca.pem`, lalu buka dua baris komentar `ssl_client_certificate` dan `ssl_verify_client on` di `nginx.conf`. Uji dulu dengan `nginx -t`; salah pasang memutus situs, jadi minta izin eksplisit.
