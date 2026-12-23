# Inkastarna: Futsal Fight Club — STATUS

Updated 2026-12-22. **M0 complete; M1 local vertical slice passed automated native and Web smoke.** Manual play/balance and real-device performance remain before production deployment.

## Implemented in source

- Independent Godot 4.5+ Compatibility project, typed GDScript, single-thread Web export preset. No changes to the existing 2D game rules, database schema, authentication or realtime service.
- 5v5 match: 4 outfield players and 1 keeper per side, 3-minute clock, broadcast camera, movement, stamina, sprint, assisted passing/shooting, dribbling, switching, positional AI and physics ball. Board rebounds instead of formal kick-ins for M1.
- Arena: original parquet, court lines, goals, nets, player benches, tiers, instanced crowd, banners, lighting and physical score display. Synthesized kick, hit, goal and whistle sounds. Instanced floor, net and crowd geometry reduce draw calls.
- 10 distinct original low-poly humanoids plus blue/red Frigolito variants. GLB skin with a shared 16-joint skeleton and 8 animation clips each; three celebration patterns. Tony has very blond hair and a tall muscular silhouette, Joel a distinct face and skin tone, Ahmet broad shoulders. These are stylized prototypes, not likenesses or production-quality models; lift anatomy, facial detail, skin blending and animation polish during M3.
- Light/heavy attacks, combo counter, block, dodge, knockback and goal-triggered celebration/1v1 duel. Explicit phase guard, 22-second duel timeout, 30-second exclusion (configurable). Match/penalty clocks pause in duel/celebration. At least one available player per side. Prototype: contact during football stuns/knocks back, duel damage is separate.
- Keyboard, gamepad, landscape-oriented multitouch HUD and quality toggle. No actual mobile FPS measurement yet.
- Tony/Rom och cola, Kaggen and Frigolit have prototype boost/aftereffects. Other abilities use generic boost until M5.
- Existing Fotbollsarenan now links to /fight-club. That route shows an honest not-yet-exported state until the 4 exported files appear in public/fight-club. It then redirects to the standalone game. No production deployment.

## Run and verify

1. Install a stable Godot 4.5+ **standard (not .NET)** executable and matching Web export templates. Import game-3d/project.godot in the editor and press F6/F5 (main scene: scenes/match.tscn).
2. From repository root (Windows; prefer the console executable):

   ```powershell
   $env:APPDATA = (Join-Path $PWD ".local\godot-4.8\runtime-data")
   node game-3d/tools/export-web.mjs ".local\godot-4.8\Godot_v4.8-stable_win64_console.exe"
   $env:PLAYWRIGHT_BROWSERS_PATH = (Join-Path $env:USERPROFILE "AppData\Local\ms-playwright")
   node game-3d/tests/web-smoke.mjs
   ```

   The first command performs import, native gameplay smoke, then the release Web export. The second serves the actual WASM/HTML export locally, checks the clock and keyboard movement, and captures desktop and mobile-layout screenshots into game-3d/screenshots. It requires the existing Playwright Chromium browser.
3. Start the existing app with npm run dev; open Fotbollsarenan → Futsal Fight Club. Test with an authenticated roster session; the standalone game works offline with defaults.
4. Goal/duel acceptance: score, confirm one score increment, watch celebration, win/lose or wait for timeout, verify exactly one exclusion, resume football and verify player returns after 30 seconds of football time. Test multitouch and performance on a real phone before deployment. The headless smoke script covers key transitions but not visual feel.

Controls: WASD/arrows or left stick to move. Shift/LB sprints, Space/A shoots, F/X passes, J punches, K/Y kicks or tackles, L/RB blocks and E/B dodges. H or D-pad down jumps. Press K while airborne for a jump kick. U or D-pad left grabs and throws a nearby rival. T or D-pad up toggles target lock. Tab/left stick click switches players, Q/right stick click activates the special, V changes camera, G changes quality and R/Start restarts. Touch screens have buttons for these actions. During a duel, X also punches and A also kicks.

## Repo layout

- scenes/match.tscn, scripts/match.gd: match composition, state transitions, camera, roster mapping.
- scripts/{arena,athlete,ball,ai,combat,rules,controls,hud,audio}.gd: independent systems.
- assets/players/*.glb, tools/generate-athletes.mjs: original generated skinned assets, no external art copied.
- tests/assets.test.mjs: binary/accessor/skin/animation verification; tests/smoke.gd: actual Godot smoke; tests/web-smoke.mjs: browser smoke and screenshot capture.
- tools/export-web.mjs, export_presets.cfg: reproducible import/test/export.

## Research and license decisions

No third-party code/art downloaded yet because the execution host cannot resolve GitHub or external DB DNS. No purchases, no unlicensed imports. The best future candidates:

| Resource | Decision |
|---|---|
| [Godot demo projects](https://github.com/godotengine/godot-demo-projects) | MIT, use matching stable branch as references for Web, physics and input; no code imported. |
| [Godot Third Person Controller](https://github.com/Jeh3no/Godot-Third-Person-Controller) | MIT; useful animation/locomotion reference but football needs broadcast not third-person camera. |
| [Quaternius](https://quaternius.com/packs/universalanimationlibrary.html) | CC0 GLB retargetable animations, free subset; strong M3 candidate. |
| [Mesh2Motion app](https://github.com/Mesh2Motion/mesh2motion-app) and [assets](https://github.com/Mesh2Motion/mesh2motion-assets) | MIT app, CC0 models/rigs/animations; strongest candidate for improving current rig animations. |
| [KayKit](https://kaylousberg.com/game-assets/character-animations) | CC0 humanoid animation files; good alternate combat/emotes. |
| [MPFB2](https://github.com/makehumancommunity/mpfb2) | Blender add-on GPLv3; evaluate exact bundled asset/output licenses separately before importing models. M3 character anatomy option. |
| [Poly Haven](https://polyhaven.com/license) | CC0 source for wood/concrete textures; resize and bake for mobile. |
| [Kenney](https://kenney.nl/assets) | Candidate for lightweight sound/UI; official source blocked at research time, verify exact pack license before importing. |
| [GUT](https://github.com/bitwes/Gut) | MIT; suitable when engine is installed; built-in SceneTree smoke avoids new dependencies in M1. |
| [Soccer Box](https://github.com/namelesssyf/soccer-box-game) | Similar gameplay reference only. License not confirmed; no reuse. Its native ENet architecture is not a direct Web port. |
| [Godotball](https://github.com/aliyavuzz/Godotball) | Godot 4 GDExtension/C++ core and rendering features not aligned with low-dependency single-thread Web; no reuse. |
| [GameplayFootball](https://github.com/BazkieBumpercar/GameplayFootball), [Google Research Football](https://github.com/google-research/football) | Former discontinued; latter Apache 2.0 code. Both large native-engine dependencies, useful tactical AI concepts later; no reuse. |

Web target: [Godot official Web export docs](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html), Compatibility / WebGL2 / WASM / non-threaded for easier static hosting.

## Roster and multiplayer integration

Existing /api/team is session-authenticated, returns player names and authoritative speed/acceleration/size/tackling/abilityId. Godot requests same-origin in browser; it matches known names and ability aliases. The fallback uses neutral 3/5 attributes, user-provided first names, and known Tony/Ahmet ability IDs. Live read-only roster query failed with ENOTFOUND: **Frigolito's real name is unconfirmed**. If the authenticated response has abilityId=frigolit, use the tall slender reddish-bearded alternate model with the correct roster display name. No ethnic gameplay modifiers.

Existing /api/game-ticket uses short-lived HMAC signed room/character tokens, validates origin and authentication. The realtime Cloudflare Worker uses Durable Objects for authoritative 2D state, WebSocket messages, room discovery and persisted state. Future M6 should version a distinct 3D protocol and room namespace, reuse ticket/auth concepts safely, retain current 2D clients. No ticket or database writes were made for M1.

## Verification and blocking issues

- PASS: node --test game-3d/tests/assets.test.mjs — 15/15 tests (12 GLBs, skin/inverse bind data, geometry indices, animation channels and quaternions, visual variant/preset integrity).
- PASS: npm run typecheck — no TypeScript errors after adding arena entry/route.
- PASS: local Next.js production build with `npm run build -- --webpack`, including static `/fight-club`. Default Turbopack build blocked by Windows junction permission (OS error 5); database schema checks also warn because network DNS is unavailable. Linux CI and live environments still need to pass before release.
- PASS: Godot 4.8 stable installed portably at D:/Projekt/Inkastarna/.local/godot-4.8, matching Web templates and test app data on D:. All 12 GLBs imported; Godot smoke failures: 0 (including goal/duel/penalty transitions). Web release generated at public/fight-club. ETC2/ASTC import enabled for Godot 4.8.
- PASS: node game-3d/tests/web-smoke.mjs using installed Playwright Chromium. Desktop WebAssembly game loads ten players, clock advances and keyboard moves player; mobile-sized browser loads touch HUD and tap switches player. Screenshots captured and inspected. Corrected MultiMesh vertex colors for parquet/crowd; real-phone FPS unknown.
- BLOCKED: authenticated roster fetch and profile mapping not exercised (DB DNS failed).
- Existing Next.js dev server started, but separate shell HTTP access to its localhost port was blocked; the app redirect itself has not been exercised end-to-end. Standalone Web smoke used an in-process HTTP server and passed.
- Production publication expressly approved by the owner on 2026-12-22. Netlify uses feature/* → pre → main via PRs and required CI/deploy checks. No preview/production deploy yet: both github.com and api.netlify.com fail DNS from the local terminal and GitHub CLI authentication is unavailable. GitHub/Netlify connectors requested. Existing user modifications in AGENTS.md/auth.ts were left intact and must not be included in the game release.

## Next steps

1. Manual desktop/phone play, measure performance, balance controls and AI; check authenticated roster when database access is available.
2. Deploy isolated Netlify preview and verify /fight-club from existing app when hosting access is available. Keep production unchanged until approved.
3. M2 improve futsal tactics and goalkeepers; M3 better retargeted humanoid art and player profiles; M4 advanced combat/celebrations, M5 all individual abilities, M6 server-authoritative rooms, M7 graphics/mobile/audio optimization.

## Current iteration

- Replaced the runtime athletes with five cartoon variants on the
  [Quaternius Universal Base Characters](https://quaternius.com/packs/universalbasecharacters.html)
  CC0 rig. Custom faces, hair, fists, shoes and clothing use the shared rig.
  The animation clips are adapted from Mesh2Motion. Source and regeneration
  instructions are in `tools/hero-source/README.md`.
- Added a third-person follow camera, orbit and spectator controls, combo attacks,
  guard timing, dodge windows and impact feedback.
- Added private multiplayer rooms, signed game tickets and a separate
  authoritative Fight Club Durable Object. The existing 2D room protocol remains
  separate. The lobby is at `/fight-club/lobby`.
- The Web export and browser screenshots are in `public/fight-club` and
  `game-3d/screenshots`. Run the targeted asset and simulation tests with
  `node --test game-3d/tests/hero-assets.test.mjs realtime/tests/fight-club.test.mjs`.
- Local Worker and two-browser tests use a test ticket secret and simulated
  authentication. Live authentication, real-device performance and deployed
  multiplayer still require verification. Production deployment requires explicit approval.

## Contact and performance iteration

- Added swept body contacts with matching client and server radii, including
  court-edge correction. Hits cause directional stagger and accumulated balance
  loss can cause a temporary knockdown during football.
- Added a slicked-back hairstyle and more varied body proportions. Reduced
  decorative geometry and reused character materials. Rendering quality adjusts
  automatically when frame rate stays low.
- Rooms support ten human players and fill empty positions with bots. The server
  sends fewer snapshots in larger rooms.
- Godot smoke tests, asset and simulation tests, a ten-client capacity test,
  two-browser multiplayer and desktop/mobile Web exports passed locally.
  Real-device performance still needs measurement.

## Combat iteration

- Health decreases during football as well as duels. It regenerates after a pause outside duels. A zero-health knockdown lasts 5.4 seconds.
- Target lock turns the fighter toward a nearby rival and follows the target with the camera. The lock releases when the rival leaves range.
- Higher jumps can clear another player. Jump kicks use an airborne attack window. Close-range grabs alternate between paired slam and trip animations and knock the rival down for 5.4 seconds.
- Mobile uses a movement stick, action buttons and touch gestures. Tap a rival to target and attack, tap repeatedly for heavier hits, hold near a rival to throw, and drag to rotate the camera. Pushing the stick outward sprints.
- Blocking drains a separate meter. Front-facing blocks reduce damage, while exhaustion temporarily prevents blocking.
- The authoritative multiplayer simulation validates target selection, jumps, throws and guard energy.

## Touch actions and counterplay

- Tap the controlled athlete's legs to kick or shoot a nearby ball, and tap the upper body for alternating headbutts and punches. Tap a teammate to pass to that player.
- Hold the controlled athlete to attempt a grab when a rival enters range. Grabs have a 0.4-second preparation window and can be blocked with the shield. Throws alternate between slam, half nelson, airborne toss and trip.
- Touch gestures, targeted passes and grab counters are validated by the authoritative simulation. The mobile HUD shows the action zones and an incoming-grab warning.
