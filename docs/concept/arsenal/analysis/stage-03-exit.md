# Stage 3 (Era VI base, economy and science): the exit measurements

The record of stage 3 of [`ConceptArsenal.md`](../ConceptArsenal.md), written by its closing pull request (section 16, autonomous execution, rule 7; the stage file is
[`stages/stage-03.md`](../stages/stage-03.md), every box of it is ticked). The pace of era VI itself, the one balance measurement of the stage, is in
[`era-six-pace-stage-3.md`](era-six-pace-stage-3.md).

## The pull requests

| Pull request | What | Kind | Merged |
|---|---|---|---|
| [335](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/335) | the stage file | documents only (no check starts) | 2026-12-21 |
| [337](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/337) 3.1 | the sixth `EraRules` row, the counts and the UI read from the tables | no game changes | 2026-12-21 |
| [342](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/342) 3.2 | the ten technologies, the research weights, `era_six_test`, `tech_effects_test`, `research_priority_test`; no free mastery level for era VI | content: only the games that open era VI | 2026-12-21 |
| [346](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/346) 3.3 | the era lines of `ai_duel`, the research view tests, `neural_new_techs_test`, the documents, the pace measurement and D-45, D-46 | tool, tests, documents | 2026-12-21 |
| [348](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/348) 3.4 | the late-era determinism set in both scripts and the workflow comment | scripts | 2026-12-21 |
| [350](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/350) | the closing record (this file, the status table, the history) | documents only | 2026-12-21 |

## The standard exit criteria, pull request by pull request

| | 3.1 (337) | 3.2 (342) | 3.3 (346) | 3.4 (348) |
|---|---|---|---|---|
| tests | `game_core` 1437 passed, `flutter_app` all passed | `game_core` 1491 (before the last merge of stage 1), `flutter_app` 1383, `game_scenarios` 17, `game_world` 60 | the new tests pass; CI green | CI green |
| `dart analyze` (`game_core` / `flutter_app`; baselines 114 / 79) | 114 / 79 | 114 / 79 | 114 / 79 | 114 / 79 |
| `determinism_base_vs_head.sh` | identical, 17 games | identical on the three sets, 17 games (the sets never get beyond era IV) | identical, 17 games | identical, 19 games (four sets) |
| `determinism_head_twice.sh` | `RESULT PASS` | `RESULT PASS` | `RESULT PASS` | `RESULT PASS` (19 games) |
| work counters (`save-mid`, `save-late`, `calls-mid`, `calls-late`) | equal to the base | equal to the base | no behaviour added | no behaviour added |
| regenerated files | none | `golden.json` (7 of 32 games: the ones that open era VI), `--check` afterwards: 32 identical | none | none |
| CI `determinism` / `game-core` / `flutter-app` (half of 45 minutes is 22.5) | 1 m 23 s / 2 m 53 s / 7 m 03 s | 1 m 37 s / 2 m 30 s / 7 m 08 s | 1 m 26 s / 2 m 25 s / 6 m 26 s | 2 m 01 s / 2 m 02 s / 6 m 26 s |

The set table of the content pull request 3.2: `default`, `classic` and `options` **not reachable** (the highest era any game of them reaches is IV), `late` **reachable** (run by hand
before PR 3.4 added it: on the base `eras` 5 and 5, on the head 6 and 6, and the result lines of seeds 3 and 4 differ). The job `determinism` was green on every pull request of the stage.

## The head of `main` after stage 3 (`c6e5069e`, with the stage 1 pull requests merged up to 1.3)

- `dart test` in `packages/game_core`: 1528 passed, 1 skipped (2 m 36 s); `game_scenarios`: 17 passed; `game_world`: 60 passed; `flutter test --concurrency=2 --exclude-tags screenshots`: 1391 passed (3 m 45 s).
- `dart analyze`: `game_core` 114, `flutter_app` 79 (the baselines 114 and 79).
- `determinism_head_twice.sh HEAD`: `determinism: the head gives identical lines twice on all sets (19 games)`, `RESULT PASS`.
- `bench.dart golden --suite full --check`: `behaviour lock holds: 32 games identical`.

## The checklist of stage 3 against the evidence

| Box | Evidence |
|---|---|
| `EraRules.eras.length` is 6 and no literal count of eras or technologies remains outside the frozen neural features | `era_rules_test`; the grep below |
| `era_rules_test` and `era_catchup_test` derive every count and threshold from the tables | PR 3.1; they passed on the base before and after the sixth row and after stage 1's technologies without a pin changed by hand |
| 8 of 10 seeded games reach era VI and the AIs can afford it | `era-six-pace-stage-3.md`: no exception in 10 of 10, **1 of 10 within 80 rounds, 10 of 10 within 120** (the first number is replaced by D-45), **17 of 20** basic or advanced players complete 3 technologies within 60 rounds (D-46 for the costs) |
| `EraPresets.techsFor(6)` closed under `requires`, `eraOf` of the whole tree is 6 | `era_six_test` |
| the golden vectors are unchanged with the ten technologies present | `features_golden_test` (0 differences) and `neural_new_techs_test` |
| every technology has an effect or an unlock | `tech_effects_test` |
| `docs/era-research.md` updated | PR 3.1 and 3.3 |

The grep of the first box, on the head of `main` (`plannedCostFactorVI` only in the concept's own history and in one sentence of `docs/era-research.md` that says it is gone; every other hit is a reference to the 59 legacy technologies (the first 59 of the tree, the table of the legacy ids, the frozen neural inputs) or to the five tiers of the mastery range, not a count of the game's tree):

```
docs/era-research.md:25:reserved its factor, `plannedCostFactorVI`, is gone. A Stone Age before era I is not built. The era of a technology is just its
packages/game_core/lib/src/rules/era_rules.dart:167:  /// The events of the rules asked for "era 2" of three; with five eras it
packages/game_core/lib/src/rules/mastery_rules.dart:603:  /// ten levels, so the first five eras): the Digital Age (era VI) adds no level
packages/game_core/test/era_rules_test.dart:119:      expect(tree.technologies.take(59).map((t) => t.id).toSet(), {for (final e in legacyEraTable.values) ...e},
packages/game_core/test/era_rules_test.dart:120:          reason: 'the 59 of before the concept are the first 59 of the tree: what `EraPresets.techsFor` picks stays');
packages/game_core/test/era_rules_test.dart:121:      expect([for (final t in tree.technologies.skip(59)) if (t.era <= 5) t.id], ['pike_formations', 'machine_guns', 'anti
packages/game_core/test/era_rules_test.dart:124:      final afterLegacy = tree.technologies.skip(59).toList();
packages/game_core/test/era_rules_test.dart:130:      expect(sizes, [for (var e = 1; e <= 5; e++) legacyEraTable[e]!.length + tree.technologies.skip(59).where((t) => t.er
packages/game_core/test/era_rules_test.dart:287:      final added = tree.technologies.skip(59).where((t) => t.era <= 3).length;
packages/game_core/test/era_six_test.dart:66:      expect(tree.technologies.take(firstOfSix).every((t) => t.era <= 5), isTrue, reason: 'eras I to V come first, in their o
packages/game_core/test/land_units_test.dart:115:      expect([for (final t in TechTree.standard.technologies.skip(59)) if (t.era <= 5) t.id], ['pike_formations', 'machin
packages/game_core/test/land_units_test.dart:116:      for (final id in ids.skip(59)) {
packages/game_core/test/neural_new_techs_test.dart:11:/// content only; this is the other half: the same states with every technology beyond the 59 legacy ones **present*
packages/game_core/test/neural_new_techs_test.dart:13:/// What the network reads **about research** (the share of the 59 done, the era, the share of the era, the busy uni
packages/game_core/test/neural_new_techs_test.dart:26:/// `Observation` index 11 (done / 59) and the research block of the empire features (the era, its share, the busy u
packages/game_core/test/neural_new_techs_test.dart:34:  test('the tree holds technologies beyond the 59 legacy ones, so the test has something to add', () {
packages/game_core/test/neural_new_techs_test.dart:49:      expect(after[observationResearch], before[observationResearch], reason: 'done / 59 counts the legacy technolog
packages/game_core/test/mastery_test.dart:263:      for (var era = 1; era <= 5; era++) {
```

## Decisions and corrections of the concept made on the way

- **D-44** (PR 3.2): era VI gives no free mastery level (the table-driven code would have granted one; 6.2.4 rule 6 and `docs/military-mastery.md` say so).
- **D-45** (PR 3.3): "within 80 rounds" becomes "within 120 rounds" (measured 1 of 10 and 10 of 10); the second half of the box holds.
- **D-46** (PR 3.3, text corrected after the review of stage 3): the base costs of the ten technologies are about **a twentieth** of the first design and of era V's (14 / 12 / 11 against about 280 / 240 / 220), so a technology costs about **half** of one of era V; the estimate of the AGI chapter (6.2.10, K-21) falls about 18-fold, from 15 M to about 0.85 M wood per resource; stage 15 recomputes it and the owner may revisit the cost level before then.
- **D-47** (the review fix): the worth of a technology in a trade reads `EraInfo.tradeFactor` (the cost factor, 75 for era VI), because at 1500 a technology of era VI was worth 8 times the price of its research.
- 6.3 rule 3: `robotics` lists every armed land type and a new armed land type joins it (and has a `robotics` entry in the table of `bonus_maps_test`); 6.3 carries the base costs and times of the ten.
- The score of the neural features: found in PR 3.2 and fixed there for a moment, then taken from stage 1 (D-43), which froze the same input at the same time; `neural_new_techs_test` pins the rest.

## Not done as written, and why

- The first number of the pace box (80 rounds): replaced by D-45, no criterion dropped.
- The raise of `timeout-minutes` of the `determinism` job (PR 3.4): not needed, the four sets take about 3 minutes on a 4-core machine and about 2 in CI, 60 minutes is far above twice that; the workflow comment says what to do if a set ever comes near half of it.
- No independent Opus review was asked for during the stage (an option for a pull request of size L, section 16, autonomous execution, rule 5): the tools of that session cannot start a subagent. One was made afterwards (2026-12-21, read-only, of the merged stage): its findings are fixed in [352](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/352) (the trade value of era VI, D-47; the scratch tools; the era help) and [353](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/353) (D-46, 6.2.10, 6.3 and K-21 stated with the true ratios, the statuses of D-43 to D-46, the reachability box of stage 15).
