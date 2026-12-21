# Stage 2 (Stealth core, submarines): the exit record

The record of the closing pull request of stage 2 of [the arsenal concept](../ConceptArsenal.md) (section 16, checklist 2, the stage file
[`stages/stage-02.md`](../stages/stage-02.md)). Stage 2 is **complete except two items that say what is open** (section "Open" below).
Written on 2026-12-21 against `main` after PR 2.5, with the SDK of CI (Dart 3.14.3, Flutter 3.50.3). No stage-level review (Opus) was made:
the implementing session had no subagent tool.

## The pull requests

| PR | What | Pull request |
|---|---|---|
| stage file | the exit checklist as boxes | [358](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/358) |
| 2.0 | `counter_matrix`: the stealth strike (x1.25, the first strike of a stack that strikes in every round), concealment in the engagement and reach passes, check (c), the Stealth section | [359](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/359) |
| 2.1 | `Stealth`, `Detectors`, `UnitSpec.stealth/detects`, the submarine and the destroyer, `submarines` and `sonar`, `StealthRules`, `Perception.measure`; D-50 | [364](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/364) |
| 2.2 | the concealment layer of the perception (`Perception.conceal`, the tracker), the bump, the stealth strike, tower fire, mines, the app's reads of foreign units, the stealth saves and gate rows of the bench; D-51 | [369](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/369) |
| 2.3 | `MoveUnit.covert`, the covert variant of the closed land, `CovertRules`, `TerritoryExpulsion` with the stealth units, the incident `covertIntrusion` | [375](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/375) |
| 2.4 | `CovertModule`, `ArsenalSkill.crossesCovertly` and `wantsDetectors`, `AiMemory.stealthSeen`, the destroyer wish, the research wishes | [376](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/376) |
| 2.5 | `StealthInfo` and `StealthLines`, "Go covert" in the border question, `RoundReport.stealthNews` | [377](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/377) |
| closing | this record, the counter-matrix report, the tournament files, the status row, `docs/ai/covert-module.md`, the handover | [378](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/378) |

## The standard criteria, pull request by pull request

What was measured on the head of each pull request (the CI jobs `game-core`, `flutter-app`, `build` and `game-scenarios` were green on every merged head; `apk` and `ipa` are ignored by the owner's rule).

| PR | Analyzer (`game_core` / app) | Determinism (base against head) | Counters, golden |
|---|---|---|---|
| 2.0 | 114 / 79 | identical (tool only) | not involved |
| 2.1 | 114 / 79 | the `late` set differs, on purpose and said in the description (the era VI threshold 8 to 9 and the two technologies); head twice identical | `golden.json` regenerated (5 games); the counters equal to the base |
| 2.2 | 114 / 79 | identical on the four sets; head twice identical | 32 games identical, `save-stealth` added; the new gate rows `perceptionScans / (commands + 1)` and `concealTiles / perceptionScans` |
| 2.3 | 114 / 79 | identical on the four sets (19 games, base `4b721d02`); head twice not run (nothing differs) | 33 games identical; every counter equal to the base; `dart test` 1744 passed, 1 skipped |
| 2.4 | 114 / 79 | identical on the four sets (19 games); head twice identical (19 games) | `golden.json` regenerated, 10 of 33 games change on purpose (the Hard levels research the submarine line); the fixed-call counters equal to the base; `dart test` 1752 passed, 1 skipped; unit mix within the band (largest 0.79 points) |
| 2.5 | 114 / 79 | no game change | not involved; `stealth_ui_test` (7 cases) and the neighbouring widget tests pass |

The tests that depend on the clock (`pacing_test`, `explore_test` of the app) fail when the machine is loaded and pass alone; no test was skipped, disabled or quarantined.

## The balance measurements

**Counter matrix** (`counter-matrix-stage-2.md`, `dart run tool/counter_matrix.dart --pass all --new submarine,destroyer`): (a) and (b) hold on the engagement and both reach passes; (c) holds for the submarine (attack helicopter from 2 tiles at 380, destroyer from 4 tiles at 400, harbour from 2, lighthouse from 3); RESULT PASS. D-50 (cost 420 and the exemption of hard-counter targets in check (b)) is what makes (a) and (b) hold together.

**Tournament gate** (section 17; the files `tournament/2-head-<pairing>.jsonl`, see `tournament/README.md`): the four adjacent pairings, 100 games each, seeds 1 to 100, `--swap`, fog and deep diplomacy on, 400 turns, the binary built from the head of PR 2.4 (the code of PR 2.4 and 2.5 plays the same games), base side the stage 1 files `1-fix-*.jsonl`. x per seed is the score of the higher level's seat on the head minus on the base, L = mean(x) - 1.2816 s / sqrt(n); the gate passes at L of -10 points or more.

| pairing | games | base share | head share | m (points) | L (points) | decided games of the higher level (base / head) | mean rounds (base / head) | agent errors | verdict |
|---|---:|---:|---:|---:|---:|---|---|---:|---|
| ve-e | 100 | 0.600 | 0.600 | +0.0 | +0.0 | 0 / 0 | 401.0 / 401.0 | 0 | pass |
| e-m | 100 | 0.845 | 0.845 | +0.0 | -1.6 | 12 / 10 | 389.9 / 388.0 | 0 | pass |
| m-h | 100 | 0.975 | 0.975 | +0.0 | -1.3 | 59 / 47 | 307.9 / 313.5 | 0 | pass |
| h-vh | 100 | 0.705 | 0.725 | +2.0 | -0.4 | 38 / 40 | 288.7 / 285.9 | 0 | pass |

Very easy against Easy plays the same 100 games as on the base (both levels are `none`, nothing of stage 2 reaches them); the other pairings differ only through the levels from `basic` upwards.

**Unit mix** (`ai_units.dart --mix --games 20 --turns 150 --levels veryEasy,easy` against `ai-unit-mix-base.json`): within the band of 10 points; the largest change is -0.79 points (siege at Easy). Very easy and Easy train no ship or aircraft of a type outside the 31 of stage 0.

**Performance** (`bench.dart run --suite full --only calls-mid,calls-late,calls-stealth,save-stealth`, head of 2.4 against the base before it): every counter equal to the base; the stealth gate rows hold (`perceptionScans / (commands + 1)` at most 1, `concealTiles / perceptionScans` 680 on `calls-stealth`).

**Incidents** (`border_incidents.dart --level medium --seeds 1..20 --players 3 --turns 250`): 20 Medium games, no `covertIntrusion` (the totals: borderTension 220, cityTaken 134, peaceKept 81, sharedWar 51, warDeclared 130, peaceRefused 451, allianceLeft 5, treatyBroken 6).

**Stall probe** (`stall_probe.dart --levels hardRules,hardRules --rounds 1000` to 1500): seed 100001 ends on the base in round 241 and stays open on the head (50 cities each after 1000 rounds); seed 100002 ends on both (256 and 271); seed 100003 stays open on both after 1001 rounds. A Hard against Hard game that does not end exists on the base too; whether the research wish moves the share of such games was not measured (three seeds are no statistic).

## Decisions and concept corrections

- **D-50** the submarine costs 420 and check (b) does not count a unit's hard-counter targets (PR 2.1); **D-51** one stealth scan per state serves every viewer, and the perception gate counts distinct unit lists (PR 2.2).
- Concept corrections made in the pull request that found them: 6.2.2 rule 9 (the stealth strike is on the first strike of a stack that strikes in every round), rule 10 case (vii) (a first-tile bump cannot arise), 11.4 (2) (the cache as built), Appendix C (the stealth save is made by `tool/bench/make_stealth_save.dart`, not `ai_duel.dart`: the benchmark games never build a harbour).
- Not a concept correction, found on the way: the status table at the end of section 16 has no row for stage 1.

## Open

1. **The AI trains no submarine in a game.** `FleetModule` wishes for destroyers (from `basic`, after a sighting) and `CovertModule` moves submarines (at `advanced`), both pinned by `ai_covert_module_test`, but in 12 seeded Hard games of 300 rounds (`ai_units.dart --mix --games 12 --turns 300 --levels hardRules`) no submarine and no destroyer was trained (roles `submarine` and `escort` 0.0; 17 warships in all). So the covert move and the destroyer wish are not seen in a game. Continue: let `FleetModule` train one submarine for a level that `crossesCovertly` once `submarines` is known and a harbour stands; regenerate `golden.json`; run the gate and the mix again; look for the destroyer after a sighting.
2. **Own concealed units are not drawn translucent, and the submarine and the destroyer have no manifest entry** (the 2D painter draws every ship the same way). Continue: see the box in `stages/stage-02.md`.
3. Other modules do not plan around a stealth unit that stands on closed land (6.5); an ordinary move there is refused.
4. No stage-level review. The review rule of the run (the handover, section 3) asks for one read-only Opus review over the merged diff of stage 2.
