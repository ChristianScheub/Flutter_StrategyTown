# Stage 0: Guardrails (stage file)

This file quotes [`ConceptArsenal.md`](../ConceptArsenal.md) and decides nothing (section 16, autonomous execution, rule 7). It is the working
copy of the exit checklist of stage 0, extended by one box for every named test of the stage and for every row of Appendix A and Appendix C whose
column "Stage" names stage 0. Each box has its source line in the concept. A pull request ticks the boxes it completes; stage 0 is complete when
every box is ticked, or an unticked one is covered by a Proposed decision row (section 16, autonomous execution, rule 3).

Stage 0 is pure refactoring: it changes no game result and no save (the three display renames of D-35 change display text only).
The default order of the pull requests is 0.3a, 0.1, 0.2, 0.3b, 0.3c, 0.3d, 0.3e, 0.4, 0.5, 0.6 (concept line 4368).

## The six standard exit criteria (every pull request; concept 3996-4033)

1. Tests (`dart test` in `packages/game_core`, `flutter test` in `flutter_app`; CI time at most half of `timeout-minutes`).
2. Analyzer (`dart analyze` findings no more than the baseline of PR 0.3a).
3. Determinism (`determinism_head_twice.sh` PASS; a stage 0 pull request also passes `determinism_base_vs_head.sh`: base equals head).
4. Performance (the three existing counters of `save-mid` and `save-late` equal the base; in full once PR 0.3c has merged).
5. Models are optional and never a gate.
6. Balance (no fights change in stage 0; the stage 0 record of the tournament gate is made by PR 0.3e).

## Checklist 0: Guardrails (concept 4128-4145)

- [ ] **[every PR]** `determinism_base_vs_head.sh` PASS on all sets (identical) (4130)
- [x] **[0.1]** a test proves `matchup == strongAgainst[domain] ?? 1.0` for every pair of the 31 existing unit types (4131)
- [x] **[0.1]** preview equals damage (4132)
- [x] **[0.2]** feature vectors for existing states equal the golden vectors, including a state exactly at an era threshold and one at the V to VI boundary (7 of the 11 era V ids plus `radar` gives era 5, N-05) (4133)
- [x] **[0.1]** `UnitSpecs` length equals the enum length (pinned) (4134)
- [ ] **[0.5]** `unit_names_test` (every display name is unique and every `UnitType` id and save name is unchanged, D-35) (4135)
- [x] **[0.3d]** `ai_counter_picker_test` passes on this head with expected values written from the unchanged modules (the only frozen record of Very easy and Easy), and `tool/ai_units.dart --mix --compare` against the base record stored by this stage prints no difference (4136)
- [ ] **[0.4]** `ai_levels_test` pins the `ArsenalSkill` of every level, and a grep in the pull request shows `.arsenal` only in `ai_profile.dart` and `ai_levels.dart` (4137)
- [ ] **[0.3e]** `--start-era 4` on the three tools starts every player with `EraPresets.techsFor(4)` and research goes on (test; the library rule is handled, Appendix C) (4138)
- [ ] **[0.6]** `EraRules.skyAndSeaTechs` is 40 and derived (eras I to III plus 3; `era_rules_test`) (4139)
- [x] **[0.3a]** `determinism_head_twice.sh` prints PASS on the head (the sets of `determinism_base_vs_head.sh`, each run twice) (4140)
- [x] **[0.3a]** `docs/concept/arsenal/analysis/baseline-<date>.md` holds `dart --version` and `flutter --version`, the `dart analyze` counts of `game_core` and `flutter_app`, the CI durations of `game-core` and `flutter-app` (against half of their `timeout-minutes`) and the branch protection of `main` (4141)
- [x] **[0.3a]** `packages/game_core/dart_test.yaml` declares the tag `slow`; `determinism_check.dart` prints the `eras` line per game; the `determinism` job uploads `out/diff.*.txt` with `if: always()` (4142)
- [x] **[0.3b]** the bench scenarios print the new work counters (N-02) and `bench.dart compare` prints the ratios of N-02 (3); the three existing counters equal the base (4143)
- [ ] **[0.3c]** the hand-count test of the fixed-call program passes (one reach query of budget 3 gives `reachCalls` 1 and `reachNodes` 25) and `calls-mid` and `calls-late` have their base record in `baseline-<date>.md` (4144)
- [ ] **[0.3e]** the Q-09 save-by-name test passes and the stage 0 record of the tournament gate (section 17) is stored under `docs/concept/arsenal/analysis/tournament/` (4145)

## The named tests of stage 0 (concept 4382-4406, 1625-1627, 4545-4560)

- [x] **[0.1]** `combat_role_test` (4384)
- [x] **[0.1]** `counter_table_test` (equals the legacy factor) (4384)
- [x] **[0.1]** `unit_specs_table_test` (length and names) (4384)
- [x] **[0.1]** `unit_roster_test` (R-24, with its exemption list written in the test) (4384)
- [x] **[0.1]** the unlocker test (`canTrain` without an unlocker; `unit_unlocker_test`, section 17) (4385)
- [x] **[0.1]** `preview_equals_damage_test` (every pair of unit types) (4386)
- [x] **[0.1]** the trainer test of 6.3 for the types that exist: every unit type a trainer lists costs at least one resource above 0 and is listed by exactly one trainer (1625)
- [x] **[0.2]** `features_golden_test` (the frozen neural vectors) (4133, section 17)
- [x] **[0.3b]** the work counters `pathNodes`, `reachNodes` and `gameOverRuns` behind their flags (4394)
- [ ] **[0.3c]** `Kind.calls`, `fixed_calls.dart`, `calls-mid` and `calls-late` (4395)
- [x] **[0.3d]** `ai_counter_picker_test` with the golden choices only; `tool/ai_units.dart --mix` and `--compare`; `ai-unit-mix-base.json` (4396)
- [ ] **[0.3e]** `tool/counter_matrix.dart` skeleton; the Q-09 test; `--start-era N` and `--tech ids` on `tool/tournament.dart`, `tool/ai_duel.dart` and `tool/determinism_check.dart` (4397)
- [ ] **[0.4]** `ai_levels_test` (4402-4404)
- [ ] **[0.5]** the three display renames of D-35 and the update of every test and label that shows one of the three names (4405)
- [ ] **[0.6]** `era_rules_test` pinning 40 and the derivation of `skyAndSeaTechs` (4406)

## Appendix A rows of stage 0 (concept 4751-4921)

- [x] **[0.1]** `models/units/unit_spec.dart`: `role` field with a default and the `role` of the 31 existing rows (the other new fields arrive with the stages that use them)
- [x] **[0.1]** `models/combat/combat_role.dart`: new (the 19 roles; the 19th, `gas`, is an enum value and a table row from the start)
- [x] **[0.1]** `models/combat/counter_table.dart`: new, no entries in stage 0 (the values arrive in stage 1)
- [x] **[0.1]** `models/combat/combat_system.dart`, `attack_breakdown.dart`: `matchup` instead of `strongAgainst[domain]` (one line each)
- [x] **[0.1]** `agents/rule_based/tactics.dart` (~226), `air_module.dart` (~229): the other two readers call `matchup`
- [x] **[0.2]** `agents/neural/features.dart`, `observation.dart`: freeze (the 59 legacy technology ids and a frozen `_legacyEra`; no size change)
- [ ] **[0.6]** `rules/era_rules.dart`: `skyAndSeaTechs` derived from the sizes of eras I to III (read by `agents/rule_based/doctrine.dart:75`)
- [ ] **[0.4]** `agents/rule_based/ai_profile.dart`, `ai_levels.dart`: `ArsenalSkill`, `AiProfile.arsenal`, one line each in `copyWith` and `sameDials`, a value per level
- [ ] **[0.3e]** `packages/game_core/tool/counter_matrix.dart`: new tool, the skeleton

## Appendix C rows of stage 0 (concept 4965-5042)

- [ ] **[0.3e]** How a seeded start set of `--start-era N` survives `ResearchRules.advance` (a player without a library forgets it): seed again in every round for a player with a library, as `--alltech` does
- [ ] **[0.3e]** That a save made by `ai_duel.dart --save-at` with `--start-era` and `--tech` loads in the bench harness unchanged, that `bench.dart run --only <names>` selects it, that the fixed-call program of PR 0.3c runs on it and that `compare` prints the counters of a scenario the base lacks
- [x] **[0.3a]** That the commands of the determinism procedure exist as written: `bench.dart golden --suite full --check` and `--update`, `tool/determinism_head_twice.sh`, and that `determinism_base_vs_head.sh` prints the `diff.<set>.txt` files that the pull request attaches (`tool/record_fixture.dart` arrives with PR 1.6)
- [x] **[0.3a]** The `dart analyze` baseline: the root `analysis_options.yaml` includes `flutter_lints` while the pubspecs list `lints`, and CI runs no analyzer
- [x] **[0.1]** How `AttackBreakdown` is used outside the combat rule (C-10)
- [ ] **[0.5]** Where the display names `Galleon`, `Fighter` and `Bomber` (`UnitSpec.name`) are shown and whether any display name enters a checksum or a log text (saves are by enum name)
