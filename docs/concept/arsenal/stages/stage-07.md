# Stage 7 — Rockets and missile defence

See [ConceptArsenal.md](../ConceptArsenal.md), sections 6.2.6 and 16, and the [local evidence](../analysis/stage-07-exit.md).

- [x] 7.0 Building-strike table compares city centre and silo damage at equal resource cost.
- [x] 7.1 Three conventional missiles and four technologies. Expendables cannot move, board or be attacked and are consumed on launch.
- [x] 7.2 Silo and battery build and save normally. City and stock limits are enforced.
- [x] 7.3 Two batteries leave 0.4225 of cruise damage and 0.7225 of ballistic damage. The preview matches execution.
- [x] 7.3 Losing a silo clears missiles on its tile through the conventional removal and capture paths.
- [x] 7.4 Fixed Basic AI scenario verifies a defensive battery and war-only launches.
- [x] Launch after save-state round trip reproduces the checksum.
- [x] Verify the player's range outline and interception warning by running Flutter.
- [x] Observe missile use in seeded games.
- [x] Four batteries make equal-cost missile volleys take at least two rounds longer than ground siege (D-90).

## Acceptance evidence (D-101)

Flutter missile_range_test records the actual outline path. combat_test computes interception against a defended target and renders the warning and launch range.

## Combined acceptance (D-107–111)

Thirty-three V2 launches in 100 seeded opportunities. At 2,160 resources the four-battery city requires 3, 6 and 3 rounds versus 1 for ground siege. See [integration checks](../analysis/integration-checks.md) for the sample and limitations.
