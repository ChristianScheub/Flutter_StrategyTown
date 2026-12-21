# Stage 2: Stealth core and submarines (stage file)

This file quotes [`ConceptArsenal.md`](../ConceptArsenal.md) and decides nothing (section 16, autonomous execution, rule 7). It is the working
copy of the exit checklist of stage 2, extended by one box for every named test of the stage and for every row of Appendix A and Appendix C whose
column "Stage" names stage 2. Each box has its source line in the concept. A pull request ticks the boxes it completes; stage 2 is complete when
every box is ticked, or an unticked one is covered by a Proposed decision row (section 16, autonomous execution, rule 3).

Stage 2 is a **content** stage and the first one that touches the perception: `Stealth` and `StealthRules` (concealment is a detection layer on top of sight,
D-18), the filtered perception of every viewer (`Perception`, `PerceptionTracker`, `game_screen._known`), the bump, the stealth strike, tower fire that skips
concealed units, covert crossing of closed land (`MoveUnit.covert`, D-23 of the concept, ADR-009) with its round-end consequences (`CovertRules.settle`,
`IncidentKind.covertIntrusion`), the `submarine` and the `destroyer` with the technologies `submarines` (era IV) and `sonar` (era V), and the AI minimum
(D-14: detectors wished when stealth is seen; no covert crossing below `advanced`, so no incident by the lower levels). Every pull request says which kind it is
and follows the determinism procedure of section 16 (the set table, the regenerated files, `determinism_head_twice.sh`). A game without a stealth unit must
play as before (the fast path of 11.4 (1)).
The pull requests, by dependency (concept 4450-4461): 2.0 (`counter_matrix` learns the stealth strike and check (c)), 2.1 (the data model, `StealthRules`,
`submarine`, `destroyer`, `submarines`, `sonar`), 2.2 (the perception, the bump, the stealth strike, tower fire, mines), 2.3 (covert crossing and incidents),
2.4 (the AI: `CovertModule`, the fleet list from the harbour, detectors, research weights), 2.5 (the UI: unit panel lines, "Go covert", notifications, models),
then the closing record (the measurements, the status row, the documents). Stage 2 depends on stages 0 and 1 (12.7); it merges in any order against stages
3 and 4, so every count is relative: a pull request pins what its base holds after the rebase plus its own additions (two technologies, two unit types) and
derives every threshold from the tables.

## The six standard exit criteria (every pull request; concept 3996-4033)

1. Tests (`dart test` in `packages/game_core`, `flutter test` in `flutter_app`; CI time at most half of `timeout-minutes`).
2. Analyzer (`dart analyze` findings no more than the baseline: 114 for `game_core`, 79 for `flutter_app`).
3. Determinism (`determinism_head_twice.sh` PASS; a content pull request turns `determinism_base_vs_head.sh` red only in the sets marked
   `reachable by this PR: yes`, with the set table, the regenerated files and their table in the description; a pull request that changes no game
   keeps it green).
4. Performance (a pull request that adds no rule or AI behaviour keeps the counters of `save-mid`, `save-late`, `calls-mid` and `calls-late` equal to the base; for any other the per-call ratios stay within N-02; N-02b on `save-stealth` and `calls-stealth`).
5. Models are optional and never a gate.
6. Balance (a pull request that changes fights runs `tool/counter_matrix.dart`; the tournament measurement of the stage is made on the head of the last content slice, 2.4).

## Checklist 2: Stealth core and submarines (concept 4173-4186)

- [ ] With no stealth unit on the map `Perception.of(s, p)` and `PerceptionTracker.of(s)` return the same object as they return without the concealment layer (the real state with fog off, the same fog state with fog on) and `perceptionScans` shows no scan beyond the O(units) check (unit test) (4175)
- [ ] with fog off and a concealed unit the filtered state carries `playersIn` (a rival whose only unit is a concealed submarine and who has no base is not eliminated on the perception: `stealth_rules_test`) (4176)
- [ ] and the committed stage 1 command log replays exactly, or is re-recorded in the pull request with the reason (step 2 of the determinism procedure: new era IV and V technologies, tower fire and the bump can move it; `replay_fixture_test`; `rulesVersion` is not raised, `exposedRound` is hashed only when above 0) (4177)
- [ ] the tracker `check` oracle is green over seeded games with submarines (4178)
- [ ] the `stealth_attack_test` cases of 6.2.2 pass (a move onto or through a tile with a concealed enemy at war succeeds, ends early and exposes both; `validMoves` offers that tile) and the scenarios of 6.2.3 (4179)
- [ ] alternating covert and ordinary path queries equal the unmemoized answers (4180)
- [ ] a Medium AI with a submarine next to a neutral neighbour issues no move that ends or passes on closed land (0 in 20 seeded games, proposal) (4181)
- [ ] `counter_matrix` runs the stealth strike and check (c) for the submarine (PR 2.0, `counter_matrix_test`) (4182)
- [ ] tournaments with submarines: no stall (`tool/stall_probe.dart`), the AI builds destroyers against submarines, and Very easy and Easy train no ship or aircraft of a new type and keep every legacy role within 10 points of the stage 0 record (the unit-mix tool run and the fleet list of 6.5: today's list first, cut to the legacy types at `none`; the golden rows of `ai_counter_picker_test` unchanged) (4183)
- [ ] performance: the gate of N-02 on the fixed-call scenarios `calls-mid` and `calls-late` (stealth-free saves) and N-02b on `save-stealth` and `calls-stealth` (made by `ai_duel.dart --start-era 4 --tech submarines --save-at`, submarines on both sides) (4184)
- [ ] Q-02, Q-15 and Q-19 decided (4185)
- [ ] N-02b, the second case: alternating two viewers on one state gives one scan for each on the first pass, no scan on the second and identical list identities on the second pass (the one-slot-per-side cache of 11.4 (2)) (4186)

## The named tests, tools and pull requests of stage 2 (concept 4450-4461, 4572-4600, 698-740, 741-841, 1894-1906, 2010-2031)

- [x] **[2.0]** `counter_matrix` learns the stealth strike (a stealth stack that starts un-exposed deals x1.25 with its first strike only and is exposed afterwards; alternate rounds, both starting orders averaged), the concealment rule of the reach pass (a concealed stack is struck only by a hunter that detects it) and check (c); the report prints the detector of every stealth unit (4450, 1829-1833) — PR 2.0: `tool/counter_matrix_stealth.dart` (the factor, the two rounds of exposure, `detectionRange`, check (c) with `DetectorSource` and `StealthCheck`), `Stack.volleyFactor` and `Stack.struck` in the passes, the "Stealth" section and the `(c)` verdict of the report; a stack that strikes in every round has the factor with its first strike only (6.2.2 rule 9 says so since this pull request). The units get their stealth data from `UnitSpec` in PR 2.1, so the stage 1 report is byte-identical (checked against `analysis/counter-matrix-stage-1.md`)
- [x] **[2.0]** `counter_matrix_test` gets two hand-computed cases: the x1.25 applies to the first strike of the stack and not to the second; a concealed stack out of every hunter's detection range takes no damage (4450) — PR 2.0: the group "the stealth strike and concealment (PR 2.0)" (25 + 20 against 46 health, 98 of 100 kept; a blind hunter keeps striking nothing for two rounds while the stack takes 0, the same stack with a detection range or without stealth is struck in round 1)
- [x] **[2.1]** `Stealth`, `StealthMedium`, `Detectors` (`models/units/stealth.dart`, `models/units/detectors.dart`), the `UnitSpec` fields `stealth` and `detects`, `Technology.detectionBonus`, the exports (4451, 4792, 4821) — PR 2.1: `models/units/stealth.dart`, `models/units/detectors.dart` (the base ranges of the harbour, the lighthouse, the airfield, the flak tower and the city centre), `UnitSpec.stealth` and `detects`, `Technology.detectionBonus`, the exports
- [x] **[2.1]** `CombatCapability.exposedRound` in its five places (field and `copyWith`, `Unit.props`, `Unit.toJson` only when above 0, `UnitFactory.fromJson`, the checksum of `GameRecorder`), with the checksum test (`checksum == checksumOfText` for a state with an exposed unit); an unarmed unit has no capability and cannot be exposed (4451, 4800, 2801, 618) — PR 2.1: the field, `Unit.props`, `Unit.toJson` (only above 0), `UnitFactory.fromJson`, `GameRecorder` (key and hash order); `stealth_rules_test` (the checksum equals `checksumOfText` for an exposed unit, a game without exposure serialises as before)
- [x] **[2.1]** `StealthRules` (`concealedFrom`, `isConcealed`, `bonusOf`, `seenOnPath`, `detectionRisk`, `expose`; the outward scan and the last-value cache with one slot per side) and `stealth_rules_test` (range minus signature, minimum 1, adjacency, side sharing, technology bonus, exposure window; the partisan, spy and special-forces rows of 6.2.2) (4451, 4576, 598-740, 2859) — PR 2.1: `concealedFrom`, `isConcealed`, `bonusOf` (through `ResearchRules.detectionBonus`), `expose`, `isExposed`, `strikeFactor`, `anyStealth`, the cache with one slot per side and the scan outward from the stealth units; `seenOnPath` comes with 2.3 and `detectionRisk` with 2.5 (the callers that need them); `stealth_rules_test` (range minus signature, minimum 1, adjacency, side sharing, technology bonus, buildings, exposure window, fast path, cache hits and the two-viewer case)
- [x] **[2.1]** `submarine` (IV, 18/4/90 r2 a4, stealth submerged signature 2, harbour, `submarines`) and `destroyer` (V, 13/7/110 r3 a5, detects submerged 6, harbour, `sonar`) with their `UnitSpecs` rows, `UnitFactory` cases, harbour cost rows, roles (`submarine`, `escort`), mastery (navy line) and group rows, `submarines` (`naval_mines`, `steel_hulls`) and `sonar` (`submarines`, `detectionBonus[submerged]` +2), appended at the end of `TechTree.standard`; the `mastery_test` navy list and the `unit_roster_test` cover the two units (4451-4453, 1518-1519, 1671, 1679, 1623) — PR 2.1: `submarine_test` (numbers, harbour order and prices 420 and 400, D-50, the unlocks, mastery and group, matchups); the navy line of `mastery_test` holds both
- [x] **[2.1]** the `detects` entry of the stage 1 `attackHelicopter` (submerged 4, the detection table of 6.3) (4452, 1516) — PR 2.1 (also the patrol bomber's, 6 submerged, of the detection table)
- [x] **[2.1]** the era sizes and thresholds derive from the tables (two technologies of eras IV and V: `era_rules_test` pins what the base holds plus two), and the note for the scenario session (the ids that arrive and the thresholds that move) is in the description (K-19, 3926, 4557) — PR 2.1: era IV holds 13 and era V 14; the thresholds II to V stay 8, 9, 7 and 8 and era VI opens at 9 (8 before); the note for the scenario session is in the description of PR 2.1
- [ ] **[2.2]** `Perception._of`, `PerceptionTracker` (the concealment filter with fog on and off; `playersIn` kept with fog off), `game_screen._known` (one line), the counters `perceptionScans` and `concealTiles` (N-02b) (4454, 4849-4850, 620-628, 374)
- [ ] **[2.2]** targets in `CombatRules.attack` (`ActionError.nothingToAttack` where the attacker's side sees no unit), tower, fortress and flak fire skipping concealed units (`defensive_tower.dart`, `flak_tower.dart`; `turn_service.dart` untouched), `EraRules.visibleRivals` skipping concealed units, mines (4454-4455, 629-647, 4857, 698-702)
- [ ] **[2.2]** the bump (the blocker predicate of the path finder leaves out units concealed from the mover's side, `PathFinder.blocked` answers free, `MovementRules.moveUnit` stops the mover on the last free tile and exposes both), the stealth strike (x1.25, `CombatSystem.attackDamage`, `AttackBreakdown.of`, the damage cache bit of `tactics.dart`) (4454-4455, 648-697)
- [ ] **[2.2]** `stealth_attack_test` (the eight cases of 6.2.2 rule 10, no target, mines and the stealth strike: x1.25 only for an un-exposed unit, at most every second round), `perception_stealth_test` (the tracker oracle over seeded random walks with stealth units), `tower_fire_stealth_test`, `preview_equals_damage_test` with the stealth strike (4454-4455, 4572-4584)
- [ ] **[2.2]** the three places of the HUD that read foreign units on the real state, `Stats3D._standing`, `ForeignCard3D.objectsAt` and `Diplomacy3D.fightersOf`, read the filtered state, and a grep of `ui3d` and `screens` for other reads of foreign units (4454, 4851, 623-625, 2122)
- [ ] **[2.2]** `NavalRules.embark` and `MovementRules.boardableBoat` refuse a stealth unit (`wrongUnitType`, no cargo, Q-14) (703-709)
- [ ] **[2.3]** `MoveUnit.covert` (codec written only when true, executor, `MovementRules.moveUnit`), the covert variant of `TerritoryRules.closedLand`, the covert bits of the path finder (the context slots, the route and the reach key, the defaulted `covert` parameter of `path` and `reachable`), `BorderCrossing` (4456-4458, 4852-4855, 748-784)
- [ ] **[2.3]** `CovertRules.settle` (one call inside `DiplomacyRules.endOfRound`, between `DealRules.settle` and `TerritoryExpulsion.settle`), `CovertRules.checkPath`, `TerritoryExpulsion.expel` as the one function that moves stranded units, `settle(state, {passageEnded})`, `IncidentKind.covertIntrusion` (-8, 20 rounds, no reputation weight) with its case in `diplomacy_details.dart` (4456-4458, 4858-4859, 787-832, 4377-4379)
- [ ] **[2.3]** `covert_crossing_test` (a covert move through closed land, no `DeclareWar`; the same move without the flag stays refused with `borderClosed`; the flag is ignored for a unit without stealth; alternating covert and ordinary path queries with `memoize` on and off; undetected stays quiet, detected gives one incident and an expulsion, one incident per directed pair per 3 rounds, a pass-through recorded at move time and never twice, tiles with a building of the land owner stay closed, war and peace transitions) (4583, 4180)
- [ ] **[2.3]** a recorded replay that includes a covert crossing reproduces its final checksum (4630)
- [ ] **[2.3]** the border owner is told in the pull request description (the coordination rule of section 16) (4458)
- [ ] **[2.4]** `CovertModule` (`agents/rule_based/covert_module.dart`) with covert moves at `advanced` (`ArsenalSkill.crossesCovertly`), its only distinct verb; the module is the only AI code that sends `MoveUnit(covert: true)` and plans with `PathFinder.path(..., covert: true)` (4459, 2010-2022)
- [ ] **[2.4]** the `FleetModule` list built from the harbour's `trainableUnits` (today's list first, cut to the legacy types at `none`, 6.5), the destroyer wish from `basic` when a visible enemy has stealth or after a `covertIntrusion`, the research weights of `submarines` and `sonar` in `ResearchModule.priority` (K-20), `AiMemory.stealthSeen` (4459, 2023-2028, 4802)
- [ ] **[2.4]** `ai_covert_module_test` (a Medium AI with a submarine next to a neutral neighbour issues no move that ends or passes on closed land; `advanced` crosses before a declaration; Very easy, Easy and Medium create no incident by themselves) and `ai_counter_picker_test` unchanged (4600, 4181)
- [ ] **[2.5]** unit panel stealth lines (signature and detection range, "concealed" / "exposed" with icon and text, not by colour alone, N-06), the "Go covert" choice of the border prompt with the hint of `StealthRules.detectionRisk` (sends `MoveUnit(covert: true)`), the notifications derived from `RoundReport.between`, own concealed units drawn translucent, models (a manifest entry that reuses an existing `.glb`, or the capsule) (4460-4461, 1894-1906, 4856)
- [ ] **[2.5]** widget tests (derived values only) for the unit panel lines, the covert hint and the notifications (4666)
- [ ] **[closing]** the exit record under `docs/concept/arsenal/analysis/` (the measurements of checklist 2), the counter-matrix report with check (c) for the submarine, the tournament record of the gate, the status row at the end of section 16, the documents (`docs/ai/`) and the ticked boxes of this file (4364-4370)

## Appendix A rows of stage 2 (concept 4785-4876)

- [x] **[2.1, 2.5]** `models/units/unit.dart`: `UnitType.submarine` and `UnitType.destroyer` appended in merge order (4789) — PR 2.1 appended both (2.5 adds no type)
- [x] **[2.1]** `models/units/unit_spec.dart`: the fields `stealth` and `detects` with defaults; the two rows at the end of `UnitSpecs._byIndex` (armed, `builtFromSpec: true`), the `detects` entry of the attack helicopter (4790) — PR 2.1
- [x] **[2.1]** `models/units/unit_factory.dart`: one case per new type (4791) — PR 2.1
- [x] **[2.1]** `models/units/stealth.dart` and `models/units/detectors.dart`: new (4792) — PR 2.1
- [x] **[2.1]** `models/buildings/harbour.dart`: a row in `_costs` for `submarine` and `destroyer` (4794) — PR 2.1 (420 and 400, D-50)
- [x] **[2.1]** `models/units/capabilities/combat_capability.dart`, `models/units/unit.dart` (`props`, `toJson`), `unit_factory.dart` (`fromJson`), `commands/game_recorder.dart` (`_unitKeys`, hash order): `exposedRound` in all five places (4800) — PR 2.1
- [ ] **[2.1, 2.4]** `agents/rule_based/ai_memory.dart`: `stealthSeen` (4802)
- [x] **[2.1]** `rules/veteran_rules.dart` (`groupOf`) and `rules/mastery_rules.dart` (`lineOf`): a row for the armed new units, and the pins of `mastery_test` for the navy line (4801, 1623) — PR 2.1: the navy line and the navy group hold both units; `mastery_test` pins the navy list
- [ ] **[2.2]** `models/combat/combat_system.dart`, `attack_breakdown.dart`: targets from the perception, the stealth strike (4809)
- [ ] **[2.2]** `rules/combat_rules.dart`: the targets of `attack`; `blockingUnitAt` stays in step with the path finder's blocker predicate (4811)
- [x] **[2.1]** `models/research/technology.dart`: the field `detectionBonus` with its default, `submarines` and `sonar` appended at the end of `TechTree.standard`, each requirement checked against the real ids (4821) — PR 2.1: `detectionBonus`, `submarines` and `sonar`
- [ ] **[2.2]** `rules/era_rules.dart`: `visibleRivals` skips concealed units (4824)
- [ ] **[2.3]** `flutter_app/lib/ui3d/hud/diplomacy_details.dart` (`:175-186`): one case for `IncidentKind.covertIntrusion`, in the pull request that adds the value (4841, 4377-4379)
- [ ] **[2.1, 2.2, 2.3]** `rules/stealth_rules.dart`, `covert_rules.dart`: new (4848)
- [ ] **[2.2]** `rules/fog_of_war.dart`: the concealment filter in `Perception._of` and `PerceptionTracker` (fog on and off) (4849)
- [ ] **[2.2]** `flutter_app/lib/screens/game_screen.dart` (`_known`): read the filtered perception, one line, announced (4850)
- [ ] **[2.2]** `flutter_app/lib/ui3d/hud/stats_3d.dart` (`_standing`): the unit counts of other players come from the filtered state; the grep for other reads (4851)
- [ ] **[2.3]** `rules/territory_rules.dart`: `closedLand(state, player, {bool covert = false})` (4852)
- [ ] **[2.3]** `commands/game_command.dart`, `command_codec.dart`, `command_executor.dart`: the optional field `covert` of `MoveUnit` (4853)
- [ ] **[2.2, 2.3]** `rules/path_finder.dart`: the blocker predicate (2.2) and the covert parameter with the bits of the three keys (2.3); `_sameWorld` also compares the research maps and `turn`; a context with a non-empty concealed set does not take over the previous blocker set (4854)
- [ ] **[2.2, 2.3]** `rules/movement_rules.dart`, `border_crossing.dart`, `territory_expulsion.dart`: the bump (2.2); the covert flag, `expel` and `settle(state, {passageEnded})` (2.3) (4855)
- [ ] **[2.5]** the UI's move handler where the border prompt is shown: the "Go covert" choice sends `MoveUnit(covert: true)`; the other callers stay as they are (4856)
- [ ] **[2.2]** `models/buildings/defensive_tower.dart`, `flak_tower.dart`: tower, fortress and flak fire skip concealed units (4857)
- [ ] **[2.3]** `rules/diplomacy_rules.dart`: one call `CovertRules.settle` inside `endOfRound` (4858)
- [ ] **[2.3]** `models/game/diplomacy.dart`: `IncidentKind.covertIntrusion` with its weight (4859)
- [ ] **[2.4]** `agents/rule_based/covert_module.dart`: new (4870)
- [ ] **[2.4]** `agents/rule_based/fleet_module.dart`, `research_module.dart`, `rule_based_agent.dart`: the fleet list from the harbour, the wishes, the research weights, the pipeline entry (4872)
- [x] **[2.0, 2.1]** `packages/game_core/tool/counter_matrix.dart`: the stealth strike and check (c) (4875) — PR 2.0 (the engine and its report); PR 2.1 wires the stealth data of the units — PR 2.0 (the engine) and PR 2.1 (the stealth data of the units, the building detectors, check (b) without the targets of a hard counter, D-50)
- [ ] **[2.1 to 2.4]** `test/era_rules_test.dart` and the other pinned counts: the pins change (announced, not edited in `scenario/presets/era_presets.dart`) (4876)

## Appendix C rows of stage 2 (concept 4993-5070)

- [x] **[2.1]** Whether the last-value memo of `StealthRules.concealedFrom` keyed by the identity of the unit, building and research lists is sound (does every update replace those lists; `models/list_changes.dart` suggests so) (5021) — PR 2.1: sound. Every rule that changes a unit, a building or a research map builds a new list or map (`CombatSystem.damageUnit`, `StealthRules.expose`, `ResearchRules`, `GameState.copyWith`); the lists that `ListChanges.replacedMore` touches are changed before anyone else sees them; the slot also compares the diplomacy, the round and the deep flag, and a test builds new lists, rounds and research maps and sees a new scan each time
- [ ] **[2.2]** Whether `PerceptionTracker` takes the full path of `Perception._of` while a concealable unit exists and stays equal to `Perception.of` (its `check` mode is the oracle) (5022)
- [ ] **[2.3]** How the covert variant of `closedLand` is built from `ClosedLand` (it closes only tiles with a building of a land owner) and that `MovementRules`, the path finder and `BorderCrossing` use it for a covert move only (5023)
- [ ] **[2.3]** That the covert bit in the context slots and in the route and reach keys leaves every answer for a move without the flag unchanged (the alternating-query test of 6.2.3) (5024)
- [ ] **[2.5]** That `RoundReport.between` is fed the perception of the viewing player, so a concealed enemy unit never shows up as an event (5025)
- [ ] **[2.2, closing]** That a save made by `ai_duel.dart --save-at` with `--start-era` and `--tech` loads in the bench harness unchanged (`tool/bench/sim.dart`, the `save:` of a `GameSpec`; the stage 2 saves become new scenarios `save-stealth` and `calls-stealth`, `tool/bench/README.md`: a scenario is never changed in place), that `bench.dart run --only <names>` selects them, that the fixed-call program of PR 0.3c runs on them and that `compare` prints the counters of a scenario the base lacks (5027, 375)
- [ ] **[2.2]** Q-02, Q-15 and Q-19 (3945, 3958, 3962): the numbers hold (-8 for a covert intrusion at peace and in a pact, a move onto a concealed enemy succeeds and exposes both, the REST `/state` stays the real state)

## Decisions and record of stage 2

(The decisions that the implementation needs and that the concept leaves open are recorded as new rows of section 9, numbered after D-47, and listed here when they exist.)
