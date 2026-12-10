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

## On this branch (against main 4e55bc06)
1. Part lists, threats, visible enemies and owners worked out from the last lists (plain loops,
   change notes, parts kept with their places, the same key strings per player).
2. Path search: heap that keeps its size, blockers kept while the wars stay the same or one unit
   came or went, tile grid read in place, tiles by integer with the last few changes.
3. Map: the map a map was made from kept in a field instead of an expando (that table grew with
   every map and kept being rebuilt), walkability set once per tile.
4. Breach search stops its enclosure walk once it reaches the army.
5. Buildings: yield gain and upgrade cost worked out once per building; yields of a round
   summed per type.
6. Combat: attacker spent in the copy the hit makes, units by tile followed from list to list,
   enemies out of reach passed over before the scoring.
7. Ids written without a check per byte; rosters, cargo ids and id indexes carried over.
8. Diplomacy: city distances once per player while sorting.

All checks identical: determinism_check against main, 15 extra games, Hard games, the CI guard's
sets, 7 broad sets (mediumEnhanced, mediumNext, Hard with a random network, turtle, rusher,
erratic, 300-500 rounds), `dart test`.

## Measurements (main 4e55bc06 and branch side by side)
| run | main | branch |
|---|---|---|
| instructions, 1 game (seed 21, 3 players, 250 rounds, 4 levels, AOT) | 31.81 G | 22.25 G (-30.1 %) |
| set a under dart run, internal total (two runs) | 36.2 / 35.0 s | 26.7 / 26.3 s (-25 to -26 %) |
| tool/speedup_check.sh (JIT, best of two) | 36.7 s | 28.6 s (-22.2 %, PASS) |

The machine is shared and its timings vary by up to 20 %, so every number is from runs side by side.

## Next
Unit list copies per move, path contexts rebuilt against an old list, the remaining expandos
(id index, parts), the AI's test units for training choices.
