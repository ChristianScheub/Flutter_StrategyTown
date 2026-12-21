# Stage 4 (Cyber warfare): the exit measurements

The record of stage 4 of [`ConceptArsenal.md`](../ConceptArsenal.md), written by its closing pull request (section 16, autonomous execution, rule 7; the stage file is
[`stages/stage-04.md`](../stages/stage-04.md), every box of it is ticked). The one balance measurement of the stage, the hack window, is in
[`cyber-window-stage-4.md`](cyber-window-stage-4.md).

## The pull requests

| Pull request | What | Kind | Merged |
|---|---|---|---|
| [351](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/351) | the stage file | documents only (no check starts) | 2026-12-21 |
| [356](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/356) 4.1 | `PlayerResearch.hackedUntil`, `Technology.hackResistance` and `enablesHack`, `CyberRules.dragOf` and `skipsTick`, the tick skip and the carry-through in `ResearchRules.advance`, `cyber_rules_test` | no game changes (nothing writes `hackedUntil` yet) | 2026-12-21 |
| [360](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/360) 4.2 | the command `Hack`, `CyberRules.hack`, `check` and `priceOf`, `BuildingType.dataCentre`, `cryptography`, `cyber_warfare`, `firewalls`, `IncidentKind.cyberAttack`, the app cases, `hack_command_test`, D-48 | content: only the games that open era VI and go on to the cyber branch | 2026-12-21 |
| [361](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/361) 4.3 | `CyberModule`, `ArsenalSkill.hacks` and `guardsResearch`, the research weights, `tool/cyber_window.dart` and its measurement, `ai_cyber_module_test`, D-49 | content (the AI minimum): the games in which a Hard player reaches `cyber_warfare` | 2026-12-21 |
| [362](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/362) 4.4 | the Cyber panel, the research of a hacked target, the banner and the report line, the tile of the data centre, its manifest entry | UI (no game changes) | 2026-12-21 |
| [365](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/365) | the closing record (this file, the status row, the history, the stage file) | documents only | 2026-12-21 |
| [366](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/366) | the cooldown, the price and the stacking as cases of `cyber_rules_test` (section 17 names them there), and no direct `TileMap(...)` call in `hack_command_test` | tests only | 2026-12-21 |

## The standard exit criteria, pull request by pull request

| | 4.1 (356) | 4.2 (360) | 4.3 (361) | 4.4 (362) |
|---|---|---|---|---|
| tests | `game_core` 1577 passed, 1 skipped (base before the last merges of stage 1); `game_scenarios` 17, `game_world` 60 | `game_core` 1613, 1 skipped; `game_scenarios` 17, `game_world` 60 | `game_core` 1631, 1 skipped; `game_scenarios` 17, `game_world` 60 | `flutter_app` 1411 passed and one pacing test that passes alone (a loaded machine); CI green |
| `dart analyze` (`game_core` / `flutter_app`; baselines 114 / 79) | 114 / 79 | 114 / 79 | 114 / 79 | 114 / 79 |
| `determinism_base_vs_head.sh` | identical, 19 games | identical on all four sets, 19 games (see the set table) | identical on all four sets, 19 games (see the set table) | identical, 19 games |
| `determinism_head_twice.sh` | `RESULT PASS` | `RESULT PASS` | `RESULT PASS` | `RESULT PASS` |
| work counters (`save-mid`, `save-late`, `calls-mid`, `calls-late`) | equal to the base | equal to the base | equal to the base (module `cyber`: 8 ms of 7 631 in the profile run) | no change under `packages/` |
| regenerated files | none | `golden.json` (3 of 32 games: `ci-a-p4-s33`, `ci-b-p3-s5`, `ci-b-p4-s13`), `--check` afterwards: 32 identical | `golden.json` (2 of 32 games: `ci-b-p3-s5`, `ci-b-p4-s13`), `--check` afterwards: 32 identical | none |
| CI `determinism` / `game-core` / `flutter-app` (half of 45 minutes is 22.5) | 1 m 43 s / 2 m 55 s / 4 m 48 s | 1 m 45 s / 2 m 20 s / 6 m 36 s | 1 m 58 s / 2 m 11 s / 4 m 39 s | 2 m 05 s / 2 m 51 s / 5 m 04 s |

The set table of the content pull requests 4.2 and 4.3: `default`, `classic` and `options` **not reachable** (the highest era any game of them reaches is IV), `late` **reachable** (the
games reach era VI: highest era 6 on base and head) **and identical**: in 120 rounds from era V no player finishes the ten technologies of stage 3 and goes on to `cryptography` or
`cyber_warfare`, so no result line of the four sets moves; the job `determinism` was green on every pull request of the stage. What moves is the behaviour lock: the long games of
250 to 300 rounds in which a player gets there (`golden.json`, rows above). The only red tests met on the way were two pins that the new content has to change by definition
(`save_by_name_test`: the appended `dataCentre`; `research_priority_test`: the tenth pick of the levels that hack) and a merge conflict of the stage 1 and stage 4 additions at the end of
`ai_levels_test.dart`, resolved by keeping both.

## The head of `main` after stage 4 (`55c4baf2`)

- `dart test` in `packages/game_core`: 1639 passed, 1 skipped (4 m 05 s); `game_scenarios`: 17 passed; `game_world`: 60 passed; `flutter test --concurrency=2 --exclude-tags screenshots`: 1412 passed (5 m 31 s).
- `dart analyze`: `game_core` 114, `flutter_app` 79 (the baselines 114 and 79).
- `determinism_head_twice.sh HEAD`: `determinism: the head gives identical lines twice on all sets (19 games)`, `RESULT PASS`.
- `bench.dart golden --suite full --check`: `behaviour lock holds: 32 games identical`.
- `dart run tool/cyber_window.dart --games 50`: `RESULT PASS`, 307 windows (`cyber-window-stage-4.md`).

## The checklist of stage 4 against the evidence

| Box | Evidence |
|---|---|
| the hack is measured in research ticks: 70 % of the unhacked sum (85 % with `cryptography`) within one tick per university, played twice from one saved state, the completed technologies reported and not gated | `hack_command_test` (the window from five start rounds, 7 of 10 per university, 8 or 9 with `cryptography`, the unhacked run loses nothing) and `tool/cyber_window.dart` |
| `tool/cyber_window.dart` prints both figures over 50 seeded games | 307 windows, 357 universities through the window: **2 500 of 3 570 ticks hacked (70.0 %)**, **3 056 with `cryptography` (85.6 %)**, every university within one tick; finished technologies 161 unhacked, 87 hacked, 99 with `cryptography` (reported) |
| `CyberRules.priceOf` equals 5 % of `EraRules.costOf` of `cyber_warfare` per resource and `Hack` charges exactly it | `hack_command_test` (1 125 wood, 975 stone, 900 iron; one short in any resource gives `notEnoughResources`; the price follows the cost factor of a made tree) |
| `skipsTick` skips 30 +-1 of 100 rounds at drag 300 | `cyber_rules_test`: exactly 30 from every start, any ten in a row skip exactly three |
| a drag never exceeds 300 per mille | `CyberRules.dragFor` asserts it; `cyber_rules_test` runs every resistance from 0 to 1000 |
| `cryptography` halves the drag | `cyber_rules_test` (a made technology of 500) and `hack_command_test` (the real one: 150; with `firewalls` 75) |
| `hackedUntil` survives `ResearchRules.advance` for a player without a library | `cyber_rules_test` |
| a recorded replay with hacks reproduces its checksum | `hack_command_test` (three hacks in 14 rounds replayed `exact`, the final checksum equal) |
| a state without a hack serialises and hashes as today | `cyber_rules_test` (no `hackedUntil` in the JSON; `checksum` equals `checksumOfText` with one) and `determinism_base_vs_head.sh` identical |
| the research speed of a player that is not hacked does not change (a test) | `cyber_rules_test` and `hack_command_test` ("no tick is lost in 90 rounds", "the same speed as before"), and the work counters equal to the base |

## Appendix C of stage 4 (the facts to check at the start of the stage)

| Fact | Result |
|---|---|
| Where `PlayerResearch` is rebuilt without carrying every field | one place, `ResearchRules.advance` for a player without a library (it now carries `hackedUntil`); `scenario_start.dart:175` makes a fresh seeded record; the rest are tests |
| Whether the API of the backend documents its commands | no: `command_handlers.dart` decodes through `CommandCodec`, a codec case is enough (Q-10); `backend_service` compiles on every pull request of the stage |

## What the stage decided on the way

- **D-48** (4.2): the drag slows the research of technologies and not the levels of military mastery; the data centre is a `CityBuilding` of 300 / 250 / 150 with a level cap of 1; the three technologies cost 14 / 12 / 11, 15 / 13 / 12 and 14 / 12 / 11 (the price of one hack is 1 125 / 975 / 900); `DiplomacyRules.recordCyberAttack`. The figure "about 20 000 of each resource" of 6.2.5 rule 1 was a twentieth of a technology of the first design and is corrected.
- **D-49** (4.3): `ArsenalSkill.hacks` and `guardsResearch`, the research bonuses (+200, +100, +3), the target of a hack, the grudge of 30 rounds.
- Text corrected by the code in the same pull requests: 6.2.5 rules 1, 2 and 4, 6.3 (the data centre), 6.5 (principle 2 and the `CyberModule` bullet as built), Appendix A (the stage columns of the technology and the diplomacy rows).
- Nothing the owner decided changed; no exit criterion was dropped.

## What the next stages find

- The data centre is a `CityBuilding` in `cityLifeTypes` and `CityArea.cityOnly`; stages 6 to 8 and 14 add their buildings the same way (one `case` in `Building.create`, `createBuilding` and `_buildFromJson`, one app case each). The rogue-AI event of stage 14 reads "a data centre" with `state.buildings.any((b) => b.type == BuildingType.dataCentre && b.ownerID == p)`.
- `CyberRules.check` is the one place that says whether a hack is allowed; the AI and the panel both ask it. `ArsenalSkill.hacks` and `guardsResearch` are the getters; stage 15 adds the hack against a research leader to `CyberModule` (the payment is exempt from the reserve, 6.5).
- The measurement tool saves seeded games and plays windows from them: the same shape serves any later stage that measures an effect over a window (`SeededResearch` with `--start-era 6`).
