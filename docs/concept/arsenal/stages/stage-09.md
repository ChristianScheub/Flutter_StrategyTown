# Stage 9: Espionage

Implemented. Dependencies from section 12.7: 2, 5 (M).

`espionage` (era IV) and `spy` (a stealth infiltrator); the theft of 6.8 item 2; detection by city centres and `counter_intelligence`; the espionage incident (deep diplomacy only); AI minimum; models

## The six standard exit criteria (every pull request; concept 3996-4033)

1. Tests (`dart test` in `packages/game_core`, `flutter test` in `flutter_app`; CI time at most half of `timeout-minutes`).
2. Analyzer (`dart analyze` findings no more than the baseline: 114 for `game_core`, 79 for `flutter_app`).
3. Determinism (`determinism_head_twice.sh` PASS; a content pull request turns `determinism_base_vs_head.sh` red only in the sets marked
   `reachable by this PR: yes`, with the set table, the regenerated files and their table in the description; a pull request that changes no game
   keeps it green).
4. Performance (a pull request that adds no rule or AI behaviour keeps the counters of `save-mid`, `save-late`, `calls-mid` and `calls-late` equal to the base; for any other the per-call ratios stay within N-02).
5. Models are optional and never a gate.
6. Balance and performance follow section 16, subject to D-82. Leave missing evidence open.

## Exit criteria from section 16

- [x] A spy within 3 tiles of a target city centre that is given `StealTechnology` (6.8 item 2) steals **exactly one** technology the target has and the thief lacks (test)
- [x] a caught spy books the `espionage` incident (weight -6) and is expelled
- [x] `counter_intelligence` raises the detection range by 2 (test)
- [x] no theft when the target has nothing the thief lacks
- [x] the stolen technology counts toward the era thresholds like any other
- [x] the AI uses spies only at `advanced` (6.5)

## Implementation slices

- [x] **9.1** `espionage`, `spy`, the theft rule and its tests.
- [x] **9.2** The espionage incident, detection, expulsion, app lines.
- [x] **9.3** AI minimum, UI, models.

## Appendix A and C checks

- [x] `models/units/unit_factory.dart` — one `case` per new type in the exhaustive `createUnit`: an armed type `throw StateError('built from the unit table')`; the unarmed `awacs`, `reconDrone`, `spy`, `mobileRadar` and `transportHelicopter` join the `CivilianBoat.create` case of `scoutPlane` and `transportPlane` (the class name is misleading, it builds from the table; Appendix C)
- [x] `models/buildings/city_center.dart` — `spy` joins `trainableUnits` and the discounted food price in `CityCenter.create` (the way `mercenary` does); the city-centre list in `flutter_app/lib/widgets/unified_action_panel.dart` (`:576-583`) shows it
- [x] `models/research/technology.dart` — new fields with defaults (`detectionBonus`, `hackResistance`, `enablesHack`, `chapterCostShare`, `tradable`); the 22 new technologies of eras I to V **appended at the end** of `TechTree.standard`, with each requirement checked against the real ids; existing technologies that gain an unlock or an effect (`siege_crews` and `heavy_ordnance` unlock `catapult` and `howitzer`, `armoured_warfare` the light tank, the mechanized infantry and the self-propelled gun, `anti_air` the mobile flak, `radar` the mobile radar and its detection bonus); technologies of this plan with a second unlock, counted once in the stage that introduces them (`rotorcraft` the two helicopters of stage 13, `anti_tank_weapons` the tank destroyer, `jet_engines` three aircraft, `integrated_air_defence` the SAM launcher)
- [x] `flutter_app/lib/ui3d/hud/building_info.dart` (`:18`), `ui3d/hud/foreign_card_3d.dart` (`:161`), `ui3d/render/models.dart` (`:220-445`), `ui3d/hud/diplomacy_details.dart` (`:175-186`) — one `case` per new `BuildingType` (the first three) and per new `IncidentKind` (the last): exhaustive switches, in the pull request that adds the value
- [x] `models/game/diplomacy.dart` — `IncidentKind` (`:104`): `covertIntrusion`, `cyberAttack`, `nuclearStrike`, the gas incident (`chemicalAttack`, 6.2.8 rule 4), the espionage incident (`espionage`, weight -6 (proposal), 6.2.3 rule 5); each with a weight
- [x] `commands/game_command.dart`, `command_codec.dart`, `command_executor.dart`, `game_event_log.dart`, `rules/fog_of_war.dart` (`_actorPosition`) — `StealTechnology(playerId, spyId, techId)` (stage 9, 6.8 idea 2: one codec case, one executor arm that applies `TechTradeRules.apply` after the checks, the spy among the actors of the embarked guard, one event-log case, one arm of `_actorPosition`); `LeaveAlliance` exists and is not touched

## Decisions and evidence

Pin the rebased counts plus the additions of this stage until the last merge.

### Evidence

- espionage_test covers a codec round trip, all-or-nothing consumption, directions, trade window, rejected thefts, immediate era change, detection radii 2 and 4, expulsion, attribution and the three-round window. Its recorded session moves and steals only at advanced. D-88 corrects the proposer direction and separately enforces prerequisites.
- UnitFactory uses the existing unarmed path. CityCenter charges 60 food before upgrades. The central era IV technology has a research priority. A generic architect model is mapped to the spy in all eras. No new building or building UI case is needed.
- The executor checks embarkation, the event log names the action and the fog rule locates its actor. The diplomacy panel shows espionage incidents and the unit panel lists eligibility and confirmation. spy_action_test verifies cancellation. Model and counter widget tests passed.
- After integrating #397, 95 focused tests passed across espionage, save names, roster, priorities, mastery, era, unit spec and role tests. Era IV has 18 entries and opens V at 11. The combined roster has 105 technologies and 71 unit types.
