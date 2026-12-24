// Browser audio starts after a user gesture. Tracks remain private behind the API.
(() => {
  const tracks = [
    { title: "Inkastarna – In på planen", url: "/api/fight-club/anthem" },
    { title: "Inkastarna – Lås igen målet", url: "/api/fight-club/anthem?track=keepers" },
    { title: "Inkastarna – Höger träfot", url: "/api/fight-club/anthem?track=speed" },
    { title: "Inkastarna – Rött och vitt", url: "/api/fight-club/anthem?track=style" },
    { title: "Inkastarna – Kalmar till hallen", url: "/api/fight-club/anthem?track=team" },
  ];
  let enabled = true, index = 0, audio, activated = false;
  try { enabled = localStorage.getItem("fight-club-music") !== "off"; } catch {}

  const controls = document.createElement("div");
  controls.className = "fight-music-controls";
  const toggle = document.createElement("button");
  const next = document.createElement("button");
  toggle.type = next.type = "button";
  next.textContent = "⏭";
  next.title = "Nästa låt";
  next.setAttribute("aria-label", "Nästa låt");
  controls.append(toggle, next);
  document.body.appendChild(controls);

  function update() {
    toggle.textContent = enabled ? "♫" : "🔇";
    toggle.title = (enabled ? "Stäng av musiken" : "Slå på musiken") + " · " + tracks[index].title;
    toggle.setAttribute("aria-label", toggle.title);
    toggle.setAttribute("aria-pressed", String(enabled));
    next.title = "Nästa låt · " + tracks[(index + 1) % tracks.length].title;
  }
  function play() {
    if (enabled && activated && audio?.paused) audio.play().catch(() => {});
  }
  function load() {
    if (audio) {
      audio.onended = audio.onerror = null;
      audio.pause();
      audio.removeAttribute("src");
      audio.load();
    }
    audio = new Audio(tracks[index].url);
    audio.volume = 0.35;
    audio.preload = "none";
    audio.onended = () => { failures = 0; advance(); };
    audio.onplaying = () => { failures = 0; };
    // Skip unavailable tracks once; never spin on an API or network failure.
    audio.onerror = () => {
      if (!activated) return;
      if (++failures < tracks.length) advance();
      else { enabled = false; update(); }
    };
    update();
    play();
  }
  let failures = 0;
  function advance() {
    index = (index + 1) % tracks.length;
    load();
  }
  function interaction(event) {
    if (controls.contains(event.target)) return;
    activated = true;
    failures = 0;
    play();
  }
  toggle.addEventListener("click", () => {
    activated = true;
    enabled = !enabled;
    try { localStorage.setItem("fight-club-music", enabled ? "on" : "off"); } catch {}
    if (enabled) play(); else audio.pause();
    update();
  });
  next.addEventListener("click", () => {
    activated = true;
    failures = 0;
    advance();
  });
  document.addEventListener("pointerdown", interaction, true);
  document.addEventListener("keydown", interaction, true);
  window.addEventListener("pagehide", () => audio?.pause());
  load();
})();
