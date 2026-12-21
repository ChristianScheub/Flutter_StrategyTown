# The stage 0 record of the tournament gate

Section 17 of the arsenal concept ("Tournament gate"): one measurement per stage, a **paired** run of two adjacent difficulty levels,
`--swap` so that each level plays both seats, the same seeds on base and head. This is the record of **stage 0**: the "after" of stage 0,
which is the "before" of stage 1 (stage 0 changes no game, `baseline-2026-12-21.md`), so stage 1 takes the stored head side as its base side.

| File | Pairing | Levels given to `tournament.dart` (the game's names are in the second column of 6.5) |
|---|---|---|
| `0-head-ve-e.jsonl` | Very easy against Easy | `veryEasy,easy` |
| `0-head-e-m.jsonl` | Easy against Medium | `easy,medium` |
| `0-head-m-h.jsonl` | Medium against Hard | `medium,hardRules` (`hardRules` is "Hard") |
| `0-head-h-vh.jsonl` | Hard against Very hard | `hardRules,mediumEnhanced` (`mediumEnhanced` is "Very hard") |

200 games per pairing (the cap of section 17), seeds 1 to 200 (`--seed 1`, game *g* uses `seed + g`), 400 turns, two players, fog of war
and deep diplomacy on, random events off, start distance medium, the realistic world, `--swap` (every second game has the levels in
reverse order). Played with the binary built from the code of the end of stage 0 (`dart compile exe tool/tournament.dart`; stage 0 changes
no game, so the binary of `main` before and after the stage plays the same games), three shards at a time:

```
tournament --games 200 --seed 1 --players 2 --turns 400 --fog --deep --swap --levels <a,b> --shard i/3 --quiet \
    --jsonl 0-head-<pairing>.shardI.jsonl --tag 0-head-<pairing>
```

The three shard files of a pairing are joined and sorted by seed. One line per game: `seed`, `levels` (the level of each seat in this
game), `winners` (seats), `rounds`, `fog`, `deep`, `events`, `distance`, `tag`, `water`, `styles`, `errors`, `seconds` (wall-clock, not a
result) and `standing` (the end standing of each seat).

The score of a game for a seat is the one of `tool/baseline_plan.dart`: 1 for a win, 0 for a loss, and a game without a winner by the
standing at the end (1 at 0.2 or more, 0 at -0.2 or less, otherwise one half). What the files say (the share of the higher level is the mean score of its seat, 0 to 1; none of the 800 games had an agent error):

| pairing | lower | higher | games | higher won | higher lost | open | share of the higher level | spread | mean rounds | agent errors |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| ve-e | Very easy | Easy | 200 | 0 | 0 | 200 | 0.583 | 0.186 | 401 | 0 |
| e-m | Easy | Medium | 200 | 22 | 0 | 178 | 0.840 | 0.233 | 385 | 0 |
| m-h | Medium | Hard | 200 | 95 | 0 | 105 | 0.985 | 0.085 | 320 | 0 |
| h-vh | Hard | Very hard | 200 | 80 | 0 | 120 | 0.705 | 0.265 | 284 | 0 |

The two lowest pairings end with almost no decided game (Very easy against Easy: none; the 400 turns are too short for either), so there the standing decides, as in the baseline measurement of `tool/MEASURING.md`.

Stage 1 compares its own
head with these files by the statistic of section 17 (the paired difference of the share of the higher level).
