# Realistic map: performance work handover

The entry point for the performance work on the realistic map. The history, the numbers and the rejected ideas are in
[PERFORMANCE.md](PERFORMANCE.md), the feature state in [STATUS.md](STATUS.md), how models are made in
[MODELS.md](MODELS.md). Keep this file current when a round of work ends.

## Quality levels (2026-12-23)

The map has three levels (High = the look as before) with automatic choice and a fallback to the classic map, see
"Quality levels for weaker devices" in [PERFORMANCE.md](PERFORMANCE.md). Keep in mind when adding something costly:
give `QualityProfile` a knob for it. Open: measure on real weak phones and tune the limits of `DeviceHints` and
`FrameGovernor`; models per era are not preloaded but also never freed (needed before 180 buildings per era are in).

## Goal

Keep improving the speed of the realistic map (and the engine around it) **without a visible loss of
resolution or detail**; small losses that are hardly noticed are fine, visible ones are not. Measure first, then build,
then measure again. The owner's targets:

- at least 60 % less graphics-card and main-thread load, and no stutter or hang while zooming and panning (also on phones:
  a recording showed the map going empty after a long zoom session, the browser had taken the graphics context away);
- the map completely rendered (buildings, units, everything) at most 2 s after the game is opened on the Mac, using caching
  and loading in the background while the game is being set up;
- going on with general savings after the targets are met: the less CPU and GPU the better.

## State (2026-12-21)

The work is measured on a MacBook (M1, headed Chrome, release web build, round 81 save of seed 7 with 3 opponents).
What a phone recording of the owner showed (black squares at the far edge, a blurry ground, stutter while zooming and
in the end an empty map for seconds) led to a round about graphics memory and the start of the map. Merged since the
first changes (details and numbers in the "Accepted" table of [PERFORMANCE.md](PERFORMANCE.md)):

- **Ground** (306): mesh detail by distance, textures by distance (1024 px within 20 tiles, 256 px beyond), 170 chunks.
- **Models** (307, 308): 512 px model textures, one small texture file per distinct image (`assets/models/textures/`,
  `tools/models/share_textures.py`), `SceneWarmUp` (started from `main()` when the realistic style is chosen) loads the
  models in the background during the menus.
- **Start** (308): the objects layer starts 12 models per frame, the plants layer and the ground use a startup budget, the
  ground bakes in rounds (128 px, then 256 px, then 1024 px) and the baker keeps noise lattice values between pixels.
- **Memory** (310, 311): shadow maps of 1024 px per cascade (-204 MB), the pooled render targets are given back after a
  change of the render resolution.
- **Moving camera** (311): 75 % of the pixel ratio while the camera moves, sharp ground
  bakes only while the view is still.
- **Lit shaders without the features we never use** (318): the still frame 60 -> 34 ms, pan and zoom about 40 % faster, the same picture. The build
  setting lives in `flutter_app/pubspec.yaml` (`hooks: user_defines`); the engine's package carries a performance guide in
  `skills/flutter_scene-performance` that is worth reading before the next idea.
- **Render target release** (316): the pooled targets go back after 2.5 s of rest, not in the middle of a gesture; fewer stalls.
- **Ground bake** (315): 350 -> 255 ms per 1024 px chunk, normal map of a sharp texture at a quarter of the pixels (-53 MB).
- **Idle** (305, 347, 726): 10 frames per second when nothing is touched, 3 when also nothing on the screen moves by itself. A timer in `scene_map_view.dart` asks for each
  frame while the rate is limited (the engine's own limit cannot sleep when frames come more than 25 ms apart). At rest the cost is the 10 renders
  a second (about 27 ms of main thread each); the frames in between are gone.
- **Measuring tools** (309, 312): see "Tools" below.

Numbers (M1, window 2560 x 1326, default zoom unless said otherwise):

| What | Before | Now |
|------|--------|-----|
| Scene complete after Continue (7 s of menu before) | 17-25 s | about 1 s (buildings, units, plants, a ground texture everywhere; the sharp ground near the camera follows in 3-9 s) |
| The same with 1 s of menu (nothing warmed up) | 17-25 s | about 2.5 s |
| Texture memory | 1320 MB | 502 MB (shared textures 786, shadow maps -204, ground normal maps -53, model normal maps -32) |
| Circle pan, ms per frame | 69 | 28 (43 before the lit shader change) |
| Still map, ms per frame (2560 x 1326, ratio 2) | 91-100 | 34 |
| Zoom, ms per frame | about 70 | 21 |
| Frame time by pixel ratio 2 / 1.5 / 1.25 / 1 | | 60 / 52 / 40 / 31 ms before the lit shader change (the table was measured then; the AO part, 31 / 19.5 / 10 ms, is now 4 ms at ratio 2) |

The frame time on the M1 follows the pixels rendered, not the triangles (far tree models from 20 tiles on cut the triangles by
a third and changed nothing). The engine rebuilds everything after a lost WebGL context within about half a second when the
context returns (`tools/realistic-map/measure/contextloss.js`).

## Tools (`tools/realistic-map/measure`)

- `measure.js`: frame times per phase (`--phases idle,pan,zoom,travel`), `--zoomin N`, `--probe 1` (draws, triangles and
  graphics memory estimated from the GL calls), `--gc 1`, `--raf 1` (time between animation frames), `--mode trace|profile`.
- `startup.js`: from the click on Continue until the scene stands: layer ready times, readouts, pictures at chosen times
  (`--at`), a CPU profile of the first seconds (`--profile 1`), `--menu N` seconds of menu before Continue (1 = cold).
- `contextloss.js`: takes the scene's WebGL context away and gives it back.
- `analyze_profile.js`, `analyze_trace.js`, `glprobe_report.js`, `pngdiff.py` (picture difference): see PERFORMANCE.md.
- `measure.js --rafstack 1` records who calls `requestAnimationFrame` (`<label>-<phase>.rafstack.json`); `rafstack_report.js <file> <main.dart.js.map>`
  prints the callers with Dart names. It showed which ticker kept the page at 30 frames a second at rest.
- `profile_windows.js <profile> <main.dart.js.map> [minMs]` lists the stretches where the main thread was busy without a break (long frames) and
  what ran in them (build the app with `--source-maps` to read the names). Read the shadow pass of a probe frame by frame from the
  `.glprobe.json` (`frames[].passes[0]`: a viewport of 1024 x 1024 is one cascade tile drawn again).
- The save for the scene is a round 81 save; put it anywhere and pass `--save`. Use the address switches (`?fps=1`,
  `?pixelratio=N`, `?movescale=N`, `?shadowres=N`, `?fx=...`) to compare two variants; repeat each twice.

## How to continue

1. Read the "Ideas queue" and the "Rejected" table of PERFORMANCE.md first.
2. One idea at a time: own branch from `origin/main`, measure before and after with the tools above (same scene, same view,
   two runs), compare pictures with `pngdiff.py` (a mean difference under about 2 of 255 and a fraction of a percent of clearly
   different pixels is noise), then a small PR with an accepted or rejected row in PERFORMANCE.md.
3. Keep the machine quiet while measuring (another Chrome, indexing or a build skews every number; the start profile shows
   the machine load before the run).

## Lighting features as flags

`flutter_app/pubspec.yaml` compiles ten lighting features of the engine out of the lit shaders (irradiance field, area lights,
environment blending, parallax reflection, point and spot shadows, PCSS and variance shadows, shadow transmission, advanced occlusion).
They are flags, all `false`: the realistic map does not use them and the shader without them is about half as expensive on a phone
(PERFORMANCE.md, row 318). To bring one back when phone graphics cards allow it, set its key to `true` in both blocks (`flutter_scene`
and the mirror under `flutter_city_frontend`), run a clean build, and drop its pattern from `test/ui_scene/lighting_features_test.dart`.

## Where the owner's targets stand (closing note, 2026-12-21)

The autonomous round of work ended here (the two-hourly loop was stopped by the owner); everything below is measured on the M1 in
headed Chrome with the round 81 save. Numbers and the rejected experiments are in [PERFORMANCE.md](PERFORMANCE.md).

| Target | Status |
|--------|--------|
| At least 60 % less graphics-card and main-thread work per frame | Reached per frame: still map 91-100 -> 34 ms, circle pan 69 -> 28, zoom about 70 -> 21, graphics memory 1320 -> 502 MB. **Not reached as load at rest:** the idle map costs about 57 % of a core (renderer 30 %, graphics process 27 %) before and after, because the cost is the 10 renders a second (about 27 ms of main thread each), not the frames in between (347). |
| No stutter or hang while zooming and panning | Better, not gone: a travel over new ground still shows slow frames because the static shadow tiles are drawn again in about 70 % of the frames (3-8 million triangles, almost all plants), and the first gesture after a rest waits about 300 ms for the graphics card. |
| Map completely rendered at most 2 s after opening | About 1 s after Continue with the usual 7 s of menu, about 2.5 s with 1 s of menu; the sharp (1024 px) ground near the camera follows after 3-9 s. |

Reading the numbers: a profile of the first 9 s of a cold start is 99 % busy main thread: the ground bake 3.4 s, decoding the leaf card PNGs in Dart
about 1 s, the mip chains of the model textures 0.6 s. With the menu time these run before Continue.

## Open ideas

Ordered by what I would do first (gain for the owner's targets against effort); the entries below the list say more.

1. **Cheaper renders at rest.** The idle map is 10 renders a second at about 27 ms of main thread. A cheaper render is the only way to lower
   the CPU at rest without a visible loss: cull and pack the instance data less often when neither the camera nor anything in a layer
   changed (the engine does it every render: `RenderItem.cullVisibleInstances`, `packInstanceDataBatches`, `Node.scenePrePass` are the
   top Dart entries of an idle profile), and skip the sun's shadow pass for frames where only waves move. Lowering the rest rate to 5
   would halve the load but makes waves and sails visibly choppy (the owner asked for 10).
2. **Shadow models for the near plants** (travel). A model made for shadows with the density of the far model but fewer triangles; the
   third level `*_far2.glb` made for far chunks (339) is too thin for near ones (forest shadows 1.3-1.7 of 255 darker). Needs the generator
   (`tools/models/build_vegetation.py`, Blender through bpy). Expected: the slow frames of a travel (14-24 per run) mostly gone.
3. **Start.** Ground bake 255 ms per 1024 px chunk (nine value noises per pixel) and the Dart PNG inflate of the leaf cards. A decode
   through the browser (not available for the engine's textures, they are read back in Dart) or fewer, smaller leaf cards would
   shorten the cold start by 1-1.5 s.
4. Small: a fixed shadow cascade count or longer hold of the atlas shapes (a change of the count costs 100-200 ms while zooming); the first
   gesture stall (300 ms) by keeping the low-ratio render targets (costs memory, bad for phones); a hint when the browser takes the
   graphics context away (the map rebuilds itself within half a second when it returns).
5. Not worth it (measured): more texture shrinking (row in PERFORMANCE.md), a shorter or stepped shadow reach, a third tree level as a
   colour model, render cap 2.0, cascade count or shadow map size as levers.

Known, not mine: two runs of the same build with the engine's own frame limit off can start with different cameras (a start-up
variance of the camera flight; a pixel comparison of such runs shows 6 of 255); compare only runs that start on the same view.

- A still faster ground bake: 255 ms of main thread per 1024 px chunk (after 315) is still the biggest single cost while
  travelling over new ground; what is left is the nine value noises per pixel (`tools/realistic-map/measure/ground_bench.dart`
  times the baker alone). Fewer noises or a repeating baked noise tile would change the picture.
- Ground texture upload: the engine reads the pixels of an image back and builds the mip chain in Dart (about 100 ms per
  chunk on the web). Uploading a browser image source would avoid that but the engine does not refill such textures after a
  lost context, so the ground would stay blank until it is baked again.
- While the camera moves the engine draws the static shadow tiles again in most frames (a travel: 71 %, 3-4 million triangles each, up to 8 with
  the third model level of the far plants, 13 before it); `fx=noshadow` takes the travel from 28 to 37 fps and the slow frames from 14-24 to 2. The plants are
  almost all of those triangles (`fx=noprops`: 0.6 million). Cheaper shadow casters for the near chunks too would help, but a third level at all distances
  makes the shadows of the forests visibly denser (mean difference 1.3-1.7 of 255 at the default and the closest zoom), so it needs
  models made for shadows (same density as the far model with fewer triangles).
- Trees are bound by fill, not by triangles: the cost is the area of the alpha-tested leaf cards (`stats.json` of the generator has a `leaf`
  column). A third model level with a third of the leaf area made the far crowns look thin (rejected, see PERFORMANCE.md); only models that keep the
  density of the crown but have fewer overlapping cards, or a cheaper way to shade leaf fragments, would help.
- The first gesture after a rest still pays about 300 ms of waiting for the graphics card (the low-ratio set of render targets is made
  then); a change of the shadow cascade count while zooming costs 100-200 ms each. Instance culling cost, further render target and shadow savings for phones, the shader link at
  the first draw (0.2-0.4 s).

## Pitfalls

- Anything that changes the render size or the cascade shapes makes the engine pool another set of render targets; call
  `releaseTransientRenderTargets()` afterwards.
- A hidden or throttled browser tab measures nothing useful; the measuring tools start their own window.
- Measured frame intervals of the page (`--raf 1`) come in two groups when the card is behind; use them to compare builds only.
- `Texture2D.fromPixels` builds mip chains in Dart on the main thread; ground textures go through `fromImage` for that reason.
- Dark squares in a zoomed-out view can be unexplored (fogged) land, not missing chunks (`?fps=1` shows `ground N tex M`).

## Working rules

- Code, comments, UI texts, commits, PR texts and docs in English; talk to the owner in German.
- No mention of tools or assistants in commits, code, comments, PR texts or docs; no co-author or
  "generated with" lines. Commits use the owner's git identity
  (`git -c user.name="Christian Scheub" -c user.email="christian.developer.app@gmail.com" commit`, also for merges).
- Stay in `flutter_app/lib/ui_scene/**`, `tools/models`, `docs/realistic-map`. Another line of work owns
  scenario/borders/start screens/game state/`tile_map`/`world_*`/`europe_*`/`game_*_screen`/`hud_nav`/
  save-load/recording/`iso_camera`/mini maps/`test/support`/workflows/`pubspec.yaml`: do not touch them (one exception with the owner's OK: the `hooks: user_defines` block of the lighting features, 318).
- No game-rule changes, no change to the order of `GameRng` draws. Do not touch
  `packages/game_core/lib/src/agents/neural/`, `packages/game_core/tool/train_es.dart`,
  `packages/game_core/tool/saves/*` (network weights). No retraining. No `dart format` on existing files.
- Each change: own branch from `origin/main`, small PR, tests where possible (no GPU in unit tests;
  `Scene()` throws), `flutter analyze` must not add issues (baseline 77, none in `lib/ui_scene`).
  Every merged PR also updates PERFORMANCE.md (accepted table with PR number, or rejected table with reason).
- Merge your own PRs when green. Accepted red: the APK/SDK-download infra failure and the known
  `test/ui3d/mastery_ui_test.dart` failure ("unarmed boats and planes ...", also red on `main`). Docs-only
  PRs only run a skipped check and can be merged right away. Real new failures are not merged.
  If the determinism check fails because `main` moved, merge `main` into the branch and rerun.
- Nothing paid; no paid model generation.
- Screenshots from tests are never committed; PR screenshots go to `docs/pr-screenshots`.
- Backlog only on the owner's word: meadow optimisation (grass wind, better tufts), smoke, flags.
- The owner said: keep going autonomously and continuously, and stop only when told.
