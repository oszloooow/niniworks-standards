export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="id" data-gaya="pro">
      <body>{children}</body>
    </html>
  );
}
