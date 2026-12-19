# Realistic map: status

Plan: [plan.md](plan.md). A second way to draw the map (flutter_scene), switchable
in a running game under **More > Settings > Map** ("Classic" / "Realistic (beta)").
The default is Classic.

## Done

- **Package 0 (foundation)**
  - `lib/ui_scene/map_renderer.dart`: the interface `MapRenderer` (a renderer turns a
    `MapRenderInput` into a widget); `ClassicMapRenderer` wraps the existing map.
  - `lib/ui_scene/map_render_input.dart`: everything a renderer gets (the flat map
    description with its tap callbacks, overlays, layout hints).
  - `lib/ui_scene/map_style.dart`: the setting `MapStyle` and `mapStyleProvider`,
    saved with the other settings; switchable at any time in the game.
  - `lib/ui_scene/realistic/`: `SceneSupport` (starts the engine once),
    `SceneGate` (loading, then the scene, or the classic map with one message if
    the engine cannot start), `SceneMapView` (an empty landscape with the camera
    over the place the game looks at).
  - Build setup: `flutter_scene` and `hooks`, `hook/build.dart`,
    `flutter_scene_generated/` (asset entries), Flutter GPU switched on for Android
    (manifest) and iOS (`Info.plist`); the web needs nothing. The SDK minimum is
    now Dart 3.10.
  - Tests: style setting, gate (loading, success, failure, started once), the More
    window lists the new row.

## How to try it

Start a game, open More, then Settings, then Map. The realistic map shows an empty
green landscape with a note for now; switching back restores the classic map.

## Next

- Terrain and water in chunks (package A), trees and rocks (B), the model table
  and the first draft buildings (C).

## Known gaps

- The camera place carries over a switch only as the place the game looks at, not
  the exact pan and zoom (the controls of the realistic map come with package D).
- Not yet checked on a real iOS or Android device. The build hook has run for the
  web only; the first native build of each platform must be watched.
- Models and textures do not exist yet.
