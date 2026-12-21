# Stage 7 verification

The three conventional missile types use the existing attack, building and training commands. Launches require an owned silo on the missile's tile. Missiles neither block aircraft nor enter ordinary movement, boarding and targeting. The air and ground AI leave the missiles to the Basic and Advanced strike module.

The focus suite checks the launch checksum on a JSON round trip, unit and building attack previews for all three types, ownership at launch, stock and city limits, direct capture, city fall, demolition, ram damage, tower bombardment and both missile classes under stage 6 laser defence. A fixed AI scenario verifies a launch and a defensive battery at war, no launch at peace, and no strike-module commands from ArsenalSkill.none.

The focused Dart run passed 72 tests across the strike, drone, role, roster, era and rocket launcher suites. Static analysis of the Flutter UI reached the missile files without reporting errors in them. Full app analysis reported unresolved `RegionLayer` errors in the existing faction view.

## Building strike table

From `packages/game_core`, run `dart run tool/counter_matrix.dart --strikes --budget 2160`. The table reads each trainer's prices and calls the building damage rule with the target and surrounding defences. Each round uses a fresh volley. For the city centre, a round count measures damage down to one health so a capture can finish the job.

| Unit | City rounds, no batteries | City rounds, four batteries |
| --- | ---: | ---: |
| Cannon | 1 | 1 |
| V2 rocket | 1 | 1 |
| Cruise missile | 1 | 2 |
| Ballistic missile | 1 | 1 |

The results do not meet the proposed two-round gap. That criterion remains open under D-90. Seeded tournament observations, app interaction checks and full CI were outside the focused local run. The missile units use the generic model fallback. The silo and battery use draft aliases for the warehouse and flak tower models.

## Coordination

Era V adds `liquid_rockets`, moving the era-VI threshold from 11 to 12 with the merged rosters. Era VI adds `rocketry`, `missile_defence` and `hypersonics`. The scenario files are unchanged.

## Review and integration correction

The comparator is the cannon alone. The fixture measures unit training prices, excluding construction, emplacement, batteries and repairs. D-90 remains open. The table does not establish a two-round delay.

The cross-stage save test caught a grouped switch case that routed housing, the great library, arena, granary and lighthouse through the silo factory. Both construction paths and restoration now handle the silo separately. The training roster includes silos and verifies that expendable missiles have no mastery line. All four technologies enter research priorities. All 84 focused tests passed, including every building's save and load round trip.
