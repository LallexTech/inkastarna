import { auth } from "@/lib/auth";
import { db } from "@/lib/db";

export const runtime = "nodejs";
const tracks = new Set(["keepers", "speed", "style", "team", "kalmar", "together"]);

export async function GET(request: Request) {
  const session = await auth.api.getSession({ headers: request.headers });
  if (!session) return new Response(null, { status: 401 });

  const track = new URL(request.url).searchParams.get("track");
  if (track !== null && !tracks.has(track)) return new Response(null, { status: 404 });
  const id = track === null ? "fight-club-anthem" : `fight-club-anthem-${track}`;
  const result = await db.query<{ audio: Buffer }>(
    "SELECT audio FROM game_audio_asset WHERE id=$1", [id],
  );
  const audio = result.rows[0]?.audio;
  if (!audio) return new Response(null, { status: 404 });
  const headers = new Headers({
    "Content-Type": "audio/mpeg",
    "Cache-Control": "private, no-store",
    "Accept-Ranges": "bytes",
    "Vary": "Cookie",
  });
  const range = request.headers.get("range");
  if (!range) {
    headers.set("Content-Length", String(audio.length));
    return new Response(new Uint8Array(audio), { headers });
  }
  const match = /^bytes=(\d+)-(\d*)$/.exec(range);
  const start = match ? Number(match[1]) : -1;
  const end = match && match[2] ? Math.min(Number(match[2]), audio.length - 1) : audio.length - 1;
  if (!Number.isSafeInteger(start) || !Number.isSafeInteger(end) || start < 0 || start > end || start >= audio.length) {
    headers.set("Content-Range", `bytes */${audio.length}`);
    return new Response(null, { status: 416, headers });
  }
  headers.set("Content-Range", `bytes ${start}-${end}/${audio.length}`);
  headers.set("Content-Length", String(end - start + 1));
  return new Response(new Uint8Array(audio.subarray(start, end + 1)), { status: 206, headers });
}
