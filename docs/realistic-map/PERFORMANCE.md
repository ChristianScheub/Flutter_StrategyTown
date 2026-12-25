# Realistic map: performance log

Every performance change of the realistic map, accepted or rejected, newest last.
Keep this file current: one entry per idea, with the reason and the numbers (or why
there are none). It is the memory of the performance work.

## How we measure

- **Real traces** from the player (Chrome DevTools performance recording, `.json.gz`):
  main thread, GPU process, per-second busy time. The trustworthy source.
- **Software-GL browser** (headless Chromium with swiftshader, seeded `Math.random` so
  the map is the same): only *relative* numbers, noisy (the same setting can differ
  by 2x between runs, so repeat every variant at least twice). This is not a toy: laptops without a
  real GPU render in software exactly like this, so these numbers describe those machines.
- **Web address switches** (`SceneDebug`): `?fps=1` readout at the left (fps, ms, plant meshes
  and far chunks, objects and their parts, wall parts; also printed to the console), `?fx=noshadow,noao,nobloom,nograde,novig,nofocus,nofog,noprops,nograss,notrees`,
  `?cascades=N`, `?shadowres=N`, `?shadowfilter=name`, `?idlefps=N`.
- **Real GPU (local Chrome)**: `tools/realistic-map/measure/` (see "Real GPU" below). `make_late_save.dart` builds
  a late-game save, `measure.js` drives a headed Chrome (fps readout, Chrome traces, CPU profiles), `ab.sh` runs
  A/B series with the address switches, `analyze_trace.js` / `analyze_profile.js` summarise what was recorded.
  Only one Chrome may run at a time (the scene is heavy even when still; a second one spoils every number).
- Rule: no visible loss of resolution or detail; savings must not be noticeable.

A CPU profile (CDP profiler, source maps) of the static map in the software-GL browser was tried: 98 % of
the main thread's time is one blocking call (`transferToImageBitmap`, waiting for the software renderer), so
no Dart or engine function can be told apart. CPU questions need a real trace from a real GPU.

## Console output and tools

- `?fps=1` also prints `scene-stats ...` lines to the browser console, including
  "ready <layer> after N ms" (layer start-up times).
- Instanced batching (`models/instance_batches.dart`): still buildings, units and wall pieces share one
  instanced mesh per (geometry, material); moving or animated parts stay own nodes.
- Mac / real GPU plan: a session on a MacBook can measure with local Chrome (real traces, `?fps=1`);
  its numbers belong into this file under a "Real GPU" heading. Pending the owner's decision.

## What the traces say

- Trace 1 (classic autopilot, 48 s): GPU process ~100 % busy, main thread idle 62 %: GPU bound.
- Trace 2 (20 autopilot rounds, 139 s): the static scene already saturated the GPU; computer
  players took ~34 s CPU (map independent).
- Trace 3 (200 s, user's saved game): main thread 100 % busy at ~7 fps (~125 ms per frame),
  75-85 % of it inside `canvaskit.wasm` (the engine submitting draw commands), my Dart code
  only 3-5 s per 20 s, `bufferSubData` growing to 3-5 s per 20 s late in the trace; GPU only
  30-75 % busy. So the limit there is the number of draw calls / buffer uploads on the main
  thread, not the graphics card. Working theory: draw calls = instanced meshes (chunks x
  kinds x parts) x (1 + shadow cascades).

## Real GPU

### Set-up (2026-12-20)

- Machine: MacBook, Apple M1 (7-core GPU), built-in display 2560x1600 at 2x. Chrome 159, headed, real GPU
  (`ANGLE Metal Renderer: Apple M1`). `flutter build web --release` (Flutter 3.50.1) of `main` served locally.
  The desktop apps of the session stayed open (about 40-55 % of one core summed over all processes before each
  run, mostly the window server and the session's own app); one Chrome at a time.
- Scene: a generated realistic world (seed 7, 3 computer players, 80 rounds, `tools/realistic-map/make_late_save.dart`),
  the nation with most buildings as the human player: round 81, 70 buildings (6 cities, 20 farms, 19 mines,
  9 lumber camps, 5 universities ...), 33 units, no walls, no fog of war, camera at its first city, default zoom,
  default look. Readout: `props 719 far 30 objects 295 parts 260`.
- Window 1280x663 CSS px at 2x = 2560x1326 pixels (3.4 M pixels), address `?fps=1`. Each number is the median of
  the one-second readouts of a 10-15 s phase after the scene stood still; every variant ran twice, each in a fresh
  Chrome profile. The two runs of one variant differ by up to ~15 ms, so a difference under ~10 ms is not trusted.
- Phases: **idle** (nothing touched), **pan** (pointer held, camera on a circle), **zoom** (wheel in and out).
- To repeat (Node 22 or newer, no packages; Chrome in `/Applications`):

  ```
  (cd packages/game_core && dart pub get)
  dart run --packages=packages/game_core/.dart_tool/package_config.json \
    tools/realistic-map/make_late_save.dart --seed 7 --players 3 --turns 80 --out late.json
  (cd flutter_app && flutter build web --release) && (cd flutter_app/build/web && python3 -m http.server 8765 &)
  node tools/realistic-map/measure/measure.js --save late.json --phases idle,pan,zoom --secs 15
  tools/realistic-map/measure/ab.sh late.json out 2 12 "base=" "noshadow=fx=noshadow"   # A/B series
  node tools/realistic-map/measure/measure.js --save late.json --mode trace --phases idle --secs 10 --out out
  node tools/realistic-map/measure/analyze_trace.js out/run-idle.trace.json
  ```

  More options of `measure.js`: `--zoomin N` (wheel notches before the phases: positive in, negative out, so
  `--zoomin -6` is the zoomed-out view), `--shot 1` (a jpeg of the view per run, for picture comparisons; compare
  two with `pngdiff.py a.png b.png` after converting to png, on macOS `sips -s format png a.jpg --out a.png`), `--mode profile` (CPU profile, summarised by
  `analyze_profile.js <file> <main.dart.js.map>`), `--probe 1` (injects `glprobe.js`: counts draws, triangles and
  instances per render pass and times the passes with GL timer queries; `glprobe_report.js` prints the table; the
  timings are inflated by the queries, use them for the ranking of passes only). For builds that print `pace ...` in the
  `?fps=1` readout the harness waits until nothing loads or bakes any more, so the phases measure the steady state. Use
  `?idlefps=60&staticfps=0` in the address when measuring the frame time of a map that would otherwise run at the idle rate.

### Baseline (`main`, default settings)

| Phase | fps | ms per frame |
|-------|-----|--------------|
| idle | 10.0-11.6 | 91-100 |
| pan | 9.5-9.6 | 105 |
| zoom | 12.5 (min 5.4) | 79 |

The idle cap (15 fps) never takes effect: a still frame already takes ~90 ms.

Chrome trace of 10 s idle: the renderer main thread is busy **31 %** (22-59 % per second; `FireAnimationFrame` ~25 ms
per frame, 11.1 frames per second), the GPU process main thread (`CrGpuMain`) **96-100 %**, the compositor 1 %.
So on this machine the realistic map is **limited by the GPU side, not by the main thread** (the player's trace of
7 fps with a saturated main thread came from another machine and a heavier scene).

### What each part costs (idle, ms per frame; two runs each)

| Variant | ms | fps | Reading |
|---------|----|-----|---------|
| default | 91-100 | 10.0-11.6 | |
| `?pixelratio=1` (a quarter of the pixels) | 48-54 | 18.5-21 | about half is resolution independent |
| `?fx=noshadow` | 50-51 | 19.7-20 | shadows cost ~44 ms |
| `?fx=noao,nobloom,nofocus,nograde,novig` | 53-54 | 18.7-18.8 | the post effects cost ~40 ms |
| `?fx=noprops` | 48-55 | 19.7-20.7 | all plants ~43 ms (colour and shadow) |
| all three of props, shadow and post off | 17 | 60 | the scene itself is cheap (capped by the display) |
| `?fx=noao` | 61-63 | 15.9-17 | **ambient occlusion alone ~32 ms** |
| `?fx=nobloom` | 81-97 | 10.3-12.4 | ~0-13 ms (noisy) |
| `?fx=nofocus` | 94-99 | 10.1-10.6 | ~0 |
| `?fx=nograde,novig,nofog` | 91 | 11 | ~0 |
| `?fx=nograss` | 71-85 | 11.8-14.1 | grass, flowers, reeds ~10-25 ms |
| `?fx=notrees` | 68-70 | 14.3-14.7 | trees and bushes ~25 ms |
| `?shadowres=1024` | 79 | 12.6-12.7 | ~15 ms less than 2048 |
| `?cascades=2` / `?cascades=1` | 99-103 / 77-81 | 9.8-10.3 / 12.4-13 | 2 cascades: nothing; 1: ~15 ms |

(The same sets in the pan phase read about 10 ms higher and rank the same.)

What this says: the frame is the sum of three blocks of similar size, not one hot spot: the shadow work (~44 ms),
the colour pass of the plants (~25-40 ms) and the post effects, where **ambient occlusion alone costs about a third of
the frame**. Fog, depth of field, grading and vignette are free. The old software-GL finding that single effects
are each under 10 % does not hold on a real GPU.

### After the first changes (294, 296, 297; 2026-12-20, evening)

Same scene, same machine, `?idlefps=60&staticfps=0` (so the 15 fps idle cap does not hide the frame time), one run per
variant, steady state (the harness now waits until nothing loads or bakes). A run differs by 5-10 ms from the next one
(the machine drifts with its temperature), so read the ranking, not the last digit.

| Variant | ms | Reading |
|---------|----|---------|
| default | 80-85 | |
| `shadowfilter=rotatedPoisson` (the old default) | 102 | `bilinearPcf` (296) saves ~23 ms in this series |
| `fx=noshadow` | 59 | shadows ~25 ms left |
| `fx=noao` | 44 | **ambient occlusion ~40 ms, half of the frame** |
| `fx=noprops` | 50 | all plants ~35 ms |
| `fx=nograss` / `fx=notrees` | 65 / 68 | small plants ~20 ms, trees and bushes ~17 ms |
| `fx=nobloom` | 85 | free |
| `pixelratio=1` | 41 | half of the frame depends on the pixel count |
| `fx=noao` together with one of noprops, nograss, notrees, noshadow | 33-34 | the display locks at 30 fps; nothing below ~33 ms can be told apart |

Ambient occlusion is the biggest block. With the plants switched off it costs at most ~17 ms (50 -> 33), with them 40: the
**depth pass of the plants (about 3.4 M triangles again) is worth up to ~24 ms**. Its parameters do not change the price.
The engine has no switch to keep single meshes out of that depth pass (only a material can opt out, and the plant
materials come from the glb files), so the way down is fewer plant triangles, not a cheaper AO.

**Zoomed out is the most expensive view** (6 wheel notches, view radius over 90, before 301): 119 ms (8.4 fps); `notrees`
61, `noprops` 45, `noao` 56, `noshadow` 73. There the trees and bushes (all far models) carry the frame: about 58 ms for the
trees alone. A cheaper far level for trees (Ideas queue, 3) is the next lever; needs models.

**Steady-state main thread** (CPU profile of 15 s idle at ~11 fps, after loading finished): busy 22 % (3.4 s; ~20 ms per
frame), of which Dart 59 % (~12 ms per frame), the engine submitting draw calls (`canvaskit.wasm`) 19 %. The heaviest
single function is the engine's per-instance culling of the trees (`RenderItem._outsidePlane`, 188 ms of 15 s); the rest is a
flat list of engine work (instance packing, `bufferSubData`, vertex array state per draw). Our own code is hardly
visible. **During loading** the ground bake (`_RecipeGroundJob`) alone took 3.2 s of 15 s (21 % of the thread); a profile
taken before the bake finished showed the main thread at 44 %. The one-time cost per chunk is why loading is long, not why the
steady frame is long.

**The main thread does not follow what is drawn.** Busy time of the main thread over 12 s idle, profile mode: default 3.1 s,
without bloom 3.2, without depth of field 3.1, without grading, vignette and fog 3.1, without plants 3.3, without trees 3.2,
without grass 3.2, without shadows 3.2, plant groups of 2, 5 or 8 chunks 3.1-3.2 s, although the frame rate runs from 17 to 25
fps between them. So there is no single cause in our code to remove: it is the engine's per-frame work (scene to
frame, draw submission, instance packing, the picture handed to the page). What moves it is the number of frames per second.

**Still map:** with water, a turning mill or walking units in view the map keeps the 15 fps idle rate (297); in the test
city that is always the case (`?fps=1` shows `pace 15.0 terrain+objects`), so there it renders what the card can deliver
(11-13 fps). Only views without anything that moves by themselves drop to 3 fps.

### Graphics memory (2026-12-20, night; found from a phone recording)

A phone recording of a long zoom session showed black squares at the far edge, a blurry ground, and in the end an empty map for
ten seconds or more. The engine says why: when the browser takes the graphics context away (memory pressure) scenes draw nothing
until it is given back. So the graphics memory has to come down. `measure.js --probe 1` now writes `<label>-<phase>.memory.json`
(estimated from the GL calls: textures, render buffers, vertex and index data, peak) and `<label>-<phase>.textures.json` (live
textures grouped by size; `--gc 1` also after two forced garbage collections). Round 81, default zoom, M1 at 2560 x 1326:

| What | Count | Memory |
|------|-------|--------|
| 1024 x 1024 textures with mips (almost all from building models, a few from the ground) | 134-146 | 715-780 MB |
| Render targets of the frame (HDR colour, depth, post effects) | | ~250 MB |
| Shadow atlas (6144 x 2048 and 4096 x 2048, two formats each) | | ~320 MB |
| 256 x 256 ground and plant textures | 92-366 | 30-120 MB |
| Vertex and index data (ground meshes, plants) | | 65 MB default zoom, 177 MB zoomed out |
| **Total** | | **1.4-1.6 GB** (peak 1.9 GB in a pan and zoom session) |

The building models carry the largest part: 62 files embed 374 images (332 of them 1024 x 1024), but only 90 differ by their
bytes. The same stone texture is uploaded again for every model that uses it (1784 MB if all models were loaded, 350 MB without
the copies). The WebGL backend has no way to free a single texture (no public call; the browser frees the object when its
JavaScript object is collected), so unneeded textures must not be created in the first place.

**The ground (PR in this section).** Triangles zoomed out by 6 notches: 125 chunks x 32,768 = 4.1 million, in the depth pass and the
colour pass (8.2 of 10.6 million triangles of a frame). Now a chunk mesh has 8, 4 or 2 quads per tile by its distance to the
view centre (first ring 8, up to 44 tiles 4, beyond 2; zoomed out beyond a view radius of 56 the first ring gets 4), with a small skirt along
its edges against cracks between neighbours of different density, and chunks with mountains in or two tiles around them keep 8
up to 44 tiles and never fewer than 4 (the relief of a mountain has a wavelength of about a tile). The mesh of a chunk is replaced
when it moves into another band (the textures stay). Ground textures: 1024 px within 20 tiles of the view centre, 256 px beyond,
128 px beyond 70 tiles; a 1024 px texture that is no longer wanted (the chunk is further than 24 tiles away) goes to a cache of
48 MB (before: all stayed until their chunk was dropped, over 400 MB after a long pan). The chunk limit is 170 (was 80, which
left the far edge of a zoomed-out view without ground: the black squares), several meshes are built per frame within the time budget (was one),
and the readout (`?fps=1`) shows `ground <chunks> tex <textured> detail <1024 px> cache <kept>`.

| View | Triangles of the ground | Vertex data | Picture against the old one |
|------|------------------------|-------------|-----------------------------|
| default zoom | ~1.0 -> ~0.6 million | 66 -> 49 MB | mean difference 0.03 of 255 |
| zoomed out by 3 notches | ~2.2 -> ~0.9 million | 119 -> 86 MB | 1.45 of 255, 0.09 % of the pixels clearly different (noise level) |
| zoomed out by 6 notches | 4.1 -> ~1.0 million | 177 -> 93 MB | 1.29 of 255, 0.05 % |

On the M1 the frame time hardly changes (the frame is bound by the pixels, not the vertices: 65 -> 65, 91 -> 78, 69 -> 78 ms within the noise of
the machine); the gain is memory, mesh building time on the main thread (a chunk of 17,000 vertices needs a height lookup each) and
the vertex load on phones.

### Start of the map (2026-12-20, night)

`tools/realistic-map/measure/startup.js` clicks Continue in a fresh Chrome profile and writes the time of every `scene-stats`
line (the layers' ready times, the counts of props, objects and ground chunks), takes a picture at chosen times (`--at`),
and with `--profile 1` a CPU profile of the first seconds. Round 81 on the M1 with a busy machine (60-75 % CPU used by other programs):

| Stage | Props complete | All 295 objects up | Whole picture shown |
|-------|----------------|--------------------|---------------------|
| before (1024 px model textures, every file with its own copies) | 9.5 s | 17.4 s | 25 s (ground detail) |
| model textures 512 px (PR 307) | 6.8 s | 9.8 s | |
| + shared texture files, models loaded while the menus are shown, 12 objects per frame, plants and ground with a startup budget, first ground texture 128 px (menu of 7 s) | 2.4 s | 4.5 s | about 1 s: buildings, units, plants and a ground texture everywhere; sharp near ground follows within 3-9 s |
| the same with only 1 s of menu (cold: nothing was loaded before Continue) | 5.7 s | 5.7 s | about 2.5 s |

The machine was busy while these were taken (spotlight indexing used 1.5-2.4 cores in the later runs), so the times are what a
busy Mac gives; the pictures at 1 s after Continue (`--at 1`) are the proof. `--menu N` of `startup.js` sets how long the menu
stays up before Continue (default 7 s, the time a player takes), `--menu 1` is the cold case.

What was done, in the order of its effect on the start:

1. **Shared texture files.** 62 model files embedded 374 images, 90 of them different, and the engine inflated, mipped and
   uploaded every copy. `tools/models/share_textures.py` moves the images into `assets/models/textures/<slot>_<id>.glb`, one
   small file per image, and writes the index into the manifest; `TextureSharing` loads the files a model needs once. The
   model folder shrank from 53 to 24 MB, the cooked scene data from 175 to about 50 MB (the web build downloads that), graphics memory by
   70 MB (all 90 textures are loaded, each once).
2. **Warm-up** (`SceneWarmUp`, started from `main` when the saved map style is the realistic one): the engine, all building
   models with their textures and all plant models load in the background, one at a time with a 4 ms pause between two, while
   the player is in the menus (3.2 s of work, the menus stay usable). The model library and the plant models live as long as
   the app, so a second visit to the map starts from memory.
3. **Budgets.** The objects layer starts 12 models per frame instead of 3 (the picture came 3 models per frame, 50 per
   second). The plants layer places up to 16 chunks and builds groups for 24 ms per frame until it has caught up once. The ground
   may use 48 ms of a frame in the first 8 s.
4. **Ground in rounds.** Every chunk gets a 128 px texture first (4 ms, several per frame), then the coarse 256 px where the
   view wants at least that, then 1024 px near the camera, each round for all chunks before the next. The bake itself keeps the
   four lattice values of a noise cell between neighbouring pixels (`_vnCell`) and skips the foam noise away from the shore; the
   pixels are the same (a test pins checksums of four chunks, 24 checksums were compared before and after).

Still open: the 1024 px near ground takes 3-9 s to arrive on a busy machine (a bake is 250-340 ms of main thread per chunk; a
worker would be the cure, but the web has no isolates); shaders link at the first draw (0.2-0.4 s).

**Where the first 9 s of a cold start go (2026-12-21, 1 s of menu, nothing warmed up; profile of the main thread, 99 % busy):** the ground
bake 3.4 s (`_RecipeGroundJob.step` 1.2, `_vnCell` 1.1, `_coarseAt` 0.3, the heights and the fractal noise 0.4), decoding the leaf card
PNGs in Dart (`Inflate`, `writeBackReference`, Huffman tables) about 1 s, the mip chains of the model textures in Dart (`mipmap.dart`)
0.6 s, the shader link 0.1 s, the rest the engine and the scene. The longest unbroken stretch is 2.2 s (from 1.6 s: inflate and the first
bakes). With the usual menu time (7 s) all of this runs before Continue; the stretches that the player can feel are only the bakes after it.
`profile_windows.js` lists such stretches for any profile.

### Frame time and resolution (2026-12-21)

The frame time on the M1 follows the pixel ratio the scene renders with (`?pixelratio=N`, window 2560 x 1326, round 81, default
zoom): ratio 2 60 ms, 1.5 52 ms, 1.25 40 ms, 1 31 ms. A frame costs about 22 ms plus 9.5 ms per ratio squared. A ratio of 1.5 instead of 2
is 44 % fewer pixels and a mean picture difference of 5 of 255: fine details of the buildings are softer. So the full ratio stays
at rest, and while the camera moves the scene renders at 75 % of it (`MotionScale`, `?movescale=1` turns it off): a moving picture hides the softness.

The page's animation frames (`measure.js --raf 1`: the time between two `requestAnimationFrame` calls) are not a
measure of main-thread hitches: at rest with the full frame rate they come in two groups, 17-33 ms and 150 ms, as the browser
throttles the page while the graphics card is behind (the main thread is 25 % busy). They are good for comparing two builds of the same view.

Also from this round: `releaseTransientRenderTargets()` (public in the engine) drops the pooled intermediate targets (shadow atlases,
HDR colour, depth, post chain); the pool otherwise settles at the high-water mark of every shape any frame has needed. The map calls it
0.4 s after each change of the render resolution. The WebGL context loss was tested with `contextloss.js`
(`WEBGL_lose_context`): the engine rebuilds everything and the picture is back 0.5 s after the context is restored; nothing in the layers had
to change.

Creating a set of render targets is expensive on the main thread: each new framebuffer is checked with `checkFramebufferStatus`, a
synchronous round trip that waits for the graphics card (a CPU profile of 14 s of zooming spent 950 ms there in three bursts, the
biggest right after the start of the gesture when the low-ratio set is made). PR 311 gave the pools back 0.4 s after every change of the
ratio: in the middle of a drag the set of the full ratio went away and the shadow atlases with it, and everything was made again when
the view came to rest. Now the pools are given back only after 2.5 s of rest (`?releasedelay=N`, a negative value never releases):
both sets stay while someone keeps moving the view, the stall falls on the first gesture only. A stall of the main thread
(over 0.25 s) used to be able to look like the end of a movement (the settle time is 0.5 s): the ratio then went back to full and
down again when the queued input arrived, each time with a new set of targets; `MotionScale.stalled` prevents that.
What is left in a zoom: a change of the number of shadow cascades makes a new atlas shape (3 -> 2 -> 1 cascades at camera
distances 24 and 44), about 100-200 ms of waiting each time; fixed counts (`?cascades=2` or `3`) did not show a clear gain over the
run-to-run noise (frames over 100 ms 21-29 against 18-29).

### What the frame costs now (2026-12-21)

M1, window 2560 x 1326 at ratio 2, round 81, still map, `measure.js --phases idle`, milliseconds per frame (two runs each; below
about 17 ms the display lock hides the difference).

| Variant | ms | Reading |
|---------|----|---------|
| default | 60-65 | |
| `fx=noao` | 33-34 | **ambient occlusion costs about 30 ms, half of the frame** |
| `fx=noshadow` | 47-50 | shadows about 12 ms |
| `fx=noprops` | 39-41 | all plants about 21 ms |
| `fx=noprops,noao` | 19 | plants without AO about 14 ms; AO without plants about 20 ms |
| `fx=notrees` / `fx=nograss` | 49-53 / 52-53 | trees and bushes about 12 ms, small plants about 11 ms |
| `fx=noao,nobloom,nofocus,nograde,novig` | 27-29 | the rest of the post effects together about 5 ms |
| `pixelratio=1.5` / `pixelratio=1` | 44-46 / 28-30 | with `noao`: 24-26 / 19: **AO costs 31 / 19.5 / 10 ms at ratio 2 / 1.5 / 1, in step with the pixels** |
| ground only (`fx=noprops,noobjects`), 2 / 8 quads per tile | 28-29 / 33 | AO on the bare ground 12-16 ms; without AO 17 (the display lock) |
| objects only (`fx=noprops,noterrain`) | 22-23 | AO there 5 ms |

What the AO costs does not depend on how it is made: `aosamples` 4 / 16 / 32 gives 60 / 63.5 / 67 ms, `aohalf=0` (the whole chain at full
resolution) 65 against 66 at half, `aomethod=groundtruth` 65, `aodirect=0.5` 57.5 (noise). Taking the plants out of the camera
depth that AO reads (a copy of their glb materials that opts out of the depth prepass, checked with `fx=noao`: the pictures were identical
to 0.01 of 255) saved 2 ms (64 -> 62) and changed the picture by 5.9 of 255 (3.6 % of the pixels clearly), so it was dropped.

The pass list of the GL probe (`measure.js --probe 1`, `glprobe_report.js`) shows what AO adds: with it the frame has 26 passes, the shadow atlas
(181 draws), a **half-resolution depth prepass** (225 draws, 2.3 million triangles), three half-resolution occlusion passes, the colour pass
(264 draws, 3.7 million triangles), the post chain and the final passes; with `noao` 23 passes, the depth prepass at **full** resolution (depth of field
needs it) and no occlusion passes, and the colour pass takes less than half of the time. The occlusion passes themselves are cheap (about 2 ms each
even at full resolution); the extra time sat in the colour pass.

**Found (row 318):** the engine has a lean lit shader that it uses only while none of irradiance field, area lights, environment blending, point
shadows and ambient occlusion is in use, and a full-size one with all of them. With AO on every lit fragment of the colour pass ran the full-size shader,
whose unused paths cost registers and so occupancy (the engine's own performance notes say so). Compiling the features we never use out of the shaders
(a build setting, see the accepted row) took the AO cost from 30 to 4 ms and the still frame from 60-65 to 34 ms with the same picture. The per-pass GPU times of
the GL probe cannot tell this (its timer queries of this ANGLE/Metal setup read back one cumulative value); what showed it was the pass structure, the
resolution-independent AO price and the engine's `lean_lighting_selection_test` and performance guide (`skills/flutter_scene-performance` in the package).

The same series after the change (still map, ms, two runs each; `lf` build): default 33-35, `noao` 29-31 (AO now 4 ms), `noshadow` 24 (shadows
about 10 ms), `noprops` 20 (plants about 14 ms), `noao,nobloom,nofocus,nograde,novig` 24-25, each of bloom, depth of field, grading plus vignette
and fog 0-2 ms (all together `nobloom,nofocus,nograde,novig,nofog` 31-32, so about 2 ms), `pixelratio=1` 19. Below about 17 ms the display lock hides
the difference. What is left is the shadows (10), the plants' colour pass (14), AO (4) and about 5 ms of ground, buildings and the rest of the chain.

### Ground bake (2026-12-21)

The bake of one 1024 px chunk was 250-340 ms of main thread, the largest single consumer while travelling over new ground. A profile of
the baker alone (`tools/realistic-map/measure/ground_bench.dart`, dart2js, Node `--cpu-prof`) showed the time in the pixel function itself
(object fields for the working colour, palette lookups, ten colour mixes), the lattice noise (22 %) and the coarse interpolation (12 %);
the hash is not the cost. What was changed is in the accepted row of 315. What did not move much: the noise itself (nine value noises per
pixel, each a smoothstep and a bilinear mix); the app's profile shows 6-10 % less busy time for the whole start, as the browser also
spends time on the model textures, the shader link and the engine. The next step would be a different recipe (fewer noises per pixel,
or noise baked once into a small repeating tile), which changes the picture and is not taken for now.

### Trees, shadows and the main thread with the lean lit shaders (2026-12-21)

All numbers on a build with the unused lighting features compiled out (pull request 318), M1, round 81, window 2560 x 1326, ratio 2, still map, ms per frame, two runs each.

**Where a frame goes.** Default view: 33-36; `noshadow` 24-25; `noprops` 20; `noao` 29-31; `pixelratio=1` 19. Farthest zoom-out (6 notches):
40; `notrees` 25; `noprops` 22; `noshadow` 32; `noterrain` 33; `noobjects` 35; `nograss` 37; `noao` 37.

**The trees are bound by fill, and the fill is the leaf area.** At the farthest zoom the trees cost 17 ms at pixel ratio 2, about 16 at 1.5
and 6 at 1 (the display lock hides what is below 17 ms): the cost follows the pixels, not the triangles. The leaf cards are alpha tested, so
every card that covers a pixel is shaded, hidden or not. The generator now writes the summed area of the leaf cards of a model into
`stats.json` (`leaf`, in square map units): near oak 36, far oak 18, near spruce 17, far spruce 15, far pine 8, far bush 2. Replacing
all far models by versions with about half the leaf area (8 for the oak) took 9 ms off the farthest view (41 -> 32), roughly 0.9 ms per
square unit of far oak leaf; so a far model with half the triangles but the same leaf area gains nothing. See the rejected rows for what
cutting the area does to the picture.

**Shadows.** The atlas pass costs 0.9 ms of graphics card time: the engine keeps the tiles of the still things (static casters), the pass
draws 181 times (201,000 triangles) per frame, all of them the objects layer (units and parts that move; with the layer off the pass draws
twice), against 458 draws and 8.3 million triangles with `fx=nostatic`. What `noshadow` saves (9 ms) is on the receiving side, in every
lit fragment: one cascade instead of three saves 2-4 ms and 512 instead of 1024 px per cascade 1-3 ms, both near the noise.

**The main thread at rest.** A profile of 14 s of a still view: the original build 11.5 fps at 28 % busy (about 24 ms of main thread per
frame), the build before the shader change 26 % at the same rate, the build with it 29.5 fps at 33 % busy (about 11 ms per frame, 54 % less
per frame, the same share of time because it draws 2.6 times as many frames). Where that goes: `canvaskit.wasm` (handing the picture to the
page) 23 %, the engine's culling and packing of instances (`lib/src/render`) 14 %, its graphics backend 6 %, hash maps 3 %, creating and
deleting vertex arrays per draw 3 %, our own code (`lib/ui_scene`) 3 %. The main thread follows the number of frames: a map with walking
units renders every display frame (`pace full` in the readout, as in the test city), one where only water, flags or mills move runs at
`idlefps` (10) and one where nothing moves at `staticfps` (3).

### Where we stand (2026-12-20, `main` with 294, 296, 297, 301 against the build before them)

Goal set by the owner: 60 % less graphics-card load and 70 % less main-thread load for the map, with no noticeable loss
of quality. Back-to-back runs of both builds in one session, same scene, `?idlefps=60&staticfps=0` (so the frame time is
visible), median ms per frame, two runs each:

| View | before | now | change |
|------|--------|-----|--------|
| idle (default zoom) | 85-86 | 58-59 | -32 % |
| pan | 94 | 60-63 | -35 % |
| zoom (wheel in and out) | 59-60 | 56 | -5 % |
| closest zoom (single run) | 93 | 54 | -42 % |
| zoomed out by 6 notches (single run) | 119 | 87 | -27 % |

**Not reached:** 60 % less per frame on the card, 70 % less on the main thread. Per frame the card needs about a third less; the
main thread needs about the same (~15 ms: the engine's flat per-frame work, see above). Load is frames per second times cost per
frame, and the idle cap of 15 fps now takes up the saving: before, a still city with water ran at 11.8 fps with the card at
100 %; now it runs at the cap of 15 fps (card ~87 %, main thread ~22 % as before). The gain shows as a smoother map (+27 % fps in
idle, +60 % in pan), not as a lower load. A lower load needs a lower idle rate (`?idlefps=10`: card ~58 %, main thread ~15 %;
`?idlefps=5`: card ~29 %, main thread ~7 %, but water and mills then visibly step) or less resolution, both visible.

What is left without a visible change needs models or the engine: a third tree level (trees carry the zoomed-out frame),
keeping the plants out of the ambient-occlusion depth pass (needs a material that opts out), and the engine's own per-frame work.

## Quality levels for weaker devices (2026-12-23)

Report: the realistic map does not run on many devices. Everything so far had been tuned on one M1; every device got the
same picture, and only a failed engine start led back to the classic map.

**Causes found** (from the code, the engine's sources and the earlier measurements):

- One level for all: pixel ratio up to 2.25, ambient occlusion, depth of field, bloom, 3 shadow cascades, 1024 px ground
  textures with a 48 MB cache, all models loaded in advance; on Android and iOS the engine adds 4x MSAA (on the web it
  picks FXAA itself). Render targets are about half of the graphics memory and grow with the square of the ratio.
- No safety net: without `EXT_color_buffer_float` the engine starts and draws nothing; a page killed for lack of memory
  starts the next time in exactly the same way; a lost graphics context was not watched.

**What was built** (`lib/ui_scene/quality/`): `QualityProfile` High / Medium / Low; "Auto" picks one from the device
(memory, graphics card name, processors, screen) and steps down after two stretches of slow frames (median over 50 ms; frames
right after a change of the game do not count), a second lost context or a start the page did not survive (also while the
models load in the menus); More > Settings > "Map detail" sets it by hand (`?quality=` while measuring). A device
without WebGL2 or float targets, or whose context does not come back, gets the classic map. **High is the look as before.**

| | High | Medium | Low |
|---|---|---|---|
| Pixel ratio cap / pixel budget | 2.25 / none | 1.5 / 2.2 M | 1 / 0.9 M (not under 0.75) |
| Lower ratio while moving | 75 % | no (saves a second set of targets) | no |
| Anti-aliasing | platform's (MSAA on phones) | FXAA | FXAA |
| AO, depth of field | on | off | off |
| Bloom, vignette | on | on | off |
| Shadows: cascades, reach | 3, 110 | 2, 80 | 1, 48; none from plants and units |
| Ground: near / far texture, cache | 1024 / 256, 48 MB | 512 / 256, 12 MB | 512 / 128, none |
| Far tree models from | 40 tiles | 28 | everywhere |
| Small plants / bushes kept | all | 60 % / 75 % | 30 % / 55 % |
| Still map, frames per second | 10 | 10 | 6 |
| All models loaded in the menus | yes | yes | no |

**Numbers.** Headless Chromium with SwiftShader (no graphics card), an emulated phone (412 x 915 at ratio 2.625), release
web build, round 81 save of seed 7. Memory, draws and triangles are counted from the GL calls (`glprobe.js`) and carry
over to real devices; the frame times are those of a software renderer and only compare the levels.

| Default zoom | before | High | Medium | Low |
|---|---|---|---|---|
| Graphics memory, MB | 396 | 379 (as before*) | 257 (-35 %) | 164 (-59 %) |
| Draw calls of a frame | 152 | 152 | 108 | 57 |
| Triangles of a frame, thousands | 1284 | 1284 | 857 | 350 |
| Seconds per frame (software) | 2.1 | 2.6** | 1.0 | 0.5 |

| Zoomed out by 6 notches | before | Medium | Low |
|---|---|---|---|
| Graphics memory, MB | 513 | 269 (-47 %) | 172 (-66 %) |
| Draw calls / triangles, thousands | 168 / 1594 | 123 / 995 | 65 / 495 |
| Seconds per frame (software) | 1.6 | 1.5** | 0.8 |

\* the difference is the number of sharp ground textures that had arrived; the picture differs by 0.14 of 255.
\** single runs, partly with other work on the machine; software frame times vary by some tenths from run to run.

Not measured: any real phone or weak laptop, the Android and iOS builds (where MSAA and its memory go away at Medium and
Low), load times, the frame-time limit of the automatic step down on real hardware.

## Only what is on the screen keeps the idle rate (2026-12-25)

The map renders at the idle rate while something in it moves by itself, else at the static rate (297). Water, mills, boats and
aircraft counted as moving anywhere within the loaded radius (about 40 tiles, about 12 are visible), and the water mesh also lies
flat and hidden under low land (down to 0.25 above the water; low meadows and shores are often lower than that), so views with
no water to be seen counted as moving too.
They now count only when the camera sees them (`camera/view_volume.dart`, a test in 3D, so height is covered), and water only where
it can be seen (`WaterChunkJob.waterCells`). Gliding units and tile marks count as before; fast rounds keep their rate as before.

**Numbers.** Headless Chromium with SwiftShader (no graphics card), release web build, 1280 x 800, `?fps=1&pixelratio=0.2` (so that
the software renderer does not saturate the thread at every frame), a young game of seed 7 (one city, settler, farmer), two runs
each, `main` before against the branch. Frames per second and busy main thread; only relative numbers, most of the busy time is the
wait for the software renderer.

| State | Low: fps | Low: busy | Medium: fps | Medium: busy |
|---|---|---|---|---|
| Nothing chosen, no water on screen | 5.9 / 5.7 -> 2 / 2 | 93-95 % -> 31-36 % | 4.5 / 4.1 -> 3 / 3 | 97 % -> 64-73 % |
| City chosen, no water on screen | 5.7 / 6 -> 2 / 2 | 90-96 % -> 34-35 % | 4.1 / 4.3 -> 3 / 3 | 97 % -> 70-80 % |
| Settler chosen (tile marks pulse) | unchanged, about 6 | 89-95 % | unchanged, about 4 | 97 % |
| Water on screen | unchanged, about 2 (saturated) | 99 % | unchanged, about 0.8 (saturated) | 100 % |

Medium was saturated before (it did not reach its 10 frames), so on a real device the step there is from 10 to 3 renders a second.
The pictures before and after are the same (mean difference 0.01-0.22 of 255, the higher values with waves or pulsing marks).

**Not measured:** level High, and any real device (load, battery, warmth, how waves and sails look at the edge of the screen). Views near a coast
may keep the idle rate with no water on screen (cells of 4 x 4 tiles plus a margin), so the gain is mostly inland. States with water
on screen or a unit chosen gain nothing: they render because something visible moves.

**Measuring lesson:** a build served for "before" must be checked (`curl .../main.dart.js | md5sum`): an old `http.server` on the
port kept serving the new build. Unit tests and review passed a first version that changed nothing in the app.

## Accepted

| PR | Change | Effect |
|----|--------|--------|
| 233 | Ground bake 4x coarser noise, coarse texture first and fine one near the camera, small props only near the camera | bake 728 -> 342 ms per chunk; fewer instances |
| 236 | `cullInstances` on all plant meshes | fewer drawn instances (software GL: noshadow 0.40 -> 0.78 fps) |
| 237 / 262 | Far models for trees and bushes (20-100 KB, under 45 % triangles). 262: they were never switched in (set of far chunks never filled); now chosen per chunk | fewer triangles far away |
| 238 | Shadow distance follows the zoom | seeded A/B 0.10 -> 0.13 fps (~+35 %) |
| 240 | Ground textures made mip-mapped on the GPU, not in Dart | ~3 s main thread saved per trace |
| 258 | Idle frame rate 15 fps while nothing happens (full rate on touch, camera motion, loading) | ~75 % less graphics work when still |
| 267 | Overlay meshes (fog, plan marks, tile marks), selection and team rings cast no shadows | fewer meshes in every shadow cascade; nothing visible changes |
| 263 | Plant meshes per group of 3 x 3 chunks instead of per chunk (kind x part x far/near); the engine culls single instances anyway | mesh count (draw calls per pass, each repeated per shadow cascade) 102-520 in the measured views; the old per-chunk layout needs ~chunks x kinds x parts (80 chunks x ~25 meshes ~ 2000). Frame time not measurable in software GL |
| 266 | Grass, flowers, ferns and reeds no longer cast shadows (`ShadowCastingMode.off`) | thousands of tiny instances less in every shadow cascade; their shadow is not visible. Looks unchanged in the close-up screenshot; not measurable in software GL |
| 264 | Pixel ratio capped at 2.25 (`?pixelratio=N`, 0 = device ratio) | a phone at 3x draws 2.25x fewer pixels; laptops at 1x-2x unchanged. Not measured (needs a real phone); judge sharpness on the phone |
| 268 | Units cast no shadow once the camera is further than 30 (10 % margin) | a unit has ~9 parts, each drawn again in every shadow cascade; at that zoom a unit is a few pixels and has its team ring |
| 271 | Fast rounds (3 game changes in 4 s, no touch): 5 fps instead of 15 (`?fastfps=N`, 0 = off) | in trace 3 the main thread was saturated by drawing (125 ms per frame), starving the computer players; a lower rate leaves it time for the rounds. Expected to shorten autopilot rounds; **to be verified with a 20-round run (same save, with and without)** |
| 272 | Terrain meshing and baking budget grows with the frame time (a quarter of it, 5-24 ms) | loading used 5 ms per frame; at 125 ms frames a 342 ms fine chunk took ~70 frames (~9 s). Now ~3x faster in slow-frame cases (the frames get ~20 % longer while loading). Needs a real check on the saved game |
| 275 | Still buildings and units are drawn through shared instanced meshes (one per geometry + material, e.g. all farms of one owner); moving parts (mill, boats, planes) and block placeholders stay own nodes | estimate for a nation at round 80 (~75 buildings, ~32 units, ~9 parts each): ~1000 draw calls (each again per shadow cascade) down to roughly the number of distinct models x parts (~150-250). Looks the same in the city screenshot; `?fps=1` shows the draw call count (`objects N parts M`) |
| 278 | Ground chunks further than 40 tiles from the view centre cast no shadows (15 % margin) | up to ~80 chunk draws less per cascade when zoomed out; close up (view radius 28) every chunk in view still casts, so nothing changes there |
| 277 | Wall pieces also through the shared instanced meshes (`InstanceBatches`, shared with the objects layer) | a wall ring is hundreds of pieces x ~4 parts; now one mesh per piece kind and owner colour |
| 281 | Fine ground textures of dropped chunks stay in a small cache (6 chunks, ~10 MB of graphics memory each) and are reused when the view comes back | going back to a place just left needs no bake (342 ms) and no upload. Pixels are not cached on the CPU: that would hold ~8 MB per fine chunk for all kept chunks |
| 280 | Layers attach in parallel, the ground first; each layer works as soon as it is ready. The plants layer is ready at once and loads its ~45 model files 4 at a time in the background (chunks are rebuilt as models arrive) | before: terrain, then every vegetation file one after the other, then objects etc., and nothing but ground until all were done (software GL: plants after 114 s, the rest waiting behind them); now ground after ~14 s, the others immediately, trees appear as models arrive. Real-GPU effect is smaller but the same structure |
| 284 | The fast-round rate follows the frame cost: a quarter of the main thread for drawing (125 ms frames -> 2 fps, never above 5 or below 1.5) | with 5 fps and 125 ms frames drawing still took ~60 % of the main thread, leaving the computer players ~40 %; at 2 fps they get ~75 % |
| 285 | Grass groups are not culled one by one (`cullInstances: false`); trees and bushes still are | the engine checks every instance of a partly visible mesh in Dart each frame (and again per shadow pass). Counted: ~770 small (grass...) and ~410 large instances per chunk; 25 chunks of grass = ~19k loops per pass, more than the graphics card needs to simply draw them |
| 287 | Near trees and bushes cast their shadow with the simple far model (`ShadowCastingMode.shadowsOnly` proxy mesh; the visible mesh casts none) | the shadow passes (one per cascade) draw under 45 % of the triangles; at the closest zoom (all near models, 3 cascades) about 45 % of the tree triangle load. Shadows look the same in the close-up screenshot |
| 262 | Shadow cascades 3 / 2 / 1 by camera distance (24, 44); grass only 3 x 3 chunks when the view is wider than 50 tiles | fewer draw calls zoomed out (not measurable in software GL) |
| 294 | Ground chunks, plant groups (with their shadow stand-ins) and the shared building and wall meshes are promised to the engine as static shadow casters (`Node.shadowStatic`): their shadow tiles are kept between frames and only moving casters are drawn each frame; units stay dynamic. `?fx=nostatic` turns it off | Real GPU (M1, 2560x1326, round 81): still 73-79 ms against 86 ms without (12.6-13.7 against 11.6 fps), pan 89-93 against 96 ms. The picture is the same (mean difference 1.8 of 255, which is JPEG and water noise). Most of the shadow cost is in sampling the shadows and putting the tiles together, not in drawing the casters, so this is a modest gain |
| 296 | The sun's shadow edge is filtered with the 4-tap bilinear grid (`DirectionalShadowFilter.bilinearPcf`) instead of the engine's default rotated Poisson disk (16 taps, per-pixel rotation). `?shadowfilter=name` still overrides it | Real GPU (M1, 2560x1326, round 81, still): 60-68 ms against 73-86 ms (about 15 ms per frame). The edge is a little smoother and without the dither; full-resolution crops of the city and a close-up read the same (mean difference 4.2 of 255, 0.6 % of the pixels differ, along shadow edges) |
| 297 | A map where nothing is touched, the camera rests, nothing loads **and nothing moves by itself** renders at 3 frames per second (`?staticfps=N`, 0 = idle rate). The layers say whether they animate (`AnimatedLayer`): water in view, turning parts / boats / planes, units gliding to a tile, pulsing marks. Any of them keeps the idle rate of 15, so nothing that moves looks different. A new game state gives the full rate back at once | A still view costs about a fifth of the graphics and main-thread work (3 against 15 frames). **Not in the test city (round 81, M1):** water and a mill are in view, so it stays at the idle rate (`?fps=1` shows `pace 15.0 terrain+objects`). It only helps inland views away from mills, ports and walking units |
| 301 | Small plants (grass, flowers, ferns, reeds) only in the **one ring of chunks** around the view centre at every zoom (before: two rings up to a view radius of 50). Their group meshes are not culled one by one, so the second ring was drawn without being in the picture. `?detail=N` sets the ring | Real GPU (M1, round 81): closest zoom 93 -> 54 ms, default zoom 69-86 -> 65-75 ms, zoomed out by 3 notches 105 -> 90 ms. The pictures are the same at all three zooms (mean difference 0.01-0.08 of 255, JPEG noise) |
| 301 | **Thinner meadows when zoomed out** (owner agreed: bushes and meadow plants may go when zooming out). View radius over 50 keeps 65 % of the small plants and 75 % of the bushes, over 70 keeps 40 % and 55 %; chosen by position, so the same plants stay and zooming out only removes; 8 % margin; trees keep their number; a level change rebuilds the groups (2 per frame) | zoomed out by 6 notches (the most expensive view) 119 -> 87 ms, 3 notches 105 -> 88 ms; close views unchanged. Meadows look cleaner when zoomed out (mean difference 3-4 of 255), forests and buildings the same |
| 306 | **Ground meshes by distance** (8, 4 or 2 quads per tile, skirt against cracks, mountains keep 8 within 44 tiles), **ground textures by distance** (1024 px within 20 tiles, 256 px beyond, 128 px beyond 70 tiles, a bounded cache of 48 MB for the detail textures that are no longer wanted), **170 chunks** instead of 80 (the far edge of a zoomed-out view had no ground), several chunk meshes per frame | Zoomed out by 6 notches: ground triangles 4.1 -> ~1.0 million, vertex data 177 -> 93 MB; the pictures are the same (0.05-0.09 % of the pixels clearly different, the noise of two runs). The M1 frame time hardly changes (pixel bound); the gain is graphics memory, mesh building on the main thread and the vertex load on phones |
| 307 | **512 px model textures** (the shrink tool `tools/models/shrink_textures.py`, the kit makes 512 from now on) | Start with all objects: 17.4 -> 9.8 s; texture memory 1320 -> 856 MB; closest zoom looks the same |
| 308 | **Shared texture files, warm-up, start budgets, ground in rounds** (see Start of the map) | The scene stands about 1 s after Continue (from a 7 s menu), 2.5 s cold; texture memory 856 -> 786 MB; cooked scene data 175 -> 50 MB |
| 310 | **Shadow maps of 1024 px per cascade** instead of 2048 | Graphics memory 857 -> 653 MB (the two shadow atlases were 6144 x 2048 and 4096 x 2048 each); default zoom 2.0/255 mean difference and 0.05 % of the pixels clearly different, closest zoom 0.97 and 0.00 %, zoomed out 3.2 and 0.26 % (the soft edge hides the resolution); frame time unchanged on the M1 |
| 311 | **Lower render resolution while the camera moves** (75 % of the pixel ratio, back to the full ratio 0.5 s after the last movement), **render targets given back after each change of size**, **sharp ground bakes only while the view is still** | Circle pan on the M1: 69 -> 43 ms per frame (14.5 -> 23 fps), frames over 100 ms 62 -> 13 of ~210; zoom 21.9 -> 35.8 fps; graphics memory after a forced GC 710 -> 653 MB (pan) and 804 -> 730 MB (zoom): the engine pools every render-target shape any frame has needed and never frees it, so the sizes of the zoom/pan states piled up. At rest nothing changes (full ratio) |
| 315 | **Cheaper ground bake**: the colour of a pixel is mixed in local variables with constant palette values (before: object fields and `Float64List` palettes), the hash of every noise gets its salt term once instead of per lattice point, a noise cell moving one step to the right keeps the two lattice values on the shared edge, the coarse relief rows are blended once per pixel row instead of once per pixel, and **the normal map of a sharp ground texture has a quarter of the pixels** (256 px for a 1024 px texture; it follows the smooth relief, computed straight from the height at 16 texels per tile) | Colour bytes are bit for bit the same (the pinned checksums of four chunks did not change). 1024 px chunk (Node, six chunks): 350 -> 255 ms, 256 px chunk 24 -> 22 ms. Graphics memory after a forced GC 653 -> 600 MB (the nine near chunks drop 5.2 MB each); the upload of a chunk reads back and mips a 256 px instead of a 1024 px normal image. Pictures: default zoom 0.13 of 255 mean difference and 0.02 % of the pixels clearly different, closest zoom 0.06 and 0.00 %. In the app's start profile (busy time of the first 14 s) the ground code takes 3.4 -> 3.2 s and the sharp ground near the camera is complete about 2 s earlier |
| 316 | **Render targets are given back only when the view has been still for 2.5 s** (before: 0.4 s after every change of the render size, so also in the middle of a drag or zoom), and a frame that took over 0.25 s does not end a movement that was going on (before: a stall longer than the 0.5 s settle time switched back to the full ratio and again to the low one) | M1, round 81, 12 s phases, one run each, frames over 100 ms of the page's animation frames: circle pan 20.9 -> 23.4 fps, 34 -> 16 slow frames of ~260; zoom 22.8 -> 26.4 fps (two more runs 28.8 and 24.3), 28 -> 17 slow frames. Time in `checkFramebufferStatus` during 14 s of zooming 950 -> 662 ms. Highest graphics memory of the pan and zoom phases 977 -> 948 MB; the memory at rest is the same as before (the release happens 2.5 s after the view came to rest). Travel over new ground does not change (17 fps, ~50 slow frames: the ground bakes dominate) |
| 318 | **The unused lighting features are compiled out of the lit shaders** (`hooks: user_defines: flutter_scene: lighting_features` and `flutter_city_frontend: flutter_scene_lighting_features` in `flutter_app/pubspec.yaml`: irradiance field, area lights, environment blending, parallax reflection, point and spot shadows, the PCSS and VSM sun filters, coloured shadow transmission and advanced AO are off; the sun with bilinear shadows and AO stay). With AO on the engine cannot use its lean lit shaders and drew every lit fragment with the full-size one that carries all of those | M1, round 81, window 2560 x 1326, ratio 2: **still map 59-65 -> 34 ms per frame (16 -> 29 fps)**, the cost of AO 30 -> 4 ms; circle pan 22.5 -> 35.2 fps (44 -> 28 ms), frames over 100 ms 21 -> 1; zoom 24.8 -> 42.8 fps (68 -> 21 ms), 24 -> 1 slow frames; the frames of the first seconds of a cold start 85 -> 53 ms; travel over new ground unchanged (27.5 -> 28.1 fps, the ground bakes limit it). Still map zoomed out by 6 / 3 notches 70 / 82 -> 42 / 50 ms, 5 notches in 44 -> 25 ms. The pictures are the same (0.02 of 255 at the default zoom, 0.00-0.06 at the others, the noise of two runs of one build). The shader bundles of the web build shrink by about 2 MB (base 2.7 -> 1.8 MB, canvas 2.3 -> 1.8, parallax 1.2 -> 0.7, materials 0.48 -> 0.21); the phones' builds get the same smaller shaders |
| 331 | **The 32 shared normal maps of 512 px are 256 px** (`tools/models/shrink_textures.py ... textures/normal_*.glb --max 256`; the 13 of 256 px are unchanged; the colour maps stay at 512) | M1, round 81: graphics memory after a garbage collection 600 -> 568 MB (-32 MB: 55 instead of 87 textures of 512 px with mips), embedded bytes of the normal maps 6.1 -> 2.3 MB. Pictures at the default zoom, 3 and 5 notches in: mean difference 0.27-0.33 of 255, 0.06-0.09 % of the pixels clearly different (two runs of one build: 0.00-0.02); side by side at the closest zoom nothing can be told apart. The start timeline does not change |
| 339 | **Plants of far chunks throw their shadow with a third, lighter model level** (`<name>_far2.glb`, 200-300 triangles, `lod=2` in the generator; the far model still draws them; `?fx=nofar2` gives the old behaviour) | The shadow tiles are drawn again while the camera moves (71 % of the frames of a travel; the engine keeps them only while the view stays inside the slack of the tile): per frame of a travel 3.05 -> 2.54 million triangles in the shadow pass (-17 %), a tile refresh 4.4 -> 3.5 on average and at most 13.1 -> 7.9. Frame times in motion: pan 23.8/24.6/22.9 against 24.2/21.6/23.2 fps, zoom 28.5/27.5/18 against 21/27/27, travel 17.7/19/15 against 17.1/13/16.9 (three runs each, the machine was busy: the gain is within the noise, the triangles are not). Pictures: default zoom 0.03 of 255 (0.02 % of the pixels clearly different), 3 notches out 0.21, 6 notches out 1.48 (0.14 %, speckle in the forests, side by side the same). At rest nothing changes (the tiles are kept): 600 MB, same frame time, same main-thread load |
| 347 | **A timer asks for the frames while the frame rate is limited** (`SceneView` in `onDemand` mode, one `requestFrame` per period; the clock and the step of a frame come from the wall clock) | The engine's own limit (`maxFrameRate`) can only put its ticker to sleep when the display delivers frames less than 25 ms apart; with a loaded graphics card (rAF at 30 Hz) it never sleeps. The scene did render only 10 times a second, but Flutter drew and composed the canvas at every display frame (29 a second, 18 of them without a render). Now exactly 10 frames a second at rest (trace: 120 animation frames in 12 s against 349), graphics process busy 99 -> 80 %, GPU tasks 1459 -> 1319 ms, main thread 32 -> 29 %; the picture is the same (0.07 of 255, two runs of the new build 0.01). **The main thread and the CPU do not fall by much, because the cost of the idle map is the 10 renders a second (about 27 ms of main thread each), not the frames in between.** Lowering the rest rate or making a render cheaper is what would change it. |
| 726 | **Only what is on the screen keeps the idle rate**: water, mills, boats and aircraft off screen (and water mesh hidden under land) no longer count as moving (see the section above) | Still view without water on screen: the limit goes from 6 to 2 renders a second on Low and from 10 to 3 on High and Medium. Software GL: Low 5.9 -> 2 (main thread 93 -> 35 %), Medium about 4.3 -> 3 (saturated before), High not measured. Pictures the same |

## Rejected or not needed

| Idea | Why not |
|------|---------|
| Shadow refresh `onDemand` | The engine already keeps cascade tiles while nothing changes (static signature); `onDemand` would freeze shadows of moving units and cascades that follow the camera. |
| Lower render resolution during fast rounds | Visible loss; only with the player's OK. |
| Cheaper shadow filter (`fixedPcf`, `pcss`, `vsm`) | The conclusion "no real saving" came from software GL. On a real GPU `bilinearPcf` saves ~15 ms (296, accepted). `fixedPcf` 73-78 ms (no gain over the default 73-86 ms), `vsm` 85-99 ms (worse). `pcss` not measured (its blocker search costs more taps). |
| Far models from distance 20 instead of 40 (`?fard=20`) | -17 ms (86 -> 69), but the trees look visibly lighter (mean difference 3.4 of 255, 5 % of the pixels; the birch and oak crowns thin out). 28 gives the same picture and no saving. A denser middle model (about 2,500 triangles) would be needed; that is asset work (Blender). |
| No small plants outside the centre chunk (`?detail=0`) | -15 ms, but grass is visibly missing around the centre chunk (mean difference 2.9 of 255). One ring (301) is the smallest ring with the same picture. |
| Cache of the value-noise lattice in the ground bake | Same pixels bit for bit (checksum of 16 chunks), but not faster: 109 against 114 ms per 512 px chunk (Node, same V8). The hashing is about 5 % of the bake; the rest is spread over the colour mixing and the coarse interpolation. Dropped. |
| Never giving the pooled render targets back (`?releasedelay=-1`) | Frame times like the release after calm (pan 23.5 fps, zoom 25.2), but 850 MB (pan) and 1004 MB (zoom) of graphics memory at rest against about 650: the pool keeps every size and every shadow atlas shape the view has been through. Dropped |
| Plants out of the camera depth prepass that ambient occlusion reads (a `PhysicallyBasedMaterial` subclass overriding `depthPrepassParticipates`, copies of the glb materials) | The copy is exact (with `fx=noao` 0.01 of 255 difference) but the frame only gets 2 ms faster (64 -> 62) and the picture changes (5.9 of 255, 3.6 % of the pixels clearly different, small plants only 3.9 / 1.5 %). The depth prepass of the plants is not what AO costs. Dropped |
| Ambient occlusion parameters (samples, detail, radius, mip, half or full resolution) | No effect on the cost: the depth pass over the plants and a fixed chain make the price (a full-resolution depth pass costs the same as a half-resolution one: the pass is limited by triangles, not pixels). |
| `shadowfilter=vsm`, `fixedPcf` | vsm 85-99 ms against 73-86 (worse); fixedPcf 73-78 (no gain). `bilinearPcf` is the one (296). |
| Metal system trace (`xctrace`) for the GPU timeline | Needs root; the tables stay empty without it. The pass timings come from the page-injected GL probe instead (`tools/realistic-map/measure/glprobe.js`). |
| Plant group size (2, 5 or 8 chunks per side instead of 3; `?group=N` while measuring) | No effect: 54-61 ms and a busy main thread of 25-26 % for every size (524-1004 meshes). The number of plant draw calls is not what the main thread spends its time on. |
| Ambient occlusion off beyond a view radius of 70 | -63 ms in the most expensive view (119 -> 56), but the picture is lighter and flatter (mean difference 6.9 of 255, 4 % of the pixels clearly different: the meadows and bush bases lose their shading). Visible, so no. |
| Switching bloom, depth of field, grading, vignette or fog off to save main-thread time | They cost nothing: busy 25-26 % with all of them off as well, 55-59 ms with and without. |
| Ground texture size by zoom (512 px, then 256 px for the near chunks when the view radius is over 44 or 74) | Visibly blurrier: a tile in the middle of the screen is 45 device pixels wide even at the zoom-out limit, a chunk there 720 px, so it needs its 1024 px at every zoom. Mean difference 3.8-5.4 of 255 with a clearly softer meadow. Only the distance counts. |
| Chunk meshes of 2 quads per tile everywhere beyond the first ring | Mountains turn into flat facets with hard dark shapes (the relief has a wavelength of about a tile). Chunks with mountains keep 8 within 44 tiles and 4 at least. |
| Freeing a ground texture at once (`gpuHost.releaseTexture`) | Not public: `flutter_scene` exports no call to free a single texture, and importing it from the private `scene_core` code would break with the next engine update. The textures are dropped and left to the browser. |
| `compressTextures: true` in the build hook (block-compressed model textures) | The web build transcodes them to ASTC in Dart on the main thread: 6 s of `transcode_astc.dart` in the first 12 s, and the start was not faster (all objects at 19 s). Smaller files (484 -> 308 MB cooked) but a worse start. |
| Pixel readback cache of baked ground pixels | Would hold ~8 MB per fine chunk for every kept chunk; the texture-object cache (281) gives the same result without main memory. |
| Measuring single effects (fog, ao, bloom, grade, vignette, focus) for savings | Each under 10 % in software GL; not worth quality loss. |
| The other model textures at 256 px (inventory of what is still 512 px: 32 shared building colour textures, 14 rock colour textures, 9 leaf card PNGs of oak, birch, bush and fern; everything else is already 256) | Not worth it. The rocks and leaf cards together would save about 24 MB of 600 and about 0.3 s of the load (the PNG inflate and the mip chains run before Continue with the usual menu time); the 45 MB of building textures are the only larger share, and at the closest zoom 512 texels per tile are 1.8 texels per pixel, 256 would be 0.9: visibly softer. Not tried; the normal maps (331) were the free part. |
| The shadow reach in steps (16 or 32 units) or fixed (`?shadowdist=110`) so that the cascade tiles stay valid while zooming | The tiles are not drawn again because the reach changes: with a fixed reach 65 of 113 probed frames of a zoom still draw a tile (63 of 114 with the continuous reach, 69 and 66 with steps 16 and 32), mean shadow pass 1.35 / 1.86 / 1.46 / 1.41 million triangles, frame times 44-48 ms in all four. The camera moving is what leaves the slack of a tile. Test build with `?shadowdist=` and `?shadowstep=`, removed. |
| A shorter reach of the sun's shadows (`shadowMaxDistance` cap 80 or 60 instead of 110; fewer plants in the farthest cascade tile, which is the tile that costs up to 13 million triangles per refresh) | The pictures change too much: at 6 notches out 3.2 of 255 (0.22 % of the pixels clearly different) with 80 and 3.9 (0.81 %) with 60, at 3 notches out 2.7 and 2.9; the shadows end earlier and the cascades are sharper everywhere (a test build with `?shadowdist=X`, since removed). The frame times at rest did not move (74 and 69 against 77 ms). |
| Render size cap 2.0 instead of 2.25 for displays with a ratio over 2.25 (`?pixelratio=2`; a window of 1280 x 700 emulated at ratio 3) | 40-43 -> 34-36 ms (-15 %), but a visible softening at 1:1 (mean difference 3.6 of 255, 1.2 % of the pixels clearly different; small plants and the stone of the buildings lose their edge). Only with the player's OK; phones are the ones that would gain. |
| A third level of far tree and bush models (leaf area about 8 instead of 18 for an oak, 250-300 triangles: `lod=2` in the generator) | Farthest zoom 41 -> 32 ms, but the crowns turn thin and spiky and the spruces on the mountain sparse (mean difference 6.7 of 255, 10.7 % of the pixels clearly different; 2.5 and 1.3 % at 3 notches, where most chunks are still near). The cost is the leaf area, and the density of the crown is what is seen. |
| Dropping the leaf cards deep inside the far crowns (they sit behind the outer ones) | Leaf area -20 % (far oak 18 -> 14.4, -33 % at the strongest setting), which is about 1.5 ms at the farthest zoom by the 0.9 ms per square unit above. Not built: too small for a change to the look of every tree. |
| Units' shadows off at the default zoom (`nounitshadow` in a test build) | Main thread 3.95-4.07 s busy per 12 s against 3.76: 7 %; frame time unchanged (33-35 against 32-33 ms). Not worth the loss. |
| One cascade or 512 px cascades as a cost lever | 2-4 and 1-3 ms (near the noise); the cost of the shadows is in the lit fragments, not in the maps. |

## Ideas queue (next first)

Closing note (2026-12-21): the ordered list of what is left is "Open ideas" in [HANDOVER.md](HANDOVER.md); this queue is the history of how it grew.

New first entries (2026-12-21): after row 318 look at what is next in the frame with the same method (switch a part off, read the pass list, read
the engine's own notes in the package's `skills/flutter_scene-performance`): the shadow atlas (about 12 ms before 318), the plants' colour pass (about 14 ms), and the
fixed part below that.

Further entries (2026-12-21): a fixed cascade count or a longer hold of the atlas shapes to stop the 100-200 ms hitch of a count change while zooming;
the leaf cards of the far models cut to the shape of the leaf (fewer discarded fragments per card).

Done and moved up: plant groups, objects and walls through shared instanced meshes, ground texture cache,
parallel layer start, shadow savings (grass, overlays, terrain, units), pixel ratio, idle and fast-round frame rates.

1. ~~Get a new real trace~~ Done, see "Real GPU". ~~Static shadow tiles, cheaper shadow filter, still-picture rate,
   one ring of small plants, thinner meadows zoomed out~~ Done (294, 296, 297, 301).
2. **Third tree level far away** (a flat or very light model for trees beyond the far distance, or a denser middle
   model so the far distance can come down from 40 to ~20): zoomed out the trees cost ~58 ms of 119 and `?fard=20`
   already saves 17 ms at the default zoom, but the present far model looks too thin there. Needs a modelling run
   (Blender, see `MODELS.md`); with `?fard=N` the effect can be tried the moment a model exists.
3. **Plants out of the ambient-occlusion depth pass** (up to ~24 ms): needs a material that opts out
   (`depthPrepassParticipates`, an internal engine member); the plant materials come from the glb files. Try for the
   small plants first (copy their few parameters into a subclass); check the contact darkening stays the same.
4. Per-instance culling of the trees in the engine (`RenderItem._outsidePlane`, the biggest single main-thread function in the
   steady state): bigger groups cull coarser, smaller groups mean more draw calls; measure both ways.
5. Moving objects with animation rigs (mill, boats, planes) are still own nodes and keep the map at 15 fps; check their count.
6. Look ahead: load chunks in the direction of travel. The ground bake itself is cheaper since 315 (350 -> 255 ms per 1024 px
   chunk); the rest is the nine value noises per pixel (see "Ground bake"); a bake in a web worker would need its own compiled script.
7. Idle even lower (for example 8 fps after 10 s of stillness): only if water and flags stay acceptable.
8. Real-GPU tuning of the shadow resolution and cascade split (needs a real device).
