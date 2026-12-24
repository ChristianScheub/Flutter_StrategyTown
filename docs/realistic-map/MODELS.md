# Models for the realistic map

How 3D models are stored, looked up and replaced. Code: `flutter_app/lib/ui_scene/models/`.
Files: `flutter_app/assets/models/`. Draft sources: `tools/models/`.

## Files

Each model is one `.glb` file in `flutter_app/assets/models/`. One unit is one tile;
the model stands on the tile centre with its origin on the ground.

## Map marks

Sea mines, ruins and the magic sword are no buildings or units. `MarksLayer` (`lib/ui_scene/models/marks_layer.dart`)
looks them up by the kinds `seaMine`, `ruin` and `magicSword`; a kind without a manifest entry is not drawn.

## Manifest (`assets/models/manifest.json`)

```json
{
  "version": 1,
  "models": [
    {
      "id": "tower",
      "file": "tower.glb",
      "kind": "defensiveTower",
      "era": "*",
      "tier": 1,
      "scale": 1.0,
      "groundOffset": 0,
      "yawDegrees": 0,
      "ownerMaterial": "owner_cloth",
      "attachments": {},
      "status": "draft"
    }
  ]
}
```

| Field | Meaning |
|---|---|
| `id` | Unique id, used by the loader and the report. |
| `file` | glb file name in `assets/models/` (no folders, must end in `.glb`). |
| `kind` | A game_core `BuildingType` or `UnitType` name (or a free string for other objects). |
| `era` | 1..6, or `"*"` for every era (the wildcard). |
| `tier` | Level tier, 1 is the base level. |
| `scale` | Uniform scale, > 0. |
| `groundOffset` | Shift up in world units, after scaling. |
| `yawDegrees` | Rotation around the up axis. |
| `ownerMaterial` | Name of the material tinted with the owner colour, or `null`. |
| `attachments` | Named points in model units, `[x, y, z]` (for example `flag`, `smoke`, `door`). |
| `status` | `"draft"` (made from scripts) or `"final"` (art). |

`ModelManifest.parse` checks every field and throws `ModelManifestException` with
the path of the bad field. Ids, and the triple kind/era/tier, must be unique.

## Lookup

`ModelTable.lookup(kind, era: era, tier: tier)` returns the entry for the request:

1. exact era at `tier`;
2. wildcard (`"*"`) at `tier`;
3. steps 1 and 2 for each lower tier, nearest first, down to tier 1;
4. `null`: the caller uses its own fallback look.

A `null` era means unknown: only wildcard entries match.

## Eras

A building (walls included) is drawn in the era of its owner, but not before the era in which it can be built: the same rule
as the classic map (`BuildingEras.styleOf`, `lib/ui3d/render/building_eras.dart`). The wildcard model is the look of era II
(middle ages) and the fallback: a kind without a model for an era shows it, and so does an era model that cannot be loaded.
Models of one era are not preloaded. Units have no eras.

The base model is the look of era II, except where the base model belongs to another era: the market's stalls are its
era III (it opens then), the library, university and great library's classical fronts are III, the amphitheatre is I, and the
airfield, flak tower and missile silo are V. Buildings that only exist in era VI have their base model alone.
Only eras in which a building can be built have a model. Ids are `<base id>_e<era>`, all on the town atlas (no new
textures). The wall gate is never drawn.

| Script (manifest fragment) | Buildings |
|---|---|
| `build_eras.py` (`manifest_eras.json`) | city centre, housing (three tiers), farm, barracks, walls; also the shared parts |
| `build_eras_economy.py` (`manifest_eras_economy.json`) | mine, lumber camp, warehouse, sawmill, mill, masons' lodge, granary, market |
| `build_eras_civic.py` (`manifest_eras_civic.json`) | defensive tower, library, university, great library, arena, fortress, harbour, lighthouse, dam, airfield, flak tower, missile silo |

## Loading

`SceneModelLibrary(manifest).instantiate(id)` loads a glb once (through
`loadScene`), and returns a `clone()` of it inside a parent node that carries the
scale, yaw and ground offset. It returns `null` for an unknown id or a file that
fails to load, and does not throw; the caller falls back. `FakeModelLibrary` is the
test double (no engine).

`ModelManifestAsset.load()` reads the manifest from the asset bundle. It is an
extension in its own file, so that the parser stays plain Dart.

## Adding or swapping a model

1. Make the glb (by hand, or from `tools/models/build_core.py` and `modelkit.py` for drafts).
   Keep one unit = one tile, and name the owner colour material `owner_cloth`
   if the model has an owner colour.
2. Copy the file to `flutter_app/assets/models/`.
3. Add or change the entry in `manifest.json`. To swap a draft for final art, keep
   the `id` and the `kind`, and change `file` and `status`.
4. Nothing to register in `pubspec.yaml`: it lists only `assets/models/manifest.json`. The glb files
   are cooked by the build hook (`flutter_app/hook/build.dart`, `buildScenes`) into
   `flutter_scene_generated/` and loaded by their source path (`assets/models/<file>`) through `loadScene`.
   A glb that is not in the manifest is never loaded; a manifest entry whose file is missing fails the test
   "every file named in the manifest exists on disk".
5. Run the report and the tests (below).

## Report

From `flutter_app/`:

```sh
dart run tool/model_report.dart
```

It lists every `BuildingType` and `UnitType` with the model id the table gives
(wildcard era), its status and file, and the kinds with no model (`MISSING`). It
also counts drafts and finals, and names manifest entries no kind uses. An optional
argument gives another manifest path. It exits with 1 only if the manifest cannot
be read or parsed.

## Tests

```sh
flutter test test/ui_scene/models
```

The tests cover manifest parsing (good and bad input), the lookup order, the fake
library, the loader with an injected loader, and that every file named in the real
manifest exists.

## Far versions of trees and bushes

Trees and bushes have a second, lighter model `<name>_far.glb` (about a quarter of the triangles, made by the same generator with `lod=True`, see `tools/models/build_vegetation.py`). It has the same parts as the near model and 4 px stand-in textures: `PropsLayer` draws it with the materials of the near model. A chunk uses the far models when its distance to the camera is over 40 world units (`PropsLayer.farDistance`, with 12 % hysteresis). At the closest zoom this lies beyond the view, so nothing seen there changes; further out all chunks switch. The far models also cast the shadows, which saves most of the shadow cost.

To add a far version for a new model: build it with `lod=True`, add its file name to `PropVariant.farModels`; the test checks that it has the same parts and under 45 % of the triangles.

A third level `<name>_far2.glb` (`lod=2` in the generator: 200 to 300 triangles, about half the leaf area of the far model) is only drawn into the shadow cascades: the plants of far chunks (over 40 world units from the camera) throw their shadow with it, so the cascade tiles that are drawn again while the camera moves (and the farthest cascade has the most plants) cost fewer triangles. The colour pass never draws it (its crowns are thinner than the far model's). A new model in `farModels` needs both files; the test checks the same parts, under a quarter of the triangles of the near model and under half those of the far model.

## How the draft models are made

All 60 manifest entries in `assets/models/` (buildings, walls, units) are drafts made from scripts in `tools/models/`:
no hand modelling, no downloaded art. The same scripts rebuild every file (fixed random seeds, so the same
`bpy` version gives the same files).

**Tools.** Blender as a Python package (`pip install bpy numpy pillow`), run as `python3 <script>.py -- <out dir>`.

**The kit (`modelkit.py`).** Procedural textures (noise and fractal noise, stone, timber, roofs, wood, cobble;
a colour map and a normal map from a height field), the material helper `mat()`, a small `Mesh` class
with box, roof, cylinder, door, window and flag helpers, and `export(ob, name)`, which writes
`<out>/<name>.glb` (glTF binary, y up, modifiers applied, textures as JPEG quality 90). The shared textures are 512 px
(`R` in the kit, `MODEL_TEX=1024` for a one-off bigger set): a texture covers one world unit, at the closest zoom a tile is about 280
device pixels wide, so 512 texels give about 1.8 per pixel; 1024 px cost 5 MB of graphics memory each and a lot of loading time (the
engine inflates them and builds the mip chain in Dart on the main thread). To bring glb files made with bigger textures down,
without Blender: `python3 tools/models/shrink_textures.py flutter_app/assets/models/*.glb` (Pillow only; it changes nothing that
is small enough already).

**One script per family** (each imports the kit and exports one glb per model):

| Script | Models |
|---|---|
| `build_core.py` | tower, library, city centre |
| `build_economy.py` | farm, mine, lumber camp, sawmill, mill, warehouse, granary, market |
| `build_military.py` | barracks, fortress, flak tower, masons' lodge, university, great library, arena |
| `build_misc.py` | housing tiers 1-3, harbour, lighthouse, dam, airfield |
| `build_walls.py` | wall straight, arm, post, gate, end cap |
| `build_eras*.py` | the other eras of the town buildings and walls (see "Eras") |
| `build_people.py` (kit `landkit.py`) | settler, farmer, lumberjack, miner, architect, commander, soldier troop, archer, mercenary, musketeer |
| `build_heavy.py` (kit `landkit.py`) | knight, rider, dragoon, ram, cannon, tank |
| `build_ships.py` (kit `navykit.py`) | fishing boat, scout boat, galleon, warship, cruiser, flak cruiser, minelayer, minesweeper |
| `build_navy.py` | aircraft carrier, destroyer, galley, submarine, nuclear submarine, missile submarine, unmanned submarine, sea drone |
| `build_air.py` (kit `airkit.py`) | scout plane, fighter, bomber, transport plane, patrol bomber, paratrooper |
| `build_rotor.py` (kit `airkit.py`) | attack (AH-64), transport (CH-47) and ASW (SH-60) helicopter |
| `build_missiles.py` (kit `airkit.py`) | V2, cruise missile, ballistic missile, ICBM, nuclear warhead |
| `build_jets.py` (kit `airkit.py`) | jet, strike and stealth fighter, jet, stealth and heavy bomber, AWACS |
| `build_drones.py` (kit `airkit.py`) | combat drone, recon drone, drone swarm, airship |
| `build_land.py` (kit `landkit.py`) | 24 land units: light, heavy and main battle tank, tank destroyer, self-propelled gun, mobile flak, rocket and SAM launcher, mobile radar, armoured car, mechanised and motorised infantry, howitzer, anti-tank and gas artillery, spy, pikeman, legionary, special forces, partisan, machine-gun team, marines, war elephant, catapult |
| `build_vegetation.py` | trees, bushes, grass, reed, ferns, flowers, rocks (own folder, see "Far versions") |
| `build_strategic.py` | Manhattan project, space centre, missile silo, data centre, laser defence, missile defence |
| `build_marks.py` | ruin, magic sword, sea mine (map marks, drawn by `MarksLayer`) |

The strategic buildings and map marks share `stratkit.py`: one atlas of 16 muted materials (512 px colour, 256 px normal
map) for every surface, so a model has at most two materials (atlas and `owner_cloth`).

**The town buildings (`townkit.py`).** The buildings of `build_core.py`, `build_economy.py`, `build_military.py`,
`build_misc.py` and `build_walls.py` share one atlas (`town_atlas`: 16 muted materials, 512 px colour, 256 px normal).
The scripts name a material per part (`roof_red`, `timber`, ...); on export `townkit.py` turns the name into an atlas cell
and a vertex colour tint (`SURFACES`), cuts large faces into pieces of one texture period, and bakes ambient occlusion and
ground dirt into the vertex colours. A new material name needs a line in `SURFACES`. Only the city centre, the tower, the
barracks, the fortress, the flak tower, the wall gate and the airfield carry an owner colour (a small pennant, banner or
windsock); the other buildings have `"ownerMaterial": null`, the territory borders show whose they are.

**Conventions every model follows**

- One unit is one map tile. A person is about 0.28 units tall, centred on the origin, standing on y = 0,
  facing +z (the glTF forward). Buildings stay within 0.9 x 0.9 units.
- The scripts of the newer kit (`landkit.py`) model in metres in Blender's frame (Z up, forward -Y); the exporter
  turns it into glTF's y up.
- The owner colour lives in **one material named `owner_cloth`** (an armband, a pennant, a saddle cloth,
  a sail, a roof flag). The objects layer tints exactly that material per player (`ownerMaterial` in the manifest).
- Parts are built with rods, ellipsoids, boxes and lofts (`Model` in `landkit.py`, mesh helpers in `modelkit.py`);
  one mesh per model.

**Aircraft of the newer kit (`airkit.py`).** Real proportions modelled in metres, smooth shading with hard edges at 35 degrees,
one `airframe` material with a small shared wear atlas (512 px colour, 256 px normal) tinted per part by vertex colours, ambient
occlusion, dirt and exhaust soot baked into the same vertex colours, and the owner colour only as a narrow band.
`preview_air.py` renders a review sheet (game angle, three views, about 100 px).

**The realistic style (the later navy, `navykit.py`).** The eight ships of `build_navy.py` share one 512 px colour atlas
(deck markings, plating, wear), two materials per model (`navy_atlas`, `owner_cloth` for a small pennant), ambient occlusion
and waterline grime baked into vertex colours, and smooth shading with hard edges above 35 degrees. `preview_navy.py` renders
them on dark water from the game's camera angle. GLB sizes after sharing: 59 - 397 KB.
The people, horsemen and older machines of `build_people.py` and `build_heavy.py` use the same kit and atlas: workers are
one figure with the tool and things of the trade, foot fighters groups of three; horsemen have the scale of the people.

**Land units of the newer kit (`landkit.py`).** Parts are modelled in metres from real dimensions, smooth shaded with hard
edges, textured from one 512 px atlas of muted materials that all 24 models share (one texture file), with ambient occlusion
and ground dust baked into the vertex colours. The owner colour is only a pennant, a narrow band or an armband. Each model has
two materials (atlas and `owner_cloth`). Vehicles have 2,300 to 6,000 triangles, groups of soldiers 2,200 to 4,600: more than
the table under "Size" allows for the older style (accepted in the art review for this look). The geometry of one model takes
80 to 600 kB of graphics memory, about 8 MB if all 24 are on the map at once.

**Look at a result:** `python3 preview.py -- model.glb sheet.png` renders four views.

**From the script to the game**

1. `python3 build_<family>.py -- /tmp/out`, then copy the `.glb` files to `flutter_app/assets/models/`
   (the `tex/` folder is only a by-product).
2. The entries live in `tools/models/manifest_<family>.json` (a list, same fields as the manifest).
   `python3 tools/models/merge_manifest.py` (from the repository root) merges all fragments into
   `assets/models/manifest.json` and stops if a file is missing.
3. `cd flutter_app && dart run tool/model_report.dart` and `flutter test test/ui_scene/models`.

**Commands** (run from `tools/models/`, the scripts import `modelkit` from there; every script takes its
output folder after a `--`):

```sh
# one family: the glb files and a tex/ folder with the textures land in /tmp/models
python3 build_people.py -- /tmp/models        # settler ... musketeer
python3 build_heavy.py -- /tmp/models         # knight, rider, dragoon, ram, cannon, tank
python3 build_ships.py -- /tmp/models
python3 build_air.py -- /tmp/models
python3 build_core.py -- /tmp/models          # also build_economy, build_military, build_misc, build_walls
python3 build_vegetation.py -- /tmp/vegetation [name prefix ...]   # glb files belong in assets/models/vegetation/

# the same with a Blender program instead of the bpy package (the `--` is what the scripts look for)
blender --background --python build_people.py -- /tmp/models

# look at one result (four views)
python3 preview.py -- /tmp/models/settler.glb /tmp/settler.png

# into the game (from the repository root)
cp /tmp/models/settler.glb flutter_app/assets/models/
python3 tools/models/merge_manifest.py
cd flutter_app && dart run tool/model_report.dart && flutter test test/ui_scene/models
```

A script builds every model of its family; copy only the files you changed. The `bpy` package exists for
one Python version per release, so use the Python version its wheel names (`pip install bpy` says if it does
not fit). Run end to end with `bpy` 5.3.1 on Python 3.13: `build_land.py`, `preview.py`, the copy,
`merge_manifest.py`, `share_textures.py`, the model report and the tests (the other family scripts were not
all rebuilt). With this version a rebuild is not byte identical (the triangle order, and for some older
scripts also vertex data, differ between runs), so compare pictures, not files.

## Budget for building models

For the sets of up to 180 building models per era. A weak phone is the measure: one vertex costs 72 bytes of graphics
memory (the engine's fixed layout), and the model library keeps every model it has loaded.
`test/ui_scene/models/model_budget_test.dart` checks the hard limits.

| Per model | Aim | Hard limit |
|---|---|---|
| Ordinary building: triangles / vertices | 1,500 / 3,000 (about 220 KB) | 3,500 / 7,000 |
| Landmark (city centre, fortress, wonders; at most 12 per era): triangles / vertices | 4,000 / 8,000 | 6,000 / 12,500 (900 KB) |
| Wall piece: triangles / vertices | 900 / 1,800 | 1,800 / 3,600 |
| Materials (one draw call each, again in every shadow cascade) | 1 atlas | 2 (atlas + `owner_cloth`) |
| Textures inside the model | none | none |
| Source `.glb` / cooked `.fsceneb` | 100 KB | 250 KB (landmark 600 KB) |

| Per era set | Limit |
|---|---|
| Shared atlases (colour 512 px + normal 256 px = 1.7 MB of graphics memory per pair) | 2 pairs, 3.5 MB |
| Average vertices per building | 3,600 aim, 5,000 hard: 180 models are then 47 to 65 MB |

Share atlases between eras where the material is the same (stone, timber). Build no 1024 px textures. Vertices are
what costs: keep flat shading and UV seams (which split vertices) to the edges that need them, and bake ambient
occlusion and dirt into vertex colours instead of adding geometry or textures. Models with an era in the manifest are
not preloaded; the map loads them when it first shows them.

## Adding a new unit

A new unit gets its model the same way as the existing ones. In order:

1. **Game side (not part of the scene work).** Add the value to `UnitType`
   (`packages/game_core/lib/src/models/units/unit.dart`) and the game rules for it. The scene never decides
   anything about a unit: `UnitView.kind` is `UnitType.name`, so the manifest `kind` must be exactly that
   name (camel case, for example `soldierTroop`). The `id` and the file name are snake case
   (`soldier_troop`, `soldier_troop.glb`). `UnitView.isAir` and `isNaval` come from the unit
   (`Unit.isAir`, `Unit.isNaval`) and decide where the model stands (below).
2. **Modelling script.** Add a builder function for the unit to the family it belongs to and add it to that
   file's list at the end (`MODELS` in `build_land.py`, `build_people.py` and `build_heavy.py`; `build_ships.py` and
   `build_air.py` list their builders in a dictionary at the end). Copy a neighbour: people use `figure(M, ...)` of `build_land.py`, and `gear(M, z0)` adds what makes the unit recognisable
   (hat, weapon, tool) with `M.rod`, `M.ball`, `M.box`, `M.loft`. A new family (for example mounted or space units) is a new
   `build_<family>.py` that does `from modelkit import *`, builds its models and calls `export`. Use the
   `owner_cloth` material for whatever carries the player colour (the tile `'owner'` in `landkit.py`).
3. **Size.** Stay with what exists, as measured from the current files:

   | Group | Triangles per model |
   |---|---|
   | people (one worker or a group of three, a person is 0.285 units tall) | 1,550 - 4,300 |
   | mounted, ram, cannon, tank | 3,300 - 5,050 |
   | ships (`build_ships.py`) | 1,670 - 5,170 (flak cruiser) |
   | later navy (realistic style) | 730 - 3,130; the carrier 4,564 (accepted) |
   | aircraft (`build_air.py`) | 2,700 - 5,760 (bomber, 5 meshes) |
   | paratrooper | 2,700 |

   Why it matters: a map shows dozens of units, and every part is a draw call that is repeated in the
   depth pass and in the shadow cascades (units are dynamic shadow casters; the ground, plants and buildings
   are cached). Units without moving parts are merged into shared instanced
   meshes (one per geometry and material), so a new still unit costs little; units with moving parts are
   their own nodes. Keep a new unit at or below the group's upper bound, use few materials and small
   textures (256 px or less for cloth), and test it zoomed out and zoomed in.
4. **Build, look, copy.** Run the script, look at it with `preview.py`, copy the glb to
   `flutter_app/assets/models/`, then run `python3 tools/models/share_textures.py` (standard library only). It takes the
   images out of the new file, adds the ones that are new to `assets/models/textures/` (one small file per distinct image;
   all models that use the same stone texture share one file) and writes the index into the manifest. Run it before
   committing: a model that still carries its images works, but it is loaded and uploaded a second time.
   The normal maps are kept at 256 px (the colour maps at 512): a bump pattern is soft at the closest zoom and a 512 px one costs 1.3 MB of
   graphics memory for nothing seen (the picture differs by 0.3 of 255). After a new model has been shared, run
   `python3 tools/models/shrink_textures.py flutter_app/assets/models/textures/normal_*.glb --max 256` (it leaves the small ones alone).
5. **Manifest.** Add the entry to `tools/models/manifest_<family>.json` (`id`, `file`, `kind` = `UnitType.name`,
   `era` `"*"`, `tier` 1, `scale` 1.0, `groundOffset` 0, `yawDegrees` 0, `ownerMaterial` `"owner_cloth"`,
   `status` `"draft"`) and run `python3 tools/models/merge_manifest.py`.
6. **Moving parts (only if it has any).** Rotors and sails: name the parts `propeller`, `propeller_2` ...
   `propeller_4`, or `sails` (the sails lie in the local xy plane), and add the model id to `_propellerModels`
   or `_sailModels` in `models/objects/animation_plan.dart`. Boats that bob on the water: add the id to
   `_boatModels`. Such a unit is drawn as its own node and counts as "moving", which keeps the map at the idle frame
   rate (10) instead of the still-picture rate; add one only if the motion is worth it. Update
   `animation_plan_test.dart`.
7. **Where it stands.** Naval units are lifted to the water level if the ground is lower; air units are lifted
   by 0.1 (with a model) or 0.8 (placeholder block) above the ground and get no team ring.
8. **Check.** `dart run tool/model_report.dart` must list `unit <kind> <id> draft <file>` and no `MISSING` for
   the new kind (`virtualTower` is missing on purpose: it is only used in tower combat calculations and
   is never shown). Run `flutter test test/ui_scene/models`, then open the realistic map and look at the unit
   at two zoom levels, owned and enemy (the tint) and dimmed (out of sight).

Replacing a draft with final art keeps the `id` and the `kind`; change `file` and set `status` to `"final"`.
A unit without a manifest entry is drawn as a coloured capsule in its owner's colour (the placeholder of
the objects layer; a building without a model is a grey block) until it has a model, so the game never
breaks for a missing asset.
