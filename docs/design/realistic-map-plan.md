# Realistic map mode: plan

A second way to draw the map. Only the map is replaced: the HUD, the bars and all
popups stay as they are. The current 3D map stays the default.

## Goals

- A richer look for the map: textured terrain with relief, real shadows, fog, soft
  focus, water, models for buildings, trees and rocks.
- The same look on iOS, Android and web.
- Models can be swapped later (for example generated or bought assets) without code
  changes: a model is a file plus a small table entry.

## Engine

`flutter_scene` (built on Flutter GPU). It lists iOS, Android and web (a WebGL2
backend stands in for Impeller on the web). A spike in a web build rendered
terrain, instanced props, shadows, fog, depth of field and ambient occlusion.
Not yet checked on a real iOS or Android device; frame times on phones must be
measured before the mode is offered to players.

Needs: Dart 3.10+, Flutter 3.47.6+, Flutter GPU enabled on iOS (`Info.plist`) and
Android (manifest meta-data), and a build hook (`hook/build.dart`) that cooks
models and textures.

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
