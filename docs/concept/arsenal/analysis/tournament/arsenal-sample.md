# Historical adjacent difficulty comparisons

This is a partial section 17 record (D-119). It contains two seeds per pairing per revision. The first regular decision requires 100. No timeout or early pass is claimed.

| Stage | Base | Last content head |
| --- | --- | --- |
| 12 | 8ed0421c | 8a941c7c (#392) |
| 14 | a3335316 | 6eb355d7 (#402) |
| 16 | ddba408a | 60889900 (#405) |

Each revision used its own compiled `tool/tournament.dart` with Dart 3.14.0. In this directory the file name is the tag followed by `.jsonl`. Each command used the following arguments.

```
--games 2 --seed 1 --players 2 --turns 400 --swap --fog --deep --levels LEVELS --tag TAG --jsonl FILE
```

The pair codes in order use `veryEasy,easy`, `easy,medium`, `medium,hardRules` and `hardRules,mediumEnhanced`. Seed 1 places the higher level second and seed 2 places it first. Base and head match on seed and seat within each pair. The two seeds use different maps. Events were off, distance medium. The engine reports turn 401 after 400 rounds.

Run `dart tool/arsenal_pairs.dart` in packages/game_core to regenerate the table without playing games. The higher level receives 1 for a win and 0 for a loss. With no winner, standings at or above 0.2 earn 1, at or below −0.2 earn 0 and otherwise earn half. Change and bounds are percentage points per section 17. With two observations a zero spread can arise from two identical scores even if the games diverge substantially. It provides no guarantee of parity.

| Stage | Pair | n | Base % | Head % | Change (pp) | L | U |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 12 | ve-e | 2 | 50.0 | 50.0 | 0.0 | 0.0 | 0.0 |
| 12 | e-m | 2 | 75.0 | 75.0 | 0.0 | 0.0 | 0.0 |
| 12 | m-h | 2 | 100.0 | 100.0 | 0.0 | 0.0 | 0.0 |
| 12 | h-vh | 2 | 50.0 | 50.0 | 0.0 | 0.0 | 0.0 |
| 14 | ve-e | 2 | 50.0 | 50.0 | 0.0 | 0.0 | 0.0 |
| 14 | e-m | 2 | 50.0 | 50.0 | 0.0 | 0.0 | 0.0 |
| 14 | m-h | 2 | 100.0 | 100.0 | 0.0 | 0.0 | 0.0 |
| 14 | h-vh | 2 | 50.0 | 50.0 | 0.0 | 0.0 | 0.0 |
| 16 | ve-e | 2 | 50.0 | 50.0 | 0.0 | 0.0 | 0.0 |
| 16 | e-m | 2 | 50.0 | 50.0 | 0.0 | 0.0 | 0.0 |
| 16 | m-h | 2 | 100.0 | 100.0 | 0.0 | 0.0 | 0.0 |
| 16 | h-vh | 2 | 50.0 | 25.0 | -25.0 | -57.0 | 7.0 |

All 48 games completed with zero recorded agent errors. Eleven comparisons have unchanged scores. In stage 16 Hard against Very hard, seed 1 moved from an open half point to zero for Very hard (standing −0.187 to −0.427). Seed 2 remained a half point. This warrants attention if the comparison is extended. Two observations cannot determine the population effect or attribute it to a particular upgrade decision.

A continuation starts at seed 3 with the same seat order. Completing the first look would cost another 98 × 4 × 2 × 3 = 2,352 games. No extension was launched.
