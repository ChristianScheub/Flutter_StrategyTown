# Stage 1 (Counter system, land counters): the exit record

The record of the closing pull request of stage 1 of [the arsenal concept](../ConceptArsenal.md) (section 16, checklist 1, the stage file
[`stages/stage-01.md`](../stages/stage-01.md)). Stage 1 is **complete**: every box of the stage file is ticked with its evidence. Written on
2026-12-21 against `main` after PR 1.6, with the SDK of CI (Dart 3.14.3, Flutter 3.50.3).

## The pull requests

| PR | What | Pull request |
|---|---|---|
| stage file | the exit checklist as boxes | [334](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/334) |
| 1.0 | `counter_matrix`: the engagement pass with check (a) and (b), the reach pass, the report format; hand-computed tests | [336](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/336) |
| 1.1 | the 52 entries of the counter table (6.3), the shape tests, the interim report | [338](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/338) |
| 1.2 | the technologies `pike_formations`, `machine_guns`, `anti_tank_weapons` and the five land units (pikeman, machine-gun team, anti-tank gun, tank destroyer, mobile flak), cost, mastery and group rows, D-42 and D-43 | [341](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/341) |
| 1.3 | `attackHelicopter` with `rotorcraft` | [343](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/343) |
| 1.4 | `CounterPicker`, `AiView.matchupPower` and `roleCount`, the calls in the training, fleet, air, threat and military modules; one read-only review of the pull request and its findings fixed | [345](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/345) |
| 1.5 | the role badge and the counter lines of the unit panel, the "Counter" line of the preview, the model entries | [354](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/354) |
| 1.6 | the replay fixture, `tool/record_fixture.dart`, `replay_fixture_test` | [355](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/355) |
| closing | the tournament record, the accepted `counter_matrix` report, this record, the status table, the documents | [357](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/357) |

## The six standard criteria, pull request by pull request

| PR | Tests (`game_core` / app) | Analyzer (`game_core` / app) | Determinism (base against head) | Counters |
|---|---|---|---|---|
| 1.0 | 1449 + 1 skipped / not touched | 114 / 79 | identical (tool only) | not involved |
| 1.1 | 1449 / 1381 | 114 / 79 | the three sets differ (default 8 of 9 games, classic 4 of 4, options 3 of 4), head twice identical | the lock `golden.json` regenerated |
| 1.2 | 1485 + 1 / 1382 | 114 / 79 | the three sets differ (9, 4, 4), head twice identical | the lock regenerated (28 of 32 games) |
| 1.3 | 1494 / 1383 | 114 / 79 | identical (no set reaches era V), head twice identical | the lock regenerated (9 of 32 games) |
| 1.4 | 1558 + 1 / 1383 | 114 / 79 | the four sets differ (default 9 of 9, classic 4 of 4, options 4 of 4, late 2 of 2), head twice identical (19 games) | fixed calls equal to the base; the lock regenerated (10 of 32 games on the review commit) |
| 1.5 | 1558 + 1 (the head of 1.4; one label changed) / 1401 | 114 / 79 | identical on the four sets (19 games) | not involved |
| 1.6 | 1564 + 1 on `main` after 1.6 (the 1558 of 1.4, the 3 cases of the fixture and the tests that other pull requests added in between) / not touched | 114 / 79 | identical on the four sets (19 games) | not involved |

The CI jobs on the last two pull requests of the stage: `game-core` 2 m 49 s and 2 m 53 s, `flutter-app` 4 m 54 s and 6 m 57 s (the limit of both is 45 minutes, half of it 22.5); `ipa` and `apk` were ignored as ordered, `determinism` was red by design on 1.1, 1.2 and 1.4 and green on the others.

## The exit checklist, in short

- **`counter_matrix` accepted** on the 37 types of the roster: [`counter-matrix-stage-1.md`](counter-matrix-stage-1.md), `RESULT PASS` (engagement, reach with stride 1, reach with stride 2). The hard counters hold: the
  pikeman beats cavalry with 73 % of its force left on average, the anti-armour units beat armour with 71 %, the attack helicopter beats armour with 100 %; no new type beats more than three quarters of the other armed types of its domain. The readings of (a) and (b)
  are those of D-42 (the engagement pass over the hard counters of the table, check (b) per domain for the types the stage adds) and the table value machine-gun team against pikeman is 1.2, not 1.3 (6.2.1 rule 7(b): no unit type has a matchup of 1.3 or more against more than half of the other armed unit types; with the machine-gun team at 1.3 it was one type over).
- **Very easy and Easy choose as before**: the golden rows of `ai_counter_picker_test` are as stage 0 recorded them (30 pass unchanged on every pull request of the stage); the unit mix of both levels is within 10 points of the stage 0 record
  (`tool/ai_units.dart --mix --games 20 --turns 150 --levels veryEasy,easy --compare ...`: exit 0; Very easy footman 26.17 % against 26.84, ranged 35.20 against 35.01, none 38.63 against 38.16; Easy footman 21.25 against 21.12, ranged 34.50 against 33.86, siege 6.64 against 7.43), and
  they train none of the new types in 150 turns.
- **`tool/ai_units.dart --versus cavalry`** shows pikemen trained against cavalry-heavy opponents (six cavalry units in sight, 3 rounds, two barracks): Medium trains 8 pikemen next to 16 machine-gun teams, Hard and Very hard 12 next to 25; against armour the tank destroyer comes first (16 and 25), against aircraft the mobile flak; Very easy and Easy ignore the enemy.
- **Tournament gate** (section 17), below: passes on all four pairings, on the code of the merged head of PR 1.4.
- **Replay fixture**: `test/fixtures/stage1_replay.jsonl` replays exactly (60 of 60 rounds checked, 0 mismatches, 0 rejected, the recorded final checksum 3400208166).
- **Pins**: 63 technologies in eras I to V (12 / 15 / 11 / 12 / 13; 73 with the ten of era VI that stage 3 added) and 37 unit types, the thresholds of eras II to V 8, 9, 7 and 8, all derived from the tables in `era_rules_test` (relative pins); the neural network still reads the 59 legacy technologies (D-43 froze the one place where the era threshold leaked into its score input).

## The tournament gate

One measurement of the stage, as section 17 asks: a paired run of two adjacent levels, `--swap`, the same seeds on both sides, 400 turns, two players, fog and deep diplomacy, random events off, the realistic world. The base side is the stored
record of stage 0 (`tournament/0-head-<pairing>.jsonl`; stage 0 changes no game). The head side is `tournament/1-head-<pairing>.jsonl`: seeds 1 to 100 (the look at 100 games), played with the binary built from the commit `212a9f32` (the code of PR 1.4 merged as `87b7f123`). The statistic is the paired difference
of the score of the higher level's seat per seed, the one-sided 90 % interval L = m - 1.2816 s / sqrt(n); the gate passes when L is at least -10 points.

| pairing | base share of the higher level (100 games) | head share | m (points) | s | L | U | decided games of the higher level (base / head, none lost) | mean rounds (base / head) | agent errors | verdict |
|---|---:|---:|---:|---:|---:|---:|---|---|---:|---|
| Very easy / Easy | 0.595 | 0.600 | +0.5 | 0.251 | -2.7 | +3.7 | 0 / 0 | 401.0 / 401.0 | 0 | pass |
| Easy / Medium | 0.825 | 0.845 | +2.0 | 0.265 | -1.4 | +5.4 | 8 / 12 | 391.7 / 389.9 | 0 | pass |
| Medium / Hard | 0.980 | 0.980 | 0.0 | 0.123 | -1.6 | +1.6 | 46 / 57 | 321.4 / 307.4 | 0 | pass |
| Hard / Very hard | 0.710 | 0.700 | -1.0 | 0.246 | -4.2 | +2.2 | 42 / 38 | 278.8 / 288.7 | 0 | pass |

The order of the levels holds in every pairing (the head share of the higher level is above one half with its margin). **The first look passed on all four pairings**, so the gate stopped at 100 games (the cap is 200); no other look was taken.

**Two runs, both kept.** The first run was made on the binary of `eff86153`, the code of PR 1.4 as first pushed (m +0.5, +2.5, 0.0, +2.0; L -2.7, -1.0, -1.3, -0.7: pass on all four). The review of PR 1.4 found that Medium and up could train attack helicopters against infantry (finding 1); the fix
changes what Medium and up train, so the measurement was made again on the fixed code (the table above) and is the one that counts; the first is stored as `tournament/1-head-eff86153-<pairing>.jsonl` (the two runs differ in 95 of the 100 games of Easy against Medium, 65 of Medium against Hard and 62 of Hard against Very hard, and in none of Very easy against Easy; besides the fix they differ by the stage 3 content that `main` had gained in between, era VI). The base side of both is the stage 0 record; the head includes the stage 3 content that was on
`main` at the time (era VI and its pace; the first run had a part of it, the second all of it), which the base does not: a stage 3 effect on these 400-turn games shows as a difference here and did not harm the head. Later pull requests of other stages (for instance the trade value of stage 3's fix) are not in the measured code.

## Decisions and corrections made on the way

- **D-42**: the readings of checks (a) and (b) of `counter_matrix` (section 9). **D-43**: the neural freeze had a hole (the era threshold moved the score input); `_frozenTotal` reads the legacy technologies.
- 6.3: the exact costs of the five land units and the helicopter; N-05 corrected; the machine-gun team against the pikeman is 1.2.
- 6.5, as built: at `ArsenalSkill.none` the fleet and air lists are **exactly today's lists** (galleon and warship; fighter, bomber, patrol bomber), not "cut to the 31 legacy types" (the cruiser and the flak cruiser join from `basic`); the enemy mix is read by unit type; the bomber count leaves the sea hunters out; `matchupPower` is read by `ThreatModel.assess` and
  `MilitaryModule._allocate`, not by `DefenceModule`; the fall-back of the air list leaves the helicopter and the sea hunter out (they have a wish and a limit of their own); the lists rank only what the AI can train now (review of PR 1.4).
- Appendix C: the replay fixture's first line is 2.4 KB (the map is written as generator parameters), not large; a seeded game of 60 rounds passes the first era threshold (two of three players reach era II), not the second.

## Not done as written, and why

- The unit panel's counter lines are in the large card of a foreign unit (a single unit), not in the small card or the stack card (they have no room; the panel header of an own unit is the place that matters).
- The attack helicopter has no model: it is drawn as the coloured capsule (criterion 5, models are optional); the other five units reuse existing `.glb` files.
- Cruiser and flak cruiser are not in the lists of Very easy and Easy (today's lists never named them), which is why the lists at `none` differ from the wording of 6.5 (see above).
- The tournament was played at 100 games per pairing (the first look); 200 games were not needed.
- The measurement of the gate was made twice because the review changed the code under test (above); the first run is kept.
- One Opus review was requested for PR 1.4 (the complex one); it found one major and four minor findings, all fixed in the same pull request.

## After the independent review of stage 1 (2026-12-21)

A read-only Opus review of the merged stage found four things (section 18): **1 (major)** the strength comparisons of the counter AI read the picker's zero against aircraft; **2 (minor, documentation)** the neural score freeze of D-43 is partial; **3 (minor, documentation)** the replay fixture
does not fail on a change of what a computer player does; **4 (note)** the base side of the tournament gate is the stage 0 record, so the head's stage 3 content confounds that measurement. The fixes are one pull request (the number is in `stages/stage-01.md`); it changes games on purpose at `basic` and above (an AI decision).

### Finding 1: enemy aircraft and the strength comparisons (D-52)

`CounterPicker.matchupPowerOf`, read by `ThreatModel.assess` (weight 1.0 at `advanced`) and by `MilitaryModule._allocate` (0.5 at `basic`), multiplied a unit by the mean of the picker's `_hit`, which is 0 when the defender is an aircraft and the attacker cannot shoot at the sky. `threatsNear` and the fighters of
`ThreatModel` include enemy aircraft, so a land unit counted 0 (Hard) or half (Medium) of its strength against them. Verified by `test/ai_matchup_air_test.dart` on the unfixed code (7 of its 13 cases fail there), with 16 soldiers on campaign and one enemy bomber six tiles from the city:

| | at `none` | before the fix | after the fix |
|---|---|---|---|
| Hard and Very hard: ratio of `ThreatModel` | 0.07 | 1.00 | 0.07 |
| Hard and Very hard: posture, army target of `AiPlan` | calm, 25 | defensive, 75 | calm, 25 |
| Medium: defenders pinned by `_allocate` | 2 | 4 | 2 |

The comparison now reads `CounterTable.matchup` as it is; the zero stays in `CounterPicker.score`, where it ranks the mobile flak first against a bomber. At `none` nothing changes. The evidence of the six criteria is in the description of the pull request: the four sets of `determinism_base_vs_head.sh` identical (19 games; no game of them has an enemy
aircraft near a city of a counter AI), `determinism_head_twice.sh` PASS, `golden.json` regenerated for 2 of 32 games (`ci-b-p3-s5` from round 291, `save-air` from round 70), the work counters of `save-mid`, `save-late`, `calls-mid` and `calls-late` equal to the base, the analyzer at 114.

### The tournament gate again, on the fixed head

The command and the options are those of the first record (above); the head side is the binary of the fix (base `c7134673`), 100 games per pairing, seeds 1 to 100; the base side is the stage 0 record, as before.

| pairing | base share | head share | m (points) | s | L | U | decided games of the higher level (base / head, none lost) | mean rounds (base / head) | agent errors | verdict | L of the first record |
|---|---:|---:|---:|---:|---:|---:|---|---|---:|---|---:|
| Very easy / Easy | 0.595 | 0.600 | +0.5 | 0.251 | -2.7 | +3.7 | 0 / 0 | 401.0 / 401.0 | 0 | pass | -2.7 |
| Easy / Medium | 0.825 | 0.845 | +2.0 | 0.265 | -1.4 | +5.4 | 8 / 12 | 391.7 / 389.9 | 0 | pass | -1.4 |
| Medium / Hard | 0.980 | 0.975 | -0.5 | 0.133 | -2.2 | +1.2 | 46 / 59 | 321.4 / 307.9 | 0 | pass | -1.6 |
| Hard / Very hard | 0.710 | 0.705 | -0.5 | 0.241 | -3.6 | +2.6 | 42 / 38 | 278.8 / 288.7 | 0 | pass | -4.2 |

The order of the levels holds. Against the first record (`1-head-*.jsonl`, the binary of `212a9f32`) the games are identical in 100 of 100 (Very easy / Easy), 100 of 100 (Easy / Medium), 70 of 100 (Medium / Hard) and 93 of 100 (Hard / Very hard): the fix reaches only games in which an aircraft is near a city of a counter AI (and the
binary also holds what `main` gained since the first record).

### Note 4: the base side is confounded, and an adjacent pairing cannot see a flaw both levels share

The base side of the gate is the stored record of stage 0 and the head includes stage 3's era VI content, so every comparison of the gate measures the stage 1 content **and** the era VI content together; and in an adjacent pairing both levels use the counter AI (Medium at `basic`, Hard at `advanced`) or neither (Very easy and Easy), so a flaw
that Medium, Hard and Very hard share moves the higher level less than the gate can tell. The clean measurement of the counter AI is **one level against itself, once with `ArsenalSkill.advanced` and once with `none`**, the same code on both sides.

### The counter AI against itself (D-53): a negative result

`tool/tournament.dart --games 100 --seed 1 --players 2 --turns 400 --fog --deep --swap --levels hardRules,hardRules^none`: 100 games, seeds 1 to 100, both seats played by Hard (no head start), one of them with the counter AI switched off. The score of a game for a seat is 1 for a win, 0 for a loss and, for an open game, 1, 0.5 or 0 by the standing at the end (0.2 or more, between, -0.2 or less);
the standing is the share of cities (60 %) and army strength (40 %) against a fair share, from -1 to 1.

| run | share of the counter AI (90 % interval) | decided (won / lost / open) | end standing of the counter AI (mean, se) | ahead / behind at the end | mean rounds |
|---|---|---|---|---|---|
| **Hard `advanced` against Hard `none`, fixed head** | **0.425** (0.382 to 0.468) | 3 / 14 / 83 | **-0.168** (0.041) | 15 / 85 | 364.5 |
| the same, code before the fix | 0.425 (0.382 to 0.468) | 3 / 14 / 83 | -0.168 (0.041) | 16 / 84 | 364.5 |
| strength comparisons at the weight of `none` (scratch variant) | 0.410 (0.364 to 0.456) | 4 / 14 / 82 | -0.169 (0.042) | 17 / 83 | 361.9 |
| land picker without the cost divisor (scratch variant) | 0.470 (0.425 to 0.515) | 7 / 11 / 82 | -0.062 (0.044) | 41 / 58 | 359.8 |
| the picker orders nothing, the candidate lists as at `advanced` (scratch variant) | 0.475 (0.434 to 0.516) | 8 / 9 / 83 | -0.034 (0.044) | 51 / 47 | 363.9 |
| Medium `basic` against Medium `none`, fixed head (the code before the fix was not played) | 0.455 (0.429 to 0.481) | 0 / 3 / 97 | -0.082 (0.020) | 18 / 82 | 398.4 |

**Reading.** The counter AI at Hard is clearly **weaker** than the same level without it: it holds 41.6 % of cities and army at the end on average, is behind in 85 of 100 games and in both seats (first seat -0.145, second -0.191), and the whole 90 % interval of its share (0.425) is below one half. Medium has the same sign
and a smaller size (-0.082, behind in 82 of 100 games). It does not come from the fix of finding 1: 2 of the 100 games differ between the code before and after it (seeds 43 and 67), because enemy aircraft near a city are rare in these games. It does not come from the strength comparisons either: the variant that reads the weight of `none` there is as weak
(-0.169), although 43 of its games differ. It comes from the **ordering of the picker** (`CounterPicker.rank`): the variant in which the picker orders nothing (the candidate lists and the weights as at `advanced`) is at parity (-0.034, share 0.475, interval 0.434 to 0.516), and the variant without the cost divisor in the land list recovers about two thirds of the
loss (-0.062). With no enemy in sight the score of a candidate is its strength over its cost (times the diversity), an order that differs from the strongest-first order that `none` keeps; which units it puts first was not measured here. The gate of section 17 passed all four pairings because it compares adjacent levels, which cannot see this. This is a finding and not a fix
of this pull request: D-53 records it; what to do about it (the score of the picker is a proposal of 6.5) is for the next change of the picker, which has the same-level run as its acceptance test.
