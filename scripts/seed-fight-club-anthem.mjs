import { readFile } from "node:fs/promises";
import { createHash } from "node:crypto";
import { Pool } from "pg";

const file = process.argv[2];
if (!file || !process.env.DATABASE_URL) throw new Error("Provide an audio file and DATABASE_URL.");
const track = process.argv[3];
if (track && !["keepers", "speed", "style", "team", "kalmar", "together"].includes(track)) throw new Error("Unknown track.");
const id = track ? `fight-club-anthem-${track}` : "fight-club-anthem";
const audio = await readFile(file);
if (audio.length < 1024 || audio.length > 10 * 1024 * 1024) throw new Error("Unexpected audio size.");
const sha256 = createHash("sha256").update(audio).digest("hex");
const db = new Pool({ connectionString: process.env.DATABASE_URL, connectionTimeoutMillis: 10000 });
try {
  const client = await db.connect();
  try {
    await client.query("BEGIN");
    await client.query(`CREATE TABLE IF NOT EXISTS game_audio_asset (
      id text PRIMARY KEY, audio bytea NOT NULL, sha256 text NOT NULL,
      updated_at timestamptz NOT NULL DEFAULT now()
    )`);
    await client.query(
      "INSERT INTO game_audio_asset(id,audio,sha256) VALUES($1,$2,$3) ON CONFLICT(id) DO NOTHING",
      [id, audio, sha256],
    );
    const saved = await client.query("SELECT sha256 FROM game_audio_asset WHERE id=$1", [id]);
    if (saved.rows[0]?.sha256 !== sha256) throw new Error("A different anthem already exists.");
    await client.query("COMMIT");
    console.log("Fight Club anthem stored and verified.");
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally { client.release(); }
} finally { await db.end(); }
