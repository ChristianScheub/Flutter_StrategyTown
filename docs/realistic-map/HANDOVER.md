# Realistic map: performance work handover

The performance work moves to a machine with a real CPU and GPU (MacBook). This file is the
entry point; the history is in [PERFORMANCE.md](PERFORMANCE.md), the feature state in [STATUS.md](STATUS.md).

## Goal

Keep improving the speed of the realistic map (and the engine around it) **without a visible loss of
resolution or detail**. Measure first, then build, then measure again. Two target groups:
phones/laptops with a real GPU (main thread draw submission was the limit in the player's trace) and
laptops without a real GPU (software rendering, CPU does everything).

## State at handover

- All planned map features are merged. Performance PRs merged so far: see the "Accepted" table in
  PERFORMANCE.md (idle and fast-round frame caps, cascades by zoom, plant groups, instanced batching of
  buildings/units/walls, shadow savings, ground texture cache, parallel layer start, loading budget).
- Never measured on a real GPU. Last real trace (player's saved game): main thread 100 % busy at ~7 fps,
  75-85 % inside `canvaskit.wasm` (draw submission), GPU 30-75 % busy. Changes since then (batching,
  groups, cascades, caps) are not yet verified with a new trace.
- A software-GL A/B series (headless Chromium + swiftshader, base ~0.12 fps) was running and is not
  finished: repeat it (see "How we measure") instead of trusting any single number.
- Known user observation: 20 autopilot rounds take ~140 s on the realistic map vs ~20 s on the classic map.
  Not yet explained or fixed beyond the fast-round frame cap.

## First steps on the new machine

1. Build the web app (`flutter build web --release` in `flutter_app/`), serve `build/web`, open Chrome
   with `?fps=1` (see switches in PERFORMANCE.md). Load a late-game save.
2. Record a Chrome DevTools performance trace of ~30 s: idle, camera pan, zoom, fast rounds. Note fps,
   main thread busy %, GPU busy %, time in `canvaskit.wasm`. Put the numbers into PERFORMANCE.md under a
   new "Real GPU" heading (date, machine, scene, settings).
3. Use real CPU profiles (they work there, unlike in software GL) to find Dart hot spots.
4. A/B every idea with the address switches (`?fx=...`, `?cascades=N`, `?shadowres=N`, `?pixelratio=N`,
   `?idlefps=N`, `?fastfps=N`); repeat each variant twice.
5. Work through the "Ideas queue" in PERFORMANCE.md, plus whatever the traces show. Also check:
   does the engine skip `shadowsOnly` proxy meshes in the colour pass; the 140 s vs 20 s round gap.

## Working rules

- Code, comments, UI texts, commits, PR texts and docs in English; talk to the owner in German.
- No mention of tools or assistants in commits, code, comments, PR texts or docs; no co-author or
  "generated with" lines. Commits use the owner's git identity
  (`git -c user.name="Christian Scheub" -c user.email="christian.developer.app@gmail.com" commit`, also for merges).
- Stay in `flutter_app/lib/ui_scene/**`, `tools/models`, `docs/realistic-map`. Another line of work owns
  scenario/borders/start screens/game state/`tile_map`/`world_*`/`europe_*`/`game_*_screen`/`hud_nav`/
  save-load/recording/`iso_camera`/mini maps/`test/support`/workflows/`pubspec.yaml`: do not touch them.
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
