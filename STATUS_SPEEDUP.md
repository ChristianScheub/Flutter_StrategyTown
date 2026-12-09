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

## On this branch (against main ceb5ac5f)
1. Move range in an array; enemy tiles collected once per list.
2. Round checksum: strings in one pass, numbers without text, each unit hashed field by field
   from prepared key bytes, the text of each building kept.
3. Path searches and floods: neighbours worked out in place, a smaller window per path context.
4. Buildings near a tile counted once while my buildings keep their kinds and tiles.
5. Breach search in arrays; city safety kept for the same fighters; upgrade cost per building;
   building and harvest changes noted for the views.
6. Eye grid with cells that are skipped beyond reach and accepted wholly in reach; enemy grid
   cells merged instead of sorted; enemy grid kept through hits.
7. Research sums (tower range, upgrade discount, attack and defence bonus) once per list of
   technologies; eras unlocked kept per set.
8. War checked once per run of owners; tower and attack targets found without a sort.
9. Lists copied with sublist; parts and threats not copied again.
10. Id index built in one backward pass and kept through kills (the dead unit's place is taken
    out of the old index).
11. Values kept in static maps held in plain classes (a record of generic lists had its types
    checked on every store); the military module's grids in a ring of four slots.
12. Enemies in sight asked once per tile; the army carried over from the last view; the nearest
    fighter of a threat asked once per tile; food income kept per list of buildings.

All checks identical: determinism_check against main, 15 extra games, Hard games, the CI guard's
sets, 7 broad sets (mediumEnhanced, mediumNext, Hard with a random network, turtle, rusher,
erratic, 300-500 rounds), `dart test`.

## Measurements (main ceb5ac5f and branch side by side)
| run | main | branch |
|---|---|---|
| instructions, 1 game (seed 21, 3 players, 250 rounds, 4 levels, AOT) | 47.51 G | 31.74 G (-33.2 %) |
| tool/speedup_check.sh (JIT, best of two) | 56.0 s | 42.1 s (-24.8 %, PASS) |

The machine is shared and its timings vary by up to 20 %, so every number is from runs side by side.

## Next
Plan target of the diplomacy (the plan is worked out twice a turn), unit list copies per move,
visible enemies after moves.
