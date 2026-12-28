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

Every variant is a list of switches joined by `+`, as `trial.dart` reads them. `mapped`, the variant the concept proposes, is
`grace8+field+weigh+orders+assaultwaits+closer+focus+engage`; `mapped_script_fights` is the same without `focus+engage`. `standard` is
`grace8+field+weigh+orders+assault`, `all_free` the same without `assault`, `free_<style>` adds `style_<style>`, `free_<level>` adds
`level_<level>`, `noearly_<style>` adds `noearly` (no earliest round for an attack).
