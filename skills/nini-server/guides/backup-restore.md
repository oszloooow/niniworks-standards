# Cadangan dan restore

Garis besar, perintah lengkap (`pg_dump`, jadwal, restore) ada di `scripts/` (Tugas 13).

- Cadangan database harian (`pg_dump`), bernama bertanggal, dengan masa simpan jelas.
- Salinan di luar server (penyimpanan terpisah), bukan hanya di VPS yang sama.
- Uji restore berkala ke database sementara, bukan ke produksi; catat hasilnya.
- Berkas cadangan tidak masuk repo dan tidak dibagikan; berisi data pengguna.
- Restore ke produksi mengubah data hidup: minta izin eksplisit, sebut data yang akan tertimpa, cadangkan kondisi sekarang dulu.
- `.env` (termasuk `BETTER_AUTH_SECRET`) dicadangkan terpisah dan aman; kehilangannya membatalkan OTP tertunda.
