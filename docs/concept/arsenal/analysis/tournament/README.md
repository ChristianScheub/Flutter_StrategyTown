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

## The stage 1 record

The head side of the gate of stage 1 (section 17; the report is `../stage-01-exit.md`): the same four pairings, the same options and the same seeds as above, **seeds 1 to 100** (the first look of the gate; the base side is the first 100 games of the files above), played with the
binary of the commit `212a9f32`, the code of PR 1.4 as merged (`87b7f123`), three shards at a time (`--games 100 --seed 1 --shard i/3`; the shard files are joined and sorted by seed).

| File | Run |
|---|---|
| `1-head-ve-e.jsonl`, `1-head-e-m.jsonl`, `1-head-m-h.jsonl`, `1-head-h-vh.jsonl` | the measurement that counts: the binary built from `212a9f32` (after the review of PR 1.4) |
| `1-head-eff86153-<pairing>.jsonl` | the first measurement, from the binary of `eff86153` (PR 1.4 before the fix of the review, which stopped Medium and up from training attack helicopters against infantry, and before part of the stage 3 content reached `main`); kept because the gate was passed on it too |

| pairing | lower | higher | base share (first 100 games) | head share | m (points) | L (points) | decided games of the higher level (base / head) | mean rounds (base / head) | agent errors | verdict |
|---|---|---|---:|---:|---:|---:|---|---|---:|---|
| ve-e | Very easy | Easy | 0.595 | 0.600 | +0.5 | -2.7 | 0 / 0 | 401.0 / 401.0 | 0 | pass |
| e-m | Easy | Medium | 0.825 | 0.845 | +2.0 | -1.4 | 8 / 12 | 391.7 / 389.9 | 0 | pass |
| m-h | Medium | Hard | 0.980 | 0.980 | 0.0 | -1.6 | 46 / 57 | 321.4 / 307.4 | 0 | pass |
| h-vh | Hard | Very hard | 0.710 | 0.700 | -1.0 | -4.2 | 42 / 38 | 278.8 / 288.7 | 0 | pass |

The statistic is the paired one-sided 90 % interval of section 17: per seed x = the score of the higher level's seat on the head minus on the base, L = mean(x) - 1.2816 s / sqrt(n); the gate passes when L is at least -10 points (and the order of
the levels holds). Reproduce it with the scores of `tool/baseline_plan.dart` (above): 1 for a win, 0 for a loss, a game without a winner by the standing (1 at 0.2 or more, 0 at -0.2 or less, otherwise one half). Not one game of the 800 had an agent error.

## The record after the independent review of stage 1

The review of the merged stage 1 (finding 1 and note 4, `../stage-01-exit.md`, section 9: D-71 and D-72) asked for the gate again on the fixed code and for one measurement that the adjacent pairings cannot make: **a level against itself, once with and once without
the counter AI** (`tool/tournament.dart --levels hardRules,hardRules^none`: the suffix `^none`, `^basic` or `^advanced` of `tool/player_spec.dart` sets the `ArsenalSkill` of the seat). The same options, seeds 1 to 100, `--swap`, three shards at a time, as above; the binaries were built from the commit before the
fix (`c7134673`, with only the `^` suffix added: `pre`) and from the head of the fix (`fix`).

| File | Run |
|---|---|
| `1-fix-ve-e.jsonl`, `1-fix-e-m.jsonl`, `1-fix-m-h.jsonl`, `1-fix-h-vh.jsonl` | the four adjacent pairings of the gate on the fixed head (base side: the stage 0 files above, the first 100 games) |
| `1-fix-same-h.jsonl` | Hard (`advanced`) against Hard at `none`, the fixed head: the counter AI against itself |
| `1-pre-same-h.jsonl` | the same, on the code before the fix |
| `1-fix-same-m.jsonl` | Medium (`basic`) against Medium at `none`, the fixed head (the code before the fix was not played for Medium) |
| `1-abl-noweights-same-h.jsonl`, `1-abl-nocost-same-h.jsonl`, `1-abl-noorder-same-h.jsonl` | scratch variants of the fixed head, **not committed code**, Hard (`advanced`) against Hard at `none`: the strength comparisons at the weight of `none` (`ThreatModel` and `_allocate` read 0); the land picker without the cost divisor (`costOf: (_) => 1`); the picker orders nothing (`CounterPicker.rank` returns the input order, the candidate lists stay as they are at `advanced`) |

The numbers (`stage-01-exit.md` has the table and the reading): the gate passes on the fixed head on all four pairings (L = -2.7, -1.4, -2.2, -3.6 points); the counter AI at Hard is **behind** the same level at `none` (share 0.425, behind at the end in 85 of 100 games), the same before the fix.

## The stage 2 record

The gate of stage 2 (section 17; the report is `../stage-02-exit.md`): the same four pairings, options and seeds 1 to 100 as the stage 1 record, played with the binary of the head of PR 2.4 (PR 2.5 changes no game), two shards at a time (`--games 100 --seed 1 --shard i/2`; the shard files are joined and sorted by seed). The base side is the stage 1 files `1-fix-<pairing>.jsonl`.

| File | Pairing |
|---|---|
| `2-head-ve-e.jsonl`, `2-head-e-m.jsonl`, `2-head-m-h.jsonl`, `2-head-h-vh.jsonl` | Very easy against Easy, Easy against Medium, Medium against Hard, Hard against Very hard |

| pairing | base share | head share | L (points) | verdict |
|---|---:|---:|---:|---|
| ve-e | 0.600 | 0.600 | +0.0 | pass |
| e-m | 0.845 | 0.845 | -1.6 | pass |
| m-h | 0.975 | 0.975 | -1.3 | pass |
| h-vh | 0.705 | 0.725 | -0.4 | pass |

Not one of the 400 games had an agent error.
