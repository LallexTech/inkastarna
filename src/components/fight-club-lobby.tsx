"use client";

import { useEffect, useState } from "react";
import styles from "./fight-club-lobby.module.css";

const pattern = /^[A-HJ-NP-Z2-9]{6}$/;
const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
function roomCode() {
  const bytes = crypto.getRandomValues(new Uint8Array(6));
  return Array.from(bytes, b => alphabet[b % alphabet.length]).join("");
}

export default function FightClubLobby({ ready }: { ready: boolean }) {
  const [code, setCode] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [copied, setCopied] = useState(false);
  useEffect(() => {
    const room = new URLSearchParams(location.search).get("room")?.toUpperCase() ?? "";
    if (pattern.test(room)) setCode(room);
  }, []);

  async function enter() {
    if (!pattern.test(code)) { setError("Ange en giltig rumskod med sex tecken."); return; }
    setBusy(true); setError("");
    try {
      const response = await fetch("/api/game-ticket", {
        method: "POST", headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ roomId: code, game: "fight-club" }),
      });
      if (!response.ok) {
        const data = await response.json().catch(() => ({}));
        throw new Error(data.error || "Kunde inte ansluta till multiplayer.");
      }
      location.assign("/fight-club/index.html?room=" + code);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Kunde inte ansluta till multiplayer.");
      setBusy(false);
    }
  }
  async function copyInvite() {
    try {
      await navigator.clipboard.writeText(location.origin + "/fight-club/lobby?room=" + code);
      setCopied(true);
    } catch { setError("Dela rumskoden manuellt: " + code); }
  }
  return <main className={styles.page}>
    <div className={styles.hero}>
      <span className={styles.kicker}>INKASTARNA · ARCADE 3D</span>
      <h1>Futsal Fight Club</h1>
      <p>Fem mot fem. Spela fram ett mål, utmana din motståndare och vinn duellen.</p>
    </div>
    <div className={styles.cards}>
      <section className={styles.card}>
        <span className={styles.kicker}>01 · SOLO</span>
        <h2>Träna i arenan</h2>
        <p>Spela direkt mot datorstyrda lag.</p>
        <a className={styles.button} href={ready ? "/fight-club/index.html" : undefined}>Starta solospel</a>
      </section>
      <section className={styles.card}>
        <span className={styles.kicker}>02 · MULTIPLAYER</span>
        <h2>Spela tillsammans</h2>
        <p>Skapa ett privat rum eller gå med med en rumskod. Botar fyller tomma platser.</p>
        <button className={styles.secondary} disabled={!ready || busy} onClick={() => { setCode(roomCode()); setCopied(false); setError(""); }}>Skapa rum</button>
        <form className={styles.form} onSubmit={e => { e.preventDefault(); void enter(); }}>
          <label htmlFor="fight-room">Rumskod</label>
          <input id="fight-room" value={code} maxLength={6} autoComplete="off" placeholder="ABC234"
            onChange={e => { setCode(e.target.value.toUpperCase().replace(/[^A-Z2-9]/g, "")); setCopied(false); }} />
          <button className={styles.button} disabled={!ready || busy || !pattern.test(code)}>{busy ? "Ansluter…" : "Gå in i rummet"}</button>
        </form>
        {pattern.test(code) && <button className={styles.secondary} onClick={() => void copyInvite()}>{copied ? "Länken kopierad" : "Kopiera inbjudan"}</button>}
        {error && <p role="alert" className={styles.error}>{error}</p>}
      </section>
    </div>
    {!ready && <p role="status">Webbversionen är ännu inte exporterad.</p>}
    <p className={styles.hint}>Tangentbord och handkontroll stöds. På mobil används skärmkontrollerna.</p>
    <details className={styles.guide}>
      <summary>Strid och kontroller</summary>
      <dl>
        <div><dt>J / K</dt><dd>Slag och spark</dd></div>
        <div><dt>N</dt><dd>Skallning</dd></div>
        <div><dt>H + K</dt><dd>Hoppa och tryck K i luften för hoppspark</dd></div>
        <div><dt>U</dt><dd>Greppa och kasta en motståndare på nära håll</dd></div>
        <div><dt>T</dt><dd>Lås eller släpp målet</dd></div>
        <div><dt>Håll L</dt><dd>Blockera framifrån. Blockeringen tröttar ut spelaren.</dd></div>
        <div><dt>E</dt><dd>Ducka</dd></div>
      </dl>
      <p>På mobil styr du med spaken. Tryck på din spelares ben för att sparka eller skjuta med bollen. Tryck på överkroppen för skallningar och slag. Tryck på en medspelare för att passa. Håll på din spelare för att greppa när en rival kommer nära.</p>
      <p>Tryck på skölden när ett grepp varnas för att blockera. Dra över skärmen för att vrida kameran och för spaken utåt för att springa. Du kan också sikta och slå genom att trycka på en rival.</p>
      <p>Tryck på HOPP och sedan på din spelares ben i luften för en hoppspark. Kast växlar mellan bodyslam, halvnelson, luftkast och bensvep. En nedslagen spelare ligger i ungefär 5,4 sekunder.</p>
    </details>
    <a className={styles.back} href="/">Tillbaka till Inkastarna</a>
  </main>;
}
