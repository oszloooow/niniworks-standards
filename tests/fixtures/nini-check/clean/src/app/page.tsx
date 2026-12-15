import { Button } from "@/ui/niniworks/button";
import { MoneyInput } from "@/ui/niniworks/form";
import { PasswordInput } from "@/ui/niniworks/secret-input";

export default function Page() {
  return (
    <main style={{ color: "var(--ink)" }}>
      <a href="#isi">Lewati ke isi</a>
      <PasswordInput name="password" />
      <MoneyInput name="harga" />
      <Button>Simpan</Button>
      <p>Tombol &#39;Simpan&#39; menyimpan data.</p>
    </main>
  );
}
