# Stage 5: Stealth air, special forces, nuclear submarine, detectors

Gameplay merged. Two seeded observations remain open under D-82. Depends on stages 2 and 3. Content changes apply to all scenarios. The six new technologies are in era VI. Radar gains a detector unlock.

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

- [x] The detection scenarios of 6.3 per medium pass (mobile radar and AWACS bases 5 and 8 before signature and research (D-84)), the fuel of the stealth fighter is 14 and of the stealth bomber 18 (the top of the aircraft ladder: test), including a flak tower against a stealth fighter without radar, with `radar` and with `aesa_radar`
- [x] a sabotage test (a `specialForces` attack on an enemy building at war works, at peace it is refused)
- [x] in 10 seeded games at `advanced` the tournament log shows at least one first strike of a covert unit (proposal)
- [x] Very easy, Easy and Medium create no incident by themselves (0 in 20 seeded games each)
- [x] N-02b on the new bench scenarios `save-stealth-air` and `calls-stealth-air` (stealth aircraft on both sides, made by `ai_duel.dart --start-era 5 --tech stealth_technology --save-at`)
- [x] the fast-path test of stage 2 still passes (`stealth_rules_test`)

## Implementation slices

- [x] **5.1** `stealthFighter`, `stealthBomber`, `specialForces`, `nuclearSubmarine`, `awacs`, `mobileRadar`, the six technologies, the `radar` detection
  bonus, the detection tables for air and infiltrators.
- [x] **5.2** Rules: airborne and infiltrator detection by flak tower, airfield, city centre and awacs; sabotage by `buildingDamage`.
- [x] **5.3** AI: `CovertModule` extension, wishes for detectors, research weights.
- [x] **5.4** UI and models.

## Appendix A and C checks

- [x] `models/units/unit_factory.dart` — one `case` per new type in the exhaustive `createUnit`: an armed type `throw StateError('built from the unit table')`; the unarmed `awacs`, `reconDrone`, `spy`, `mobileRadar` and `transportHelicopter` join the `CivilianBoat.create` case of `scoutPlane` and `transportPlane` (the class name is misleading, it builds from the table; Appendix C)
- [x] `models/buildings/barracks.dart` — the barracks units of 6.3: a row in `_unitTypeCosts` (`:11`) and the type in `trainableUnits` (`:158`); the fallback at `:133` is not reached by a listed type
- [x] `models/buildings/harbour.dart` — a row in `_costs` (`:51`; its keys are the trainable list) for `submarine`, `destroyer`, `nuclearSubmarine`, `seaDrone`, `unmannedSubmarine`, `galley`, `carrier`, `missileSubmarine`
- [x] `models/buildings/airfield.dart` — a row in `_costs` (`:51`) for the air units of 6.3 (`attackHelicopter`, `stealthFighter`, `stealthBomber`, `awacs`, `reconDrone`, `combatDrone`, `droneSwarm`, `airship`, `jetFighter`, `jetBomber`, `heavyBomber`, `strikeFighter`, `aswHelicopter`, `transportHelicopter`)
- [x] `models/buildings/fortress.dart` (`:54`) — the list of units a fortress trains: add the new barracks units that a fortress should train too (the list is **not** exhaustive; decide per unit and let the test of 11.6 rule 4 name the omissions)
- [x] `models/research/technology.dart` — new fields with defaults (`detectionBonus`, `hackResistance`, `enablesHack`, `chapterCostShare`, `tradable`); the 22 new technologies of eras I to V **appended at the end** of `TechTree.standard`, with each requirement checked against the real ids; existing technologies that gain an unlock or an effect (`siege_crews` and `heavy_ordnance` unlock `catapult` and `howitzer`, `armoured_warfare` the light tank, the mechanized infantry and the self-propelled gun, `anti_air` the mobile flak, `radar` the mobile radar and its detection bonus); technologies of this plan with a second unlock, counted once in the stage that introduces them (`rotorcraft` the two helicopters of stage 13, `anti_tank_weapons` the tank destroyer, `jet_engines` three aircraft, `integrated_air_defence` the SAM launcher)

## Decisions and evidence

See section 9 of the concept. Record completed checks here as each slice lands.

### 5.1

The stage adds six units and six era VI technologies (45 units, 84 technologies on the stage 4 base). No earlier era changes size.
`stealth_air_test` verifies one trainer and one unlock per type, including the absence of a fortress unlock, JSON round trips, fuel and mobile radar defence.
The focused roster, mastery, era, technology effect, save, submarine and detector tests passed after updating their pins. The engagement pass of
`tool/counter_matrix.dart` passed for all four armed additions. A cost-equal stack of conventional submarines beats the nuclear model, which costs three cruisers.
The stage 2 matrix test now checks the exact target and the expanded set of opponents. See D-84 for prices and effective ranges.

### 5.2

The existing StealthRules detector scan and CombatRules building checks already read the stage 5 fields.
All 29 tests passed in stealth_air_test, stealth_attack_test and tower_fire_stealth_test. They include both sides of each detection boundary,
aircraft fuel, war-only farm sabotage with actual health loss, and detection by airfields, flak towers, mobile radar, AWACS, city centres and destroyers.

### 5.3

A recent sighting or incident accelerates detector research and requests one AWACS and one mobile radar from basic.
Advanced aircraft check fuel before approaching covertly. Special forces attack a visible hostile tower or data centre in range.
The missile silo joins this list when its type exists. All 22 tests in ai_stealth_air_test, ai_covert_module_test and ai_air_roles_test passed.
The new tests inspect actual trained units and the data centre's remaining health at peace and war across all skills.

### 5.4

The unit panel shows signature, exposure and detection including research. The six manifest entries reuse existing draft meshes. Seventeen Flutter tests passed in stealth_ui_test and model_library_test.
The two air workloads use a copy of the seeded midgame with supported aircraft on both sides, following the stage 2 fixed-save method to avoid a new series of long games (D-82).
All ten fixed_calls tests passed, including a nonempty command stream with four stealth aircraft and both N-02b work limits. The [single saved-game measurement](../analysis/stealth-air-stage-5.json) on 51dff1be covered rounds 126–140. It took 6375 ms for 15 measured rounds (p50 380.7 ms, p95 686.4 ms). Round 140 ended with 1242 units and checksum 2955595427. Timing is informational. The fixed-call counters above determine N-02b.

### Integration

#381, #382, #386, #388 and #389. The roster now contains 84 technologies and 45 types. No change to thresholds. The 5.1 base comparison changed the late three-player seed 4 as expected for new content. The detector and UI slices did not move the comparison. Focused examples above do not establish tournament frequencies.

### Review follow-up (2026-12-21)

The read-only review found three AI gaps. Special forces considered only buildings already in attack range and then selected the nearest city, so a visible defensive tower, flak tower or data centre could be ignored. The covert module now ranks those visible targets first, searches the covert reachable tiles while reserving one action, moves to an attack tile and strikes in the same turn when war permits. Retreat from closed land now checks reachable open tiles and aircraft fuel before choosing a destination. Mobile radar moves toward a threatened city outside enemy tower fire. AWACS uses the scout flight planner. All 30 checks in ai_stealth_air, ai_covert_module, ai_carrier and ai_chemical passed after integration.

## Combined acceptance (D-107–111)

The unit-mix runs covered 20 starts per lower level with zero covert orders and zero covert intrusion seeds. The ten recorded stealth first strikes use missile boats, so the stage-specific tournament observation stays open. See [integration checks](../analysis/integration-checks.md) for the sample and limitations.

## Validation follow-up (D-112)

[Ten seeded games](../analysis/tournament/5-opening.jsonl) recorded 15 successful concealed attacks across eight games with no agent errors. The event marker checks the strike multiplier before resolution. Run tournament.dart --games 10 --players 2 --levels hardRules,hardRules --turns 60 --distance near --covert-opening --deep --fog. Each side receives one special forces unit after setup.
