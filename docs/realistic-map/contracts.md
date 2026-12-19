# Realistic map: contracts for the packages

Read [plan.md](plan.md) first. This page fixes what the packages share, so they can
be built in parallel without touching each other's files.

## Environment (every shell call)

```sh
export GIT_CONFIG_GLOBAL=/tmp/gc_flutter PATH=/opt/fl/flutter/bin:$PATH FLUTTER_ALLOW_ROOT=1 CI=true
```

Run `flutter` commands in `flutter_app/`. Checks: `flutter analyze` (must stay at 72
issues, add none) and `flutter test` (all green; screenshot tests are skipped).
Web build and a screenshot of the realistic map: `tools/realistic-map/build_and_serve.sh`
and `tools/realistic-map/shot.js` (read their headers). A web build takes about two
minutes. Take few and small screenshots.

## Rules

- Comments and UI text in English. No mention of tools or assistants anywhere
  (code, comments, commits, file names). Commits: `git -c user.name="Christian Scheub"
  -c user.email="christian.developer.app@gmail.com" commit ...`. One command per shell
  call, no long `&&` chains. Never run interactive git.
- Do not touch `packages/game_core/lib/src/agents/neural/`,
  `packages/game_core/tool/train_es.dart`, `packages/game_core/tool/saves/*`.
- Do not run `dart format` on existing files. Do not change game rules.
- Work only in your own folder (below) and your own tests. Shared files are edited
  by the integrator only: `lib/ui_scene/scene_layer.dart`,
  `lib/ui_scene/realistic/*`, `lib/ui_scene/map_*`, `pubspec.yaml`, `docs/**`.
  If you need a change there, say so in your report.
- Pure logic (no GPU) goes in plain Dart classes with unit tests; widget tests cannot
  run the 3D engine. Anything that touches `flutter_scene` is checked by the web
  screenshot.
- Never block a frame: heavy work in small pieces per frame or on an isolate.
- Everything swappable: look and content come from tables or files, not from code
  (see plan.md, "Everything swappable").
- Report briefly: done or failed, files changed, the check results (analyze count,
  test count, screenshot path).

## World coordinates

One tile is one unit. Tile `(x, y)` has its centre at world `x = x`, `z = y`; `y` is
up; water level is `0`. The tile map is `TileMap` (`getTileAt(x, y)`,
`TileType.grass/water/mountain/forest`, `resourceType`). The map is unbounded.

## The layer interface (`lib/ui_scene/scene_layer.dart`)

A package delivers a `SceneLayer` (attach / update / dispose). The map view calls
`update(SceneFrame)` every frame with the game, the centre tile and the view radius.
The integrator adds the layer to `defaultSceneLayers()`.

## The height of the ground (`lib/ui_scene/terrain/terrain_height.dart`)

`TerrainHeight.at(map, x, z)` is the one source of ground height. Plants and
buildings stand on it. Package A replaces its body (keeping the signature); until
then it is flat. It must be a pure function of seed and position.

## Packages and folders

| Package | Folder | Delivers |
|---|---|---|
| A terrain and water | `lib/ui_scene/terrain/` | `TerrainLayer`, chunks, ground texture, water |
| B plants | `lib/ui_scene/props/` | `PropsLayer`, placement, vegetation table |
| C models | `lib/ui_scene/models/`, `assets/models/`, `tools/models/` | `ModelTable`, manifest, loader, `ObjectsLayer`, draft models |

Tests mirror the folders under `flutter_app/test/ui_scene/`.

## Model files and the table (package C, used by B and others)

Models are `.glb` files in `flutter_app/assets/models/` (cooked by `hook/build.dart`,
loaded with `loadScene('assets/models/<file>.glb')`). A manifest
`assets/models/manifest.json` has one entry per model: `id`, `file`, `scale`,
`groundOffset`, `yawDegrees`, `ownerMaterial` (name of the material tinted with the
owner colour, or null), `attachments` (named points, for example flag, smoke, door),
`status` (`draft` or `final`). The model table maps `(kind, era, tier)` to a model
id; era `*` is the wildcard (every era) and the lookup falls back from the exact era
to `*`. Plants use the same manifest; their table is `vegetation` in package B.
