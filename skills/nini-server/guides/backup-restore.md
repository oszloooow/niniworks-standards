# Cadangan dan restore

Skrip: `skills/nini-server/scripts/backup.sh` dan `restore.sh`. Keduanya DRY-RUN tanpa `--yes`, membaca `DATABASE_URL` dari berkas `.env` berizin 600 (tidak lewat argumen, tidak dicetak).

```
bash backup.sh  --env-file <app>/shared/.env --dir <app>/backups --yes      # pg_dump -Fc, diverifikasi pg_restore --list, simpan 30 hari
bash restore.sh --env-file <env> --file <dump> --dir <folder> --yes         # snapshot kondisi sekarang dulu, lalu pulihkan; ketik "restore"
```
Cadangan lama dihapus hanya setelah yang baru terverifikasi. Salinan di luar server: atur `NINI_BACKUP_HOOK=<program>` yang dipanggil dengan jalur berkas (misalnya `rclone copyto`); gagalnya kait membuat skrip keluar 2.
Jadwal harian (cron milik pemilik server, contoh): `17 2 * * * bash /path/backup.sh --env-file ... --dir ... --yes`.

- Cadangan database harian (`pg_dump`), bernama bertanggal, dengan masa simpan jelas.
- Salinan di luar server (penyimpanan terpisah), bukan hanya di VPS yang sama.
- Uji restore berkala ke database sementara, bukan ke produksi; catat hasilnya.
- Berkas cadangan tidak masuk repo dan tidak dibagikan; berisi data pengguna.
- Restore ke produksi mengubah data hidup: minta izin eksplisit, sebut data yang akan tertimpa, cadangkan kondisi sekarang dulu.
- `.env` (termasuk `BETTER_AUTH_SECRET`) dicadangkan terpisah dan aman; kehilangannya membatalkan OTP tertunda.
