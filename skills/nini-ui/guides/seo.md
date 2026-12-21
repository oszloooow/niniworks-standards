# SEO (Publik vs Internal)

Pilih mode SEO saat inisiasi aplikasi dan catat di `nini.json` (`"seo": "publik"` atau `"seo": "internal"`).

## Mode `internal`
Untuk dashboard bisnis, POS, keuangan, gudang, admin, atau aplikasi klien tertutup:
- **Tidak perlu SEO.** Jangan buat `sitemap.xml`, konten artikel SEO, atau skema terstruktur.
- Pasang `robots: { index: false, follow: false }` pada metadata dan `Disallow: /` di `robots.ts` supaya halaman internal tidak diindeks Google.

## Mode `publik`
Untuk produk konsumen, web tool publik, katalog, atau landing page:
- **Wajib `src/app/robots.ts`:** `Allow: /`, dan blokir rute privat/API (`/pengaturan/`, `/profil`, `/api/`, halaman share privat).
- **Wajib `src/app/sitemap.ts`:** sertakan **semua** halaman publik (termasuk fitur baru seperti `/matrix` atau `/learn`) dan pasang `alternates.languages` (`hreflang`) bila aplikasi multibahasa (EN/ID).
- **Metadata & OG:** setiap halaman publik punya `title`, `description`, `alternates` (`hreflang` + canonical), dan `opengraph-image.tsx` berlogo Nini (hapus `openGraph.images` / `twitter.images` bawaan agar Next.js memakai file dinamis).
- **Verifikasi Search Console:** submit `https://<subdomain>.niniworks.com/sitemap.xml` pada property domain `niniworks.com` dan tambahkan link balik dari landing utama `https://niniworks.com`.
- **Saat migrasi/ubah fitur:** setiap kali menambah route publik baru, pastikan ikut masuk ke `sitemap.ts`.
