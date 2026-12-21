# Form dan input

## Rupiah (`MoneyInput`)
- Diketik: angka polos, keyboard angka. Ditinggalkan: `1.500.000`, awalan `Rp` tetap di kiri.
- Tempel `Rp 1.500.000` atau `1500000` menghasilkan nilai sama. Tempel `1.500.000,00` dari Excel atau mutasi bank menjadi 1500000, bukan 150000000 (`parseMoney`).
- Kosong berbeda dengan 0. Negatif hanya bila field mengizinkan. Disimpan bilangan bulat.
- Kuantitas dan persen: `DecimalInput` (koma desimal, `parseDecimal`).

## Lainnya
- Nomor HP disimpan `62...` (`normalizePhone`). Email dipangkas dan dikecilkan (`normalizeEmail`): ` Owner@Toko.ID ` sama dengan `owner@toko.id`.
- Password: `PasswordInput` dengan tombol mata (default tersembunyi, sendiri-sendiri, tidak mengirim form, label "Tampilkan/Sembunyikan password"). Boleh tempel dan diisi password manager. Minimal 8 karakter, tanpa kewajiban simbol (`passwordError`).
- OTP: `OtpInput`, 6 angka, keyboard angka, tempel 6 angka sekaligus, isi otomatis dari HP (`sanitizeOtp`).
- Pilihan master data yang banyak atau butuh tambah cepat di tempat: `Combobox` (alias `SearchableSelect`) dari `form-kit` dengan prop `onCreate`. Dibuka sebagai `<dialog>` (lembar bawah di HP), mendukung cari multi-kata dan navigasi keyboard.
- Susun dengan `FormGrid`, `FormSection`, `FormActions`. Label di atas, error di bawah field.
- Tombol simpan nonaktif selama permintaan berjalan: ketuk dua kali tetap satu permintaan. Isian tidak hilang saat gagal.
- Layar auth: `LoginScreen`, `RegisterScreen`, `ForgotPasswordScreen`, `SetPasswordScreen`, `ChangePasswordForm`, semua menerima adapter `AuthClient`. Pesan gagal login `Username/email atau password salah.`; lupa password selalu `Kalau akunnya terdaftar, kode sudah dikirim.`
