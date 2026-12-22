# Stage 11: Ladder II: the industrial wars

Gameplay integrated after stages 10 and 12. Dependencies from section 12.7: 0, 1, 2 (L).

`motorizedInfantry`, `armouredCar`, `howitzer`, `gasArtillery`, `airship`; `motorisation`, `chemical_weapons`, `protective_equipment`, `airships`; the role `gas` and its row (6.2.8); the gas incident through the incident mechanism of stage 2; the `scenario_fit_test` rows of the American Civil War and the First World War; models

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

- [x] `combat_role_test` asserts 19 roles
- [x] the `gas` row is pinned (footman x1.5, ranged x1.4, pikeman x1.4, cavalry x1.3, machineGun x1.4, armour x0.3, proposal) and the no-dominator test holds with it
- [x] a gas attack hurts only the units of players at war with the attacker within the splash (an own unit and a unit at peace in the blast stay unharmed: test)
- [x] with deep diplomacy every player not allied with the actor loses 10 opinion points (test), without it nothing is booked
- [x] `protective_equipment` gives +10 % defence to the infantry line (test)
- [x] the AI uses gas only at `advanced` and only at war (0 gas attacks by Very easy, Easy and Medium or against a player at peace in 100 seeded games)
- [x] Rebased roster tables pin 96 technologies and 62 unit types and threshold 11 for era V

## Implementation slices

- [x] **11.1** The five units and four technologies.
- [x] **11.2** The `gas` role, its row, the splash rule for the players at war and the gas incident.
- [x] **11.3** AI (gas at `advanced`), `protective_equipment` effect.
- [x] **11.4** UI and models.

## Appendix A and C checks

- [x] `models/units/unit_factory.dart` — one `case` per new type in the exhaustive `createUnit`: an armed type `throw StateError('built from the unit table')`; the unarmed `awacs`, `reconDrone`, `spy`, `mobileRadar` and `transportHelicopter` join the `CivilianBoat.create` case of `scoutPlane` and `transportPlane` (the class name is misleading, it builds from the table; Appendix C)
- [x] `models/combat/combat_role.dart` (`gas` joins in stage 11), `models/units/stealth.dart`, `models/units/detectors.dart` — new
- [x] `models/buildings/barracks.dart` — the barracks units of 6.3: a row in `_unitTypeCosts` (`:11`) and the type in `trainableUnits` (`:158`); the fallback at `:133` is not reached by a listed type
- [x] `models/buildings/airfield.dart` — a row in `_costs` (`:51`) for the air units of 6.3 (`attackHelicopter`, `stealthFighter`, `stealthBomber`, `awacs`, `reconDrone`, `combatDrone`, `droneSwarm`, `airship`, `jetFighter`, `jetBomber`, `heavyBomber`, `strikeFighter`, `aswHelicopter`, `transportHelicopter`)
- [x] `models/buildings/fortress.dart` (`:54`) — the list of units a fortress trains: add the new barracks units that a fortress should train too (the list is **not** exhaustive; decide per unit and let the test of 11.6 rule 4 name the omissions)
- [x] `rules/combat_rules.dart` — `damageToBuilding(state, unit)` (`:413`; callers `_ramBuilding :393`, `_planDefensive :426`, `ai_view.dart:1303`, tests) gets an optional target building and takes the interception factor from `StrikeRules`; `_ramBuilding`, `_attackDefensive (:472)` and `captureBuilding (:548)` call `StrikeRules.withoutMissilesAt`; `blockingUnitAt (:189)` stays in step with the path finder's blocker predicate (it is documentation of `blocked`); splash and the gas incident in `attack`
- [x] `flutter_app/lib/ui3d/hud/building_info.dart` (`:18`), `ui3d/hud/foreign_card_3d.dart` (`:161`), `ui3d/render/models.dart` (`:220-445`), `ui3d/hud/diplomacy_details.dart` (`:175-186`) — one `case` per new `BuildingType` (the first three) and per new `IncidentKind` (the last): exhaustive switches, in the pull request that adds the value
- [x] `models/game/diplomacy.dart` — `IncidentKind` (`:104`): `covertIntrusion`, `cyberAttack`, `nuclearStrike`, the gas incident (`chemicalAttack`, 6.2.8 rule 4), the espionage incident (`espionage`, weight -6 (proposal), 6.2.3 rule 5); each with a weight
- [x] Whether the reputation part of the gas incident (6.2.8 rule 4: every player not allied with the actor) can be written as the one condition in `DiplomacyOpinion` that 6.2.8 names (`rules/diplomacy_opinion.dart:125` calls `reputationOf(state, b, memory: m, except: a)`), and the weights of `IncidentKind.chemicalAttack` in the table beside `treatyBroken` — 6.2.8

## Decisions and evidence

Pin the rebased counts plus the additions of this stage until the last merge. Check historical fit against the roster without editing scenario data.

11.1 — Based on #373 to share the splash rule. Industrial unit, combat role, technology effect and bonus map tests passed (17). D-87 brings the infantry defence effect forward. Relative totals here are 92 technologies and 57 types, with era V opening at 11.

11.2 — 12 counter table tests pass with all 60 pairs. Three chemical attack and eight launcher tests pass. Gas attacks cannot target buildings. Two shots per directed pair book one incident, renewed next turn. With deep diplomacy the victim and neutral lose ten each, the ally loses zero. Without it there is no incident.

11.3 — All six combinations of skill and peace/war passed in ai_chemical_test, including a gun already on the map. All 46 legacy picker checks passed. No seeded frequency measurement.

11.4 — The shared unit counter panel shows target restrictions and the attack preview warns of the opinion penalty in deep diplomacy. All five types have era-independent model aliases. 22 unit counter and model tests passed. The industrial roster uses four barracks rows and one airfield row, with the fortress unchanged per 6.3.

Integration — 188 tests passed on the combined roster, including replay, chemical attacks, counter rows, historical fit for the American Civil War and First World War, and the protective equipment bonus across all eight infantry types.

## Acceptance evidence (D-101)

The gas role, stealth and detector tables are present. CombatRules delegates silo cleanup through StrikeRules.onBuildingLost in the three loss paths and uses interceptionFactor for building hits. The chemical, industrial and missile suites passed. The building switches include missile defence and the space centre, and diplomacy_details.dart renders chemicalAttack. The integrated Flutter suite passed on #407.

## Combined acceptance (D-107–111)

The 100 seeded gas encounters recorded 16 attacks, all at advanced during war. Each also checked orders from a full AI turn. See [integration checks](../analysis/integration-checks.md) for the sample and limitations.
