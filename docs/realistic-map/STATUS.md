# Realistic map: status

Plan: [plan.md](plan.md). A second way to draw the map (flutter_scene), switchable
in a running game under **More > Settings > Map** ("Classic" / "Realistic (beta)").
The default is Classic.

## Done

- **Package 0 (foundation)**: the renderer interface (`MapRenderer`, `MapRenderInput`), the
  setting `MapStyle` (More > Settings > Map, switchable in a running game), the gate
  that falls back to the classic map, `flutter_scene` with its build hook and the
  Flutter GPU switches for Android and iOS.
- **Contracts**: `SceneLayer` / `SceneFrame` (how a part plugs into the map view),
  `TerrainHeight` (one source of ground height), tools in `tools/realistic-map/`,
  rules for helpers in [contracts.md](contracts.md).
- **A: terrain and water** (`lib/ui_scene/terrain/`): chunks of 16x16 tiles built in
  slices (mesh with shared edges, ground texture and normal map baked per chunk by
  `RecipeGroundBaker`, a bounded cache), the real relief in `TerrainHeight`, a
  translucent water plane.
- **B: plants** (`lib/ui_scene/props/`): `VegetationTable` (kinds, densities, models),
  a deterministic `PropPlacer`, `PropsLayer` with instanced models standing on the
  terrain. Draft models are from a CC0 kit (see `assets/models/vegetation/SOURCES.md`).
- **C: models** (`lib/ui_scene/models/`): manifest, `ModelTable` (kind, era wildcard,
  tier), `ModelLibrary`, the report tool, and `ObjectsLayer` (buildings from the table
  with the owner colour, simple placeholders for units, a selection ring, fog of war
  as in the classic map). Three draft models exist: tower, library, city centre
  ([MODELS.md](MODELS.md)). All other building kinds show a grey block for now.

## How to try it

Start a game, open More, then Settings, then Map. The realistic map shows terrain, water,
trees and rocks, and your buildings; the camera is fixed over the place the game looks at
(controls come with the next stage). Switching back restores the classic map.

- **Stage 2: controls like the classic map**
  - **Camera** (`lib/ui_scene/camera/`): pan, pinch and wheel zoom, glide, `flyTo`, the
    `MapCamera` contract, the hand-over with `GameMapController`.
  - **Taps** (`lib/ui_scene/input/`): screen to ground ray, picking units and buildings, the
    classic tap rules, wall-plan drags.
  - **Tile marks** (`overlays/tile_marks_*`): move tiles, attack targets, selected tile, plan frame.
  - **Overlays** (`overlays/`): routes, destinations, explore marks, city zones, defence view,
    founding sites, placement ghost, wall plan, event marks, fog of war on the ground.
  - **Controls** (`controls/`): zoom buttons, world overview, mini map, position label.

## Next (stage 3: all models, water, look)

- Draft models for the other building kinds and units; owner colour check on real models.
- Water with waves, foam and reflections; sky, fog, focus, bloom, colour grading.
- Small animations (flags, smoke, mill sails, boats).

## Known gaps

- Wall-plan frame (`input.frame`) and panel clearance (`input.covered`) are not used by the camera.
- Overlays have no text (plan order numbers, route turn numbers, damage numbers).
- Translucent surfaces blend weaker than their alpha says in this engine; dark overlays need strong alpha.
- Buildings and units: only three draft building models; units are capsules.
- The ground has no roads or dirt around buildings (the tile map holds no buildings), and
  fields come from tiles with food.
- Water has no waves or foam yet; no sky, fog or post effects yet (stage 3).
- The tip card of the first round covers part of the map on small phones (HUD, unchanged).
- Not yet checked on a real iOS or Android device (the CI builds both).
