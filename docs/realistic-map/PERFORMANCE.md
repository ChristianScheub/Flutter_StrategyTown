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

## Rejected or not needed

| Idea | Why not |
|------|---------|
| Shadow refresh `onDemand` | The engine already keeps cascade tiles while nothing changes (static signature); `onDemand` would freeze shadows of moving units and cascades that follow the camera. |
| Lower render resolution during fast rounds | Visible loss; only with the player's OK. |
| Cheaper shadow filter (`bilinearPcf`, `fixedPcf`, `pcss`) | Screenshots next to the default (`rotatedPoisson`) are indistinguishable, but all read about 16 texels per pixel, and the engine's shader already skips the filter where its probes agree (fully lit or fully shadowed): no real saving. |
| Pixel readback cache of baked ground pixels | Would hold ~8 MB per fine chunk for every kept chunk; the texture-object cache (281) gives the same result without main memory. |
| Measuring single effects (fog, ao, bloom, grade, vignette, focus) for savings | Each under 10 % in software GL; not worth quality loss. |

## Ideas queue (next first)

Done and moved up: plant groups, objects and walls through shared instanced meshes, ground texture cache,
parallel layer start, shadow savings (grass, overlays, terrain, units), pixel ratio, idle and fast-round frame rates.

1. **Get a new real trace / `?fps=1` screenshot** of the saved game and check the draw call numbers
   (`props`, `objects ... parts`, `walls`) and the per-frame time. Decide the next step from that.
2. Instance buffer uploads (`bufferSubData`) with `cullInstances` while the camera moves: bigger groups
   mean bigger uploads; check whether per-group culling by distance (hide groups outside the view) helps.
3. Third tree level far away (flat or very few triangles).
4. Moving objects with animation rigs (mill, boats, planes) are still own nodes; check their count.
5. Look ahead: load chunks in the direction of travel.
6. Idle even lower (for example 8 fps after 10 s of stillness): only if water and flags stay acceptable.
7. Real-GPU tuning of the shadow resolution and cascade split (needs a real device).
