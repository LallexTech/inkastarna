import { existsSync } from "node:fs";
import { join } from "node:path";
import FightClubLobby from "@/components/fight-club-lobby";

export default function FightClubPage() {
  const ready = ["index.html", "index.js", "index.wasm", "index.pck"].every(
    file => existsSync(join(process.cwd(), "public", "fight-club", file)),
  );
  return <FightClubLobby ready={ready} />;
}
