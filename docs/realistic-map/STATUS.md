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
- **Idle frame rate** (`realistic/frame_pacer.dart`): while nothing happens (no touch,
  camera at rest, nothing loading) the map renders at 10 frames per second instead of
  every display frame. Touch, drag, zoom, a camera flight or loading terrain, plants
  and models give the full rate back at once (and keep it 1.5 s). Computer-player
  rounds do not count as activity. `?idlefps=N` in the web address changes the rate,
  `?idlefps=0` turns the limit off.
- **Zoom-dependent load**: the sun uses 3 shadow cascades close up, 2 from a camera
  distance of 24 and 1 from 44 (with a 10 % margin, `LookApplier.cascadeCount`); grass,
  flowers and ferns only in the 3 x 3 chunks around the centre once the view is wider than
  50 tiles (`PropsLayer.detailRadiusFor`). The far tree and bush models are now really
  switched in per chunk (`PropsLayer.isFar`; before, the switch was never made). Measuring
  switches in the web address: `?cascades=N`, `?shadowres=N`, `?shadowfilter=name`; with
  `?fps=1` the readout also shows the instanced mesh count and the far chunks.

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

- **Stage 3: models, vegetation, look** (in progress)
  - **Models** (`assets/models/`, made by `tools/models/*.py`, see [MODELS.md](MODELS.md)): draft
    models for 18 building kinds, three housing tiers, and 27 unit kinds (people, mounted
    units and machines, aircraft). All are drafts. Missing: walls (need segment logic), ships
    the internal virtual tower.
  - **Units** use their models from the table when there is one (a capsule otherwise).
  - **Vegetation**: 23 models (spruces, pine, oaks, birches, bushes, grass, reeds, flowers, rocks)
    with alpha-masked leaf cards, several variants per kind.
  - **Look** (`lib/ui_scene/look/`): one preset `LookPreset.day`: sun with cascaded shadows, sky,
    fog tied to the camera distance, AO, bloom, warm grading, vignette, depth of field; water with
    depth colour, waves, shore foam, sky reflection (`assets/water.fmat`).

- **Walls** (`lib/ui_scene/walls/`): stone pieces (straight, half arm, post, end, gate) joined by the
  four neighbours; a wall is not drawn twice by the objects layer.
- **Animations**: windmill sails, propellers and bobbing boats (`objects/animation_*`).

## Next

- Smoke, waving flags, a pulsing lighthouse lamp; palisade walls; diagonal wall joins.
- Tuning of the look on a real GPU (glint, depth of field, deep water colour, AO strength).

## Known gaps

- Wall-plan frame (`input.frame`) and panel clearance (`input.covered`) are not used by the camera.
- Overlays have no text (plan order numbers, route turn numbers, damage numbers).
- Translucent surfaces blend weaker than their alpha says in this engine; dark overlays need strong alpha.
- All models are drafts (see the model report: `dart run tool/model_report.dart`).
- The ground has no roads or dirt around buildings (the tile map holds no buildings), and
  fields come from tiles with food.
- The look was only judged in the web build under software GL (slow): glint, wave motion, depth of
  field and AO strength are unverified; chunks show dark squares while they load.
- A forest tile is about 14k triangles; weak phones may be slow (fewer trees per tile in the vegetation table).
- The tip card of the first round covers part of the map on small phones (HUD, unchanged).
- Not yet checked on a real iOS or Android device (the CI builds both).

Performance work, measurements and rejected ideas: see [PERFORMANCE.md](PERFORMANCE.md).

## Units stay in sight in woods

Plants on a visible unit's tile and on a narrow strip toward the camera shrink (`PropPlacer.coverScale`: gone right on
and in front of the unit (rocks stay at a quarter), a quarter up to 1.9 tiles, about half up to 2.8) and grow back when it leaves, over the time of a step (`PlantClearing`; instance
transforms are changed in place, no group is rebuilt). Units of others count only in sight. The owner ring under a unit
is wider, lighter and has a dark rim. Not covered: ground that rises between camera and unit can still cut the flat
rings.

## Units stay in sight at buildings

A unit on a building's tile (not a wall) is drawn on the tile's front corner, in front of the model (`sight_plan.dart`);
ring, badge, selection, taps and the view's "keep the selection free" go with it. A building on another tile that would
hide a visible unit turns see-through (`BuildingFade`, over the time of a step; it leaves the shared meshes while it is).
An aircraft over a building on
its tile flies above the roof. Opponent things count only in sight. With "reduce motion" nothing glides or fades. A unit on a wall tile does not step
forward; the wall piece there is lowered to a solid parapet (`WallLowering`) and the unit stands on it. Not covered: ships do not step forward, and the classic map is
unchanged.

