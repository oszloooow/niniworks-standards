# Cadangan dan restore

Skrip: `skills/nini-server/scripts/backup.sh` dan `skills/nini-server/scripts/restore.sh`. Keduanya DRY-RUN tanpa `--yes`, membaca `DATABASE_URL` dari berkas `.env` berizin 600 (tidak lewat argumen, tidak dicetak).

```
bash backup.sh  --env-file <app>/shared/.env --dir <app>/backups [--storage-dir <folder>] --yes      # pg_dump -Fc (+ .storage.tar.gz bila ada isi), simpan 30 hari
bash restore.sh --env-file <env> --file <dump> --dir <folder> [--storage-file <tar.gz>] --yes         # snapshot dulu, lalu pulihkan; ketik "restore"
```
Cadangan lama dihapus hanya setelah yang baru terverifikasi. Bila `<app>/shared/storage` tidak kosong (atau `--storage-dir` diberikan), `backup.sh` ikut mengarsipkannya ke `<nama>-<tanggal>.storage.tar.gz` (izin 600) dan memanggil `NINI_BACKUP_HOOK` untuk kedua berkas. `restore.sh` tidak menimpa `shared/storage` kecuali `--storage-file` diberikan secara eksplisit (arsip diperiksa dari jalur `../` sebelum ekstraksi). Salinan di luar server: atur `NINI_BACKUP_HOOK=<program>` yang dipanggil dengan jalur berkas (misalnya `rclone copyto`); gagalnya kait membuat skrip keluar 2 (cadangan lokal tetap jadi; `deploy.sh` dan `restore.sh` lanjut dengan peringatan keras, keluar 1 tetap menghentikan). `DATABASE_URL` dipecah menjadi `PGHOST/PGPORT/PGUSER/PGDATABASE` dan sandi masuk `PGPASSFILE` sementara izin 600. `restore.sh` mencetak host dan nama database yang akan ditimpa sebelum meminta ketikan `restore`.

Jaminan restore: `pg_restore --single-transaction --exit-on-error --clean --if-exists --no-owner`. Galat pertama membatalkan seluruh transaksi, termasuk DROP dari `--clean`, jadi database tidak tertinggal setengah pulih; skrip keluar bukan nol dan menunjuk snapshot `pre-restore-*.dump`. Tidak dijamin: objek di luar dump tetap ada, role dan objek global tidak ikut, dan aplikasi yang masih menulis selama restore dapat tertahan lock atau membuat restore gagal (hentikan dulu bila perlu, dengan izin). Uji restore ke database sementara sebelum mengandalkannya.

`restore.sh` memakai kunci yang sama dengan deploy (`<app>/shared/.nini.lock`); bila `--env-file` tidak berada di `<app>/shared` (misalnya uji restore ke database sementara), tambahkan `--app <app-dir>`.

Query `DATABASE_URL` yang didukung: `host`, `port`, `user`, `dbname`, `password`, `sslmode`; kunci lain ditolak.
Jadwal harian (cron milik pemilik server, contoh): `17 2 * * * bash /path/backup.sh --env-file ... --dir ... --yes`.

- Cadangan database harian (`pg_dump`), bernama bertanggal, dengan masa simpan jelas.
- Salinan di luar server (penyimpanan terpisah), bukan hanya di VPS yang sama.
- Uji restore berkala ke database sementara, bukan ke produksi; catat hasilnya.
- Berkas cadangan tidak masuk repo dan tidak dibagikan; berisi data pengguna.
- Restore ke produksi mengubah data hidup: minta izin eksplisit, sebut data yang akan tertimpa, cadangkan kondisi sekarang dulu.
- `.env` (termasuk `BETTER_AUTH_SECRET`) dicadangkan terpisah dan aman; kehilangannya membatalkan OTP tertunda.
