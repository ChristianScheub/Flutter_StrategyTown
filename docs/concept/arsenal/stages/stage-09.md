# Stage 9: Espionage

In progress. Dependencies from section 12.7: 2, 5 (M).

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

- [ ] A spy within 3 tiles of a target city centre that is given `StealTechnology` (6.8 item 2) steals **exactly one** technology the target has and the thief lacks (test)
- [ ] a caught spy books the `espionage` incident (weight -6) and is expelled
- [ ] `counter_intelligence` raises the detection range by 2 (test)
- [ ] no theft when the target has nothing the thief lacks
- [ ] the stolen technology counts toward the era thresholds like any other
- [ ] the AI uses spies only at `advanced` (6.5)

## Implementation slices

- [ ] **9.1** `espionage`, `spy`, the theft rule and its tests.
- [ ] **9.2** The espionage incident, detection, expulsion, app lines.
- [ ] **9.3** AI minimum, UI, models.

## Appendix A and C checks

- [ ] `models/units/unit_factory.dart` — one `case` per new type in the exhaustive `createUnit`: an armed type `throw StateError('built from the unit table')`; the unarmed `awacs`, `reconDrone`, `spy`, `mobileRadar` and `transportHelicopter` join the `CivilianBoat.create` case of `scoutPlane` and `transportPlane` (the class name is misleading, it builds from the table; Appendix C)
- [ ] `models/buildings/city_center.dart` — `spy` joins `trainableUnits` and the special case in `getTrainingCost` (the way `mercenary` does); the city-centre list in `flutter_app/lib/widgets/unified_action_panel.dart` (`:576-583`) shows it
- [ ] `models/research/technology.dart` — new fields with defaults (`detectionBonus`, `hackResistance`, `enablesHack`, `chapterCostShare`, `tradable`); the 22 new technologies of eras I to V **appended at the end** of `TechTree.standard`, with each requirement checked against the real ids; existing technologies that gain an unlock or an effect (`siege_crews` and `heavy_ordnance` unlock `catapult` and `howitzer`, `armoured_warfare` the light tank, the mechanized infantry and the self-propelled gun, `anti_air` the mobile flak, `radar` the mobile radar and its detection bonus); technologies of this plan with a second unlock, counted once in the stage that introduces them (`rotorcraft` the two helicopters of stage 13, `anti_tank_weapons` the tank destroyer, `jet_engines` three aircraft, `integrated_air_defence` the SAM launcher)
- [ ] `flutter_app/lib/ui3d/hud/building_info.dart` (`:18`), `ui3d/hud/foreign_card_3d.dart` (`:161`), `ui3d/render/models.dart` (`:220-445`), `ui3d/hud/diplomacy_details.dart` (`:175-186`) — one `case` per new `BuildingType` (the first three) and per new `IncidentKind` (the last): exhaustive switches, in the pull request that adds the value
- [ ] `models/game/diplomacy.dart` — `IncidentKind` (`:104`): `covertIntrusion`, `cyberAttack`, `nuclearStrike`, the gas incident (`chemicalAttack`, 6.2.8 rule 4), the espionage incident (`espionage`, weight -6 (proposal), 6.2.3 rule 5); each with a weight
- [ ] `commands/game_command.dart`, `command_codec.dart`, `command_executor.dart`, `game_event_log.dart`, `rules/fog_of_war.dart` (`_actorPosition`) — `StealTechnology(playerId, spyId, techId)` (stage 9, 6.8 idea 2: one codec case, one executor arm that applies `TechTradeRules.apply` after the checks, the spy among the actors of the embarked guard, one event-log case, one arm of `_actorPosition`); `LeaveAlliance` exists and is not touched

## Decisions and evidence

Pin the rebased counts plus the additions of this stage until the last merge.
