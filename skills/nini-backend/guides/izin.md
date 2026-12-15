# Izin

- Peran punya peringkat (`RoleRank`). Fungsi murni: `can`, `canDeactivate`, `canAssignRole`, `assignableRoles`, `isLastActiveAdmin`.
- Server menegakkan dengan `assertCanDeactivate` dan `assertCanAssignRole` di setiap action; `createAdminActions(deps)` membungkusnya. Admin aktif terakhir tidak boleh dinonaktifkan.
- UI (`visibleNav`, `UsersScreen`) hanya menyembunyikan. Jangan jadikan itu satu-satunya pengecekan.
- Data antar pengguna atau antar toko tidak boleh bocor: filter per pemilik di query, uji dengan dua akun.
- Perubahan peran dan status akun masuk `audit_log`.
