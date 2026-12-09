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
| 1 | Spike: `main_3d.dart`, tilted terrain, pan / pinch / wheel zoom | `ui-3d-m1` | done, PR open |
| 2 | Picking and selection, highlights | `ui-3d-m2` | in progress |
| 3 | Buildings and units as models | `ui-3d-m3` | planned |
| 4 | Fog, mines, move range, light, water animation, polish | `ui-3d-m4` | planned |
| 5 | Switch in the options menu (tiny diff) | `ui-3d-m5` | planned |

The pull requests are stacked: each milestone branch starts from the previous
one, so a later PR also lists the earlier commits until those are merged.
`ui-3d` follows the newest milestone.

## Measurements

Web release build (`flutter build web -t lib/main_3d.dart`), headless Chromium
with SwiftShader (software GPU, so pessimistic), 1280 x 800, medium map,
requestAnimationFrame intervals while dragging continuously:

| Milestone | Scene | median | p95 | JS heap |
|-----------|-------|--------|-----|---------|
| 1 | pan, default zoom | 16.7 ms | 66.7 ms | 58 MB |
| 1 | pan, fully zoomed out (~150 x 150 tiles) | 16.7 ms | 66.7 ms | 58 MB |

The p95 spikes are frames in which new chunks are built (bounded at ~7 ms of
building plus their rasterisation on the software GPU).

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
   change until told otherwise.
