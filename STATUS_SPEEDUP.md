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

## On this branch (against main 9e7af990)
1. Landing sites: boats, passengers and dams looked up once per question set.
2. Checksum: hashed while walking the state's JSON values instead of encoding a string.
3. Units by id from the id index (economy, expansion, fleet, erratic agent).
4. Hostile tiles per player kept while the diplomacy and the hostile units stay.
5. Game-over check and cargo clean-up skip their work when nothing they depend on changed.
6. AiView: city safety per view, front city once.
7. Enclosures (path searches, wall breaches): flood fill over a stamped array (TileArea).
8. TileMap: generated tiles in 64 x 64 arrays; changed tiles kept as a chain and made into
   one map only when asked (a harvest no longer copies every changed tile).
9. AiView: the grid of my eyes in a dense array; opponents kept while the diplomacy, the
   roster and the owners stay the same.
10. Ids built without a byte list; archer copies without a value map; enum names directly.
11. Passengers as a set per cargo map; the reach check first when choosing a target.
12. ListChanges: notes in a fixed table by identity instead of an Expando.
13. Food income summed directly from the farms.
14. Known enemy towers without filtering every enemy building for sight; enemy owners from the
    owner lists kept per list.
15. Training options look up the first city once.

All checks identical: determinism_check against main, 15 extra games, Hard games, the CI guard's
sets, 7 broad sets (mediumEnhanced, mediumNext, Hard with a random network, turtle, rusher,
erratic, 300-500 rounds), `dart test` (new: tile map test).

## Measurements (AOT, CPU time, main 9e7af990 and branch one after the other)
| run | main | branch |
|---|---|---|
| CI guard set a (seeds 21,33,64; 2-4 players; 250 rounds) | 79.7 s / 87.9 s | 54.8 s / 53.0 s (-31 to -40 %) |
| tool/speedup_check.sh (JIT, best of two) | 79.6 s | 59.4 s (-25.4 %, PASS) |

The machine is shared and its timings vary by up to 20 %, so every number is from runs side by side.

## Next
Visible enemy buildings and towers per view, plan target of the diplomacy, unit list copies per move.
