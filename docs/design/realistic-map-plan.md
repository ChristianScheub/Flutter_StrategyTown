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

## Models and eras

First version: every building, unit and ship has **one model for all eras**. The
model table already has an era field in its key (type, era, level tier), but it
starts with a single entry per type that applies to every era (the era part is a
wildcard). Nothing in the renderer depends on the era yet; the lookup falls back
from the exact era to the wildcard entry.

Era-dependent looks (town hall in timber and stone in era I, a keep in era II, a
baroque hall in era III, brick and iron in era IV, glass and concrete in era V;
units and ships likewise, with a short transition when a player enters a new era)
are in the **backlog** (see below). Adding them later means adding table entries
and model files, not changing code.

Props (trees, rocks) and terrain never change with the era.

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
| C | Model table (type, era wildcard, level tier, owner colour), loader, draft building and unit models (one model per type for now) | 0 |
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

## Who does what, in detail

Rule: hard work goes to Sonnet, dull work goes to Haiku. Sonnet is the default
for anything that needs understanding, a design decision or debugging; Haiku gets
work that follows a template and is proven right by one command.

Work is cut into small slices with a written contract, a list of files it may
touch and a check (test, analysis or a screenshot against a reference). A slice
a small helper fails twice moves to Sonnet.

Sonnet writes:
- A: terrain chunks and streaming (chunk grid and cache, height mesh, release of
  far chunks, no frame stalls), assembly of the ground texture and normal map.
- D: camera (pan, zoom, glide), tap by ray on the terrain and objects, selection,
  fog of war; it reads the current map and keeps its behaviour.
- E: wall plans, camera jumps from the HUD, the hand-over when the switch is used.
- Custom shaders: water waves, shore foam, wind sway.

Haiku writes:
- B: placement of trees, rocks, bushes, instanced copies, wind parameters.
- C: model table, manifest, loader, missing-entries tool, tests; draft models from
  the template scripts (one family and era per task).
- A (parts): the port of the ground recipe from the script (checked against a
  reference image), the water plane, tests.
- D and E (parts): plain overlays (selection ring, move and attack tiles, flags,
  route lines), event marks, the minimap (copied from the current one).
- Routine: tests, `STATUS.md`, PR screenshots, release notes.

Integrator (the coordinating session): package 0, all contracts, the look (F),
style decisions on models, a check of every return (the check command and one
screenshot), merging and documentation. Final review of the whole work: one run
by the largest model.

Saving tokens: short briefs (goal, files, contract, check), short reports, few
and small screenshots, one model per type for all eras, no per-PR second review.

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

## Backlog

- Era-dependent building, unit and ship models (five eras) with a transition when a
  player enters a new era; a family and an era at a time, using the era part of the
  model table key.
- Replacing draft models with final art (for example generated models), weakest
  first, tracked by the missing-entries tool.
- Quality tiers for weaker devices (lower shadow resolution, fewer instances,
  simpler water).
- Time of day and weather presets beyond the first day preset.
- More animation: boats on water, smoke, workers, flags in more places.
