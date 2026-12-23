# Europe 2020 performance: live status

This file is the memory of the speed-up work: the goal, who works on what and why, what was found. It is updated about every hour
(times are UTC). The measurements behind it are in [europe-2020-round-time.md](europe-2020-round-time.md).

## Goal and rules (set by the owner, 2026-12-23)

- **Goal:** with the autopilot playing the human's side on level `hard`,
  **20 rounds take at most 7 s** and **40 rounds at most 14 s** on the development VM, all computer turns and the app's own pauses
  included. After the goal is reached the work goes on until the owner says stop.
- **The goal holds in the late game too** (owner, 00:51): for example rounds 80-100, with many more units, buildings, wars and trade,
  not only the first rounds. The late game is the harder and primary mark.
- **Which game:** the Europe 2020 game as the owner plays it - very many buildings, many units (mostly from rounds 2-3 on), many
  opponents (36 countries). Small games (one against one) do not count.
- **The run of the game must not change.** Same seed, same game: checksums per round, the determinism gate and the tests.
  The set-up (buildings, resources, units) stays.
- The problem is felt on Android and iOS; web-only remedies (dart2wasm) are not wanted.
- Pull requests may be merged by the coordinating session after reading the diff, with green CI and equality evidence.
- New tasks go to a free cloud session or a new one (Sonnet). No two workers on the same files.

## The benchmark

`packages/game_core/tool/europe_prof.dart`, native (AOT), Europe 2020, seed 1, side `hard`:

```
dart compile exe -DSIDE=hard -DROUNDS=20 tool/europe_prof.dart -o /tmp/goal && /tmp/goal      # also -DROUNDS=40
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
| 5 | Path search context, end of round, recording checksum | path 8-10 %, round end up to 14 % with fog | cloud `session_01R2eVWTbsyaaREDdt1biC5F` | `claude/perf-path` | rechecking equality (00:45); reports the fog context cost down from 9.3 % to 4.7 % (not yet verified) | part of the path/round-end share |
| 6 | Analysis: garbage, redraw of map and HUD, save/autosave, selective autopilot, `_nextLandmark`, more | find the next items | cloud `session_01R2eVWToPmGExZVHnPG8LWW` | report | **final report 01:10**, items handed out (11-13) | - |
| 7 | The human's side on `hard` (the network player) | 63 ms a round early, 423 ms around round 100 (8.5 of 69 s) | cloud `session_01R2eVWWvaCmjzmWZmykAkyV` | `claude/perf-hardside` | started 00:49 | unmeasured |
| 8 | Memory: `TileMap` keeps every earlier map; then the `TileTable` copy (every 5th tile change copies two 65 536-slot lists) | peak RSS 2 983-2 999 MB at rounds 101-106 -> 1 295 MB with a tried fix (757 -> 458 MB at rounds 1-20), same checksums; `_List` is the top allocator | cloud `session_01R2eVWWJ5yro3kpZYUPCvJE` (the analysis session keeps to analysis) | `claude/perf-tilemap`, then `claude/perf-tiletable` | started 01:12 | memory -1.7 GB late (measured in the analysis); round time unchanged within noise |
| 9 | Late-game profile, rounds 80-100: hot spots, how far behaviour-neutral work can get | the goal holds there, about 8x less compute is needed | cloud `session_01R2eVWW3Lxtc3eDLxAAZXdy` | report only | started 00:51 | - |
| 10 | Follow-ups from item 4: other list copies without change notes (tower fire ...), stealth check per new unit list, AI view parts after each command, `withoutBuilding` | what is left of the attack commands | cloud `session_01R2eVWXYaePEET1n43qtZvr` | `claude/perf-military-2` | ordered 01:04 | unmeasured |
| 11 | Redraw of the map after each of the two state changes of a round: name-sign pieces, far picture, layout of all buildings | classic map: 176-217 ms next frame + 86-122 ms following frame (debug widget test) | cloud `session_01R2eVWXYiLB8AxCaqDQ26Rj` | `claude/perf-redraw` | started 01:11 | unmeasured; counts towards the 7 s |
| 12 | Small items: auto-upgrade scan, `TerritorySource` allocations, `_nextLandmark`, autosave encoding in an isolate, double autosave on backgrounding | each found in the profile | cloud `session_01R2eVWUwRjfBDVHs2osFKm9` | `claude/perf-misc` | started 01:11 | each small |
| 13 | `getBuildingAt` index (autopilot workers 133 ms at round 102) | full scan per call | cloud `session_01R2eVWXYaePEET1n43qtZvr` | `claude/perf-military-2` | added to item 10 (01:11) | selective autopilot only |
| 14 | `ThreatModel._reachable`: path probes to closed land at peace fail at once | ~1.7 s of ~23 s native in rounds 81-100 (measured by the late-game session) | cloud `session_01R2eVWXYaePEET1n43qtZvr` | `claude/perf-reachable` | ordered 01:21 (prototype kept the checksum) | ~2.9 s of 22.5 s (single runs) |

Not allowed by the rules (change the run or not wanted): running the countries in parallel, dropping the diplomacy module's planning pass,
dart2wasm.

## Findings so far

- About 85-90 % of the compute is the 35 computer countries; each is small, the number of them and the quadratic "per owner x everything" parts add up.
- Around round 100 the diplomacy module's planning pass (every non-allied country is an opponent) and the military dominate.
- With `hardRules` opponents, diplomacy (~44 %) and upgrade commands (territory rebuild) dominate early (item 2).
- A wall or tower hit rebuilt the whole building list and forced a territory recheck (found twice, item 4).
- `ListChanges` hints are often missing; an `identical()` prefix test against the kept list is far cheaper than re-checking entry fields (item 3).
- dart2wasm is 1.65x faster for the engine but web only; not wanted.
- Checked and dropped: dart2js type tests (under 1 % in release), repeated `AiView` construction, upgrade and expansion modules on their own.

## Hourly log

- **00:45** Hourly job set up (minute 45). Baseline measured. Status asked from all workers.
- **00:50** Goal corrected by the owner to 7 s (20 rounds) and 14 s (40 rounds); game clarified (Europe 2020). Local agents reported (items 2, 3);
  cloud sessions not yet.
- **00:52** Owner: keep going on his behalf, small savings count too. New cloud session for the `hard` side (item 7).
