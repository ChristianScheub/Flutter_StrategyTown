# Further figures of the trial (2026-12-28)

Single figures the concept quotes from earlier runs of the same day. Their raw logs (up to 5 MB each) are not in the
repository, so these can only be repeated by running [`trial.dart`](trial.dart) with [`trial.patch`](trial.patch) again. The main
table is in [`trial_results.csv`](trial_results.csv) and can be recomputed with [`summary.py`](summary.py).

| Figure | How it was taken | Result |
|---|---|---|
| The central AI gives commands to units that have an order | Variant `release20+orders`: from round 20 the central AI plays, units with an order stay with the script. The units were only marked in `AiMemory.drafted`. Counted: commands for a marked unit. | 176 attempts, all in one mission. In the others the mark was enough. |
| Memory wiped every round | `release20+forget` against `release20`: every game in which a side was handed over; compared: won, stars, last round | 210 of 211 games end the same (the other one: `alexander_05`, idle player) |
| Sides that never do anything | `release20` against `release20+field`, idle player; sides without a city that were at war for 10 rounds or more | without the change 71 of 97 never moved or attacked, with it 6 of 76 |
| Time per round | `today` against `standard` (storming sides with the old code), development machine, all missions, one game at a time per core, 4 cores | solution 1.35 → 1.40 ms, blunt 1.10 → 1.30 ms, idle 0.59 → 0.78 ms |
| Leash of a guard | central target choice (a first version of the switches), leash 3 against leash 6, model solution: same or better / fewer stars / loses | 48 / 24 / 28 against 42 / 28 / 30: a longer leash makes missions a little harder |
| `near` where armies start within 5 tiles | `mapped` without and with `closer` (one tile less than the start distance), idle player hurt by round 8; model solution same or better / fewer stars / loses | 17 → 12; 38 / 21 / 41 → 39 / 21 / 40 |
| Enemy beside a free side, by level | `mapped` with `level_<level>`, with and without `home`, idle player; side-turns with an enemy fighter within 2 tiles of a free unit, and how many of them passed without an attack | Very easy 246 of 426 (58 %), Easy 249 of 444 (56 %), Medium 21 of 489 (4 %), Very hard 66 of 664 (10 %), Hard 64 of 672 (10 %). With `home`: 50, 49, 4, 10, 9 % |
| Model solutions won by level | the same runs | Very easy 61, Easy 61, Medium 60, Very hard 52, Hard 51 |
| Seeds | `mapped` with seeds 5, 6, 7; `today` with 5, 6 | the same result for every model solution; with seed 7 three of 300 games take another course |
| Mission tests | `dart test` in `packages/game_scenarios` with the switches of the variant built in as defaults; 1,410 tests, of which 2 need files of the app and were left out | `mapped` 146 new failures (40 of them in `campaign_win_test`), `guardstays` 99 |
| Finales, time per round | chapters' last missions, `today` → `mapped`, best of three, one process | solution 2.6–4.0 → 3.2–6.2 ms, blunt 2.3–9.2 → 1.5–8.1 ms, idle 0.8–7.6 → 0.7–7.0 ms |
| Time per round, all missions | `today` → `mapped`, best of two, one process | solution 1.34 → 1.43 ms, blunt 1.06 → 1.25 ms, idle 0.58 → 0.79 ms |

## Sensitivity: small changes of the AI against `mapped`

Each row is one change of `agents/rule_based/`, built and played over all 100 missions with the three test players.

| Change | Wins of the solution that differ | Star results that differ | Games of 300 that take another course |
|---|---|---|---|
| `69d8a0f8`, `824154d0`, `8e37fefe` taken back, one at a time | 0 | 0 | 0 |
| target choice: weight of the distance 0.1 → 0.15 | 1 | 2 | 27 |
| `Tactics.safeShare` 0.35 → 0.40 | 1 | 3 | 17 |
| `Tactics.pushRatio` 1.5 → 1.4 | 0 | 0 | 9 |
| `MilitaryModule.retreatBelow` 0.35 → 0.30 | 0 | 0 | 3 |
| `matchShare`, `counterRatio`, `towerReachForStaging`, `_walkOnClear` by one step each | 0 | 0 | 0 |

The three commits say little: `69d8a0f8` says itself that games of the computer players do not change, `8e37fefe` enlarges a cache, `824154d0`
is a set of small repairs. The large change of the air force (`8d32535b`) could not be taken back alone. For comparison, a real change of
tactics, the target choice (`mapped_script_fights` → `mapped`): 14 wins of the solution differ (10 lost, 4 won), 26 results.

Every variant is a list of switches joined by `+`, as `trial.dart` reads them. `mapped`, the variant the concept proposes, is
`grace8+field+weigh+orders+assaultwaits+closer+focus+engage`; `mapped_script_fights` is the same without `focus+engage`,
`guards_stay` adds `guardstays`, `guards_leash` adds `guardstays+leash`, `mapped_home` adds `home`. `standard` is
`grace8+field+weigh+orders+assault`, `all_free` the same without `assault`, `free_<style>` adds `style_<style>`, `free_<level>` adds
`level_<level>`, `noearly_<style>` adds `noearly` (no earliest round for an attack).
