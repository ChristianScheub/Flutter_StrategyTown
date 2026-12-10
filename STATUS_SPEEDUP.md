# Status: AI speed-ups (branch claude/hopeful-darwin-dp9don)

## Rules
- Results stay byte-identical: tool/determinism_check.dart against main, 15 extra games,
  Hard-level games, the CI guard's game sets (tool/speedup_check.sh), `dart test`.
- A `perf:` pull request with the label `speedup` is opened once the branch is clearly
  faster than the current main.

## Merged
- #22: about 25 % less AI time.
- #25: about 40-47 % less AI time.
- #28: about 33-44 % less AI time (CI guard 32.6 %).
- #31: CI guard 32.9 % less time.
- #33: CI guard 30.6 % less time.

## On this branch (against main 17d9ad5c)
1. AI view: sight after moves with marks instead of sets, units and buildings per tile from one
   array, enemies on the tile of the one before keep its answer.
2. Part lists (mine, the enemy's, workers): a changed entry's place looked for near where it
   would stand, parts carried over with up to 64 changed entries and with one unit removed or
   added at the end.
3. Path search: building tiles in one open-addressing table, reach answers in a read-only map
   over arrays, route and reach memos keyed by classes, the context's answers array read in place.
4. Game state: id index followed step by step from the latest list of about the same length,
   base owners kept while a building list only changed otherwise or grew by one.
5. Combat target search and the military's cell search fill reused buffers.
6. Upgrades: discount and economy summed without building maps; economy cities sorted by
   keys worked out once per city.

All checks identical: determinism_check against main, 15 extra games, Hard games, the CI guard's
sets, 7 broad sets (mediumEnhanced, mediumNext, Hard with a random network, turtle, rusher,
erratic, 300-500 rounds), `dart test`.

## Measurements
| run | main | branch |
|---|---|---|
| instructions, 1 game (seed 21, 3 players, 250 rounds, 4 levels, AOT), since the last merge | 19.75 G | 19.08 G (-3.4 %) |
| tool/speedup_check.sh (JIT, best of two) | 37.4 s | 33.7 s (-9.7 %, PASS) |

The machine is shared and its timings vary by up to 20 %, so every number is from runs side by side.

## Next
Visible enemies carried along per command instead of asked anew; unit list copies per move
(only with another layout of the units in the state).
