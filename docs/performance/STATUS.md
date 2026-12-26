# Europe 2020 performance: live status

This file is the memory of the speed-up work: the goal, who works on what and why, what was found. It is updated about every hour
(times are UTC). The measurements behind it are in [europe-2020-round-time.md](europe-2020-round-time.md).

## Goal and rules (set by the owner, 2026-12-23)

- **Goal:** with the autopilot playing the human's side on level `hard` (the owner's word; the app shows `hardRules` as "Hard" and
  uses it by default, so that is the level to measure: `-DSIDE=hardRules`, the tool's default),
  **20 rounds take at most 7 s** and **40 rounds at most 14 s** on the development VM, all computer turns and the app's own pauses
  included. After the goal is reached the work goes on until the owner says stop.
- **The goal holds in the late game too** (owner, 00:51): for example rounds 80-100, with many more units, buildings, wars and trade,
  not only the first rounds. The late game is the harder and primary mark.
- **Which game:** the Europe 2020 game as the owner plays it - very many buildings, many units (mostly from rounds 2-3 on), many
  opponents (36 countries). Small games (one against one) do not count.
- **The computer opponents are on `hard`** (owner, 12:25): `hardRules` on both sides is the case that counts, above all the late
  game (rounds 80-130). `easy` opponents are a side value from now on.
- **The run of the game must not change.** Same seed, same game: checksums per round, the determinism gate and the tests.
  The set-up (buildings, resources, units) stays.
- The problem is felt on Android and iOS; web-only remedies (dart2wasm) are not wanted.
- **Every 1 % counts** (owner, 09:36): several of them add up. A gain too small to time is proven by the instruction count
  (`packages/game_core/tool/europe_instructions.sh`, repeats to about 0.001 %): from about 0.3 % of the instructions it is worth a
  pull request, if the code stays simple, the game is unchanged and alternated timed runs are not slower.
- Pull requests may be merged by the coordinating session after reading the diff, with green CI and equality evidence.
- New tasks go to a free cloud session or a new one (Sonnet). No two workers on the same files.

## The benchmark

`packages/game_core/tool/europe_prof.dart`, native (AOT), Europe 2020, seed 1, side `hardRules`. **Correction 03:25:** every row
below before that time (except the two of 12-22) was measured with `-DSIDE=hard`, which is "Adaptive AI", not the app's "Hard". The
times are close (see the 03:21 rows).

```
dart compile exe -DROUNDS=20 tool/europe_prof.dart -o /tmp/goal && /tmp/goal      # also -DROUNDS=40
```

The opponents' level of the owner's game is not known. `easy` is what a new scenario game starts with; `-DLEVEL=hardRules` is tracked
beside it (it costs 2-3 times as much).

Total = the compute it prints **plus** the app's waits, which the tool does not spend: `TurnService.breath` (16 ms x 37 per round) and the
`pace` between rounds of "Run N rounds" (600 ms, `mode_provider.dart`). Not included yet: the recording's checksum per round (the app records
every game, the tool does not) and the drawing of the map.

| When | Game | Build | VM load (4 cores) | Compute | Waits | Total | Goal |
|---|---|---|---|---|---|---|---|
| 12-23 00:45 | rounds 1-20, easy | main `16835ff6` | ~12.7 | 16.4 s | 23.8 s | **~40 s** | 7 s |
| 12-23 00:46 | rounds 1-40, easy | main `16835ff6` | ~13 | 48.3 s | 47.6 s | **~96 s** | 14 s |
| 12-23 00:48 | rounds 101-120, easy (4 300 units) | main `16835ff6` | ~12.3 | 69.4 s | 23.8 s | ~93 s | (tracked) |
| 12-23 00:55 | rounds 81-100, easy (3 000 units, 24 wars) | main `16835ff6` | ~8-12 | 48.3 s | 23.8 s | **~72 s** | 7 s |
| 12-23 00:55 | rounds 81-120, easy | main `16835ff6` | ~8-12 | 109.9 s | 47.6 s | **~157 s** | 14 s |
| 12-23 01:42 | rounds 1-20, easy, logs off as in the app | main `d2d7f697` (436, 439, 440, 441) | idle | 6.7 s | ~0.6 s | **~7.4 s** | 7 s |
| 12-23 01:42 | rounds 1-40, easy | main `d2d7f697` | idle | 16.4 s | ~1.3 s | **~17.7 s** | 14 s |
| 12-23 01:42 | rounds 81-100, easy | main `d2d7f697` | idle | 26.9 s | ~0.6 s | **~27.5 s** | 7 s |
| 12-23 01:49 | rounds 1-20, easy | main `e58cd4bc` (through PR 448) | idle | 5.0 s | ~0.6 s | **~5.7 s: reached** | 7 s |
| 12-23 01:49 | rounds 1-40, easy | main `e58cd4bc` | idle | 13.1 s | ~1.3 s | **~14.4 s: 0.4 s over** | 14 s |
| 12-23 01:49 | rounds 81-100, easy | main `e58cd4bc` | idle | 21.4 s | ~0.6 s | **~22 s: ~3x over** | 7 s |
| 12-23 02:10 | rounds 1-20, easy | main `3f0bc426` (through PR 451) | idle | 4.6 s | ~0.6 s | **~5.2 s: reached** | 7 s |
| 12-23 02:10 | rounds 1-40, easy | main `3f0bc426` | idle | 11.7 s | ~1.3 s | **~13.0 s: reached** | 14 s |
| 12-23 02:10 | rounds 81-100, easy | main `3f0bc426` | idle | 19.0 s | ~0.6 s | **~19.7 s: ~2.8x over** | 7 s |
| 12-23 02:58 | rounds 1-40, easy (3 alternating runs) | main `3454cc18` (through PR 454, with the slowdown of PR 457) | idle | 14.7 / 15.1 / 17.0 s | ~1.3 s | ~16-18 s: over | 14 s |
| 12-23 02:58 | rounds 1-20, easy | `d213c9d5` (the same with PR 457's list views taken back) | idle | 4.1 / 4.2 / 5.0 s | ~0.6 s | **~4.7-5.6 s: reached** | 7 s |
| 12-23 02:58 | rounds 1-40, easy | `d213c9d5` | idle | 10.2 / 11.0 / 12.1 s | ~1.3 s | **~11.5-13.4 s: reached** | 14 s |
| 12-23 03:00 | rounds 81-100, easy (2 alternating runs) | `d213c9d5` | idle | 16.6 / 18.2 s | ~0.6 s | **~17-19 s: ~2.5x over** | 7 s |
| 12-23 03:15 | rounds 1-20, opponents `hardRules` | main `4a89cd85` | idle | 9.3 s | ~0.6 s | **~9.9 s: over** | 7 s |
| 12-23 03:15 | rounds 1-40, opponents `hardRules` | main `4a89cd85` | idle | 32.4 s | ~1.3 s | **~34 s: ~2.4x over** | 14 s |
| 12-23 03:15 | rounds 81-100, opponents `hardRules` | main `4a89cd85` | idle | 64.3 s | ~0.6 s | **~65 s: ~9x over** | 7 s |
| 12-23 03:22 | rounds 1-40, easy (3 runs) | main `4a89cd85` | idle | 9.8 / 10.0 / 9.9 s | ~1.3 s | **~11.2 s: reached** | 14 s |
| 12-23 03:21 | rounds 1-20, **side `hardRules`**, opponents easy (3 runs) | main `4a89cd85` | idle | 4.0 / 4.1 / 4.5 s | ~0.6 s | **~4.7-5.1 s: reached** | 7 s |
| 12-23 03:21 | rounds 1-40, side `hardRules`, opponents easy (3 runs) | main `4a89cd85` | idle | 10.5 / 10.8 / 11.1 s | ~1.3 s | **~12 s: reached** | 14 s |
| 12-23 03:21 | rounds 81-100, side `hardRules`, opponents easy | main `4a89cd85` | idle | 19.9 s | ~0.6 s | **~20.5 s: ~2.9x over** | 7 s |
| 12-23 03:50 | rounds 1-20 / 1-40 / 81-100, opponents easy | main `16f2f076` | ~1 | 3.7 / 9.0-9.3 / 18.2-19.1 s | 0.6 / 1.3 / 0.6 s | **~4.3 / ~10.5 / ~19-20 s: reached / reached / ~2.8x over** | 7 / 14 / 7 s |
| 12-23 03:55 | rounds 1-20 / 1-40 / 81-100, opponents `hardRules` | main `16f2f076` | ~1 | 8.6 / 28.6 / 66.7 s (old `4a89cd85`, same run: 70.5 s) | 0.6 / 1.3 / 0.6 s | **~9.2 / ~30 / ~67 s: over** | 7 / 14 / 7 s |
| 12-23 05:00 | rounds 1-20 / 1-40 / 81-100, opponents `easy` (2 alternating runs each) | main `93120394` (through PR 470); before: `16f2f076` | own runs only | 3.5-4.0 / 8.8-9.1 / 14.8-16.0 s (before: 3.5-3.6 / 8.9-9.0 / 15.8-17.4) | 0.6 / 1.3 / 0.6 s | **~4.1-4.6 / ~10.1-10.4 / ~15.4-16.6 s: reached / reached / ~2.3x over** | 7 / 14 / 7 s |
| 12-23 05:00 | rounds 1-20 / 1-40 / 81-100, opponents `hardRules` (1-40: 2 runs; 81-100: 1 run) | main `93120394`; before: `16f2f076` | own runs only | 7.5-7.9 / 24.0-25.4 / 45.8 s (before: 7.9-8.2 / 26.9-27.0 / 62.0) | 0.6 / 1.3 / 0.6 s | **~8.1-8.5 / ~25-27 / ~46 s: ~1.2x / ~1.9x / ~6.6x over** | 7 / 14 / 7 s |
| 12-23 05:52 | rounds 1-20 / 1-40 / 81-100, opponents `easy` (1 run each, back to back) | main + PR 475 (with 474); before: `93120394` | own runs only, VM just restarted | 3.2 / 7.8 / 14.2 s (before: 3.4 / 8.7 / 15.9) | 0.6 / 1.3 / 0.6 s | **~3.8 / ~9.1 / ~14.8 s: reached / reached / ~2.1x over** | 7 / 14 / 7 s |
| 12-23 05:52 | rounds 1-20 / 1-40 / 81-100, opponents `hardRules` (1 run each) | main + PR 475; before: `93120394` | own runs only | 6.3 / 20.6 / 41.8 s (before: 7.3 / 23.5 / 42.6) | 0.6 / 1.3 / 0.6 s | **~6.9 / ~22 / ~42 s: reached (barely, one run) / ~1.6x / ~6x over** | 7 / 14 / 7 s |
| 12-23 06:55 | rounds 1-20 / 1-40 / 81-100, opponents `easy` (1 run each, alternated with the older build) | main through PR 479; before: main + PR 475 | own runs only; VM 15-20 % slower than at 05:52 | 3.7 / 8.5 / 16.5 s (before, same hour: 4.1 / 9.6 / 18.1) | 0.6 / 1.3 / 0.6 s | **~4.3 / ~9.8 / ~17 s: reached / reached / ~2.4x over** | 7 / 14 / 7 s |
| 12-23 06:55 | rounds 1-20 / 1-40 / 81-100, opponents `hardRules` | main through PR 479; before: main + PR 475 | same | 7.3 / 24.5 / 48.8 s (before, same hour: 7.4 / 24.5 / 50.2) | 0.6 / 1.3 / 0.6 s | **~7.9 / ~26 / ~49 s: ~1.1x / ~1.8x / ~7x over** | 7 / 14 / 7 s |
| 12-23 07:58 | rounds 1-20 / 1-40 / 81-100, opponents `easy` (1 run each, alternated with the older build) | main `4021523e` (through PR 483); before: through PR 479 | own runs only | 3.3 / 7.9 / 13.5 s (before, same hour: 3.4 / 8.0 / 13.7) | 0.6 / 1.3 / 0.6 s | **~3.9 / ~9.2 / ~14 s: reached / reached / ~2x over** | 7 / 14 / 7 s |
| 12-23 07:58 | rounds 1-20 / 1-40 / 81-100, opponents `hardRules` (2 alternating runs each) | main `4021523e`; before: through PR 479 | own runs only | 5.3 / 16.8-17.2 / 36.0-36.1 s (before: 5.5-6.3 / 17.9-19.9 / 42.1-42.4) | 0.6 / 1.3 / 0.6 s | **~5.9 / ~18 / ~37 s: reached / ~1.3x / ~5x over** | 7 / 14 / 7 s |
| 12-23 09:59 | rounds 1-20 / 1-40 / 81-100, opponents `easy` (2 alternating runs each) | main `17edf43a` (through PR 490); before: `4021523e` | own runs only, load 1.0-1.5 | 3.0-3.3 / 7.3-7.9 / 12.8-13.5 s (before, same hour: 3.1-3.2 / 7.4-7.7 / 13.6-13.7) | 0.6 / 1.3 / 0.6 s | **~3.8 / ~8.9 / ~14 s: reached / reached / ~2x over** | 7 / 14 / 7 s |
| 12-23 09:59 | rounds 1-20 / 1-40 / 81-100, opponents `hardRules` (2 alternating runs each) | main `17edf43a`; before: `4021523e` | same; the VM slowed in the second late run (both builds) | 5.0-5.6 / 17.2-18.9 / 36.8-43.8 s (before: 5.3-6.0 / 17.7-19.5 / 38.6-43.5) | 0.6 / 1.3 / 0.6 s | **~5.9 / ~19 / ~41 s: reached / ~1.4x / ~6x over** | 7 / 14 / 7 s |
| 12-23 10:58 | rounds 1-20 / 1-40 / 81-100, opponents `easy` (2 runs each, alternated) | main `a08d0d83` (through PR 497); before: `17edf43a` | own runs only, load 0-1.2 | 2.9-3.1 / 7.4-7.6 / 13.3-14.2 s (before, same hour: 3.6-4.0 / 8.7-9.0 / 13.5-14.3) | 0.6 / 1.3 / 0.6 s | **~3.6 / ~8.8 / ~14 s: reached / reached / ~2x over** | 7 / 14 / 7 s |
| 12-23 10:58 | rounds 1-20 / 1-40 / 81-100, opponents `hardRules` (2 runs each, alternated) | main `a08d0d83`; before: `17edf43a` | same; the VM slowed in the second late run (both builds) | 4.9-5.6 / 17.1-18.3 / 34.4-41.6 s (before: 5.5-5.6 / 17.8-18.2 / 37.8-45.3) | 0.6 / 1.3 / 0.6 s | **~5.9 / ~19 / ~39 s: reached / ~1.4x / ~5.5x over** | 7 / 14 / 7 s |
| 12-23 11:45 | rounds 1-20 / 1-40 / 81-100, opponents `easy` (2 runs each, alternated) | main `ad23d201` (through PR 504); before: `a08d0d83` | own runs only | 3.0-3.8 / 7.4-8.7 / 13.3-15.0 s (before, same hour: 3.0-3.5 / 7.4-8.9 / 14.5-16.0) | 0.6 / 1.3 / 0.6 s | **~4 / ~9 / ~15 s: reached / reached / ~2x over** | 7 / 14 / 7 s |
| 12-23 12:10 | rounds 1-20 / 1-40 / 81-100, opponents `hardRules` (1-20 and 1-40: 6 alternated pairs; late: 2) | main `ad23d201`; before: `a08d0d83` | own runs only | 5.3-6.3 / 17.5-20.8 / 37.7-39.0 s (before: 4.9-6.6 / 16.8-21.0 / 36.4-42.2) | 0.6 / 1.3 / 0.6 s | **~6.4 / ~21 / ~39 s: reached / ~1.5x / ~5.5x over** | 7 / 14 / 7 s |
| 12-23 12:30 | rounds 81-106 / 107-120 / 121-130, both sides `hardRules` (1 run, `SECTIONS=true`) | main `428a8d12` | own run only | ~2.1 / ~8.2 / ~10.8 s **a round** (81-100: 42 s; 101-120: 127 s) | - | **~6x (81-100) to ~25-30x (from round 111) over** | 7 s per 20 rounds |
| 12-22 | rounds 1-20, side `hardRules`, opponents `easy`, before PR 436 | main `5a5fcde1` | idle | ~10 s | 23.8 s | ~34 s | |
| 12-22 | rounds 1-20, side and opponents `hardRules`, before PR 436 | main `5a5fcde1` | idle | ~27.5 s | 23.8 s | ~51 s | |

The load inflates the compute by roughly half. What the goal needs on an idle machine: the waits nearly gone (they alone are more than
three times the goal) and the compute about halved for 20 rounds, about 2.5 times faster for 40.

## Work items

| # | Topic | Why | Who | Branch / PR | State (UTC) | Expected gain |
|---|---|---|---|---|---|---|
| 1 | AI view and threat model: group by owner once | a planning view asks 30+ owners, each time over all buildings | local agent (finished) | PR 436 | merged 00:25 | ~20 % compute early (one JS run on a loaded VM); late unmeasured |
| 2 | Site score, building counts, event log only on request, pauses in time slices, pace to 16 ms, lookup by id, round digest | waits were 24 s per 20 rounds; site search and log early | local agent (finished) | PR 441 | **merged 01:32** (diff reviewed, CI green) | waits 23.8 s -> about 0.6 s per 20 rounds (arithmetic); compute ~10 % early (unmeasured) |
| 3 | Territory patched after a build command instead of rebuilt | `Territory.of` 15 % early | local agent (finished) | PR 440 | **merged 01:02** (diff reviewed, CI green, 5 608 patched territories equal a fresh build) | ~5 % of compute (estimate) |
| 4 | Military module; wall and building hits without rebuilding the building list; free-site counts; attack targets | 39 % of the countries' time late | cloud `session_01R2eVWXYaePEET1n43qtZvr` | PR 439 | **merged 01:03** (diff reviewed, CI green) | rounds 101-105: military 5.3 -> 3.8 s, countries 2.7 -> 2.4 s a round (measured by the session) |
| 5 | Path search context, end of round, recording checksum | path 8-10 %, round end up to 14 % with fog | cloud `session_01R2eVWTbsyaaREDdt1biC5F` | PR 446 | **merged 01:46**; checksum left as is (not worth it, 6-11 ms) | countries+end ~10 % early, context share 10.8 -> 2.7 % (measured by the session) |
| 6 | Analysis: garbage, redraw of map and HUD, save/autosave, selective autopilot, `_nextLandmark`, more | find the next items | cloud `session_01R2eVWToPmGExZVHnPG8LWW` | report | **final report 01:10**, items handed out (11-13) | - |
| 7 | The human's side on `hard` (the network player) | 63 ms a round early, 423 ms around round 100 | cloud `session_01R2eVWWvaCmjzmWZmykAkyV` | PR 445 | **merged 01:44** | side: -13 % early, -8 % late (measured by the session) |
| 8 | Memory: `TileMap` kept every earlier map; then the `TileTable` copy | 3 GB at round 101 | cloud `session_01R2eVWWJ5yro3kpZYUPCvJE` | PR 443, PR 451 | **merged** (01:45, 01:52) | peak memory 2 794 -> 1 051 MB at rounds 101-105 (measured by the session) |
| 9 | Late-game profile, rounds 80-100: hot spots, how far behaviour-neutral work can get | the goal holds there, about 8x less compute is needed | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | report only | started 00:51 | - |
| 10 | Follow-ups from item 4; buildings-by-owner index and `roundYield` cache (D); military target lists (E) | late round end; diplomacy caps | cloud `session_01R2eVWXYaePEET1n43qtZvr` | PR 450, 455, 466 | all **merged**; E **dropped** (its ceiling is 1.3 %) | 466: round end about -40 % late, ~3 % overall (my alternating runs) |
| 11 | Redraw of the map after each state change: name-sign pieces, far picture, layout of all buildings | classic map ~200 ms a frame after a change (debug widget test) | cloud `session_01R2eVWXYiLB8AxCaqDQ26Rj` | PR 448 | **merged 01:46** (diff reviewed: same pixels) | territory view 62 -> 16 ms, far picture 85 -> 30 ms, layout 25 -> 10 ms (widget test/AOT) |
| 12 | Small items: auto-upgrade look-up, cached territory sources, autosave packing in an isolate, one autosave at a time, landmark count | each found in the profile | cloud `session_01R2eVWUwRjfBDVHs2osFKm9` | PRs 442, 444, 447, 449 | **all merged** (01:45-01:51) | ~260 ms less on the main isolate per save; the rest small |
| 13 | `getBuildingAt` index (autopilot workers 133 ms at round 102) | full scan per call | cloud `session_01R2eVWXYaePEET1n43qtZvr` | `claude/perf-military-2` | added to item 10 (01:11) | selective autopilot only |
| 14 | `ThreatModel._reachable`: path probes to closed land at peace fail at once | ~1.7 s of ~23 s in rounds 81-100 | - | PR 460 (closed) | **dropped** (02:09): gains nothing since PR 446; PR 460 closed unmerged | - |
| 15 | `Territory.of`, fog view per command, territory owners | 10-12 % of JS time | cloud `session_01R2eVWTbsyaaREDdt1biC5F` | PR 457, PR 459 | 457 merged (list views taken back in PR 438); 459 **closed** 04:16: no measurable native gain | none measured |
| 16 | More redraw work per state change and frame (motion, land tint, theme, picture, walls, HUD counts) | left over after PR 448 | cloud `session_01R2eVWXYiLB8AxCaqDQ26Rj` | PR 452, PR 456 | **both merged** (02:18, 02:39) | layout 10 -> 4 ms, far picture 30 -> 14 ms (widget test proxies, measured by the session) |
| 17 | Diplomacy pact/alliance pass and opinions | 19 % of the hard side, more in countries | cloud `session_01R2eVWWvaCmjzmWZmykAkyV` | PR 454 | **merged 02:48** (diff and conflict resolution reviewed, CI green) | countries -4 % late, -5 % early (measured by the session, AOT) |
| 18 | Allocations and garbage collection | GC + runtime ~30 % of the late profile | cloud `session_01R2eVWUwRjfBDVHs2osFKm9` | PR 453, next F prototype | 453 **merged** (02:30, the red apk job was a 429 from Maven) | allocations -12 %, work -6 % (measured by the session) |
| 19 | Remaining memory (0.7-1 GB at round 101) | phones; garbage collector work | cloud `session_01R2eVWWJ5yro3kpZYUPCvJE` | PR 463 | **merged 03:38** (diff reviewed) | peak memory 434 -> 328 MB at rounds 101-105 (session); speed unchanged (3 alternating runs: 40 rounds 9.8 vs 10.0 s, rounds 81-100 20.0 vs 20.1 s) |
| 20 | `PerceptionTracker.of` answers the last state again | prototype said ~-8 % late | cloud `session_01R2eVWTbsyaaREDdt1biC5F` | PR 459 | **dropped** 04:16: native rounds 81-90 7.0 -> 6.8 s, fog 7.7 -> 8.0 s, noise (session, 3 alternating runs) | - |
| 21 | Per-owner index for AI view buildings and units; yields cached on the player's own group; military per-target lists from a grid | late-game profile | hard/diplomacy and military sessions | after items 10, 17 | ordered 02:22 | -5..10 % each (estimates) |
| 22 | Chunked copy-on-write unit/building lists | every command copies 9-70 KB, GC | cloud `session_01R2eVWUwRjfBDVHs2osFKm9` | - | **dropped** (02:29): at most 2 % to gain, the prototype was 13-16 % slower on reads | - |
| 25 | Needless filter/append copies in hot paths | follow-up of item 18 | cloud `session_01R2eVWUwRjfBDVHs2osFKm9` | PR 458 | **merged 02:48** | within noise |
| 23 | Mutable core / incrementally kept aggregates | the route the profiler first saw to 3x+ late | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | - | **dropped** (03:34): no measurable gain in 5 interleaved runs | - |
| 24 | Simulation in a worker isolate | redraws would not add to the rounds on a phone | cloud `session_01R2eVWUnePtkbLg9edPdVjv` | - | **measured, not built** (02:49): state copy 60-360 ms; net -0.7..+1.3 s per 20 rounds | none worth the cost |
| 26 | Totals-only score for the ranking in the HUD | ~87 of ~530 UI samples | cloud `session_01R2eVWXYiLB8AxCaqDQ26Rj` | - | **dropped** (03:13): the cost was item 30 | - |
| 27 | `ThreatModel.assess` and the breach search | ~80 ms a round late | cloud `session_01R2eVWWvaCmjzmWZmykAkyV` | PR 465 | **merged 03:49** | breach search -12 %, whole rounds not measurably |
| 28 | Caches for what the AI recomputes although it (almost) never changes | computer countries are 83 % of a late round | cloud `session_01R2eVWUwRjfBDVHs2osFKm9` | PR 464 | **merged 03:40** (the big one was item 30) | ~2.5 % (session) |
| 29 | Why strong computer players (`hardRules`) cost ~4x late | 64 s for rounds 81-100 | cloud `session_01R2eVWToPmGExZVHnPG8LWW` | report | **done 03:46**: 2.7x the units, and every upgrade makes a new building list that voids the per-list caches | items 31-35 |
| 30 | `countrysideCityOf`: cities grouped by owner once per area | every farm, mine and camp looked through all 304 cities | cloud `session_01R2eVWXYiLB8AxCaqDQ26Rj` | PR 461 | **merged 03:27** | 20 rounds: work -9 %, round end 400 -> 165 ms in all (AOT, side `hard`, 3 alternating runs, session) |
| 31 | Incomes and workshop bonuses kept per owner across builds and upgrades | ~17 % of a late `hardRules` run | cloud `session_01R2eVWXYaePEET1n43qtZvr` | PR 466, PR 475 | **both merged** (475 05:52, diff reviewed, CI green) | 475: late `hardRules` 43.7 -> 41 s (-6 %, AOT alternating, session) |
| 32 | String keys in `Diplomacy.relation`, sets rebuilt in the hunt module, views/casts in hot paths | late profile | cloud `session_01R2eVWUwRjfBDVHs2osFKm9` | PR 470 | **merged 04:32** (diff reviewed) | ~2 % late `hardRules` (AOT, 3 alternating pairs, session) |
| 33 | `DiplomacyOpinion` strength sums; reach probe without copying the state | late profile | cloud `session_01R2eVWWvaCmjzmWZmykAkyV` | PR 468 | **merged 04:28** (diff reviewed) | computer countries -2.5 % late (AOT, 4 alternating pairs, session) |
| 34 | `TerritoryExpulsion.settle` after every border-affecting command | 3.6 % of late `hardRules` | cloud `session_01R2eVWTbsyaaREDdt1biC5F` | PR 473 | **dropped**: the owner cache in `settle` and the memo (0 of 5 400 hits) gain nothing | none |
| 35 | Linear building look-up in the upgrade command | 1.6 % of late `hardRules` | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | PR 469 | **closed** 04:20: no measurable gain | - |
| 36 | What the app adds while "Run N rounds" plays | the phone | cloud `session_01R2eVWXYiLB8AxCaqDQ26Rj` | - | **measured** (widget-test proxy); no redundant redraws; more needs a visible change, **owner asked** | A: redraw once a round, ~1/6-1/4 of total in the proxy |
| 37 | Front building and the cost of attack commands | where the military time is (military session) | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | PR 472 | **closed** 05:00: tile index follow, no measurable gain | - |
| 38 | Inlining hints for small hot functions | late profile | cloud `session_01R2eVWUwRjfBDVHs2osFKm9` | - | **dropped 04:45**: 6 alternating AOT pairs, 11.22 -> 11.13 s, noise | - |
| 39 | New late-game profile on the newest main | direct the next items | cloud `session_01R2eVWToPmGExZVHnPG8LWW` | report | **done 04:41** (through PR 470): 81-100 37.9 s `hardRules`, 12.6 s easy (one run each, its machine) | items 40-43, ~10 % `hardRules`, ~8 % easy (estimates) |
| 40 | `hasLibrary` from the player's own buildings | 2.4 % late `hardRules` | cloud `session_01R2eVWXYaePEET1n43qtZvr` | PR 471 | **merged 05:00** (diff reviewed) | ~2 % (estimate) |
| 41 | `closedOwners` cache, cheaper `settle`, `CityArea._reuse` by changed entries, shared built-tile set in the hunt module | upgrade commands are the biggest command cost | cloud `session_01R2eVWTbsyaaREDdt1biC5F` | PR 473 | **merged 06:28** (diff reviewed, CI green): the first and third; `settle` and the hunt set gained nothing | ~2 % late `hardRules` (AOT, 3 alternating runs, session) |
| 42 | What-if path of `FrontBuilder._wallSite` builds a whole territory | 3.3 % late `hardRules` in the profile | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | - | **dropped** 05:00: measured 1.3 %, at most 0.8 % to share, and a wall does change its own tile | - |
| 43 | Fewer map look-ups and string comparisons at the biggest callers | SDK symbols: map look-up 4.5 %, `String.==` 4 % (late, perf) | cloud `session_01R2eVWUwRjfBDVHs2osFKm9` | PR 474 | **merged 05:21** (diff reviewed, CI green) | `easy` 5.21 -> 5.03 s (4 AOT pairs, session); `hardRules` no clear gain |
| 44 | Allocations counted by site (VM service), the biggest ones cut | GC + runtime 24-30 % of late rounds | cloud `session_01R2eVWWvaCmjzmWZmykAkyV` | PR 477 | **closed 06:02**: typed-array bytes -19 %, but no measurable AOT time (5 `easy`, 8 `hardRules` pairs); shared scratch buffers risky | none measured |
| 45 | Compiler settings of the AOT build | never tried; behaviour-neutral by nature | cloud `session_01R2eVWWJ5yro3kpZYUPCvJE` | report | **done 06:24, not adopted**: `--optimization_level=3` -3.6 / -2.0 % (`easy` / `hardRules`) for +3.9 MB `libapp.so` (+1.3 MB zipped); with inlining thresholds -5.7 / -5.2 % for +21.6 MB (+6.8 MB). Desktop AOT, no APK built, no phone timing | available if the owner wants the size cost |
| 46 | Military module broken down and repeated work cut | the biggest block: 23 % of late `hardRules`, 28 % easy | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | report | **done 05:05**: no repeated work large enough; about 40 % of the block (hard) and over half (easy) is applying commands | item 47 |
| 47 | What one command costs: caches rebuilt from scratch after a move or attack follow the previous list | the lever behind item 46 | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | PR 476 | **merged 05:53** (diff reviewed, CI green): tile index follows a removal, war memo 64 | `easy` -4 % (median of 14 AOT pairs, session); `hardRules` none. Per 20 late `hardRules` rounds: 11 654 upgrades 4.8 s, 57 448 moves 3.0 s |
| 48 | Fastest way to copy the unit and building lists | `sublist` is 4.5 % under moves and 3.3 % under upgrades | cloud `session_01R2eVWXYaePEET1n43qtZvr` | - | **dropped 05:56**: nothing beats `sublist(0)` (AOT microbenchmark, 8k-20k) | none |
| 49 | What the app adds per command apart from drawing (recording, checksum, listeners) | the tool measures the game core only, the owner waits in the app | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | report | **done 06:16**: about 25 ms a round, inside the noise (flutter test, JIT, rounds 81-100, 3 alternating runs; per round: recording checksum ~14 ms, digest 2-3 ms, listeners 1 ms). No autosave per round | none to gain |
| 50 | Upgrade, training and planning modules | 6.0 + 1.8 + 1.9 s of 38 s late `hardRules` | cloud `session_01R2eVWUwRjfBDVHs2osFKm9` | PR 479 | **merged 06:46** without the border skip (it could change a game; a test showed it): AGI exit and tower rank memo | ~1 % (profile, not measured alone) |
| 51 | Inside the diplomacy module | 6.5 of 38 s late `hardRules`, 3.5 of 12.6 s easy | cloud `session_01R2eVWXYaePEET1n43qtZvr` | PR 480 | **merged 07:15**: opinions kept across offers, research race asked per player, partner sort and the holder's wars once | diplomacy -10 %, total ~1.5 % late `hardRules`; `easy` unchanged (session, 4 alternated AOT pairs) |
| 52 | Tile index of buildings with flat arrays | 27 % of all list allocations (item 44) | cloud `session_01R2eVWWvaCmjzmWZmykAkyV` | - | **dropped 06:03**: the regroup costs ~0.25 % of a late `hardRules` round (3.4 of 1 400 ms) | none |
| 53 | Overall equality check: current main against `f44a67b8` (before the speed-ups), long games | many merged PRs since the last full check | cloud `session_01R2eVWWvaCmjzmWZmykAkyV` | report | **done 06:19: identical in every round** (`4117d64`; side `hardRules`: `easy` 120, `hardRules` 110, fog 60, seed 2 100 rounds; side `hard`/`easy` 100). Tool games only, no save/load or UI paths | - |
| 54 | The computer's hunt module | 2.5 of 38 s late `hardRules`, nobody looked inside | cloud `session_01R2eVWTbsyaaREDdt1biC5F` | PR 481 | **merged 07:16**: shore tiles kept with the rival's land; the set of built tiles taken over between building lists | hunt -30 %, ~2 % of 90 `hardRules` rounds (session, 3 alternated AOT runs) |
| 55 | Per-country AI view construction | `AiView._owners` 1.3 % and filters of a new country's view (item 47) | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | branch `claude/perf-aiview-owners`, no PR | **dropped** 06:41: 16 AOT pairs, mean -0.7 % | none |
| 56 | Time of applying commands against deciding them (replay), and whether any behaviour-neutral way gives 2x | the small items no longer get there | cloud `session_01R2eVWToPmGExZVHnPG8LWW` | report | **done 06:55**, see the finding below | no behaviour-neutral 2x found |
| 57 | VM garbage-collector settings | GC + runtime 24-30 % | cloud `session_01R2eVWWJ5yro3kpZYUPCvJE` | report | **dropped** 07:45: old-generation growth settings give -3 to -6 % with 1.5-2x the peak memory, and a Flutter release build cannot set them (engine source read, not tried on a device) | none |
| 58 | Applying MoveUnit and UpgradeBuilding | 3.4 + 2.8 s of the 30 s late `hardRules` on the analysis machine | cloud `session_01R2eVWTbsyaaREDdt1biC5F` | PR 486 | **merged 08:34** (one of two apk runs failed on a Maven 429, the other passed on the same commit): dam lookups by tile, border check remembers the last answer | at most ~1 % (session); settle -14 % |
| 59 | The planning pass (`findBreach`, land flood, threat model) | largest block on the deciding side | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | PR 482 | **merged**: breach search window 256 -> 512 (static arrays 3 -> 13 MB of memory; 384 would be about half) | ~3 % `easy` late (14 AOT pairs, faster in 9; findBreach 7.2 -> 4.3 % by profile); `hardRules` no difference (session) |
| 60 | Applying Attack, and the round end | 1.2 + 1.2 s | cloud `session_01R2eVWUwRjfBDVHs2osFKm9` | PR 483 | **merged 07:47**: tower fire asks only the tiles in range; applying Attack: nothing worth cutting | round ends 1.31 -> 0.57 s over rounds 81-100 (4/4 pairs, session); whole run within noise |
| 61 | Old against current main again, with save and load | "without behaviour change" has to hold for everything merged | cloud `session_01R2eVWWvaCmjzmWZmykAkyV` | report | **done** 07:45: `f44a67b8` against main through PR 481 identical in every round (side `hardRules`; computers `easy` and `hardRules`, fog off and on, two seeds, 100 rounds each; save and load after round 50 with fog) | not covered: the app's `SaveCodec` storage, recordings, UI |
| 62 | Threat model, weakest neighbour, food balance | 3.6 + 1.9 + 1.2 % of an `easy` late run | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | - | **dropped** 08:00: together at most ~1 % of an `easy` late run, below what alternated runs can show. Side finding: `String.==` is 3.6 % of the run (owner ids compared in many loops) | none |
| 63 | Fresh late-game profile: what is still repeated work | the old list is used up | cloud `session_01R2eVWToPmGExZVHnPG8LWW` | report | **done** 08:24: little left above 1 %; three small items (68), one medium (69) | - |
| 64 | Applying the diplomacy commands | propose ~0.5 s of the late rounds | cloud `session_01R2eVWUwRjfBDVHs2osFKm9` | - | **dropped** 08:00: all diplomacy commands are 0.22 % of 100 `hardRules` rounds (perf); the cost is in deciding, see item 67 | none |
| 65 | Keeping the research race | follow-up of item 51 | cloud `session_01R2eVWXYaePEET1n43qtZvr` | PR 484 | **closed without merge** 07:55: no measured gain | none |
| 66 | Rounds 21-40 with `hardRules` computers | the nearest miss: rounds 1-40 ~18 s, goal 14 s | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | - | **done** 08:01: 1-40 `hardRules` 14.8 s of computing on the session's machine; no PR. Found: `_allyFirst` runs a whole planning pass per country without an ally (7 % of rounds 21-40), passed to item 67; training choices at most ~1.5 % | see item 67 |
| 67 | Offering pacts, alliances and deals (`_offerPactsAndAlliances` 8.4 %, `_offerDeals` 1.8 % of 100 `hardRules` rounds) | the largest single block found since item 51 | cloud `session_01R2eVWUwRjfBDVHs2osFKm9` | - | **dropped** 08:02: 5.7 of the 8.1 % are the planning pass for the war target, which writes the computer's memory (cannot be cut to the target alone); sorting and opinions are already kept per call | ~1 % removable, below the noise |
| 68 | Strike module guard without missiles; `_opponentsOnly` kept; building by id without a linear search | 2.4 % + ~1.2 % + ~0.5 % late | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | PR 489 | **merged 09:18**: strike module stops early without missile and silo, opponents' picks kept, building by id | strike 3.1 -> 0.3 % and picks 1.3 -> 0.6 % of a late `hardRules` profile; no visible change in 8+8 timed runs (noise) |
| 69 | Keeping the dam crossing of the hunt module | 261 calls for 15 (country, goal) pairs, 2.5 % of `hardRules` | cloud `session_01R2eVWXYaePEET1n43qtZvr` | PR 488 | **merged 09:18** (one of two apk runs failed on a Gradle download, the other passed): 32 kept fills instead of 8; up to ~8 MB more memory | hunt 1.75 -> 1.30 s of ~35 s (3 alternated AOT runs, session) |
| 70 | The recording's checksum at every round end | ~14 ms a round in the app (item 49), not seen by the tool | cloud `session_01R2eVWWJ5yro3kpZYUPCvJE` | PR 490 | **merged 09:29** (diff reviewed, CI green; same values) | round end in the app, rounds 81-100: ~15 -> ~12 ms easy, ~21.5 -> ~18.5 hardRules, ~71 -> ~22 with fog (session, AOT, 3 alternated runs); the tool does not see it |
| 71 | Old against current main again (after PRs 482-489) | "without behaviour change" has to hold | cloud `session_01R2eVWWvaCmjzmWZmykAkyV` | report | **done 09:50: identical** in all 100 rounds of 10 setups (`f44a67b8` against `0fe181e`; computers `easy`/`hardRules`, fog off/on, seeds 1 and 2, save and load with fog) | - |
| 72 | Redraw only what changed: keep the border paths, rebuild only the parts of the screen whose data changed | owner's question 09:25; the whole `GameScreen` rebuilds on every state change (about 27 ms build/layout against 6 ms paint, debug proxy) | cloud `session_01R2eVWXYiLB8AxCaqDQ26Rj` | PR 492 | **merged 10:07** (diff reviewed, CI green). Rebuilding fewer widgets would not pay (see findings) | UI-thread time of 20 rounds 2.06-2.12 -> 1.79-1.89 s (session, AOT Linux profile build, 3 alternated runs); wall time unchanged within noise |
| 73 | False invalidations: caches keyed on a whole list that rebuild the same value after a move or upgrade | 57k moves and 11.6k upgrades per 20 late rounds throw caches away | cloud `session_01R2eVWTbsyaaREDdt1biC5F` | PR 494 | **merged 10:22** (diff reviewed, CI green); rest: `identical()` casts and re-counting the dropped items | ~0.15 s of 33 s late (session); all cache builds together ~4.8 s, only `CityArea` being made anew (~0.3 s) is waste left |
| 74 | Lazy planning pass: keep every memory write, compute the pure parts only when read (reported 09:34: only `netFood` is pure and unread, 0.8 % late, 1.8 % early) | the war-target pass is ~6 % of a `hardRules` run (items 66, 67) | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | - | ordered 09:30 | unknown |
| 75 | What the human's own side costs late, and what of it is avoidable | one country that may be far larger than the others | cloud `session_01R2eVWXYaePEET1n43qtZvr` | - | **closed 09:36**: the side is 1.4-1.5 % of a late run with `hardRules` computers, 5.5-6 % with `easy`; nothing worth cutting | none |
| 76 | Top callers of `String.==` | ~3.6 % of a late run | cloud `session_01R2eVWUwRjfBDVHs2osFKm9` | PR 502 | **merged 11:14** (diff reviewed, CI green) | -3.3 % instructions `easy` late; timed rounds 81-100: `easy` 10.38 -> 9.87 s, `hardRules` 26.01 -> 24.88 s (session, 4 pairs each) |
| 77 | During "Run N rounds" draw the map once per round; no animations meanwhile | **owner decided** (visible change approved; game unchanged) | cloud `session_01R2eVWXYiLB8AxCaqDQ26Rj` | PR 495 | **merged 10:26** (diff reviewed, CI green); follow-up: the realistic map style keeps its own clock | map paints 45-50 -> 21-23 and UI-thread time 1.53-1.81 -> 1.33-1.38 s per 20 rounds (session, AOT Linux profile, not a phone); wall time unchanged within noise |
| 78 | Inner loops of path search and land floods | under the biggest self times | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | PR 497 | **merged 10:41** (diff reviewed, CI green); follow-up (lazy far tables of the enter cache) being counted | -0.65 % instructions (session, counted) |
| 79 | Count instructions instead of timing (valgrind, `dartaotruntime --deterministic`) | VM timings vary 15-20 %, so gains of 1 % were dropped as noise | coordinator | branch `claude/nice-dijkstra-r30eou` | built 09:40; rounds 1-5: 11 051.95-11 052.26 million in five runs | none itself; lets small gains be kept |
| 80 | Build the small savings dropped as noise: `netFood` only when read (item 74), offer sorting and opinions (67), research race (65, PR 484), weakest neighbour and food balance (62) | owner: every 1 % counts | cloud `session_01R2eVWWJ5yro3kpZYUPCvJE` | - | **merged** (PRs 510, 519, and the tower sum in 523); session archived 13:57 | ~0.3-1.8 % each (earlier profile shares) |
| 81 | The same for: inlining hints (38), allocations (44, PR 477), `PerceptionTracker` (20, PR 459), building look-up (35, PR 469) | owner: every 1 % counts | cloud `session_01R2eVWUnePtkbLg9edPdVjv` | - | **done 10:05, nothing to build**: inlining, allocation arrays and `PerceptionTracker` all under 0.3 % of instructions or worse; found ~0.7 % in `identical()` on generic types (passed to items 73, 76) | none itself |
| 82 | Every candidate of at least 0.3 % of the instructions (callgrind), report only | the next round of small gains | cloud `session_01R2eVWToPmGExZVHnPG8LWW` | report | **done 10:34**: 12 candidates, handed out as items 84-87 | estimates, not additive: `freeSitesOf` ~6 % early; several of 1-3 % |
| 83 | Recordings and the app's saves across versions (old game_core against current) | not covered by item 71; the owner's saves must stay valid | cloud `session_01R2eVWWvaCmjzmWZmykAkyV` | report | **done 10:41**: saves and recordings old <-> new identical (computers `easy` fog off/on, `hardRules` fog on, 100 rounds, save and load); not covered: device storage, IndexedDB, UI | - |
| 84 | VM stubs and runtime entries of a late run | hidden costs found by item 81 (`identical()` on generic types) | cloud `session_01R2eVWUnePtkbLg9edPdVjv` | PR 500 | **merged 11:05** (diff reviewed, CI green); more candidates of item 82 in a second PR | -6.18 % instructions late, -2.66 % early (session, counted) |
| 85 | Hunt module (built set, kept land), `Tactics._enemiesAtWar`, `MilitaryModule._anyAt` | callgrind analysis (item 82) | cloud `session_01R2eVWXYaePEET1n43qtZvr` | PR 506 | **merged 11:55** (diff reviewed, CI green); `_enemiesAtWar` and `_anyAt` left (no safe cut) | -0.69 % instructions late `hardRules` (counted); timed no difference |
| 86 | `DoctrineChooser` strength of rivals, `TrainingModule._fighters` | callgrind analysis (item 82) | cloud `session_01R2eVWWJ5yro3kpZYUPCvJE` | PR 510 | **merged 12:20** (diff reviewed, CI green) | -0.50 % instructions late `hardRules`, -0.21 % late `easy` (counted) |
| 87 | Tile scan of the research and economy modules (`MapScan.nearestReachable`) | callgrind analysis (item 82) | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | - | **closed 10:52**: `nearestReachable.check` without path calls is 1.4 %, no safe change of 0.3 % or more | none |
| 88 | Allocation sites by bytes in rounds 81-100 | garbage collection is a large share of the run | cloud `session_01R2eVWToPmGExZVHnPG8LWW` | report | **done 11:07**: ~60 % of allocated bytes (late `hardRules`) are copies of the unit and building lists, no neutral fix known; rest handed out as items 92-94 | ~3-4 % of instructions in total for the rest (estimate) |
| 89 | Old against current game again after the merges of the morning (PRs 492-497) | several speed changes since the last run | cloud `session_01R2eVWWvaCmjzmWZmykAkyV` | report | **done 12:02**: 10 setups identical per round, saves and recordings cross-read (main through PR 497 against `f44a67b8`) | - |
| 90 | Fighters listed once per state, garrison and campaign look-ups, sea-landing tiles, free city sites | small repeated questions | cloud `session_01R2eVWXYaePEET1n43qtZvr` | PR 496 | **merged 10:41** (diff reviewed, CI green) | -3.6 % instructions late `hardRules` (session, counted) |
| 91 | GC settings alone (bigger new generation and others), and what a release build can set on Android and iOS | garbage collection is a large share of the run | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | report | **closed 11:56**: a release build can set only the old heap size (Android manifest), which changes no speed here; iOS nothing | 0 (settings alone: a few % at most, cannot be shipped) |
| 92 | Allocations in `ai_view.dart` | item 88 | cloud `session_01R2eVWUwRjfBDVHs2osFKm9` | PR 507 | **merged 11:55** (diff reviewed, CI green) | -7.8 % instructions late `easy` (counted); timed within noise |
| 93 | Path search buffers, double allocation in training, army strengths, diplomacy keys | item 88 | cloud `session_01R2eVWTbsyaaREDdt1biC5F` | - | **merged 13:48** (PR 517, -2.6 % instr late hard); path session now on `new _Context` | 0.3-1 % (estimate) |
| 94 | `ResearchRules.yieldMultiplier`/`canTrain`, `trainableUnits` list | item 88 | cloud `session_01R2eVWWJ5yro3kpZYUPCvJE` | - | **merged 13:18** (PR 514) | 0.3-0.4 % each (estimates) |
| 95 | Do not copy the whole unit/building list on every change | the owner asked | cloud `session_01R2eVWToPmGExZVHnPG8LWW` | report | **done 11:28**: a copy costs ~10 us per 8 600 entries, one per command; a chunked class changes in 0.25 us but random reads go 0.63 -> 2.46 ns | at most ~4 % of a late round (own test with one extra copy: median ~5 %, noisy) |
| 96 | Full scans of the unit and building lists per command | follow-up of item 95 | cloud `session_01R2eVWToPmGExZVHnPG8LWW` | report | resumed 12:43 (report only) | - |
| 97 | Rebuild the unit and building lists so that a change copies only a small part | **owner decided** (11:32): every percent counts, late games have 200+ units per player and 40+ opponents | cloud `session_01R2eVWToPmGExZVHnPG8LWW` | - | **closed 12:43, not built**: the cause of the slowdown is reading elements through the new list class (~+10 s of 140 s), the copies saved are ~-3 s; without it ~70 files in `game_core` would need retyping | at most ~4 %, several days |
| 98 | Fresh callgrind ranking after the morning's merges (late and early, `easy` and `hardRules` computers) | the profile has moved | cloud `session_01R2eVWXYaePEET1n43qtZvr` | report | ordered 11:46 (ETA about 13:30) | - |
| 99 | Counts by type follow single changes; the tracker answers a repeated state at once | callgrind | cloud `session_01R2eVWTbsyaaREDdt1biC5F` | PR 509 | **merged 12:00** (diff reviewed, CI green) | -0.80 % instructions late `hardRules` (counted) |
| 100 | City names kept, landmarks by table, `homeless` answered at once | item 84 follow-up | cloud `session_01R2eVWUnePtkbLg9edPdVjv` | PR 508 | **merged 11:55** (diff reviewed, CI green); territory items dropped (under 0.5 % inclusive) | -1.9 % instructions late, -1.1 % rounds 1-40 (counted) |
| 101 | Why rounds 101-120 on `hard` take about three times as long as 81-100 | the owner plays past round 100 against `hard` | cloud `session_01R2eVWUnePtkbLg9edPdVjv` | - | **done** (stealth units; fixed by PRs 513, 520) | unknown |
| 102 | Memory in rounds 101-130: share of garbage collection, allocation sites that grow | same window | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | - | report not finished; session archived 13:57 | - |
| 103 | Old against current game over 140 rounds `hardRules`, seeds 1/2, fog off/on | earlier checks ended at round 100 | cloud `session_01R2eVWWvaCmjzmWZmykAkyV` | report | **done 13:03** for main `428a8d1`: all 4 setups identical over 140 rounds; repeating with PRs 512/513 | - |
| 104 | War code of the AI (military, strike, siege, air, fleet, covert, hunt, defence, tactics) in rounds 101-130 | late games are full of war | cloud `session_01R2eVWUwRjfBDVHs2osFKm9` | PR 513 | **done 13:49** (PRs 513, 520) | **-41 % of rounds 101-120** (timed, 2 pairs: 83.1 -> 49.4 s, 76.6 -> 45.0 s) |
| 105 | `front_builder._wallSite` (6 % inclusive) and the flood in `ai_plan.landReachable` (2.6 %) | item 98 | cloud `session_01R2eVWXYiLB8AxCaqDQ26Rj` | - | flood **merged 14:26** (PR 524, -0.9 % instr to round 100); `_wallSite` needs `path_finder` (passed to the path session) | unknown |
| 106 | `Tactics._enemiesAtWar`, `MilitaryModule._withinReach`, `UpgradeModule._buildingById`, `garrison_rules` | item 98 | cloud `session_01R2eVWXYaePEET1n43qtZvr` | - | **merged 14:2x** (PR 523, recovered from the session transcript and re-checked) | ~1-2 % each (ranking) |
| 107 | Path search contexts rebuilt per move (`new _Context`), `_BuildingIndex._follow`, `_sameBlockers`, `Diplomacy.hasPassage` | items 98 and 104: ~13 % of rounds 101-120 | cloud `session_01R2eVWTbsyaaREDdt1biC5F` | PR 528 | **merged 15:20** (blocked tiles kept with stealth units on the map); now profiling rounds 101-130 | ~-20 % of rounds 101-120 (timed, 3 alternating pairs) |
| 108 | Building tile index, upkeep sums, `game_state` name/id look-ups, `city_area` | item 98 | cloud `session_01R2eVWUnePtkbLg9edPdVjv` | - | **merged** (PR 522) | ~1-3 % each (ranking) |
| 109 | Drawing during an autopilot run on the web: raster, scene painter, border and mini map repaints | owner's Chrome profile: ~27 % of the run | cloud `session_01R2eVWXYiLB8AxCaqDQ26Rj` | PRs 526, 531 | **526 merged 15:06** (held map kept as one image), **531 merged 15:42**; now the world picture / mini map | web, software GL, 15 rounds: raster 25 -> 12 s, run 53 -> 41 s (526); ~20 ms a round (531) |
| 110 | The recording's checksum at round end on the web, same values | owner's Chrome profile: ~80 ms a round, 5 % | cloud `session_01R2eVWWvaCmjzmWZmykAkyV` | - | **merged 13:48** (PR 518, same values; browser checksum ~10-30 % faster) | up to ~4 % of a web run (estimate) |

Not allowed by the rules (change the run or not wanted): running the countries in parallel, dropping the diplomacy module's planning pass,
dart2wasm.

## Findings so far

- **Main `d0074389` (16:0x, PRs through 531), own VM, `hardRules` both sides, one run:** rounds 81-100 36.9 s, 101-120 49.4 s,
  121-130 33.7 s (14:2x: 39.5 / 67.0 / 45.2 s); rounds 1-20 5.0 s, 1-40 16.2 s. Same last checksums (rounds 40 and 130).
- **Busy end turn button (PR 527, merged 15:39):** while the computers played, its gold pulse asked for a frame at every pump
  (test), beside the spinner's 16 a second. No pulse while busy now; the spinner steps once a second (owner: may be ugly).
  The effect on a round's time is not measured.
- **Main with PRs 522 and 523 (14:2x, own VM, `hardRules` both sides, one run):** rounds 81-100 39.5 s, 101-120 67.0 s,
  121-130 45.2 s (13:50: 41.7 / 73.7 / 53.5 s), same last checksums (rounds 40 and 130).
- **Lesson:** a stopped cloud session loses local commits (`unpushed_work: false` was wrong for two of them). Look at the
  branch and the transcript before archiving, and have workers push early.

- **Main `bc6a68b4` (13:50, PRs 513-520), own VM, countries and side `hardRules`, one run each:** rounds 81-100 41.7 s,
  101-120 73.7 s, 121-130 53.5 s (12:30 build: 42.1 / 127.4 / 107.8 s), same last checksum 759188221. Rounds 1-20
  4.6-5.7 s, rounds 1-40 16.1-19.1 s (three runs).

- **Owner's Chrome profile (13:00, web build `809a80d9`, autopilot Full/Hard, late Europe game, ~75 rounds in ~117 s of samples):**
  computer turns 52 % (~860 ms a round), GPU raster 14 %, map painting 8 %, other UI 5 %, GC 5 %, recording checksum 5 %
  (~80 ms a round; not part of the native benchmark), rest ~11 %. About 13 frames a second are drawn during the run.

- About 85-90 % of the compute is the 35 computer countries; each is small, the number of them and the quadratic "per owner x everything" parts add up.
- Around round 100 the diplomacy module's planning pass (every non-allied country is an opponent) and the military dominate.
- With `hardRules` opponents, diplomacy (~44 %) and upgrade commands (territory rebuild) dominate early (item 2).
- A wall or tower hit rebuilt the whole building list and forced a territory recheck (found twice, item 4).
- `ListChanges` hints are often missing; an `identical()` prefix test against the kept list is far cheaper than re-checking entry fields (item 3).
- dart2wasm is 1.65x faster for the engine but web only; not wanted.
- Checked and dropped: dart2js type tests (under 1 % in release), repeated `AiView` construction, upgrade and expansion modules on their own.
- **Measure natively (AOT), old and new in alternation.** A JS build said PR 457 was 17-23 % faster; natively it was about 30 %
  slower over 40 rounds, because `UnmodifiableListView` in place of `List.unmodifiable` makes shared list reads slower.
- Single timings on the VM vary by about 20 %; only alternating runs of two builds are comparable.
- Garbage-collector settings: a larger young generation brings nothing (rounds 81-100: 17.0 s default, 18.0 s with 16-64 MB; 1 MB:
  31.3 s). Only the AOT snapshot with `dartaotruntime` takes VM flags, a `compile exe` binary ignores them.
- `perf` works on the VM (apt `linux-tools-generic`) with `dart compile aot-snapshot` + `dartaotruntime` (symbols resolve).
- The late profile is flat (no app function above 2 % self time).
- Chunked lists: slower (13-16 %) than the plain copies they replace. Worker isolate: copying the state costs more than it hides.
- **The app does not play the tool's game** (item 49, verified in the code): `UnitFactory.createUnit` draws a game id, and the app
  calls it just to read a unit's name or facts (`round_digest.dart:172`, `training_runner.dart:277`, `plan_panel.dart:144`,
  `action_panel_3d.dart:183` and `:898`, `model_icon.dart:73`), some of them while building the screen. The two part at the end of
  round 1; with `UnitSpecs.of(type).name` in the round digest the checksums are identical (session). Changing it changes which
  game a seed gives in today's app, so **the owner is asked**.
- **Drawing is not in the table above** (item 72, AOT Linux profile build): 20 rounds cost about 2 s of UI-thread time on the VM.
  The widget framework is only ~1 ms per state change; the rest of the build is working out what to show (territory view ~30 %,
  yields, ranking and territory questions ~30 %, scene layout ~17 %). Drawing once a round (item 77) halves those too.
- Pre-existing quirk (session, PR 479 work): whether a unit stranded outside a command (event, elimination) is moved by a
  later command depends on which territories are cached, so it can differ after a load or with fog of war. Not changed.

### What the goal is up against (measured 06:55, item 56)

Rounds 81-100, main `4ba28e0`, side `hardRules`, AOT, the analysis session's machine (faster than the coordinator's VM). The
accepted commands were logged and replayed without any computer logic (checksums equal in all 20 rounds).

| Computers | live | deciding | applying the commands | round ends | decisions free | commands free |
|---|---|---|---|---|---|---|
| `hardRules` (91 534 commands) | 30.4-30.8 s | 68 % | 27 % (7.9-8.3 s) | 1.2 s | ~9.8 s (3.1x) | 1.37x |
| `easy` (41 855 commands) | 10.0-10.9 s | 75 % | 23 % (2.3-2.5 s) | 0.3 s | ~3.5 s (2.9x) | 1.3x |

- Garbage-collector pauses are 8-10 % of the wall time, not the 24-30 % said before (those were CPU samples over all threads).
- For `hardRules` the same 91 534 commands have to be carried out: applying them alone is more than the 7 s of the goal. With
  unchanged behaviour and set-up, further caching is estimated at 1.1-1.3x (not measured). Reaching the goal late would need
  the AI to do less (planning or military not every turn) or a smaller set-up: **the owner's decision**.
- Rounds 21-40 with `hardRules` computers (item 66): `_allyFirst` asks every country without an ally for a whole
  `AiPlan.decide` each turn. Asking only when needed would save most of it but changes games (the planning pass writes the
  computer's memory). A form that keeps the writes is being looked for.
- Candidate for the owner's decision, behaviour-changing (items 66, 67): ask a country's planning pass for its war target
  only when an offer really depends on it, or every other round. About 6 % of a `hardRules` run.
- Where applying a command goes (item 58, late `hardRules`): MoveUnit ~55 us, ~40 of it copying the unit list (8 000);
  UpgradeBuilding ~290 us, ~120 copying the building list (17 000), ~135 borders. `sublist` is already the fastest copy.
  Cutting it needs another way of keeping the lists in `GameState`: a large change, not done.

## Hourly log

- **00:45** Hourly job set up (minute 45). Baseline measured. Status asked from all workers.
- **00:50** Goal corrected by the owner to 7 s (20 rounds) and 14 s (40 rounds); game clarified (Europe 2020). Local agents reported (items 2, 3);
  cloud sessions not yet.
- **00:52** Owner: keep going on his behalf, small savings count too. New cloud session for the `hard` side (item 7).
- **02:46-03:05** Merged PRs 453, 455-458 and 454 since the last round. Found that PR 457 slowed the native build; took the list
  views back (PR 438), checks: easy 120 rounds and fog 60 rounds identical to the base. New tasks: items 26-28. No status yet
  from the military and memory sessions.
- **03:06-03:26** PR 438 (slowdown fix) merged. Redraw session found item 30. `hardRules` measured. PR 459 sent back. Small AiView
  items closed (all list filtering together only ~6 %). No status yet from the military and memory sessions.
- **03:27** The autopilot's level in the app is `hardRules` ("Hard"); measured with it, and old against new over 100 rounds with
  side `hardRules`: checksums identical. Military session answered (D next). Memory session: no answer yet.
- **03:27** PR 461 merged (item 30).
- **03:38** PR 463 merged (memory). Rounds 81-100 on `498285e1` (side `hardRules`, easy): 18.8 / 20.2 / 21.2 s, round end about
  1.0-1.2 s of it (1.4 s before PR 461).
- **03:45-04:10** PRs 461, 463-466 merged (all with green CI and equality evidence; native timings where speed was claimed). Analysis
  found why `hardRules` computers are so expensive (items 29, 31). Mutable core dropped. All other sessions have a new item. The
  owner is asked about redrawing once a round (item 36).
- **04:16** PR 459 closed: no native gain. Territory session goes on with item 34.
- **04:20** PR 469 closed (no gain); the profiler session goes on with item 37.
- **04:28** PR 468 merged (item 33).
- **04:32** PR 470 merged (item 32).
- **04:39** `AiView.myBuildings` on the new index: no gain (session, 11 alternating pairs). Likely cause, sent to the military
  session: `BuildingsByOwner` regroups all buildings when one is added or removed.
- **04:43** New profile (item 39) handed out as items 40-42. Its linear-lookup item was not passed on: PR 469 measured no gain.
- **04:45** `vm:prefer-inline` gives nothing: the hot small functions are SDK ones; only fewer calls help (item 43).
- **05:00** Hourly round. Measured main against the state before PRs 466/468/470: late `hardRules` 62.0 -> 45.8 s, late easy
  about -7 %, checksums identical in all four setups. PR 471 merged; PR 472 closed (no gain). New: items 44 and 45.
- **05:01** Item 42 dropped; the profiler session takes the military module (item 46).
- **05:05** Military module analysed (item 46): the lever is the cost of a command, not the decisions (item 47).
- **05:21** PR 474 merged (item 43).
- **05:55** Hourly round. PRs 475 and 476 merged. Early rounds: `easy` within the goal, `hardRules` rounds 1-20 just within
  it (6.9 s, one run). Late `hardRules` ~42 s. Profiler and military sessions got items 49 and 48.
- **05:58** Item 48: the list copy cannot be made cheaper, only fewer or smaller copies would help. The military session takes
  the diplomacy module (item 51).
- **06:02** PR 477 closed (item 44): fewer allocations did not show as time. Its top sites were passed to the sessions that
  own the files (items 41, 51, 52).
- **06:16** Item 49: apart from drawing, the app costs hardly more than the game core. Found the id draws in the app's UI code.
- **06:19** Overall check: all merged speed-ups together play the same game as before them.
- **06:24** Item 45: compiler flags give 2-6 % for a larger app; not adopted.
- **06:28** PR 473 merged (items 34, 41).
- **06:55** Hourly round. PRs 473 and 479 merged since 05:55. Alternated runs against the 05:52 build: late `easy` -9 %,
  late `hardRules` -3 % (one run each). The VM is slower this hour. New: items 56, 57.
- **06:55** Item 56: deciding against applying measured; no behaviour-neutral factor of 2 found.
- **07:58** Hourly round. PRs 480-483 merged. Own alternated runs: late `hardRules` 42.1-42.4 -> 36.0-36.1 s (-15 %, more
  than the sum of what the sessions measured one by one), late `easy` unchanged within noise. `hardRules` rounds 1-20 now
  reach the goal. New: items 62-65.
- **08:47** Hourly round. PR 486 merged (~1 %). Item 68 built, its PR follows. The returns are small now: the late
  profile has nothing of its own above about 7 % (moving units, which is mostly the list copy), and the last five merges
  gave 1-2 % each.
- **09:30** Owner asked why the map is redrawn regularly. Answer: two screen updates per round (the player's turn, then the computers)
  plus animations; painting is the smaller part, rebuilding the screen the larger one. The estimate of 1/6-1/4 for
  redrawing once a round (item 36) comes from a debug widget test and is probably too high for a release app. Item 72 ordered.
- **09:30** Owner: wait for the redraw measurement and go on. PR 490 merged (item 70). Items 73-76 ordered with separate files.
- **09:35** Owner: with the autopilot running, draw the map once per round (answers the question of item 36). Item 77 ordered.
- **09:36** Owner: even 1 % counts. Instruction counting built (item 79); dropped small savings are taken up again (items 80, 81).
  Item 74 reported (not worth it then), item 76 reported (list first), item 78 ordered (inner loops of path search).
- **09:46** Hourly round. PRs 490 and 491 merged. Measured through PR 490 against PR 483: `easy` late about -4 %, `hardRules`
  late -2 % (within the VM's noise), checksums identical. Items 71 (identical) and 75 (nothing there) finished; PR 492 open.
  New: items 82 and 83.
- **10:26** PRs 492-495 merged. The owner's "draw once a round" is in (item 77). Correction: the second paint per round was the
  "turn running" flag, not the player's own turn. Item 84 found two costly spots; item 81 closed with nothing.
- **10:36** The callgrind analysis (item 82) found 12 candidates; handed out as items 84-87, one owner per file.
- **11:00** Merged PRs 496, 497, 498. Main through PR 497 against PR 490, checksums identical: rounds 1-20 with `easy`
  computers about 20 % less compute, late `hardRules` about 8-9 % less in both pairs, late `easy` unchanged.
  Items 83 and 87 closed; 88 (allocations) and 89 (equality again) ordered.
- **11:14** PRs 499-502 merged. Item 88 (allocations) done; items 91-94 handed out; territory candidates of item 88 to item 84's
  session, the `_idIndex` rebuild to item 85's.
- **11:33** PR 504 merged. Owner decision: rebuild the lists (item 97); first a measured trial.
- **12:12** Hourly round. PRs 505-509 merged, PR 510 reviewed. Item 97 trial: the chunked list does not pay; not built. Items
  89 and 91 closed. Timing of main through PR 504 against PR 497: within the VM's noise (rounds 1-20 `hardRules` looked
  10 % slower in 2 pairs, 6 pairs: no difference; instructions -1.4 %). Item 98 (fresh ranking) ordered; the next work for
  the free sessions comes from it.
- **12:27** Owner: plays against `hard` computers; keep analysing and speeding up, late game first. Items 101-104 ordered, item 97
  gets a cause search. PRs 510 and 511 merged. The hourly task's text names `hard` as the case that counts.
- **12:30** Own run of rounds 81-130 `hardRules`: a step at round 107 (about 2 s -> 7-11 s a round): the air war with stealth units.
  Items 102 and 104 found the same cause independently: the list of seen units is made anew after every command.
- **12:55** Hourly round. PR 513 (conceal, -41 % of rounds 101-120) reviewed; its one red check is a Maven Central 429 in the apk
  job (re-run). Item 97 closed. Items 105-108 handed out from the fresh ranking (item 98).
- **13:10** Owner sent a Chrome profile and a screenshot of idle armies. Items 109 (drawing) and 110 (checksum) ordered. A separate
  session (`session_01R2eVWTWtLP4pu3o83KN9jC`, not part of the performance work, changes behaviour on purpose) improves what the AI
  does with idle armies in peacetime; its pull request is not merged without the owner.
- **13:56** PRs 514 and 516-520 merged since the last entry. The owner: too many sessions, hard to follow. From now on at most
  three working sessions: drawing (item 109), path search (`new _Context`), and the owner's AI request (idle armies, not merged
  without the owner). The stealth-scan and the old review session are archived; the others wrap up within 30 minutes and are then
  archived. An equality run on the merged main is still out.
- **14:47** Sessions: drawing (109), path search (`new _Context`), AI idle armies (idle fighters 40 -> 28 % by its count, tests
  running, no PR yet). PRs 522-524 merged, none open. Six sessions archived at 13:57 while still running; the two changes they
  had not pushed were recovered into PR 523.
- **15:45** Hourly round. PRs 526-528 and 531 merged, none open. Late game measured anew (above): rounds 101-130 about a
  quarter faster than at 14:2x. Sessions: drawing (mini map), path search (profiling rounds 101-130; wall-detour idea
  counted and dropped), AI idle armies (by its own count late rounds 16 % slower with its change; nothing pushed yet, asked
  to push and to win the time back).
- **16:46** Hourly round. PR 536 merged since (world picture); the drawing session is archived. New: AI speed session
  (`session_01R2eVWVHvXnqx8fPLEBhWYe`, branch `claude/ai-speed`; behaviour may change there, not merged without the
  owner). Its ranking of rounds 81-130: military 34 of 77 s (own VM), diplomacy 10, upgrades 10; it builds the war-target
  planning change first. Owner decision on PR 540 (idle armies, late rounds 16-66 % slower): one round of work to win back
  some of the time, **then merge**. The path search session has a commit ready, its equality runs had stalled. No change
  to `game_core` on main since the 16:00 measurement, so it still holds.
- **17:46** Hourly round. PR 557 merged (stealth units kept once per list: rounds 101-130 about -5 %). `Perception.conceal`
  checked by the path session: no safe gain; its next item is the computers' upgrade modules (about 1/8 of rounds 81-130).
  PR 555 (war target kept): the owner chose the middle way (anew in every round in which war is decided, reused only in the
  one after), to be merged once checked; not rebuilt yet. The AI speed session also works on units moving back and forth
  (14 % of combat moves). PR 540: the win-back hour is over, asked to finish.
- **19:10** PR 564 merged (upgrade module, same result, about -1 %). PR 569 merged (undefended cities are attacked by the
  units that reach them; asked for by the owner; no measurable cost over three games). PR 540 NOT merged: on current main it
  makes the computers' rounds 81-130 77 % slower (254 -> 449 s over three games), far above the +28 % the owner's ok was
  based on; asked again, a variant without the new wars is being measured. PR 555 (middle way) still in work. Next: the path
  session takes the upgrade command in the rules, the AI speed session the military module (the largest block).
- **20:00** Measured main at f864e99a (with PRs 555, 564, 569): rounds 1-20 4.0-4.2 s, 1-40 13.0-13.7 s (both goals
  met); late rounds 81-100 35 s, 101-120 48 s, 121-130 26 s (goal 7 s per 20 rounds; still 5 to 7 times that). PR 555
  merged by the owner's choice (no measurable time gain). PR 540 waits for the owner (+63 % late computer time, +42 %
  without the new wars) and is being brought up to date with main. AI speed session: nothing worth doing left in the
  military module itself; now on the cost of one move in the engine. Path session: upgrade command.
- **20:46** Merged: PR 540 (owner's decision; known cost about +63 % computer time in late rounds), PR 584 (a computer
  looks a unit up from its last place; same games; rounds 81-130 seed 4 128 -> 87 s, seed 2 68 -> 59 s, seed 1 none),
  PR 581 (upgrade command, about -1.4 % instructions). Diplomacy: three tries without a measurable gain, nothing pushed.
  In work: unit index, conceal and the path context in the engine (path session); the largest computer module over several
  seeds and the grouping of units by owner in AiView (AI speed session); the time PR 540's own code costs (former idle
  army session). Not measured as a whole since these merges; last at f864e99a (20:00).
- **21:46** PR 588 merged (the stealth detection is kept across upgrades and repairs; same games; seed 4 about -2 %; the
  unit index cost little once PR 584 was in). PR 589 in review (land reach of the idle army, about 2-12 % of the
  computer countries' late time, same games; one repeated pass over all buildings to be removed first). That wins back
  only a small part of what PR 540 costs; the rest is armies marching and fighting. In work: conceal and the path context
  (path session), the computer's module ranking (AI speed session). No new totals since f864e99a (20:00).
- **22:46** Merged, all with the same games: PR 591 (the unit tile index is no longer handed back and forth between the
  real and the seen unit list; late rounds seed 3 -7 %, seed 2 -5 %), PR 589 (idle army, about 2-12 %), PR 592 (a
  computer's lists with one entry fewer, about 1 %). Totals measured by the AI speed session at 65f18f0d (seed 1, one
  run): rounds 1-20 2.9 s, 1-40 10.9 s, 81-100 31.1 s, 101-120 45.2 s, 121-130 29.3 s: early goals met, late rounds 4 to
  8 times the goal. The former idle army session is finished and archived. In work: conceal and the path context (path
  session, pushed, checks running), unusually slow rounds over seeds 5-10 (AI speed session).
- **23:46** Owner's rule from now on: work and merge on its own, without waiting; a speedup that changes how the computer
  players act may be merged only when it is shown that they play as well or better (old against new over several seeds)
  and that time is saved; otherwise results stay identical. PR 595 merged (stealth units are followed on from the last
  four unit lists; same games; that function 4.0 -> 1.3 s of about 135 s on seed 4, the whole run within noise). The AI
  speed session is finished and archived (no second unusually slow case over seeds 5-10). A fresh analysis session
  (app side included) was started and has not reported yet.
- **00:46** Engine session finished, nothing merged: route search is only 6-10 % of the late rounds (no route idea above
  about 2 %, so no behaviour change built); a move command is mostly the copy of the unit list (11 s of 95 s, 260k moves),
  and no other way of copying beats `sublist`. Analysis session: caches of the computer players keep old unit and building
  lists alive (peak memory over 130 rounds 1046 -> 570 MB with them released, same checksum; being built), the app's game
  recording grows to 94 MB of text (next). Main also has PR 606 now (computers stand together against a leader, the
  owner's other work), so late-round times are not comparable with earlier ones.
- **01:46** Merged, same games: PR 613 (computer players forget the lists of earlier turns; peak memory over 130 rounds
  about 1075 -> 590 MB) and PR 616 (the app packs finished rounds of the recording; 89 -> 14.4 MB after 130 rounds, the
  text unchanged; at autosave about 2.5 ms instead of about 125 ms on the main isolate; VM, not tried on a phone). Time:
  no result-identical item of real size left (engine session finished and archived). In work: armies that march in stacks
  decide once (behaviour change, to be merged only with old-against-new proof; about 10-15 % at most with moving a stack
  in one step), and one small cache release. The 7 s goal for late rounds is not reachable with this many units by what
  was measured so far.
- **02:46** PR 621 (armies march as stacks; rounds 81-130 about 9 % faster, old against new 38:37 wins) is not merged yet:
  conflict with main in a test, and the owner asked about towers, so losses to tower fire and towers and cities taken are
  counted old against new first. Analysis session finished and archived. New session: the non-military modules of the
  computer players (diplomacy, upgrade, training, economy), same or better play only.
- **03:55** PR 621 merged: computer armies march as stacks (behaviour change) and a stack is moved with one copy of the
  unit list (same games). Rounds 81-130, both sides Hard: each step about 9 % less time on its own measurement (the two
  were not timed together); the second step does not apply with fog of war or random events. Old against new over 48
  games: wins equal (38:37 before the last merge of main, 20:21 after), losses to tower fire +3 % (noise), cities taken
  394/326, lost 333/387. Fewer-commands work is finished; its third idea (hold surplus units) was left out (at most about
  4 %, risk of weaker defence). Still working: non-military modules (training 1.5 %, identical games, in test).
- **04:55** Owner: keep optimizing and send out finder sessions regularly. Merged, same games: PR 643 (a loaded game
  shares equal strings, so it plays its computer turns as fast as a fresh one: 2.79/3.15 -> 2.31/2.34 s per round in the
  app build at round 101) and PR 644 (harbour search reads the tile byte, about 1-3 %, within noise). Waiting for checks:
  PR 636 (training reads the enemy once a turn; upgrades of a turn with one list copy, about 5-15 % of late rounds by
  the session's runs). Three sessions at work: computer modules, app side during autoplay, new costs on current main.
  Today's rule changes on main were measured and added no large cost.
- **05:10** Merged, same results: PR 646 (explored tracking no longer walks all buildings after each Combat AI order;
  that human turn 140 -> 79 ms per round) and PR 647 (recorder lines of moves, attacks and upgrades written directly,
  about 0.7 %). App-side session finished and archived (no other app item of real size; drawing 2-4 % spread out; not
  measured on a phone, on the realistic map or with fog). New finder session: release build settings, end of round,
  the autosave stall. PR 636 still waits for main to be merged into its branch.
- **05:50** Merged, same results: PR 636 (training reads the enemy army and towers once a turn; upgrades of a step share
  one copy of the building list, upgrade step under half, totals -5 to -15 % on late rounds). Planning wars less often
  was tried and dropped (about 12 % less army after 400 rounds); asking for a war plan only when needed dropped as well
  (about 1 % gain for a behaviour change). Release build settings: nothing to gain. Fog of war makes rounds 81-130
  about 3 times slower (232 s against 74 s); it is off by default and was not measured before. Sessions at work: hunt
  and economy, autosave stall then fog, allocations and garbage collection.
- **06:50** Merged, same results: PR 652 (list comparisons without the VM's number check, 0.9 % fewer instructions);
  the hunt/economy session is finished (nothing else there above 0.3 %). Measured: garbage collection is about 9 % of
  late rounds, 55 % of the allocated bytes are copies of the unit and building lists; military turns are 39-51 % of
  late rounds, applying the moves and attacks alone 14-17 %. No change of behaviour was found that gives 10 % in the
  military turns, so none was built. In review: PR 651 (autosave written in slices; rounds 81-100 with fog of war
  about 15 % faster). The 7 s goal for late rounds is not reached.
- **07:50** Merged: PR 651 (autosave written in slices, longest freeze about 150 -> 26 ms on the VM; with fog of war
  rounds 81-100 about 11 % faster), PR 655 (upgrades batched with fog as well, about 8 % more), same results. In review:
  PR 656 (trial walls and long marches cheaper, same results). Running: list copies per move; a study of computing
  the countries on several cores (measure first). The 7 s goal for late rounds is not reached.
- **08:55** Computing the countries on several cores was studied and prototyped: 4 isolates are slower than one
  (`parallel-study.md`), not built. Finding used further: carrying out the ~6,300 commands of a late round costs 0.84 s
  of 2.26 s without any deciding. A new session works on that; another on non-military modules running less often
  (no single one reaches 5 %). PR 656 (trial walls, long marches) still being compared.
- **09:50** Merged, same results: PR 656 (trial walls keep the city areas, long marches without a way are answered at
  once; about 3 % of late rounds in timed parts, not visible in whole runs). Non-military modules running less often:
  nothing to gain, dropped. At work: the cost of carrying out commands (list copies 44 %, borders 16 %; removable about
  2 % of a late round) and a new table of today's totals with app waits and memory. A first table was measured on a
  stale build (9195bdd) and is being redone.

- **11:30** Merged, same games: PR 661 (territory patch copies its sources once; about 1 % fewer instructions, no timed
  gain), PR 663 (diplomacy keeps the pair relations across offers; rounds 21-40 about 5 % faster), PR 662 (land
  searches nobody asks for again are dropped; a little less memory late). Computing only, on the VM, main before 663,
  hard computers, seeds 1 / 3, seconds: rounds 1-20 4.2 / 3.7, rounds 1-40 12.6 / 11.8, rounds 81-100 32.8 / 30.3,
  rounds 101-120 26.9 / 41.7. The app adds about 0.6 s of fixed pauses and 1.3 s (early) to 2.8 s (late) of drawing
  per 20 rounds (measured on an older main, not on a phone), so 40 rounds are about 16-17 s in the app against 14.
  The late goal is far off. At work: pauses and drawing during autoplay; further small items of rounds 1-40; late
  units that never do anything.
- **12:45** Merged, same games: PR 665 (a long list is copied with its new entry already in it), PR 666 (one of the two
  frame pauses of a round in a run removed, 0.32 s per 20 rounds), PR 669 (hunt module, 2.4 % fewer instructions in
  rounds 1-40), PR 670 (visible: during a run the map is redrawn at most once a second, about 0.7 s per 40 rounds).
  With it 40 rounds are about 13.8-14.2 s, at the 14 s goal without margin (VM; a sum of separate measurements: compute
  11.3-11.7 s, pauses 0.64 s, UI thread 1.9 s; raster and phones not measured). Late rounds remain several times over.
  Measured and not built: holding the rest of the screen during a run too (0.2-0.3 s per 40 rounds). Units that never do
  anything are 15-48 % of the late units but 5-10 % of a late round, and training less does not lower the late number.
  At work: cost by kind of low-level Dart work; work that the computer players compute and then throw away.
- **14:45** Merged, same games: PR 679 (units looked up by id without text compares, stealth note over the stealth units
  only; 0.6 % fewer instructions, no timed gain). Looking by kind of low-level Dart work found nothing larger. The owner
  asked for more: three sessions on speed (work computed and thrown away; what grows too fast late and the slowest
  turns; the whole flow a player waits for) and one on the computer players as opponents (all levels, use of every
  mechanic, proven better before a merge).
- **15:50** Merged: PR 687 (map borders on the hills are kept between frames; scrolling and zooming far out late in a
  game, UI thread per frame about 32 -> 19 ms on the VM, same pixels). In review: PR 688 (new game and load shorter).
  Waits by hand, late Europe game, VM, one run: end of turn 1.6-2.3 s, save 1.3-2.3 s, new game 1.15 s, load 0.85 s.
  Growth: from rounds 31-50 to 111-130 the military turns grow far faster than the number of units (about 8 times at
  twice the units, one seed). Computer players: several mechanics are used by no level in the first trial games
  (upgrades, hacking, mines, submarines, carriers among them); work on it has begun.
- **16:50** Merged: PR 688 (a new game and a load wait less: set-up about 550 -> 375 ms, first picture 150-300 ms
  sooner; VM). In review: PR 691 (saves in files instead of the preferences: saving a late game with its recording
  about 2 s instead of 8-15 s on the Linux VM; it moves the saved games, so it is checked for data loss first). Computer
  players: PR 690 (a rich hard computer trains its strongest units) shows more cities and larger armies but not more
  wins (61 against 63 in 62 paired games); it waits for a clean measurement and the step very hard against hard.
- **17:46** Merged: PR 693 (computer players skip searches whose result was thrown away, about 2 % in rounds 81-130,
  games identical), PR 694 (index of the buildings regrouped less often; one outlier turn about 400 -> 150 ms, whole
  run unchanged), PR 695 (a save no longer re-packs the packed pieces of the recording: 1.4 s -> 85 ms at 61 MB of
  recording; VM). In review: PR 691 (the four data-loss gaps of the first review are closed; one rare case where
  "main menu" would do nothing is being fixed). Now looked at: what the app does around the computer turns in auto
  pilot, fog of war on and other maps, the rest of the flow, and the computer players (PR 690 still being measured).
- **18:46** Merged: PR 690 (computers on hard and very hard with full stores field stronger armies, about +33 %; wins
  not clearly more), PR 691 (saves in files on phones: saving a late game about 2 s instead of 8-15 s on the Linux VM;
  Android and iOS builds on main green), PR 698 (fog of war: Europe 2020 computer turns 20-30 % less time on the VM; a
  web-only bug found in review was fixed first). In review: PR 699 (late load about half; a damaged recording must not
  swallow later turns). Found: the web build sorts equal entries differently from the phones, so the computers play
  another game there (fix being tried). Result-identical gains in the app itself are used up; now tried: fewer
  decisions per computer turn without playing weaker, and less garbage from the list copies.
- **20:12** Merged: PR 699 (a late game loads in about 0.5 s instead of 0.8-1.3 s; VM), PR 701 (the web build now
  sorts equal entries as the phones do, so the computers play the same game there). The list copies per command
  cannot be removed with identical results (measured: 6-11 % at most, no safe way; items 22, 48, 95). In work: fewer
  diplomacy and military computations per computer turn without playing weaker, app start, and the computer players
  (PR 706: hard and very hard race for the research victory in era VI, in review).
- **21:46** Merged since the last entry: PR 710 (a marching stack no longer rebuilds the owner sets, about 1 % late,
  same games), PR 715 (a large map opens about 0.1 s sooner; the mini map's land appears a moment later, agreed by the
  UX session), PR 706 (hard and very hard race for the research victory in era VI: wins 88 against 69), PR 717 (notes
  on computer-player levers measured and dropped). Military: no behaviour change found that is faster and as strong.
  In work: fewer diplomacy computations (no fog only), harvesting when the stores are full, the cost of one attack or
  move command, and the computer players' early game.
- **23:46** Merged since the last entry: PR 728 (the unit-by-tile index is cheaper to follow after a death, about 1.3 %
  of a late round, same games), PR 725 (hard and very hard reach a rival over water sooner without fog, about 30
  rounds in the island scenario; with fog no change yet). First measurement of waits by hand late in a game (round 100,
  VM): selecting a stack of 123 units 95 ms, a stack move about 80 ms, selecting anything 40-56 ms, mostly the map
  layout of all units redone on every change; a session works on it.

## Taps between the computer turns (branch `claude/perf-taps`)

Europe 2020, round 100 (8601 units), 390x844, AOT Linux profile build on the VM (a phone is slower; raster not measured).
Command plus first frame before > after: select a stack of 123: 79 > 39 ms; select a farm 43 > 23; a change under an
open window about 37 > 20; move a unit (63) and the frames of opening and closing windows unchanged. 50 frames of the
game screen (select, stack move, unit move, deselect) are pixel-identical before and after (PR 736).
Second step, the stack move command itself (before > after): 123 units 149 > 27 ms, 77 units 105 > 20 ms. The boat to
step on was looked for among all units for every tile of every unit of the stack, and every single move looked at all
units for what was seen. Same games (determinism check). Open: the map's layout is still made anew when the selected
unit changes.
Third step (same pixels): the map's painter worked out the visible part of the screen anew for every tile it asked
about (a city's zones alone are thousands of tiles), and the screen filtered all units and buildings by owner at every
change. Before > after, command plus first frame: move one unit 75 > 54 ms, select a unit 56 > 40 (worst frame 47 > 28),
a tap on a tile 30 > 14. These wall times include waiting for the next screen refresh; the work itself for a selection is
about 4-17 ms on the VM. Left, each about 1-4 ms: the map's layout and motion after a move or a new selected unit, the
rank badge after a move; the camera's glide to a selection is drawing of the map.

- **01:46** Merged since the last entry: PR 736 (selecting a stack late in a game about half the time) and PR 740 (the
  move of a large stack 149 -> 27 ms; both VM, same pixels and games). PR 734 (computer players reconsider slow things
  less often) is being closed: review found that a shut-in army could stop asking for passage, and only 1.8 % was shown.
  Build settings stay as they are (the owner wants the game itself faster). In work: harvesting only while it matters
  against the buildings' income (about 9 % of late rounds, being checked for strength), garbage and repeated walks,
  diplomacy with identical results (about 1 %).
- **02:45** Merged since the last entry: PR 744 (diplomacy and planning about 9 % cheaper with identical decisions,
  under 2 % of a late round). Held back: PR 743 (harvest only while it matters; review found that surplus workers also
  stopped building, rich players ended with far fewer mines; being fixed and measured again). In work: garbage and
  repeated walks, smooth scrolling and zooming late in a game, the wait after "End turn", computer players searching
  across water under fog.
- **03:46** Merged since the last entry: PR 746 (late game: selecting a unit 56 -> 40 ms, moving it 75 -> 54 ms,
  tapping a tile 30 -> 14 ms; VM) and PR 750 (about 10 ms less after "End turn"). Scrolling and zooming: nothing worth a
  few ms left in the Dart code (medians under 16 ms on the VM; raster needs a real phone). The wait after "End turn" is
  about 93 % computer turns. In work: less garbage and fewer full walks (PR 755, about 1-3 % of late rounds),
  harvesting only while it matters (PR 743, fixed after review, being measured), the cost of fog of war, computer
  players finding rivals across water under fog (PR 753, in review).

## End of this round (25 December, about 08:30 UTC)

The owner ended the round: the open items were finished, nothing new was started, the hourly job is off.

Merged since the 03:46 entry:

| PR | What | Measured (VM, not a phone) |
|---|---|---|
| 733 | one building-list copy for a computer turn's upgrades | about 0.4 % of a late round |
| 743 | rich Hard computers no longer walk out to harvest (behaviour change) | about 2 %; not weaker in 40 pairs, 1000 rounds, fog |
| 755 | less garbage and fewer full walks in late computer turns | 10 % fewer instructions, only 1-3 % real time |
| 761 | fog of war: cheaper views and building memory, same games | rounds 81-100 with fog 97.5 -> 77.7 s |
| 764 | ask only about the towers near a unit, same games | -0.6 % instructions |
| 769 | fog of war, the human's side: the view is followed, not made anew | 5.4 -> 0.15 ms per command while memory is unchanged |
| 753 | computer players (Hard and up, fog) find rivals across water sooner (behaviour change) | first seen, median round 214 -> 97 (Hard); not weaker; some seeds take a city much later |

**Against the goal.** 20 and 40 rounds from the start were within 7 s and 14 s when last measured (24 December, noon;
not re-measured since the computer players changed). Late rounds are not: rounds 81-100 take about 45 s against 7 s.
What is left there is mostly the computers' own turns: many units, copies of the unit list per command and garbage
collection. No result-identical cut of real size is known.

**Not measured:** phones (times and the map's raster); Very hard on the normal map for PR 753.
