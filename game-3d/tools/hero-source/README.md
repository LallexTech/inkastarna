# Character source

The base mesh and rig are from Quaternius's
[Universal Base Characters](https://quaternius.com/packs/universalbasecharacters.html),
free Standard download. The creator publishes the pack under
[CC0 1.0](https://quaternius.itch.io/universal-base-characters).

`Superhero_Male_FullBody.gltf` and its buffer are the original source.
`skin-color.png` is a resized and neutralized derivative of the pack's
`T_Superhero_Male_Dark` base color texture. The game generator adds original
cartoon faces, hair, fists, shoes and clothing to the source rig.

Run `node game-3d/tools/generate-heroes.mjs` from the repository root to
regenerate the five character scenes. Animation sources and their license are
in `game-3d/assets/animation-source`.
