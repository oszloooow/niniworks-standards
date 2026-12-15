# Modal, drawer, toast

## Bentuk form
| Bentuk | Dipakai untuk |
|---|---|
| Pop-up (`Modal`) | Konfirmasi dan isian sampai 5 field |
| Panel samping (`Drawer`) | 6 sampai 12 field, atau ubah data sambil melihat daftar |
| Halaman penuh | Lebih dari 12 field, atau ada baris item (transaksi) |

`formSurface(fieldCount, hasLineItems)` memilihkan. Di HP pop-up jadi lembar bawah, drawer jadi layar penuh. Pakai `FormOverlay`. Bila isian sudah diubah, menutup (tombol, klik luar, Esc, Back) minta konfirmasi dulu.

Kontrak: pindah halaman setelah simpan di `onClose`, bukan `onSubmit`. `backCloses` default hanya kiosk.

## Toast (`useToast`)
- Hanya untuk hasil aksi barusan. Error isian ditulis di bawah field.
- Berhasil hilang sendiri 4 detik; gagal tetap sampai ditutup. Maksimal 3.
- Kanan atas di desktop, atas di HP, tetap terlihat saat modal terbuka.
- Hapus yang bisa dipulihkan menawarkan "Urungkan".

## Konfirmasi (`ConfirmDialog`)
Hapus atau batalkan (void) wajib konfirmasi dan menyebut nama datanya (`copy.deleteConfirm(nama)`, `copy.voidConfirm(nama)`).

## Notifikasi dalam aplikasi
Ikon lonceng dengan daftar dan tanda belum dibaca (`NotificationMenu`, `CountBadge`).
