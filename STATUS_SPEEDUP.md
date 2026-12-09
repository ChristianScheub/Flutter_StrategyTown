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

## On this branch (against main 836f2c4c)
1. AiView: enemies in sight kept when nobody moved or was hit; worked out from the last
   full answer only for the enemies near tiles a unit came to or left empty (grid per kind).
2. AiView: enemies in sight and threats kept while my buildings and workers stand where they stood.
3. MilitaryModule: defenders share the filtered threats and enemy fighters.
4. PathFinder: costs, way back and tile answers in arrays around the start; blocked tiles for moves.
5. Moves, attacks and hits replace the unit at its place from the id index.
6. FrontBuilder: the way in without a wall kept like the detours; what-if map only when searched.
7. Training: trainers kept per state; unlocking technologies looked up once.
8. Checksum: the state's JSON built without the map and the view.
9. DefensiveTower: distance test first; GameState: game-over check without lists.

All checks identical: determinism_check against main, 15 extra games, Hard games, the CI guard's
sets, 7 broad sets (mediumEnhanced, mediumNext, Hard with a random network, turtle, rusher,
erratic, 300-500 rounds), `dart test`.

## Measurements (AOT, CPU time, main 836f2c4c and branch one after the other)
| run | main | branch |
|---|---|---|
| CI guard set a (seeds 21,33,64; 2-4 players; 250 rounds) | 94.8 s / 98.4 s | 70.6 s / 71.3 s (-26 to -28 %) |

The machine is shared and its timings vary by up to 20 %, so every number is from runs side by side.

## Next
Command execution (validation copies), economy harvest commands, fleet and air modules.
