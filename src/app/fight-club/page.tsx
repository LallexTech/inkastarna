import { existsSync } from "node:fs";
import { join } from "node:path";
import { redirect } from "next/navigation";

export default function FightClubPage() {
  const exportDir = join(process.cwd(), "public", "fight-club");
  const ready = ["index.html", "index.js", "index.wasm", "index.pck"].every(
    (file) => existsSync(join(exportDir, file)),
  );

  if (ready) redirect("/fight-club/index.html");

  return (
    <main style={{ maxWidth: 720, margin: "48px auto", padding: 24 }}>
      <section className="panel" style={{ padding: 28 }}>
        <span className="section-kicker">Inkastarna · 3D-arkad</span>
        <h1>Futsal Fight Club</h1>
        <p>Det nya 3D-spelet byggs separat från den befintliga fotbollsarenan.</p>
        <p>Webbversionen är ännu inte exporterad. Den kommer att kunna startas här när en verifierad Godot-export finns.</p>
        <a className="button subtle" href="/">Tillbaka till Inkastarna</a>
      </section>
    </main>
  );
}
