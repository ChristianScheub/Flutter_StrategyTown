# Stage 13: jet aircraft and transport runway

Dependencies: stages 2 and 12. This stage adds the jet generation and the
runway distinction for transport planes. The concept remains authoritative;
models are optional and the scenario files are unchanged.

## Exit checklist

- [x] Six units are appended to `UnitType` and `UnitSpecs`: `jetFighter`,
  `jetBomber`, `heavyBomber`, `strikeFighter`, `aswHelicopter` and
  `transportHelicopter`.
- [x] `jet_engines` and `strategic_bombing` are appended to the technology
  tree; `rotorcraft` also unlocks the two helicopters.
- [x] Fuel values follow the ladder: 12, 14, 12, 11, 7 and 6 respectively.
- [x] `UnitSpec.runway` is true for `transportPlane`; ordinary cargo may board
  and leave only on an own airfield, while paratroopers may jump away from a runway after boarding at one and the transport
  helicopter can use any legal landing tile.
- [x] `ActionError.noRunway` is exposed in the action-panel text.
- [x] New armed units have air mastery and veteran rows; the transport
  helicopter remains unarmed.
- [x] `transport_runway_test` covers plane runway checks, paratrooper jumps,
  helicopter cargo and cargo capacity behavior.
- [x] `counter_table_test` no-dominator checks pass with the new rows.

## Decision

D-93: the strike fighter's ground factor is 1.2 rather than 1.3. With its
bomber role, a 1.3 factor would make it a counter (>=1.3) to more than half of
the armed roster and fail the concept's no-dominator rule.

## Local verification

Focused `dart test` suites for the roster, unlockers, technology effects,
aircraft, runway, era rules, mastery, save-by-name and counter table passed on
the rebased stage-13 branch. Full game-core and Flutter suites remain pending.

116 checks passed after integration, including air roles, transport runway,
era rules, hangars, counter table, roster, scenario fit and technology effects.
The merged base has 105 technologies and 71 units. This stage gives 107 and
77, with 21 era V entries and a gate of 13. The existing panel uses tap
instructions, so it displays the runway restriction alongside the cargo list.

- [x] Dedicated closed-border helicopter test and interactive UI verification.

The independent review found a repeated transport helicopter switch label.
The runtime tests already reached the civilian factory first. Remove only
the unreachable second label, keeping helicopter boarding unchanged.

## Acceptance evidence (D-101)

border_crossing_test checks attack, ASW and transport helicopters inside and outside closed borders and at war. The Flutter selection test opens Details on transport planes on and off a runway and on the transport helicopter. This was an automated interaction, without a manual device playthrough.
