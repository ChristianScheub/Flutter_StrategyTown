# Models for the realistic map

How 3D models are stored, looked up and replaced. Code: `flutter_app/lib/ui_scene/models/`.
Files: `flutter_app/assets/models/`. Draft sources: `tools/models/`.

## Files

Each model is one `.glb` file in `flutter_app/assets/models/`. One unit is one tile;
the model stands on the tile centre with its origin on the ground.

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
| `era` | 1..5, or `"*"` for every era (the wildcard). |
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

A `null` era means unknown: only wildcard entries match. The first version has
one wildcard entry per kind; era-dependent looks are in the backlog (see `plan.md`).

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
4. Check that `flutter_app/pubspec.yaml` lists `assets/models/` under `flutter: assets:`
   (the files are loaded from the bundle; without the entry `loadScene` fails and the
   caller falls back). Not yet added: the integrator adds it with the scene layer.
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
