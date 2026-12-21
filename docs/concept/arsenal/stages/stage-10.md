# Stage 10: Ladder I: ancient to early modern

Gameplay integrated after stage 12. Dependencies from section 12.7: 0, 1, 2 (L).

`legionary`, `warElephant`, `catapult`, `galley`, `partisan`; `legions`, `seafaring`, `war_elephants`, `guerrilla_warfare`; counter rows of the five units (roles `footman`, `cavalry`, `siege`, `warship` and `infiltrator`; the existing `siege_crews` gains the catapult unlock), barracks and harbour cost rows, mastery rows, `UnitFactory` cases; the `partisan` as a stealth unit that never captures (`captures` false, 6.2.2 rule 13); the `scenario_fit_test` rows of Europe 2020, Rome, medieval Europe and Napoleon; models; the scenario session is told (K-19)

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

- [x] `counter_matrix` cross-checks hold with the five new units (no dominator)
- [x] the `scenario_fit_test` rows of Rome (with Hannibal), medieval Europe and Napoleon pass
- [x] the partisan detection scenario (found by a city centre within 3, by any unit adjacent, by a `counter_intelligence` holder from 5, 6.2.2) passes and a partisan crosses covertly only with the flag
- [x] **`partisan_capture_test`** (6.2.2 rule 13: a partisan beside an undefended library of a player it is at war with cannot take it, a `rider` can; a partisan 4 tiles from each rival library at peace, war declared, takes none in that turn; every land spec with a `stealth` field has `captures` false)
- [x] `era_rules_test` and `unit_specs_table_test` pin 92 technologies and 57 unit types after stage 12 and derives thresholds 9, 10, 8 for eras II to IV
- [x] if the replay fixture breaks, it is re-recorded in this pull request and the reason is stated

## Implementation slices

- [x] **10.1** The five units and four technologies, appended at the end of the tree, cost, mastery and factory rows.
- [x] **10.2** Counter rows and the partisan's stealth data and `captures` false (`partisan_capture_test`); `scenario_fit_test` rows.
- [x] **10.3** AI picks (`CounterPicker`), partisans at `advanced`.
- [x] **10.4** UI and models.

## Appendix A and C checks

- [x] `models/units/unit_factory.dart` — one `case` per new type in the exhaustive `createUnit`: an armed type `throw StateError('built from the unit table')`; the unarmed `awacs`, `reconDrone`, `spy`, `mobileRadar` and `transportHelicopter` join the `CivilianBoat.create` case of `scoutPlane` and `transportPlane` (the class name is misleading, it builds from the table; Appendix C)
- [x] `models/buildings/barracks.dart` — the barracks units of 6.3: a row in `_unitTypeCosts` (`:11`) and the type in `trainableUnits` (`:158`); the fallback at `:133` is not reached by a listed type
- [x] `models/buildings/harbour.dart` — a row in `_costs` (`:51`; its keys are the trainable list) for `submarine`, `destroyer`, `nuclearSubmarine`, `seaDrone`, `unmannedSubmarine`, `galley`, `carrier`, `missileSubmarine`
- [x] `models/buildings/fortress.dart` (`:54`) — the list of units a fortress trains: add the new barracks units that a fortress should train too (the list is **not** exhaustive; decide per unit and let the test of 11.6 rule 4 name the omissions)

## Decisions and evidence

Pin the rebased counts plus the additions of this stage until the last merge. Check historical fit against the roster without editing scenario data.

10.1 — 162 focused core tests passed, including roster, factory, unlocks, mastery, bonuses and era gates. Relative pins are 88 technologies and 50 types on #382. The changed early research gates caused 26 round checksum differences. After recording once, the 60-round fixture replayed exactly (1360417781, zero rejects), all three replay tests passed. The fortress retains its four existing soldiers (D-85).

10.2 — 18 tests passed across partisan_capture, scenario_fit, unit_roster and unit_specs_table. The four historical rows check every prerequisite, trainability and role coverage. Detection at 3 and 5, adjacency, explicit border crossing and both capture cases passed. The engagement and stealth checks in counter_matrix passed for the five additions after D-86 (partisan 11/20). Reach remains to check.

10.3 — 47 ai_counter_picker tests passed. A recording session checks accepted training commands for every ArsenalSkill on the same board. Only a covert-capable profile trains the partisan. Other additions use existing land, siege and fleet ranking.

10.4 — The five units use the normal panel and wildcard-era model aliases. All 12 model library tests and 3 panel tests passed. The war elephant uses a mounted placeholder until bespoke artwork is available.

Integration — 163 tests passed after merging #392, including the 60-round replay, historical fit, combat bonuses, both roster pins and era thresholds. No second recording required.

## Balance and performance evidence

See [the integrated measurements](../analysis/acceptance.md) for the matrix, the six fixed workloads, the AGI funding check and the limits of the sample.
