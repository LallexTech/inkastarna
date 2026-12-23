// Start music after the first interaction, as required by browser autoplay rules.
(() => {
  const audio = new Audio("/api/fight-club/anthem");
  audio.loop = true;
  audio.volume = 0.35;
  let enabled = true;
  try { enabled = localStorage.getItem("fight-club-music") !== "off"; } catch {}

  const button = document.createElement("button");
  button.type = "button";
  button.style.cssText = "position:fixed;top:10px;right:10px;z-index:20;width:42px;height:42px;border:1px solid #ffd477;border-radius:50%;background:#122337;color:#ffd477;font:20px system-ui;cursor:pointer";
  function updateButton() {
    button.textContent = enabled ? "♫" : "🔇";
    button.setAttribute("aria-label", enabled ? "Stäng av musiken" : "Slå på musiken");
    button.setAttribute("aria-pressed", String(enabled));
    button.title = button.getAttribute("aria-label");
  }
  function play() {
    if (enabled && audio.paused) audio.play().catch(() => {});
  }
  button.addEventListener("click", () => {
    enabled = !enabled;
    try { localStorage.setItem("fight-club-music", enabled ? "on" : "off"); } catch {}
    if (enabled) play(); else audio.pause();
    updateButton();
  });
  document.addEventListener("pointerdown", play, true);
  document.addEventListener("keydown", play, true);
  audio.addEventListener("error", () => { button.hidden = true; });
  window.addEventListener("pagehide", () => audio.pause());
  updateButton();
  document.body.appendChild(button);
})();
