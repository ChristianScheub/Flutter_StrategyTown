# Stage 4: Cyber warfare (stage file)

This file quotes [`ConceptArsenal.md`](../ConceptArsenal.md) and decides nothing (section 16, autonomous execution, rule 7). It is the working
copy of the exit checklist of stage 4, extended by one box for every named test of the stage and for every row of Appendix A and Appendix C whose
column "Stage" names stage 4. Each box has its source line in the concept. A pull request ticks the boxes it completes; stage 4 is complete when
every box is ticked, or an unticked one is covered by a Proposed decision row (section 16, autonomous execution, rule 3).

Stage 4 is a **content** stage for the games that reach era VI and a pure refactoring for every other game: the stored value `hackedUntil` is
written only by the command `Hack`, so no game changes before a player owns a data centre and `cyber_warfare`. The three technologies and the
building change what a game can research and build once a player has opened era VI, and the AI module changes what a Hard player does from then on;
only the games that get that far differ. Every pull request says which kind it is and follows the determinism procedure of section 16 (the set table,
the regenerated files, `determinism_head_twice.sh`). The sets that never reach era VI must stay byte-identical (`reachable by this PR: no`).
The pull requests, by dependency (concept 4467-4474): 4.1 (`PlayerResearch.hackedUntil`, the carry-through and the tick skip, `CyberRules.dragOf`
and `skipsTick`, tests), 4.2 (`Hack`, `dataCentre`, `cryptography`, `cyber_warfare`, `firewalls`, the `cyberAttack` incident), 4.3 (`CyberModule`,
the research weights, `tool/cyber_window.dart`), 4.4 (the Cyber panel with the research progress of the target, the data centre's card and model),
then the closing record (the measurements, the status row, the documents). Stage 4 depends on stage 3 (12.7): it reads the sixth era and
`computers`, `networks`, the dial `ArsenalSkill` of stage 0; it merges in any order against stages 1 and 2, so every count is relative: a pull request
pins what its base holds after the rebase plus its own additions (three technologies, no unit type) and derives every threshold from the tables.

## The six standard exit criteria (every pull request; concept 3996-4033)

1. Tests (`dart test` in `packages/game_core`, `flutter test` in `flutter_app`; CI time at most half of `timeout-minutes`).
2. Analyzer (`dart analyze` findings no more than the baseline: 114 for `game_core`, 79 for `flutter_app`).
3. Determinism (`determinism_head_twice.sh` PASS; a content pull request turns `determinism_base_vs_head.sh` red only in the sets marked
   `reachable by this PR: yes`, with the set table, the regenerated files and their table in the description; a pull request that changes no game
   keeps it green).
4. Performance (a pull request that adds no rule or AI behaviour keeps the counters of `save-mid`, `save-late`, `calls-mid` and `calls-late` equal to the base; for any other the per-call ratios stay within N-02).
5. Models are optional and never a gate.
6. Balance (stage 4 adds no unit and no fight: `counter_matrix` and the tournament gate do not apply; the balance of the hack is the measurement of `tool/cyber_window.dart`, checklist 4).

## Checklist 4: Cyber warfare (concept 4194-4204)

- [x] **One measured criterion, in research ticks** (review pass 4, finding 4): over the 10-round hack window the sum of the research ticks applied to the victim's universities (the `turnsLeft` decrements of `ResearchRules.advance`, per university) is **70 % of the unhacked sum, within one tick per university** (drag 300 per mille, deterministic by `skipsTick`), and **85 % within one tick with `cryptography`** (drag 150); the test plays the window twice from one saved state with the computer players off (only the commands of the test), so the two runs cannot diverge. **The number of completed technologies is reported, not gated:** an era VI technology takes 14 to 18 rounds, so a victim completes 0 to 3 in the window, the counts are small integers that depend on the phase of each running research, and the standard error of a 25 to 35 % band would be 10 to 15 points (4196) — PR 4.2 (the unit test `hack_command_test`, played twice from one saved state: 7 of 10 ticks per university, 8 or 9 with `cryptography`) and PR 4.3 (`tool/cyber_window.dart` over 50 seeded games)
- [x] `tool/cyber_window.dart` prints both figures over 50 seeded games (4197) — PR 4.3: `dart run tool/cyber_window.dart --games 50` (307 windows, 357 universities through the window: 70.0 % hacked and 85.6 % with `cryptography`, every university within one tick; `analysis/cyber-window-stage-4.md`)
- [x] The unit tests that carry it: `CyberRules.priceOf` equals 5 % of `EraRules.costOf` of `cyber_warfare` per resource and `Hack` charges exactly it (`notEnoughResources` below it) (4198) — PR 4.2: `hack_command_test` (the price is `value * 5 ~/ 100` of every resource of `cyber_warfare`, 1 125 wood, 975 stone and 900 iron, and the command charges exactly that; one short in any one resource gives `notEnoughResources`)
- [x] `skipsTick` skips 30 +-1 of 100 rounds at drag 300 (4199) — PR 4.1: `cyber_rules_test` (30 of 100 from every start, any ten rounds in a row skip exactly three at 300 and one or two at 150)
- [x] a drag never exceeds 300 per mille (assert 300, the formula's maximum at resistance 0; the 500 is only the `hackResistance` of `cryptography`) (4200) — PR 4.1: `CyberRules.dragFor` asserts it and `cyber_rules_test` runs every resistance from 0 to 1000 (at most 300, never rising, 300 at none)
- [x] `cryptography` halves the drag (4201) — PR 4.1 and 4.2: `cyber_rules_test` with a made technology, `hack_command_test` with the real `cryptography` (150) and with `firewalls` on top (75)
- [x] `hackedUntil` survives `ResearchRules.advance` for a player without a library (4202) — PR 4.1: `cyber_rules_test` (with and without a library; the other fields of the record stay)
- [x] a recorded replay with hacks reproduces its checksum (4203) — PR 4.2: `hack_command_test` (three hacks in 14 rounds recorded with `GameRecorder` and replayed: `exact`, the final checksum equal)
- [x] a state without a hack serialises and hashes as today (4204) — PR 4.1: `cyber_rules_test` (no `hackedUntil` in the JSON of a state without a hack, `checksum` equals `checksumOfText` with one) and `determinism_base_vs_head.sh` identical on all four sets

## The named tests, tools and pull requests of stage 4 (concept 4467-4474, 4577-4578, 4591-4593, 4621, 4657, 4667-4668, 2799)

- [x] **[4.1]** `PlayerResearch.hackedUntil` (with JSON, `props`, `copyWith`, `isEmpty`, written only when above 0), the carry-through in `ResearchRules.advance`, the tick skip, `CyberRules.dragOf` and `skipsTick`, tests (4467-4468, 2799, 920-926) — PR 4.1
- [x] **[4.1]** `Technology.hackResistance` and `Technology.enablesHack`, new fields with defaults (4810, 920-926) — PR 4.1
- [x] **[4.1]** `cyber_rules_test`: the derived drag, the `skipsTick` pattern, no stacking, carried through the research-record rebuild (4577-4578) — PR 4.1: `test/cyber_rules_test.dart` (the window of ten rounds is played from one state: 70 % at drag 300, 8 or 9 of 10 at 150, 9 or 10 at 75)
- [x] **[4.2]** `Hack(playerId, target)` through the codec, the executor and the event log; `CyberRules.hack` and `CyberRules.priceOf`; `ActionError.hackUnavailable`, `hackCooldown`, `notOnline`, `hackTargetInvalid` (4469, 905-914, 4855, 4829) — PR 4.2
- [x] **[4.2]** `hack_command_test`: codec round trip, preconditions, errors, attribution only with cryptography; `cyber_rules_test`: cooldown, the price as 5 % of the scaled cost of `cyber_warfare` per resource (4577-4578) — PR 4.2: `test/hack_command_test.dart`
- [x] **[4.2]** `BuildingType.dataCentre` unlocked by `computers`, with its `_buildFromJson` and `createBuilding` cases (Q-17), the building tables and the three app switches (4469, 905-906, 4822-4830) — PR 4.2 (a `CityBuilding` like the lighthouse; announced to the scenario session: `GameState.createBuilding` and `_buildFromJson` get one `case` each)
- [x] **[4.2]** `cryptography`, `cyber_warfare`, `firewalls` with `hackResistance` 500 / `enablesHack` / `hackResistance` +250, appended to the era VI file (4469, 1728-1730, 920-926) — PR 4.2 (base costs 14 / 12 / 11, 15 / 13 / 12 and 14 / 12 / 11, base times 12, 13 and 12)
- [x] **[4.2]** `IncidentKind.cyberAttack` (-10, 30 rounds), recorded for a victim with `cryptography` and deep diplomacy only; its case in `diplomacy_details.dart` (4469, 924-928, 4848, 4830) — PR 4.2 (`DiplomacyRules.recordCyberAttack`; `incident_text_test` covers the text of every kind)
- [x] **[4.2]** save and load round trips cover `hackedUntil` and the data centre (4592-4593, 2148) — PR 4.2: `hack_command_test` (the data centre by name in a saved game), `cyber_rules_test` (`hackedUntil`), `save_by_name_test` (the appended building name)
- [x] **[4.2]** a recorded replay including a `Hack` reproduces its final checksum; the checksum of a state with `hackedUntil` above 0 equals `checksumOfText` (4621, 2799) — PR 4.2
- [x] **[4.3]** `CyberModule` at `advanced` (`ArsenalSkill.hacks`): the research priority for `cryptography` when a rival has `cyber_warfare`, the data centre once `cyber_warfare` is done, one hack per round at the rival that is ahead in research and at war or hostile, honouring the per-target cooldown (4470-4471, 2032-2036) — PR 4.3 (`ArsenalSkill.hacks` and `guardsResearch`; D-49)
- [x] **[4.3]** the research weights of the three technologies in `ResearchModule.priority` and `research_priority_test` (K-20, N-08) (4470, 381) — PR 4.3 (the static order in 4.2, `CyberModule.researchBonus` in 4.3; `research_priority_test` pins the order and what the levels that hack pick tenth)
- [x] **[4.3]** `ai_cyber_module_test`; `ai_levels_test` pins the new getter (4591, 1967) — PR 4.3 (`test/ai_cyber_module_test.dart`, 16 cases; `ai_levels_test` pins `hacks` and `guardsResearch`)
- [x] **[4.3]** `tool/cyber_window.dart`: plays the window twice from one saved state with and without the hack, asserts the tick sums of the exit criterion, prints the completed technologies of both runs as a report, the state "hacked all the time" and the price share of the hack (4471-4472, 938) — PR 4.3 (the figures, the finished technologies of the three runs, the state hacked again at every cooldown for researches of 14, 16 and 18 rounds, and the price against the income of the author)
- [x] **[4.4]** the Cyber panel: the target list (players with `networks`), the cost, the cooldown, the drag of the own research and who did it when attributed; the research progress of a hacked target while the hack runs (6.8 item 20); widget tests of the panel (derived values only) (4473, 1902-1905, 4657) — PR 4.4: `ui3d/hud/cyber_panel.dart` (`CyberView` derives everything from the state: the targets with `networks` and the reason each one cannot be hacked, the price in red where the stores fall short, the cooldown, the strength of a hack on the player and its rounds, the culprit with `cryptography`, and the research of a hacked target while the hack runs; `CyberWindow` sends `Hack`); the tile of the data centre in the action panel (one line in `game_screen.dart` next to `onPlan`); the line "Research slowed 30 % for 6 more rounds" in the research view and in the round report; `test/ui3d/cyber_panel_test.dart` (11 cases, derived values only)
- [x] **[4.4]** the data centre's model entry or its capsule/generic fallback (4473, 1943) — PR 4.4: `manifest.json` has an entry `data_centre` that reuses `warehouse.glb` (scale 0.9, draft; `model_report` prints it), and the 2D renderer draws the data centre itself; no `.glb` is new
- [ ] **[closing]** the exit measurements under `docs/concept/arsenal/analysis/`, the status row at the end of section 16, `docs/era-research.md`, `docs/ai/`

## Appendix A rows of stage 4 (concept 4766-4927)

- [x] **[4.2]** `models/research/techs_digital_age.dart`: the three technologies (`cryptography`, `cyber_warfare`, `firewalls`), appended to the era VI file (4811) — PR 4.2
- [x] **[4.1]** `models/research/technology.dart`: `hackResistance` and `enablesHack` with defaults (4810; the stage column of the concept row does not name stage 4: a small correction in the closing record) — PR 4.1
- [x] **[4.1]** `models/research/player_research.dart`: `hackedUntil` in `props`, `copyWith`, `isEmpty`; `toJson` writes it only when above 0 (4812) — PR 4.1
- [x] **[4.1]** `rules/research_rules.dart`: tick skip by drag; `hackedUntil` carried through the rebuild of the research record (4814) — PR 4.1 (`CyberRules.skipsTick` for a hacked player; a player that is not hacked takes the same path as before)
- [x] **[4.2]** `models/buildings/building.dart`: `BuildingType.dataCentre`, `baseBuildingCosts`, `buildingRequiresTech`, `maxBuildingLevels`, one `case` in `Building.create` (4822) — PR 4.2
- [x] **[4.2]** `models/buildings/*.dart`: the data centre has no behaviour of its own, so it is a `CityBuilding` like the lighthouse (4823) — PR 4.2
- [x] **[4.2]** `models/game/game_state.dart`: one `case` in `createBuilding` and in `_buildFromJson` (Q-17; announced to the scenario session) (4824) — PR 4.2
- [x] **[4.2]** `rules/territory_source.dart`, `models/buildings/building_spec.dart`: a case and a row for the data centre (4825) — PR 4.2
- [x] **[4.2]** `rules/build_rules.dart`, `rules/city_area.dart`: the build row (from `cityLifeTypes`) and the zone `cityOnly` (4826-4827) — PR 4.2 (`build_rules.dart` needs no edit: its row comes from `CityBuilding.cityLifeTypes`; `city_area.dart`: `cityOnly`)
- [x] **[4.2]** `models/units/civilian/architect.dart`: the data centre in the `buildableTypes` list (4828) — PR 4.2
- [x] **[4.2]** `rules/action_result.dart`: `hackUnavailable`, `hackCooldown`, `notOnline`, `hackTargetInvalid` (4829) — PR 4.2
- [x] **[4.2]** `flutter_app/lib/ui3d/hud/building_info.dart`, `foreign_card_3d.dart`, `ui3d/render/models.dart`, `diplomacy_details.dart`: one `case` per new `BuildingType` and per new `IncidentKind` (4830) — PR 4.2 (the data centre also has its own look in the 2D renderer, `models.dart`)
- [x] **[4.4]** `flutter_app/assets/models/manifest.json`: an optional entry for the data centre (an entry may reuse an existing `.glb`) (4831) — PR 4.4
- [x] **[4.2]** `models/game/diplomacy.dart`: `IncidentKind.cyberAttack` with its weight (4848) — PR 4.2
- [x] **[4.2]** `models.dart`, other export files: the export line for `rules/cyber_rules.dart` (4849) — PR 4.2 (`rules/rules.dart` exports `cyber_rules.dart`; `models.dart` needs no new export: the data centre is a `CityBuilding`)
- [x] **[4.1, 4.2]** `rules/cyber_rules.dart`, `commands/game_command.dart`, `command_codec.dart`, `command_executor.dart`, `game_event_log.dart`: `Hack(playerId, target)`, `CyberRules.hack` and `CyberRules.priceOf` (4855) — PR 4.1 and 4.2
- [x] **[4.3]** `agents/rule_based/cyber_module.dart`, new; `ai_memory.dart` (the hack window), `research_module.dart` (priority), `rule_based_agent.dart` (the pipeline entry) (4791, 4859, 4861) — PR 4.3 (`AiMemory.hackedBy` holds the attribution; the hack window needs no memory: the cooldown and the duration are derived from `hackedUntil`)
- [x] **[4.4]** `flutter_app/lib/ui3d/hud/**` (the cyber panel) and the notices of being hacked (4863) — PR 4.4 (`cyber_panel.dart`, the tile in `action_panel_3d.dart`, the banner of `tech_tree_3d.dart`, the entry of `round_report.dart`)
- [x] **[every PR]** `test/era_rules_test.dart` and other pinned counts: the pins are derived from the tables or written relative to the base plus the three technologies (4865) — PR 4.1 and 4.2: `save_by_name_test` pins the 24 building names of before the concept and the appended `dataCentre`; the counts of `era_rules_test` are derived and needed no edit

## Appendix C rows of stage 4 (concept 4982-5060)

- [x] **[4.1]** Where `PlayerResearch` is rebuilt without carrying every field (a search for `PlayerResearch(` besides `research_rules.dart:502-505`) (5021) — PR 4.1: the only rebuild is `ResearchRules.advance` (the player without a library, now carrying `hackedUntil`); `scenario_start.dart:175` makes a fresh seeded record and the rest are tests
- [x] **[4.2]** Whether the API of the backend documents its commands (Q-10: it decodes through `CommandCodec`, a codec case is enough) (5035) — PR 4.2: it does not list commands, `command_handlers.dart` decodes through `CommandCodec`, so the codec case is enough (Q-10, answered by code reading); `backend_service` compiles
