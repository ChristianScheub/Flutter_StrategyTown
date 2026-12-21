# Stage 1: Counter system and land counters (stage file)

This file quotes [`ConceptArsenal.md`](../ConceptArsenal.md) and decides nothing (section 16, autonomous execution, rule 7). It is the working
copy of the exit checklist of stage 1, extended by one box for every named test of the stage and for every row of Appendix A and Appendix C whose
column "Stage" names stage 1. Each box has its source line in the concept. A pull request ticks the boxes it completes; stage 1 is complete when
every box is ticked, or an unticked one is covered by a Proposed decision row (section 16, autonomous execution, rule 3).

**Status: complete, merged on 2026-12-21** (pull requests 334, 336, 338, 341, 343, 345, 354, 355 and the closing record; every box below is ticked). The measurements are in
[`analysis/stage-01-exit.md`](../analysis/stage-01-exit.md), the accepted balance report in [`analysis/counter-matrix-stage-1.md`](../analysis/counter-matrix-stage-1.md) and the tournament record in
[`analysis/tournament/`](../analysis/tournament/README.md).

Stage 1 is the first **content** stage: it changes games on purpose (the table values between existing roles, the dagger entries of Q-16; the six
units and four technologies; the AI that picks by counter). Every pull request says so and follows the determinism procedure of section 16
(the set table, the regenerated files, `determinism_head_twice.sh`). The default order of the pull requests is 1.0, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6
(concept 4414-4427); the measured commit of the tournament gate is the head of 1.4, the last content slice.

## The six standard exit criteria (every pull request; concept 3996-4033)

1. Tests (`dart test` in `packages/game_core`, `flutter test` in `flutter_app`; CI time at most half of `timeout-minutes`).
2. Analyzer (`dart analyze` findings no more than the baseline: 114 for `game_core`, 79 for `flutter_app`).
3. Determinism (`determinism_head_twice.sh` PASS; a content pull request turns `determinism_base_vs_head.sh` red only in the sets marked
   `reachable by this PR: yes`, with the set table, the regenerated files and their table in the description; a pull request that changes no game
   keeps it green).
4. Performance (a pull request that adds no rule or AI behaviour keeps the counters of `save-mid`, `save-late`, `calls-mid` and `calls-late` equal to the base; for any other the per-call ratios stay within N-02).
5. Models are optional and never a gate.
6. Balance (a pull request that changes fights runs `tool/counter_matrix.dart`; the one tournament measurement of the stage is made on the head of 1.4).

## Checklist 1: Counter system and land counters (concept 4147-4158)

- [x] `counter_matrix_test` passes (PR 1.0) and the `counter_matrix` report is accepted: the cross-checks (a) to (d) of 6.3 hold, the reach pass included (no dominator; the counter side wins a cost-equal engagement with at least 60 % of its force left, proposal) (4149) — PR 1.0 (`counter_matrix_test`) and the closing pull request: `analysis/counter-matrix-stage-1.md`, `RESULT PASS` on the 37 types (engagement, reach stride 1 and 2; the readings of D-42; pikeman against cavalry 73 %, anti-armour against armour 71 %, helicopter against armour 100 %)
- [x] `ai_counter_picker_test`: `ArsenalSkill.none` returns the input order unchanged and `AirModule` and the land list choose what they choose today at `none` (golden choices) (4150) — PR 1.4: `ai_counter_picker_test` (the picker cases; the 30 golden rows pass unchanged)
- [x] the golden rows of `ai_counter_picker_test` stay as PR 0.3d recorded them, and the unit-mix tool run for Very easy and Easy is attached with every legacy role within 10 points of the stage 0 record (6.5, proposal) (4151) — PR 1.4: the rows are unedited and pass; `tool/ai_units.dart --mix --compare`: `unit mix: within the band of 10.0 points` (attached to PRs 1.2, 1.3 and 1.4)
- [x] `ai_air_roles_test` (`AirModule` counts and wishes by role: two aircraft of the role fighter are two fighters whatever their type) (4152) — PR 1.4: `test/ai_air_roles_test.dart`
- [x] the tournament gate of section 17 passes (one measurement on the head of PR 1.4, the last content slice; proposal, Q-16) (4153) — `analysis/tournament/1-head-<pairing>.jsonl` and `analysis/stage-01-exit.md`: 100 games per pairing, L = -2.7, -1.4, -1.6, -4.2 points (at least -10), the order of the levels holds, 0 agent errors; the first run on `eff86153` also passed and is kept
- [x] `tool/ai_units.dart` shows pikemen trained against cavalry-heavy opponents (4154) — PR 1.4: `ai_units.dart --versus cavalry` (Medium: machineGunTeam 16, pikeman 8; Hard: machineGunTeam 25, pikeman 12), `ai_units_mix_test`
- [x] `era_rules_test` pins 63 technologies and derives the thresholds from the tables instead of typing them; 37 unit types are pinned (relative pins) (4155) — PR 1.2 and 1.3: the tail of the tree (`pike_formations`, `machine_guns`, `anti_tank_weapons`, `rotorcraft`) is pinned, the sizes 12 / 15 / 11 / 12 / 13 and the thresholds 8, 9, 7 and 8 are derived from `TechTree.standard`; `unit_specs_table_test` pins 31 + 6 = 37 unit types
- [x] `mastery_test` and `unit_roster_test` cover the six new units (4156) — `mastery_test` pins the lines (ranged, infantry, armour, air), `unit_roster_test` and `unit_unlocker_test` run over every `UnitType` (role, trainer, price, unlocker, line, group)
- [x] `tank_destroyer_test` (24/8/150, range 2, 4 actions: it beats a cost-equal tank engagement and loses to infantry by the counter table) (4157) — PR 1.2: `test/tank_destroyer_test.dart`
- [x] the stage 1 replay fixture is committed and replays exactly (`ReplayResult.exact`: 0 mismatches, 0 rejected) (4158) — PR 1.6: `test/fixtures/stage1_replay.jsonl` (721 KB), `replay_fixture_test`: 60 of 60 rounds checked, 0 mismatches, 0 rejected, the recorded final checksum 3400208166

## The named tests and tool runs of stage 1 (concept 4414-4427, 1619-1625, 4585)

- [x] **[1.0]** `counter_matrix_test`: three hand-computed cases (two cost-equal stacks of one role at the empty table end with equal force; a stack whose range exceeds the other's `reachOf` strikes first and takes no damage; the start distance of the stride-2 run is the one the formula gives) and the factor table equals `strongAgainst[domain] ?? 1.0` for every one of the 31 x 31 pairs (4414) — [PR 336](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/336), `test/counter_matrix_test.dart`; the 31 x 31 equality with the table of 6.3 since PR 1.1
- [x] **[1.0]** the engagement pass (alternating first strikes, both starting orders averaged, checks (a) and (b)), the reach pass (checks (d)) and the report format over the unit types that exist (4414) — [PR 336](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/336): `tool/counter_matrix_passes.dart`, `counter_matrix_checks.dart`, `counter_matrix_report.dart`
- [x] **[1.1]** the table values of 6.3 with the shape tests: no dominator over the unit types, the cap 2.5, the symmetry of the derived `counteredBy` (4415, 17) — PR 1.1: `counter_table_test` (the 52 entries, the cap, the symmetry of `counteredBy`, no dominator over the unit types with the types that wait for PRs 1.2 and 1.3 written in the test)
- [x] **[1.1]** `counter_matrix` run on the table and the balance report stored under `docs/concept/arsenal/analysis/` (4415) — PR 1.1: `docs/concept/arsenal/analysis/counter-matrix-1.1.md` (interim: the 18 types of today with the table; the report the stage accepts is made on the head of PR 1.4)
- [x] **[1.2]** the four technologies and the five land units (`pikeman`, `machineGunTeam`, `antiTankGun`, `tankDestroyer`, `mobileFlak`), the barracks cost rows, `anti_air` unlocking `mobileFlak`, the mastery and group rows, the `UnitFactory` cases, appended at the end of `TechTree.standard`; the `era_rules_test` pins change (4417) — PR 1.2: three technologies (`pike_formations`, `machine_guns`, `anti_tank_weapons`; `rotorcraft` comes with PR 1.3) and the five land units, `land_units_test`
- [x] **[1.2]** `bonus_maps_test`: each `attackBonus`, `defenceBonus` and `healthBonus` map equals the table of 6.3 rule 3 (the new land types join the maps of the unit they extend) (4585, 1700) — PR 1.2: `test/bonus_maps_test.dart`
- [x] **[1.2]** `mastery_test` pins the ranged line to `[archer, musketeer, machineGunTeam, antiTankGun, mobileFlak]` and the armour line holds the tank destroyer (1619) — PR 1.2: `mastery_test` (the ranged line holds the machine-gun team, the anti-tank gun and the mobile flak; the infantry line the pikeman; the armour line the tank destroyer)
- [x] **[1.2]** the note for the scenario session (the ids that arrive and the thresholds that move) in the description of the first pull request that adds a technology (K-19) — PR 1.0 (before any technology merges) and PR 1.2 (with the measured start sets)
- [x] **[1.3]** `attackHelicopter` with `rotorcraft`, the airfield cost row, the air module wish, the `air` mastery line and group row (4420) — PR 1.3: `attack_helicopter_test`; the air module wish is gated at `basic` (`AirModule.wantsHelicopter`) until the picker of PR 1.4 builds the air list by role
- [x] **[1.4]** `CounterPicker`, `AiView.matchupPower`, `AiView.roleCount`, the calls in `TrainingModule`, `FleetModule` and `AirModule` with the lists of today first (4421) — PR 1.4 (`ThreatModel.assess` and `MilitaryModule._allocate` call `matchupPower`)
- [x] **[1.4]** the picker cases of `ai_counter_picker_test` (`none` returns the input order; the golden rows stay as recorded) and `ai_air_roles_test` (4421) — PR 1.4
- [x] **[1.4]** the unit-mix tool run (`tool/ai_units.dart --mix --compare`) attached to the pull request (4421) — PR 1.4 (and 1.2, 1.3)
- [x] **[1.5]** UI: role badge, "Strong against" / "Weak against" lists, "Counter: x1.6" line of the attack preview, widget tests (4423, 6.4) — PR 1.5: `UnitCounterInfo` (game_core), `UnitCounterLines` (the unit panel header and the large foreign card), the "Counter" line of the preview and of "Why?", `unit_counter_lines_test`
- [x] **[1.5]** (optional, criterion 5) manifest entries for the six units that reuse an existing `.glb`; the capsule is the fallback (4423) — PR 1.5: pikeman, machine-gun team, anti-tank gun, tank destroyer and mobile flak reuse `soldier_troop.glb`, `musketeer.glb`, `cannon.glb` and `tank.glb`; the attack helicopter has no suitable model and is drawn as the capsule (`model_report.dart`: MISSING, exit 0)
- [x] **[1.6]** the replay fixture of a seeded three-player AI game of 60 rounds under `packages/game_core/test/fixtures/`, `replay_fixture_test` and `tool/record_fixture.dart` (4424) — PR 1.6

## Appendix A rows of stage 1 (concept 4756-4921)

- [x] **[1.2, 1.3]** `models/units/unit.dart`: the six `UnitType` values appended in merge order (4766) — PR 1.2 and PR 1.3
- [x] **[1.2, 1.3]** `models/units/unit_spec.dart`: one row per new unit at the end of `UnitSpecs._byIndex`, armed units with `builtFromSpec: true` and their roles (4767) — PR 1.2 and PR 1.3
- [x] **[1.2, 1.3]** `models/units/unit_factory.dart`: one `case` per new type (4768) — PR 1.2 and PR 1.3
- [x] **[1.2]** `models/buildings/barracks.dart`: a row in `_unitTypeCosts` and the type in `trainableUnits` for the five land units (4770) — PR 1.2: the five rows and the five types in `trainableUnits`
- [x] **[1.3]** `models/buildings/airfield.dart`: a row in `_costs` for the `attackHelicopter` (4772) — PR 1.3: 380 (food 140, wood 110, iron 130)
- [x] **[1.2]** `models/buildings/fortress.dart`: decide per unit which of the new barracks units a fortress trains (the list is not exhaustive) (4773) — PR 1.2: decided, the fortress keeps its four soldiers (a line soldier, not a machine; `land_units_test`)
- [x] **[1.2, 1.3]** `rules/veteran_rules.dart` (`groupOf`), `rules/mastery_rules.dart` (`lineOf`): a row for every armed new unit (4778) — PR 1.2 and PR 1.3
- [x] **[1.1]** `models/combat/counter_table.dart`: the values of 6.3 (the 18 roles of the first design; the `gas` row arrives in stage 11) (4785) — PR 1.1
- [x] **[1.2, 1.3]** `models/research/technology.dart`: the four technologies appended at the end of `TechTree.standard`; `anti_air` unlocks `mobileFlak` (4798) — PR 1.2 (`pike_formations`, `machine_guns`, `anti_tank_weapons`, the `anti_air` unlock, the bonus maps) and PR 1.3 (`rotorcraft`)
- [x] **[1.4]** `agents/rule_based/counter_picker.dart` (new), `ai_view.dart` (`matchupPower`, `roleCount`), `training_module.dart`, `fleet_module.dart`, `air_module.dart` (4847-4849) — PR 1.4
- [x] **[1.2, 1.3, 1.4]** the research priorities of the four new technologies in `ResearchModule.priority` (K-20: `pike_formations` after `drill`, `machine_guns` after `rifled_weapons`, `anti_tank_weapons` after `armoured_warfare`) (6.5) — PR 1.2 and PR 1.3: `pike_formations` after `drill`, `machine_guns` after `rifled_weapons`, `anti_tank_weapons` after `armoured_warfare`, `rotorcraft` after `anti_air`
- [x] **[1.0]** `packages/game_core/tool/counter_matrix.dart`: the engagement and reach passes (4852) — [PR 336](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/336)
- [x] **[1.2]** `test/era_rules_test.dart` and the other pinned counts: the pins change (announced, not edited in `scenario/presets/era_presets.dart`) (4853) — PR 1.2: `era_rules_test`, `unit_specs_table_test`, `unit_names_test`, `save_by_name_test`, `combat_role_test`, `mastery_test`, `counter_matrix_list_test`; `era_presets.dart` is not edited
- [x] **[1.5]** `flutter_app/lib/ui3d/hud/**`: the unit panel lines and the preview line (4851) — PR 1.5

## Appendix C rows of stage 1 (concept 4965-5042)

- [x] **[1.6]** `tool/record_fixture.dart` and the commands of the determinism procedure (`tool/record_fixture.dart` arrives with PR 1.6) (5005) — PR 1.6: `tool/record_fixture.dart` (records, and `--check` replays); `bench.dart golden --suite full --check` and `--update`, `determinism_head_twice.sh` and `determinism_base_vs_head.sh` exist as written and were run on every content pull request of the stage
- [x] **[1.6]** The size of the stage 1 replay fixture (its first line holds the whole start state) and whether a seeded game of 60 rounds passes an era threshold, so that the fixture exercises it (5006) — PR 1.6: the first line is 2.4 KB (the map is rebuilt from the seed, not stored), the file 721 KB; the game passes the first era threshold (two of three players reach era II and choose the era gift), none reaches era III in 60 rounds
- [x] **[1.2]** Whether files under `scenario/` or tests such as `scenario_kit_test.dart` and `start_profiles_test.dart` name technology ids, era sizes or counts that this concept moves (a search for `techsFor`, `59` and the era sizes) (5008) — PR 1.2: no scenario file or scenario test pins an era size or a count (`start_profile_test`, `europe_medieval_test`, `start_era_test` compare with `EraPresets.techsFor`); the measured sets are in the description of PR 1.2
- [x] **[1.2]** Which existing technology bonuses name unit types (`defenceBonus`, `attackBonus` maps) and whether the new units are added to them (5012) — PR 1.2: `bonus_maps_test` (the maps of `bronze_weapons`, `ironworking`, `drill`, `steel_armour`, `rifled_weapons`, `sharpshooters` and `armoured_warfare`)
- [x] **[1.2]** Existing tests that pin counts besides `era_rules_test.dart` (a search for `59`, `31`, `5`, `60 %` and the per-era numbers) (5013) — PR 1.2: found by running the suite and by a search for `59`, `31`; the list is in the description of PR 1.2
- [x] **[every stage]** How many of the 63 new technologies the AI must rank explicitly in `ResearchModule.priority` (5014) — the four technologies of stage 1 are ranked explicitly in `ResearchModule.priority` (`pike_formations` after `drill`, `machine_guns` after `rifled_weapons`, `anti_tank_weapons` after `armoured_warfare`, `rotorcraft` after `anti_air`); `research_priority_test` (stage 3) fails for a technology that is on neither the list nor the written list of those left to the default
- [x] **[1.5]** The model library's behaviour for a missing 3D model (the coloured capsule of `docs/realistic-map/MODELS.md`) (5020) — PR 1.5: a unit without an entry is drawn as the coloured capsule of the owner (`ui_scene/models/objects_layer.dart:376`), and `model_report.dart` prints MISSING and exits 0
- [x] **[1.5]** The widget conventions of the Flutter app (state management, text, localisation) (5022) — PR 1.5: stateless HUD widgets styled with `HudStyle`, text as English literals (no localisation package in `pubspec.yaml`), state through `flutter_riverpod` in the services and screens, derived data from small pure helpers in `game_core` (`UnitCounterInfo`)

## Documents the stage lists (section 16, rule 6; the closing pull request)

- [x] the status line and the status table at the end of section 16 name stage 1 with its pull requests and the date merged — section 16: stages 0, 1 and 3 merged, the row of stage 1 with PRs 334, 336, 338, 341, 343, 345, 354, 355 and the closing pull request (2026-12-21)
- [x] the stage 1 record of the tournament gate under `docs/concept/arsenal/analysis/tournament/` and its report — `analysis/tournament/1-head-*.jsonl` (+ `1-head-eff86153-*.jsonl`), `tournament/README.md` (the stage 1 section) and `analysis/stage-01-exit.md`
- [x] `docs/ai/` and the other documents that describe the AI, the units and the research tree are updated (the picker, the counter table, the new units and technologies) — `docs/ai/counter-picker.md` (new, linked from `docs/ai/README.md`), `docs/ai_levels.md` (the arsenal dial), `docs/era-research.md` (the sizes and thresholds), `docs/military-mastery.md` (the lines of the new units; the veteran groups follow the same lines, `docs/veterans.md` names only the groups)
