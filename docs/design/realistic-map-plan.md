# Realistic map mode: plan

A second way to draw the map. Only the map is replaced: the HUD, the bars and all
popups stay as they are. The current 3D map stays the default.

## Goals

- A richer look for the map: textured terrain with relief, real shadows, fog, soft
  focus, water, models for buildings, trees and rocks.
- The same look on iOS, Android and web.
- Models can be swapped later (for example generated or bought assets) without code
  changes: a model is a file plus a small table entry.

## Quality target

The realistic mode is the mode for strong devices: it aims at the best look the
engine can give, not at saving GPU. Optimising for weaker devices comes later
(quality tiers); the classic map stays for battery saving and weak devices.

- Terrain: layered ground textures with relief, per-area detail, roads, fields,
  cliffs with rock strata, snow, wet shore.
- Water: animated waves from a custom shader, depth colour, shore foam,
  reflections of sky and objects, light on the surface.
- Vegetation: trees with real leaf cards and many variants, grass tufts, bushes,
  reeds; wind sway.
- Models: not primitive shapes. Drafts are built in a modelling tool with bevels,
  displaced stone, timber, tiles and props, baked from a high-detail version into
  normal maps, with large textures and PBR materials. Final art can replace them
  later through the model table.
- Look: shadows, ambient occlusion, reflections, bloom, god rays, depth of field,
  fog and haze, colour grading, a physical sky with a time of day, smoke from
  chimneys, small animations (flags, mill sails, boats).
- Honest limit: drafts made from scripts will not reach hand-made studio art for
  every model; the model table makes replacing the weakest ones cheap.

## Models follow the era

A building does not look the same through the whole game. The look of a building
depends on the era of its owner (`EraRules.eraOf`, five eras: Antiquity, Middle
Ages, Gunpowder Age, Industrialisation, Modern), so a town hall in era I is a
timber and stone hall, in era II a medieval keep, in era III a baroque town hall,
in era IV a brick and iron building, in era V a modern glass and concrete one.
Units and ships follow the same rule (spears and galleys, muskets and ships of the
line, tanks and cruisers). When a player enters a new era its buildings change
their model (a short transition effect).

- Model table key: type, era and level tier (for example `cityCenter` / era II /
  tier 2). Missing entries fall back to the nearest earlier era, so a family can
  be delivered one era at a time.
- Order of work: era I and II first for every building (the start of a game), then
  later eras. Each era has its own materials and colour palette; each family keeps
  one silhouette idea across eras so buildings stay recognisable.
- Props (trees, rocks) and terrain do not change with the era.

## Everything swappable

Every visual thing is data behind a small interface, so any part can be replaced
without touching game or renderer code:

- **Buildings, units, ships, aircraft, props:** one model file per entry in the
  model table (type, era, level tier). A manifest next to the files says: file,
  scale, ground offset, rotation, the name of the owner-colour material, named
  attachment points (flag, smoke, door), animations. Swapping a model is one new
  file and one manifest line; drafts and final art use the same format (glb).
- **Terrain look:** the ground recipe (colours, textures, noise, fields, roads,
  rock, snow, shore) is a set of material layers described in data, not hard-wired;
  a different texture set or a different baker can replace it.
- **Water:** a material with parameters (colours, wave size, foam, reflection) that
  can be replaced as a whole.
- **Vegetation:** a table of kinds (model, density, biome, wind) like the building
  table.
- **Look:** lighting, fog, focus, colour grading and the sky are one preset object;
  presets (day, dusk, quality tiers) are swapped as a whole.
- **Sources:** the draft models come from scripts that live in the repository
  (`tools/models/`), so a draft can be re-made or replaced by any other tool's glb.
- **Check:** a tool lists, for every table entry, which file is used, whether it is
  a draft or final art, and which entries are missing, so replacing models is
  trackable.

## Engine

`flutter_scene` (built on Flutter GPU). It lists iOS, Android and web (a WebGL2
backend stands in for Impeller on the web). A spike in a web build rendered
terrain, instanced props, shadows, fog, depth of field and ambient occlusion.
Not yet checked on a real iOS or Android device; frame times on phones must be
measured before the mode is offered to players.

Needs: Dart 3.10+, Flutter 3.47.6+, Flutter GPU enabled on iOS (`Info.plist`) and
Android (manifest meta-data), and a build hook (`hook/build.dart`) that cooks
models and textures.

## Switching in a running game

The map style is a setting in the More window, under Settings ("Map: Classic /
Realistic (beta)"; the same place where the old 3D switch was), saved with the other settings, and it can be changed at any time during
a game, for example to save battery. Changing it swaps the renderer without
leaving the game: the camera place and zoom, the selection and open overlays carry
over, and the other renderer is released (no GPU memory kept). The switch is
visible from the first PR on; the default is Classic.

## Architecture

- A small interface for "a map renderer" with the inputs `GameMap3D` takes today
  (map, units, buildings, selection, overlays, camera controller, callbacks).
- `GameMap3D` stays the default implementation. The scene renderer is a second
  implementation. The game screen picks one by a setting; if the scene renderer
  cannot start (no Flutter GPU, an error), it falls back to the first one and
  says so once.
- Game logic is untouched. The scene is a pure function of game state.
- Widget tests keep using the current renderer (Flutter GPU is not available in
  the test environment).

## Content

- Terrain: a height mesh built from the tile map, one baked ground texture plus a
  normal map per visible area (grass, forest floor, fields, rock, snow, sand,
  shore foam, roads between buildings).
- Water: a plane with depth colour, later waves and foam.
- Props: trees, rocks, bushes as instanced models.
- Buildings, units: model files looked up by a table (type, level, owner colour).
  First drafts are made from scripts; they are replaced one by one.
- Owner colour: a separate cloth/banner material, tinted per player.

## The map is unbounded

`TileMap` is a pure function of seed and position, so the terrain cannot be baked
once for a fixed area as the spike did. Terrain is built in chunks (height mesh,
ground texture and normal map per chunk), created as the camera moves, kept in a
bounded cache and released when far away. Building a chunk must not block a frame.

## Work packages

| Id | Package | Depends on |
|---|---|---|
| 0 | Foundation: renderer interface, switch, fallback, dependency, build hook, platform flags, empty scene with camera | none |
| A | Terrain and water: chunked height mesh, baked ground texture and normal map, streaming | 0 |
| B | Trees, rocks, bushes: placement from tile data, instanced models | 0 |
| C | Model table (type, era, level tier, owner colour), loader, draft building and unit models, one era at a time | 0 |
| D | Interaction: camera, tap by ray on the terrain, selection, move and attack overlays, fog, event marks | 0, A |
| E | Minimap, camera jumps, wall plans, everything else the current map offers | D |
| F | Look: light, fog, focus, colour grading, quality tiers | A to C |

A, B and C run in parallel after 0. All new code lives under `lib/ui_scene/`, one
subfolder per package, so packages do not touch the same files. Shared files
(the game screen switch, the model table) are edited only by the integrator.

## Who does what (models)

Integrator (the coordinating session) writes package 0, fixes the contracts,
reviews every return, builds the web app and takes the screenshots. Helpers work in
their own worktrees; a package is only given to a small model when one command
proves it right (test, analysis, screenshot against a reference).

- Larger model: terrain chunks and streaming (A), interaction (D), wall plans and
  camera jumps (E).
- Small model: baking the ground texture from a fixed recipe, instanced props (B),
  model table and loader (C), draft models from a template script, plain overlays,
  the minimap, tests, status notes and screenshots.
- Integrator: foundation, the look (F), style decisions on models, all reviews.
- A task a small model fails twice goes to the larger model or the integrator.

## Ground rules for the build

- No paid services and no external asset generators at first. All models and
  textures are drafts made here (scripts); they are swapped later, one family at a
  time, through the model table, without code changes.
- Clear interfaces first: the renderer interface, the model table and the chunk
  contract are written and documented before any package starts. No package
  reaches into another package's folder.
- Clean code, English comments, analysis issue count not above the current 72,
  existing tests stay green, the default map stays Classic.
- One review at the very end: a single review of the whole work (not per package
  or PR) by the largest model, followed by fixes. Per-package checks before that
  are done by the integrator.

## Documentation rule

Every PR that is merged also updates, in the same PR and on main:
- this plan (what changed in the plan, decisions made),
- the status page `docs/realistic-map/STATUS.md` (what is done, what is next, which
  models are drafts or final, known gaps, how to try it on the GitHub page).
The first PR brings this plan from the design branch into main. After that the
plan and the status page live on main and are kept current with every merge.

## Who does what, in detail (token-saving split)

Rule: a small helper (Haiku) writes first, a larger helper (Sonnet) reviews and
fixes. Reviewing a diff costs far fewer tokens than writing the code, and the
larger model only writes code itself when the small one fails twice.

Work is cut into small slices (one file group, one behaviour). Each slice gets a
written contract, a list of files it may touch and a one-command check (test,
analysis or a screenshot against a reference). No check, no slice for a small
helper.

Haiku writes (first pass):
- A: terrain chunks and streaming, cut into slices: chunk grid and cache, height
  mesh per chunk, ground texture per chunk (port of the script recipe, checked
  against a reference image), normal map, release of far chunks, water plane.
- B: placement of trees, rocks, bushes, instanced copies, wind parameters.
- C: model table, manifest, loader, missing-entries tool, tests, draft models from
  the template scripts (one family and era per task).
- D: camera, tap by ray, selection, overlays, fog, event marks, cut into slices
  after the frame exists; each slice copies the behaviour of the current map.
- E: minimap, camera jumps, wall plans, army markers, switch hand-over.
- Routine: tests, `STATUS.md`, PR screenshots, release notes.

Sonnet reviews and fixes: every Haiku return for A, D and E (diff review against
the contract and the current map's behaviour), the custom shaders (water waves,
shore foam, wind sway), and any slice a small helper failed twice.

Integrator (the coordinating session): package 0, all contracts, the look (F),
style decisions on models, a light check of every return (the check command and
one screenshot), merging and documentation. Final review of the whole work: one
run by the largest model.

Further ways to save tokens:
- Helpers get a short brief (goal, files, contract, check), never the whole chat.
- Reports are short (done or failed, what changed, the check result).
- Screenshots are small and few; they are only taken when the look changes.
- Draft models: only eras I and II for the core buildings first; later eras come
  after the first stages are played.
- No second review per PR; the single final review covers the whole work.

## Release rhythm

Small PRs, each playable in the web build, merged as they are ready:
1. Foundation with the live switch "Map: Classic / Realistic (beta)" (default Classic).
2. Terrain and water.
3. Props and draft buildings.
4. Interaction, then minimap and the rest.
5. Look in small steps in between.

## Milestones

1. **Integration**: dependency, SDK bump, hook, platform flags, a switch in the
   settings (hidden until the mode is usable), fallback path, no change for
   existing players.
2. **Terrain and water** from real game state; camera with the same pan, zoom and
   tap behaviour as now.
3. **Objects**: buildings, units, trees, rocks with draft models; selection,
   move and attack overlays, fog of war, event marks.
4. **Parity**: minimap, camera jumps, wall plans, everything the current map
   offers; tests for the table and the fallback.
5. **Look**: lighting, fog, focus, colour grading tuned per time of day; quality
   tiers for weak devices.
6. **Assets**: replace draft models with final ones, one family at a time.

## Risks

- Interaction parity is the largest part: picking, overlays and the camera of the
  current map are big. The new renderer must feed the same callbacks.
- Performance on phones is unknown until measured on a device.
- Draft models look plain; the final look depends on the asset source.
- The package is young; pin the version and re-check on upgrades.
