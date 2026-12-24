# Status: alternative 3D map view

Owner of this file: the UI work on the 3D map (`flutter_app/lib/ui3d/`).
Other agents' status files (`STATUS.md`, `STATUS_SPEEDUP.md`) are not touched.

## Goal

A tilted, Settlers-like 3D map next to the existing 2D map, as a drop-in
replacement of `GameMap` (`GameMap3D`), started separately with
`flutter run -t lib/main_3d.dart` and later switchable in the options menu
(default off).

## Approach and why

- **Canvas renderer, no GPU package.** Everything is drawn with `dart:ui`
  (`drawVertices`, paths, pictures, images). This runs unchanged on web
  (CanvasKit / skwasm), iOS and Android (Impeller / Skia). No new dependency.
- **Isometric 2:1 projection with a height field.** Each tile is four
  triangles meeting in its centre. The centre lies at the tile's (smoothed)
  height, a corner at the mean of its four tiles, so a lone mountain is a peak
  and a range is a massif. Water is flat at height 0; every corner touching
  water lies at the water line, which makes a shore. Each triangle is lit by
  its normal (sun from the left), vertex colours blend terrain types (sand on
  shores, stone near rock, snow on high peaks).
- **Painter's algorithm.** Chunks are drawn back to front; inside a chunk the
  tiles go diagonal by diagonal (x + y), the ground of a diagonal first, then
  the trees and stones standing on it.
- **Chunk cache.** 16 x 16 tiles are recorded once into a `ui.Picture`. When
  zoomed out (screen pixels per base pixel <= 1) the picture is rasterised into
  a `ui.Image` at a resolution that fits the zoom (steps of sqrt 2), so a frame
  draws one image per visible chunk. Zoomed in, the picture is drawn directly
  (sharp). Each chunk also draws one row of terrain in front of it (an apron)
  so image edges never show a gap. Chunks are only rebuilt when their
  signature (tile types, resources, buildings, explored bits of the chunk and
  its border) changes. Building is limited to ~7 ms per frame; missing chunks
  show a placeholder and follow in the next frames. Images are evicted LRU
  above 96 MB.
- **Culling.** Only chunks whose bounds overlap the view are touched.
- **Decorative randomness** comes from a hash of the tile coordinates
  (`PlaceNoise`), never from `GameRng`; the picture is identical every frame.
- **Read-only.** The widget only reads what it is given and reports taps via
  the same callbacks as `GameMap`; it never changes game state.

Layers: `ui3d/camera/` (projection and camera maths), `ui3d/render/` (terrain
field, chunks, renderer, painters), `ui3d/input/` (picking, tap rules),
`ui3d/widgets/` (`GameMap3D`, the lean `Game3DScreen` for `main_3d.dart`),
`ui3d/theme/` (colours, light).

## Milestones

| # | Content | Branch | State |
|---|---------|--------|-------|
| 1 | Spike: `main_3d.dart`, tilted terrain, pan / pinch / wheel zoom | `ui-3d-m1` | done, PR #37 |
| 2 | Picking and selection, highlights | `ui-3d-m2` | done, PR #38 |
| 3 | Buildings and units as models | `ui-3d-m3` | done, PR #39 |
| 4 | Fog, mines, move range, light, water animation, polish | `ui-3d-m4` | done, PR #40 |
| 5 | Switch in the options menu (tiny diff) | `ui-3d-m5` | done, PR #41 |
| 6 | Game interface for 3D (HUD), only while 3D is on | `ui-3d-m6` | done, PR #42 |
| 7 | Research tree and dialogs in the 3D style | `ui-3d-m7` | done, PR #43 |
| 8 | Animations: units glide, new things grow | `ui-3d-m8` | done, PR #45 |
| 9 | Performance: batched terrain, own mini map | `ui-3d-m9` | done, PR #46 |
| 10 | Effects: damage numbers, hits, lunge, death, rings | `ui-3d-m10` | done, PR #47 |
| 11 | Game feel: victory/defeat, combat preview, resources that change when harvested, joined walls, touch action panel, diplomacy | `ui-3d-m11` | merged (#48) |
| 12 | Phones: tapping next to tall models, save/load, research tree, tile card, dialog buttons, haptics | `ui-3d-m12` | merged (#49) |
| 13 | Readable terrain: wood to harvest vs. wild vs. cut forest, boulders, stronger selection, pressable action tiles | `ui-3d-m13` | merged (#52) |
| 14 | Drawn icons instead of emoji, soft edge of the explored area, compact AI difficulty picker | `ui-3d-m14` | merged (#53) |
| 15 | Phone panel at full width with the turn buttons above it, readable header, calm fog, meadows, faint tile grid, round shadows | `ui-3d-m15` | merged (#54) |
| 16 | Build preview on the map, drawn models in combat and pick list, fewer chunk images while zooming out | `ui-3d-m16` | merged (#55) |
| 17 | Units hop as they walk with dust where they set off and land, mountain peaks with snow, dark band behind the resource row | `ui-3d-m17` | merged (#56) |
| 18 | Fixes: attack targets marked again, used up quarries and fields keep their look; a paved square under cities | `ui-3d-m18` | merged (#60) |
| 19 | Wall plan for the architect: a ring around a city, a drawn line or tapped tiles; he then walks and builds by himself each round | `ui-3d-m19` | done, PR #64 |
| 20 | Blueprint mode: an architect's build queue drawn on the map (walls, dams and buildings in one order), saved with the game; replaces the wall planner of 19 | `claude/blueprint-mode` | PR open |

The pull requests are stacked: each milestone branch starts from the previous
one, so a later PR also lists the earlier commits until those are merged.
`ui-3d` follows the newest milestone.

## Measurements

Method: web release build with `--dart-define=UI3D_STATS=true` (the map
prints Flutter's own `FrameTiming`s every 3 s), headless Chromium with
SwiftShader (a software GPU: every frame costs ~37 ms of raster for the
whole window, whatever is drawn), 1280 x 800, medium map. For comparison the
old 2D map was measured the same way (a temporary entry point, not
committed). Earlier numbers in PR #37 used requestAnimationFrame intervals,
which also count idle frames and are too optimistic; they are replaced by
these.

| Map | Scene | build avg / p95 | raster avg / p95 | total avg / p95 |
|-----|-------|-----------------|------------------|-----------------|
| 2D (old) | pan, default zoom | 43 / 58 ms | 38 / 45 ms | 82 / 100 ms |
| 2D (old) | pan, zoomed out | 42 / 53 ms | 38 / 44 ms | 81 / 97 ms |
| 3D (M2) | pan, default zoom (8 chunks) | 6-9 / 9-35 ms | 39 / 46 ms | 47 / 54-80 ms |
| 3D (M2) | idle, unit selected (20 fps clock) | 1 / 1.4 ms | 38 / 44 ms | 39 / 45 ms |
| 3D (M2) | zooming out (chunks being built) | 33 / 85 ms | 38 / 55 ms | 73 / 128 ms |
| 3D (M2) | pan, fully zoomed out (71 chunks) | 6-11 / 45-48 ms | 39 / 47 ms | 45-52 / 85-90 ms |
| 3D (M3, models) | pan, default zoom | 6 / 8 ms | 41 / 49 ms | 48 / 57 ms |
| 3D (M3, models) | idle, unit selected | 2 / 1.6-5.8 ms | 41 / 47-51 ms | 44 / 51-58 ms |
| 3D (M3, models) | pan, fully zoomed out (66 chunks) | 6-10 / 34-41 ms | 43 / 48 ms | 51-53 / 72-86 ms |
| 3D (M4, water fx) | pan, default zoom | 4-5 / 9-12 ms | 40-46 / 50-56 ms | 44-51 / 55-61 ms |
| 3D (M4, water fx) | idle, unit selected | 1-4 / 1-13 ms | 39-41 / 49 ms | 41-45 / 51-54 ms |
| 3D (M4, water fx) | pan, fully zoomed out (72 chunks) | 4-11 / 18-31 ms | 39-42 / 46-53 ms | 43-53 / 58-75 ms |
| 3D (M8, before M9) | pan, default zoom | 4-5 / 8-9 ms | 45 / 52-54 ms | 50 / 61-66 ms |
| 3D (M8, before M9) | zooming out | 25-54 / 108-121 ms | 43-50 / 53-64 ms | 76-99 / 158-169 ms |
| 3D (M8, before M9) | pan, fully zoomed out | 10-18 / 50-51 ms | 43-44 / 52 ms | 54-61 / 89-95 ms |
| 3D (M9) | pan, default zoom | 3-4 / 7-8 ms | 36-37 / 43 ms | 40-41 / 48-49 ms |
| 3D (M9) | idle, unit selected | 1.4-1.9 / 2-5 ms | 35 / 40 ms | 37 / 42-44 ms |
| 3D (M9) | zooming out | 3-13 / 11-33 ms | 41-43 / 48-66 ms | 46-54 / 53-86 ms |
| 3D (M9) | pan, fully zoomed out | 4-5 / 15-16 ms | 42-43 / 47-53 ms | 47 / 55-61 ms |
| 3D (M11) | pan, default zoom | 2.6-2.8 / 5-5.4 ms | 29-30 / 35-37 ms | 32-33 / 38-42 ms |
| 3D (M11) | idle, unit selected | 1.1-1.9 / 1.5-3.9 ms | 31-33 / 38-40 ms | 33-35 / 39-48 ms |
| 3D (M11) | zooming out | 5-11 / 13-20 ms | 37-40 / 48 ms | 46-49 / 55-59 ms |
| 3D (M11) | pan, fully zoomed out | 3-5 / 10-17 ms | 41-42 / 48-49 ms | 44-48 / 55-59 ms |
| 3D (M12) | pan, default zoom | 3.0-3.1 / 5.7-6.4 ms | 31-32 / 38-39 ms | 35 / 42 ms |
| 3D (M12) | idle, unit selected | 1.1-1.7 / 1.4-3.9 ms | 31 / 38-39 ms | 33 / 39-43 ms |
| 3D (M12) | zooming out | 3-11 / 12-15 ms | 35-40 / 43-47 ms | 44-46 / 52-56 ms |
| 3D (M12) | pan, fully zoomed out | 2.7-4.0 / 12-14 ms | 39 / 46-48 ms | 42-44 / 51-56 ms |

Chunk images: 41-56 MB at the default zoom, 11-14 MB fully zoomed out. JS
heap 33 MB (2D: 82 MB). On a real GPU the raster part is a few ms; the build
part (Dart) is what the map itself costs.

Lessons: drawing chunk pictures (vector) every frame was too slow, so
chunks are images up to 2 screen pixels per base pixel now; and a 60 fps
animation clock repainted the whole map all the time, so the clock ticks at
20 fps and only while something on the screen moves.

Milestone 9 (performance), measured per part with the new profile line
(`terrain ... ms/paint (records n x ms, images n x ms) | scene | minimap`):

- A new terrain chunk cost 10-15 ms to record and 12-26 ms to turn into an
  image: every tree, tuft and stone was its own draw call (often a new
  `Path`). Now everything standing on one diagonal of a chunk is one
  `drawVertices` batch, and corner heights and colours are worked out once
  per corner instead of four times: 2-2.7 ms per chunk to record, 2.5-4 ms
  per small image.
- Unknown land shows its shape and colour only (no trees or stones there).
- Chunks are drawn as pictures from 1 screen pixel per base pixel up
  (`pictureAbove` 1.0, was 2.0): no 23 ms image making while panning close
  up, and less raster.
- The mini map of the 2D map drew every known tile every frame; the 3D map
  has its own (`MiniMap3D`): the known world as a diamond like the main view,
  drawn into a one-pixel-per-tile image only when it changes; 0.1-0.2 ms a
  frame.

Milestone 11: the richer resource tiles (quarries, fields, forests with
stumps) cost nothing extra while panning: they are recorded into the chunk
pictures once and the chunk signature changes only when a resource drops to
the next of its 4 harvest stages. Smooth (per-corner) light replaced the
flat per-tile light, also inside the chunk picture. JS heap 61 MB.

Milestone 14: measured against milestone 13 on the same machine, three
runs each, alternating: pan at default zoom and idle with a unit selected
average 39.8 ms total per frame for both (SwiftShader). Single runs drift
by up to 5 ms, so only alternating runs are compared. The icons are cached
render data (one default model per type), not game state.

Milestone 15: against milestone 14, three alternating runs each (pan at
default zoom and idle): 44.1 ms vs. 45.8 ms total per frame on average, so
the tile outlines cost nothing measurable.

Milestone 16: zooming out made 74-94 chunk images instead of 100-118 in
the same run (frame times within the noise).

## Checks

- `flutter analyze lib/ui3d lib/main_3d.dart test/ui3d`: no issues.
  (`flutter analyze` on the whole app reports 65 older infos/warnings in files
  outside the allowlist on `main` already; none in the new files.)
- `flutter test test/ui3d`: all green (camera maths, picking, chunking,
  heights, widget behaviour).
- Flutter used here: 3.50.2 stable. `package:flutter/material.dart` is
  deprecated there in favour of `material_ui`; the new files keep
  `material.dart` (with an ignore comment) so the app still builds on the
  Flutter versions the rest of the app uses.

## Decisions

- Branch layout: one stacked branch per milestone (`ui-3d-m1` ...), PRs
  against `main`, never merged by me.
- `GameMap3D.fromGameMap(gameMap)` copies every parameter of an existing
  `GameMap` and keeps that `GameMap` as its fallback. Milestone 5 then only
  wraps the existing `GameMap(...)` expression instead of repeating its
  arguments.
- `main_3d.dart` uses a lean screen (`Game3DScreen`: resources, map, turn panel,
  action panel, "new game") built from the existing public widgets, instead of
  editing or copying the 1000-line `GameScreen`. It does not record games
  (`GameRecorder`) and has no save/load menu; the real screen gets the 3D map
  in milestone 5.
- Milestone 5 touches only `settings_service.dart` (key `setting_3d_map`,
  load/save, default off) and `game_screen.dart` (menu entry "3D Map", the
  map expression wrapped in `_withMapMode(...)`, a snack bar when the 3D map
  falls back to 2D). `game_map.dart` stays unchanged.
- Same view when switching (question 1, no answer after 60 minutes): the 3D
  map reads the 2D view read-only from the mini map the 2D map builds (its
  public `camera` and `viewTilesX`), see `ui3d/widgets/flat_map_view.dart`.
  3D -> 2D goes through the existing `jumpToPosition` / `setZoom` of
  `GameMapController`. No change to `game_map.dart` is needed any more.

- Milestone 6 (asked for by the owner after milestone 5): while the 3D map is
  on, the game screen shows a different interface (`ui3d/hud/`): the map
  fills the screen, a slim see-through bar on top (menu, resources, research,
  round, player), the players on the right, a round "end turn" button bottom
  right and the action panel only while something is selected. Keys: Enter,
  Escape, R, C. The 2D interface is unchanged and stays the default. In
  `game_screen.dart` the menu, the map and the action panel moved into their
  own methods (`_gameMenu`, `_gameMap`, `_actionPanel`) so both layouts use the
  same ones; `git diff -w` shows the real change.

- Milestone 7: with the 3D map on, "Research" (menu, top bar, key R) opens
  `TechTree3D` (`ui3d/hud/tech_tree_3d.dart`), a dark version of the research
  tree with the same rules and texts as `ResearchScreen` (which stays for
  2D). Dialogs opened from the game screen while 3D is on (new game, save,
  load, difficulty, players, game over) get the dark theme through
  `_dialogContext`, a context below the theme of the 3D interface.

- Milestone 8: `render/motion.dart` compares the units and buildings it is
  given with the ones of the last build. A unit that moved up to 4 tiles
  glides there (0.2-0.55 s, a small hop on land), something new grows out of
  the ground (0.38 s). Only the drawing moves; taps and the game state use
  the new place at once. A vsync ticker repaints only while something
  animates.

- Milestone 10: `SceneMotion` also compares health and actions: lost health
  shows a rising number, sparks and a shake; the unit next to it that just
  used an action without moving lunges at it; a unit that is gone sinks
  away in dust; a new building or city gets a golden ring with sparks, a new
  unit a puff of dust. All drawn in the scene layer while the vsync ticker
  runs; nothing when nothing changed.

- Milestone 11 (asked for by the owner):
  - Victory and defeat get their own screen (`hud/game_over_3d.dart`,
    confetti or ash) with the same texts as the 2D dialog.
  - A selected unit that can attack shows what each attack would do
    (`hud/combat_3d.dart`). The numbers come from `CombatRules.attack` run on
    the current state; the result is thrown away, the game state is never
    changed. A short banner names both sides of every fight that happened.
  - A "Round n" banner, the number of units that can still act on the end
    turn button (N steps through them), and the map keeps gliding after a
    swipe.
  - Stone and iron show as quarries, food as a field, wood as a forest; each
    has 4 pictures for how much is left (`render/resource_look.dart`), and a
    harvest shows the worker, chips and "+n". A tile counts as full with the
    amount it had when first seen.
  - Walls next to walls, towers or cities are drawn as one wall
    (`WallLink` in `render/scene.dart`); every piece stays its own tile to
    tap.
  - Own action panel (`hud/action_panel_3d.dart`): big tiles (96 x 100 on
    touch) for what the selected unit or building can do, with cost and the
    reason when it cannot. Each tile is checked by running the matching rule
    on the current state, the same way as the combat preview. The classic
    panel stays available behind "Details". Zoom buttons hide once the map
    has been touched.
  - Diplomacy in the 3D style (`hud/diplomacy_3d.dart`), from the menu, a
    handshake in the top bar (gold while offers wait) or D. Same commands as
    `DiplomacyScreen`, which stays for 2D.

- Milestone 12 (phones, asked for by the owner after trying it on a phone):
  - A tap next to a tall model (a tower in front of the tile) moved the unit
    onto the tower. With a unit selected, the reachable ground tile under
    the finger now wins over a model of my own in front of it; the
    opponent's things stay targets (`input/tap_resolver.dart`).
  - Save and load (`hud/save_load_3d.dart`): big rows, one tap loads, a save
    can replace an older one. The classic dialog stays for 2D.
  - The research tree on a phone: title and close on one line, eras as a
    strip, the branch column shows only icons, the tree opens a little
    zoomed out (`TechLayout.of(..., compact: true)`).
  - A selected tile shows its own card: terrain, what is left of the
    resource, and which units can harvest it (asked of the units, the same
    `canHarvest` the harvest rule uses).
  - All buttons of the 3D theme are at least 44 px high; on a phone with one
    human player the top bar leaves out the player chip so all resources fit.
  - A short haptic tick on map taps (phones) and on end turn, and a short
    flash on the tile a tap landed on.
  - On a phone the players list starts as a small pill ("#1 of 2") and the
    row of actions fades at its edge when there is more to swipe to.

- Milestone 13: a forest with wood to harvest is a bright, leafy wood with a
  pile of logs; a forest without wood is dark pines only; a forest whose
  wood was seen and is gone shows stumps. The game state cannot tell a cut
  forest from one that never had wood, so the map remembers where it saw
  wood (drawing only). Rocky land gets boulders; the selection outline and
  ring are stronger; action tiles give a little under the finger.

- Milestone 14: the 3D panels show drawn pictures instead of emoji: action
  buttons show the building or unit they make (painted by the map's own
  model painter, without health bar), costs and the top bar show small
  painted wood, stone, iron and food. The edge of the explored area fades
  over about two tiles with a little fixed noise, so it no longer ends in a
  straight line. The AI difficulty has its own 3D picker: one row per level
  with a strength gauge and a one-line summary that opens to the full text.

- Milestone 15 (from a visual critique by a second reviewer):
  - On a phone (tall enough) an open action panel takes the full width and
    the turn buttons stand on top of it; held sideways the side-by-side
    layout stays, since stacked they would not fit. Global keys keep the
    buttons' and panel's state when the layout switches.
  - The panel header gives the name its own line; the building level is a
    small "Lv" tag and Details is an icon below 600 px.
  - Unexplored land is a calm night blue with only a trace of its relief.
  - Open grass has meadow patches; explored land tiles have a faint outline
    (drawn into the chunk picture, one path per diagonal).
  - Log piles stand on about every other tile with wood, a little off the
    same spot, instead of in a grid.
  - Round HUD buttons keep a round shadow (as ink inside the Material it
    was cut off square); the first-city hint has a gold button.

- Milestone 16:
  - While a build button is hovered (mouse) or held (finger), the building
    stands see-through on the unit's tile, outlined green when the game
    would take it (the button's own dry-run) and red when not. The screen
    owns one ValueNotifier shared by the panel and the map; each button
    clears exactly what it showed, also when the panel goes away under the
    finger.
  - The combat preview, the clash banner and the pick list show the drawn
    models instead of emoji.
  - A chunk image one zoom step sharper than needed is kept and drawn
    smaller: about a fifth fewer images are made while zooming out.
  - A placement preview for the classic "choose building, then tile" flow
    was tried and dropped: the selection cannot hold a building type and a
    tile at once, so that flow does not reach the map.

- Milestone 17:
  - A walking land unit makes small hops (two per tile) on top of its arc,
    with a puff of dust where it sets off and one where it lands. Ships and
    aircraft glide as before. The move takes the same time; only the dust
    keeps the scene busy 0.45 s longer.
  - Bare mountain tiles get one or two peaks with a lit and a shaded face
    and a crease; above a height of 1.0 they carry snow. Peak heights vary
    per tile (0.75 to 1.3) and a skirt of scree joins the feet into a ridge.
    All of it is recorded into the chunk picture, so it costs nothing per
    frame (chunk record about 3 ms, as before).
  - A dark gradient band sits behind the top bar so the resource row reads
    over bright ground; it lets taps through.
  - A screen vignette was tried and dropped: a full-window gradient added
    5 to 7 ms of raster per frame in the software-GPU benchmark.

- Milestone 18 (two fixes reported from a phone):
  - Attack targets were never marked on the 3D map: it asked whether the
    selected unit implements `CombatCapable`, which no unit does any more
    (the same dead check is in the 2D map, which stays untouched). The
    screen now passes the tiles `CombatRules.canAttack` allows, the same
    list the combat card shows, as `GameMap3D.attackTargets`. A target tile
    gets a red outline on the ground and one white marker with a red
    cross-hair above its tallest model, readable over red units and in
    stacks.
  - A used up quarry, iron pit or field looked like plain grass. The rules
    keep the resource type on the tile with an amount of 0 (and a mine can
    still be built on such stone), so the map now draws an empty pit with a
    marker stake, or a ploughed field, and the tile card says a mine or
    farm can still be built.
  - The city stands on a paved square.

- Milestone 19 (wall plan for the architect):
  - Ringing a city meant walking the architect by hand, one step and one
    wall per round. Now his panel has "Plan walls": a ring at distance 1 to
    3 around the nearest own city, a line drawn with one finger (two
    fingers still move the map), or tiles tapped in order. The map shows
    the plan as pale see-through walls with numbers for the build order;
    water and mountains close the ring by themselves, other buildings are
    marked as in the way, and a tapped ring tile is left open as a gate.
  - A ring leaves out its four corners: units move in four directions only,
    so the ring is still closed, and the 3D walls join across the corners.
    Forest and resource tiles take walls, as the rules allow.
  - The summary says how many walls, about how many rounds (walking
    included), the cost, whether the ring is closed, and how many walls the
    stone in stock pays for.
  - At the start of each of the player's turns the plan sends ordinary
    `MoveUnit` and `BuildWithUnit` commands through the game controller,
    the same commands a player's taps send; it decides them by trying them
    on a copy of the state with the game's own rules. Short of stone the
    architect waits; commanded by hand the plan pauses; Change, Pause and
    Stop sit on his panel. Plans live in the screen (no saved state) and are
    dropped with a new or loaded game.
  - While planning, the map zooms and pans so the plan fits above the sheet;
    the sheet keeps its summary and Start button in view on a phone.

- Milestone 20 (blueprint mode, design `docs/design/build-queue/`, flow B):
  - "Blueprint" on an architect's panel opens the mode in place of the action
    panel: the steps in build order, the brushes (walls with tap, draw, ring
    and gate; dams; the architect's buildings, locked ones too; barracks say
    that a commander builds them), Undo and Done. A step can be moved earlier
    or later, moved on the map or removed; a row can be redrawn. Jobs of the
    city's build plan show dashed and can be taken over. Nothing is built
    until Done (or the end of the round, or another selection).
  - `services/blueprint/`: the model, the pure rules of a turn (walls still go
    through `WallPlanner.planTurn`) and the runner. Short of money the
    architect waits at the step; a step not researched or with a taken tile
    is skipped. The blueprint is the player's own order: it runs in Manual,
    "Stop all" holds it, "Full" leaves it alone. The next round's cost is
    held back from the autopilot's areas (`Savings.first`). The architect
    autopilot leaves these architects, their tiles and their limits alone.
  - "Send to… and build" of an architect is the first step.
  - A lost architect leaves the blueprint waiting ("Needs you"): give it to
    another one, keep it for a new one, or discard it (asks first).
  - Saved with the game (area `blueprint` of `AutoHarvestSave`); the wall
    plans before were not saved at all.
  - No change to `game_core`: the computer players play as before.

## Questions for the coordinator

1. **Same camera position when switching 2D -> 3D.** The 2D map keeps its
   camera in private state (`_GameMapState._mapPosition`); nothing outside can
   read it. To open the 3D map exactly where the 2D view was, I would add one
   optional getter to `GameMapController` in `widgets/game_map.dart`
   (`Position Function()? currentPosition`, set in `initState`), a 3-line
   change outside the allowlist. Without it, the 3D map opens at
   `gameState.cameraPosition` (the last place the game jumped to) and the 2D
   map is put back where the 3D view was when switching back (that direction
   works through the existing `jumpToPosition`). I am going ahead without the
   change until told otherwise. *Resolved without that change, see
   Decisions.*

## Selection bar (phone first)

A selection now stands in one bar instead of a tall card; the attack preview opens on request and closes. See
`docs/unit-controls.md`.
