# Historical adjacent difficulty comparisons

Final section 17 record for stages 12, 14 and 16. The owner authorised completion of the partial D-119 sample overnight.

| Stage | Base | Last content head |
| --- | --- | --- |
| 12 | 8ed0421c | 8a941c7c (#392) |
| 14 | a3335316 | 6eb355d7 (#402) |
| 16 | ddba408a | 60889900 (#405) |

Each revision used its own compiled `tool/tournament.dart` with Dart 3.14.0. In this directory the file name is the tag followed by `.jsonl`. The original sample used the following arguments.

```
--games 2 --seed 1 --players 2 --turns 400 --swap --fog --deep --levels LEVELS --tag TAG --jsonl FILE
```

The pair codes in order use `veryEasy,easy`, `easy,medium`, `medium,hardRules` and `hardRules,mediumEnhanced`. Seed 1 places the higher level second and seed 2 places it first. Base and head match on seed and seat within each pair. The two seeds use different maps. Events were off, distance medium. The engine reports turn 401 after 400 rounds.

Run `dart tool/arsenal_pairs.dart` in packages/game_core to regenerate the table without playing games. The higher level receives 1 for a win and 0 for a loss. With no winner, standings at or above 0.2 earn 1, at or below −0.2 earn 0 and otherwise earn half. Change and bounds are percentage points per section 17. Equal scores can occur despite different game trajectories.

| Stage | Pair | n | Base % | Head % | Change (pp) | L | U |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 12 | ve-e | 100 | 60.0 | 60.0 | 0.0 | 0.0 | 0.0 |
| 12 | e-m | 100 | 85.0 | 87.0 | 2.0 | -0.2 | 4.2 |
| 12 | m-h | 100 | 97.5 | 97.5 | 0.0 | -1.3 | 1.3 |
| 12 | h-vh | 100 | 73.5 | 72.5 | -1.0 | -3.0 | 1.0 |
| 14 | ve-e | 100 | 62.0 | 62.0 | 0.0 | 0.0 | 0.0 |
| 14 | e-m | 100 | 75.5 | 81.5 | 6.0 | 3.9 | 8.1 |
| 14 | m-h | 100 | 95.5 | 98.0 | 2.5 | 0.6 | 4.4 |
| 14 | h-vh | 100 | 72.5 | 72.5 | 0.0 | -2.2 | 2.2 |
| 16 | ve-e | 100 | 62.0 | 63.0 | 1.0 | 0.1 | 1.9 |
| 16 | e-m | 100 | 81.0 | 81.0 | 0.0 | -1.3 | 1.3 |
| 16 | m-h | 100 | 97.5 | 95.5 | -2.0 | -4.2 | 0.2 |
| 16 | h-vh | 100 | 73.0 | 71.5 | -1.5 | -3.6 | 0.6 |


## Decision on 2026-12-22

All 12 comparisons pass at the first regular look. The minimum lower bound is −4.2 percentage points (stage 16 Medium against Hard), above the −10 threshold. All higher levels scored at least 60% on the head, so the order condition also holds. No extension, timeout exception or new draw was used. This measures adjacent difficulty scores, not the D-72 same-level counter comparison.

The local job ran 02:28–05:54 CET. It retained the original 48 games and added 2,352. Each of the 24 files contains exactly seeds 1–100, with matching water fractions and seat assignments across revisions. All games completed with zero reported agent errors. 709 had winners and 1,691 used the standing rule. The 2,352 new rows matched their individual shard outputs and completion logs. The independent Dart calculation reproduced the scheduler's results.

The continuation used `tool/arsenal_night.py` with five workers, compiled historical binaries and one shard per seed in each 50-game block. Each block used its first seed (1 or 51) and a zero-based shard offset. Only the two original seeds used the shorter command above. To audit the results use the read-only Dart command above. Raw JSONL files are alongside this report.

## Initial sample (superseded)

All 48 games completed with zero recorded agent errors. Eleven comparisons have unchanged scores. In stage 16 Hard against Very hard, seed 1 moved from an open half point to zero for Very hard (standing −0.187 to −0.427). Seed 2 remained a half point. This warrants attention if the comparison is extended. Two observations cannot determine the population effect or attribute it to a particular upgrade decision.
