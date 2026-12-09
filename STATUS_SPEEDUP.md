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
1. AiView: enemies in sight kept when nobody moved or was hit.
2. MilitaryModule: defenders share the filtered threats and enemy fighters.
3. DefensiveTower: distance test first when picking a target.
4. GameState: game-over check without lists.

Checks now also cover mediumEnhanced and mediumNext (with Hard, turtle, erratic, 300-500 rounds).

## Measurements (AOT, main and branch side by side)
| run | main | branch |
|---|---|---|
| quick (seeds 64,21; 4 players; 250 rounds) | 26.7 s | 25.4 s (-5 %) |
| mediumEnhanced, mediumNext, Hard with network (3 players, 400 rounds) | 41.0 s | 37.5 s (-9 %) |

## Next
Tower fire over all units per shot, the new force allocation (defend per unit), path searches,
per-command allocations (garbage collection is a large share).
