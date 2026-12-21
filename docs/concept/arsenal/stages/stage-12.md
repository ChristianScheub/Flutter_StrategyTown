# Stage 12: Ladder III a: land and sea of the world wars (stage file)

This file quotes [`ConceptArsenal.md`](../ConceptArsenal.md) and decides nothing (section 16, autonomous execution, rule 7). It is the working
copy of the exit checklist of stage 12, extended by one box for every named test of the stage and for every row of Appendix A and Appendix C whose
column "Stage" names stage 12. Each box has its source line in the concept. A pull request ticks the boxes it completes; stage 12 is complete when
every box is ticked, or an unticked one is covered by a Proposed decision row (section 16, autonomous execution, rule 3).

**Status: in progress** (this file is the first pull request of the stage; the boxes are ticked by the pull requests that complete them).

Stage 12 is a **content** stage: it adds seven unit types and four technologies of era V, and changes what a game can research, train and fight with
once a player reaches era V (and, because every technology of era V moves the number that opens era VI, the thresholds). The pull requests, by
dependency (concept 4523-4525): 12.1 (the seven units, the four technologies, the `armoured_warfare` unlocks, the cost, mastery and group rows,
the bonus maps and the area attack `splash` that the rocket launcher needs), 12.2 (`UnitSpec.hangar`, `MasteryRules.hangarBonus`,
`AirRules.carrierSeats`, `fuelSlack` and `inFuelRange`, the "Hangar" and "Airbase" lines), 12.3 (`UnitSpec.amphibious` and the landing of the marines),
12.4 (the AI: the picker for the new land units, the carrier as a fleet unit at `advanced`, the research weights; the UI and the models), then the
closing record (the tournament measurement, the exit measurements, the status row, the documents). Stage 12 depends on stages 0 and 1 only (12.7): it
reads the counter table, `CounterPicker` and the dial `ArsenalSkill`; it merges in any order against the other stages, so every count is relative: a
pull request pins what its base holds after the rebase plus its own additions (four technologies, seven unit types) and derives every threshold from
the tables. The note for the scenario session (the ids that arrive, the thresholds that move, K-19) is in the description of PR 12.1.

## The six standard exit criteria (every pull request; concept 3996-4033)

1. Tests (`dart test` in `packages/game_core`, `flutter test` in `flutter_app`; CI time at most half of `timeout-minutes`).
2. Analyzer (`dart analyze` findings no more than the baseline: 114 for `game_core`, 79 for `flutter_app`).
3. Determinism (`determinism_head_twice.sh` PASS; a content pull request turns `determinism_base_vs_head.sh` red only in the sets marked
   `reachable by this PR: yes`, with the set table, the regenerated files and their table in the description; a pull request that changes no game
   keeps it green).
4. Performance (a pull request that adds no rule or AI behaviour keeps the counters of `save-mid`, `save-late`, `calls-mid` and `calls-late` equal to the base; for any other the per-call ratios stay within N-02).
5. Models are optional and never a gate.
6. Balance (`tool/counter_matrix.dart`, the engagement and the reach pass; one tournament measurement of the stage on the head of the last content slice, PR 12.4).

## Checklist 12: Ladder III a: land and sea of the world wars (concept 4279-4292)

- [ ] **`carrier_hangar_test`**: 5 seats by default, the sixth aircraft in range of one carrier is out of fuel range, two carriers share the load (an aircraft with a single carrier in range is seated first, then by id), a move that unseats another aircraft is named by the preview, an aircraft within range of an airfield takes no seat, navy mastery level 2 gives 6 seats and level 10 gives 10, a sunk carrier frees nothing (its aircraft are out of range), a game without a carrier computes nothing (a guard test) (4281)
- [ ] **the same unit list with an upgraded airfield gives a new allocation, and a replay in which `carrierSeats` is called (as the unit card does) before an `UpgradeBuilding` of an airfield has the same checksums as a replay that never calls it** (4282)
- [ ] an aircraft on a seat is not out of fuel and outside the seats the existing attrition applies (4283)
- [ ] a carrier gives no healing and no training (4284)
- [ ] `TerritoryExpulsion` needs no change (its test passes unchanged) (4285)
- [ ] **`marines_landing_test`**: a marine attacks a unit on the round it lands, a soldier cannot, a marine with 0 actions left stays at 0 (4286)
- [ ] `light_tank_test` (15/5/90, range 2, **9 actions**, vision 3: three times the driving range of the tank; it captures like the other combat units; D-35, K-27; the 18 tiles with the stride are tested in stage 14) (4287)
- [ ] `rocketLauncher` splash test (4288)
- [ ] the cross-checks (a) to (d) of 6.3 hold with the new rows (the reach pass gates the self-propelled gun, the rocket launcher and the light tank at stride 1 and 2) (4289)
- [ ] `mastery_test` pins the sentence of the navy line (K-23) (4290)
- [ ] `era_rules_test` pins 108 technologies and 74 unit types and threshold 12 for era VI (relative pins: the base plus four technologies and seven unit types; the thresholds are derived from the tables) (4291)
- [ ] states without a carrier give the same `AirRules` results as before (test) (4292)

## The named tests, tools and pull requests of stage 12 (concept 4523-4525, 1111-1197, 1553-1554, 2134-2143, 4605-4610)

- [ ] **[12.1]** `heavyTank`, `rocketLauncher`, `lightTank`, `mechanizedInfantry`, `selfPropelledGun`, `marines`, `carrier` appended to `UnitType` in this order, one `UnitSpecs` row each (`builtFromSpec`), one `UnitFactory` case each, their roles (`armour`, `siege`, `armour`, `armour`, `siege`, `footman`, `warship`) and the stats of 6.3 (4523, 1548-1554)
- [ ] **[12.1]** the four technologies `heavy_armour`, `rocket_artillery`, `naval_aviation`, `amphibious_warfare` appended at the **end** of `TechTree.standard`, and `armoured_warfare` unlocking `lightTank`, `mechanizedInfantry` and `selfPropelledGun` (4523, 1681-1685, 1688-1690)
- [ ] **[12.1]** the barracks cost rows and `trainableUnits` for the six land units, the harbour cost row of the carrier (the fortress list is decided per unit), the mastery lines and the army groups (4795-4798, 4803, 1586-1587)
- [ ] **[12.1]** the bonus maps of 6.3 rule 3: `lightTank`, `mechanizedInfantry` and `heavyTank` follow the tank (the three maps of `armoured_warfare`, `robotics` health), `rocketLauncher` and `selfPropelledGun` follow the cannon, `marines` follow the soldier troop and the mercenary, and `bonus_maps_test` pins them (1701-1706, 4605)
- [ ] **[12.1]** `UnitSpec.splash` and the area attack of 6.2.1 rule 10 (`CombatSystem.splashTargets`, the half damage on every unit of a player at war within the radius, the preview line and the same function for the damage), because the rocket launcher is the first splash unit to merge (D-60; the concept assumed the drone swarm of stage 6) (569-579, 4288)
- [ ] **[12.1]** `unit_roster_test`, `unit_unlocker_test`, `combat_role_test`, `mastery_test`, `unit_specs_table_test`, `unit_names_test` and `save_by_name_test` cover the seven new units (relative pins) (4571-4580, 1611-1625)
- [ ] **[12.1]** `ResearchModule.priority` ranks the four technologies (K-20) and `research_priority_test` passes (4523, 3927)
- [ ] **[12.1]** the note for the scenario session in the description (the ids that arrive and the thresholds that move, K-19) (4006-4007, 4108)
- [ ] **[12.2]** `UnitSpec.hangar` (int, default 0; the carrier row `hangar: 5`) and `MasteryRules.hangarBonus` = navy level `~/ 2` with the sentence "+1 hangar seat per carrier" on every even level of `MasteryRules.effectText` (4524, 1120-1131, 4884)
- [ ] **[12.2]** `AirRules.carrierSeats(state, ownerId)` (two passes: an aircraft with exactly one carrier in range first, then the others, each at the nearest carrier with a free seat, ties by the lower carrier id; derived, a last-value record keyed by the unit list, the building list and the owner's navy level, computed only for an owner with a carrier) and the carriers as an anchor of `AirRules.fuelSlack` and `inFuelRange`, `AirRules.nearestBase` for the UI (1132-1157, 4816, 5164-5190)
- [ ] **[12.2]** the "Hangar 3/5" line of a carrier's card, the "Airbase: carrier, seat 2/5, 5 tiles" line of an aircraft, the move preview that names a displacement ("takes the seat of ...") and `auto_explore_service.dart` calling `AirRules.fuelSlack` (4524, 1145, 1151-1155, 4817, 1874, 1916-1918)
- [ ] **[12.2]** `carrier_air_test` (6.2.9: the carrier as a fuel anchor, no healing and no training, a sunk carrier leaves attrition, states without a carrier give the old results) (4592-4593)
- [ ] **[12.2]** the cost of `AirRules.carrierSeats` against its callers and the hit rate of the one last-value record, measured (Appendix C) (5059)
- [ ] **[12.2]** `MasteryRules.effectText` for the navy line: the sentence for every even level, the tail levels 11 to 30 and whether the mastery panel in the app reads `effectText` or builds its own text (Appendix C, K-23) (5060, 3930)
- [ ] **[12.3]** `UnitSpec.amphibious` (the marines row `amphibious: true`) and `NavalRules.disembark` leaving an amphibious passenger `max(0, actionsLeft - 1)` instead of 0 (4524, 1183-1191, 4885, 5200-5206)
- [ ] **[12.3]** the action cost of the marines: whether the actions of a unit on board are restored at the next round, so that `actionsLeft - 1` leaves a real action, and what the app's land-unit controls do for a unit on a boat (Appendix C) (5061)
- [ ] **[12.3]** the unit card line "Amphibious: keeps its actions after landing" (1875)
- [ ] **[12.4]** the AI: the new land units enter the picker by role and counter (no code of their own), `ArsenalSkill.usesCarriers` (`advanced`) and `FleetModule` wishing for one carrier once the AI has a harbour and four aircraft; the seats never bind the AI (4525, 2029-2031, 2047-2051, 1957)
- [ ] **[12.4]** `ArsenalSkill.none` exactly as before: the golden rows of `ai_counter_picker_test` unchanged, the unit mix of Very easy and Easy within its band (`tool/ai_units.dart --mix --compare`) (4163-4164, 2005)
- [ ] **[12.4]** UI and models: the unit lines of the new types, the manifest entries that reuse an existing `.glb` (an entry may reuse a model; the capsule is the fallback) (4525, 4040)
- [ ] **[12.4]** the tournament gate of section 17: one measurement of the stage on the head of PR 12.4 (the last content slice) (4042-4044, 4637-4648)
- [ ] **[closing]** `tool/counter_matrix.dart` with the seven new rows: the cross-checks (a) to (d), the reach pass at stride 1 and 2 for the self-propelled gun, the rocket launcher and the light tank, the report stored under `docs/concept/arsenal/analysis/` (4289, 1823-1870)
- [ ] **[closing]** the exit measurements under `docs/concept/arsenal/analysis/`, the status row at the end of section 16, `docs/era-research.md`, `docs/military-mastery.md`, `docs/ai/` (4094)

## Appendix A rows of stage 12 (concept 4781-4950)

- [ ] **[12.1]** `models/units/unit.dart`: the seven `UnitType` values appended in merge order (4791)
- [ ] **[12.1, 12.2, 12.3]** `models/units/unit_spec.dart`: one row per new unit at the end of `UnitSpecs._byIndex`; the fields `splash` (12.1), `hangar` (12.2, the `carrier` row `hangar: 5`) and `amphibious` (12.3, the `marines` row `amphibious: true`) with defaults (4792)
- [ ] **[12.1]** `models/units/unit_factory.dart`: one `case` per new type (4793)
- [ ] **[12.1]** `models/buildings/barracks.dart`: a row in `_unitTypeCosts` and the type in `trainableUnits` for the six land units (4795)
- [ ] **[12.1]** `models/buildings/harbour.dart`: a row in `_costs` for the `carrier` (4796)
- [ ] **[12.1]** `models/buildings/fortress.dart`: decide per unit which of the new barracks units a fortress trains (the list is not exhaustive) (4798)
- [ ] **[12.1]** `rules/veteran_rules.dart` (`groupOf`), `rules/mastery_rules.dart` (`lineOf`): a row for every armed new unit (4803)
- [ ] **[12.2]** `rules/air_rules.dart`: `fuelSlack` and `inFuelRange` take the owner's carriers as an anchor within their seats, `carrierSeats`, `nearestBase`; `TerritoryExpulsion._where` and `AirRules.endOfRound` need no change; the AI's `air_module.dart` ignores carriers and seats (4816)
- [ ] **[12.2]** `flutter_app/lib/widgets/unified_action_panel.dart`, `services/auto_harvest/auto_explore_service.dart`: the fuel line with `nearestBase`, the carrier's "Hangar" line, the explore service calling `AirRules.fuelSlack` (the runway lines of the transport plane are stage 13) (4817)
- [ ] **[12.2]** `rules/mastery_rules.dart`: `hangarBonus` and the navy sentence of `effectText`; `mastery_test` pins the texts and is extended (K-23) (4884)
- [ ] **[12.3]** `rules/naval_rules.dart`: `disembark` leaves an `amphibious` unit `actionsLeft - 1` (at least 0) (the runway part is stage 13); `capacity`, `boatFull` and the travel with the carrier stay (4885)
- [ ] **[12.1]** `models/research/technology.dart`: the four technologies appended at the end of `TechTree.standard`, `armoured_warfare` gaining the three unlocks (4823)
- [ ] **[12.1]** `models.dart`, other export files: export lines for new files (none expected: no new file in `models/`) (4862)
- [ ] **[12.4]** `agents/rule_based/fleet_module.dart`, `research_module.dart`, `ai_profile.dart`, `ai_levels.dart` (the carrier wish, the research priorities, the getter `usesCarriers`) (4874, 4872)
- [ ] **[12.4]** `flutter_app/lib/ui3d/hud/**`, `foreign_card_3d.dart`: the unit lines (4876)
- [ ] **[every PR]** `test/era_rules_test.dart` and other pinned counts: the pins are derived from the tables or written relative to the base plus the four technologies and the seven unit types (4878)

## Appendix C rows of stage 12 (concept 4995-5072)

- [ ] **[12.1]** Which existing technology bonuses name unit types (`defenceBonus`, `attackBonus` maps) and whether the new units are added to them (the three maps of `armoured_warfare`, the maps of `drill`) (5037)
- [ ] **[12.1]** That the `armoured_warfare` bonus maps (`attackBonus`, `defenceBonus`, `healthBonus`) name `lightTank`, `mechanizedInfantry`, `selfPropelledGun` and the later armour units the way they name `tank` (5063; the `integrated_air_defence` half is stage 14)
- [ ] **[12.1]** Whether the `lightTank` captures cities like other combat units (`UnitSpec.captures`) and whether a 9-action raid on an undefended city is an exploit; the raid scenario of K-27 measures it (5053)
- [ ] **[12.2]** The cost of `AirRules.carrierSeats` against the callers of `fuelSlack` and `inFuelRange` and the round end, and whether one last-value record gives enough hits (5059)
- [ ] **[12.2]** `MasteryRules.effectText` for the navy line (5060)
- [ ] **[12.3]** The action cost of the marines (5061)
- [ ] **[every stage]** How many of the new technologies the AI must rank explicitly in `ResearchModule.priority` (5039)

## Documents the stage lists (section 16, rule 6; the closing pull request)

- [ ] the status line and the status table at the end of section 16 name stage 12 with its pull requests and the date merged
- [ ] the stage 12 record of the tournament gate under `docs/concept/arsenal/analysis/tournament/` and its report
- [ ] `docs/ai/`, `docs/era-research.md`, `docs/military-mastery.md` and the other documents that describe the units, the research tree and the carrier rules are updated (the seven units, the four technologies, the hangar, the marines, the area attack)
