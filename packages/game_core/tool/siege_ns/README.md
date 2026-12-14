# Siege size: cause, variants, measurements

## Cause
`AiView.siegeNeed` sums `_siegeWeight(t) = 3 + 2.5 * towerKills(t)` over
every known tower. Towers that do not cover the target still count with a
weight of 0.25. `towerKills = shots * min(damage / armyHealth, armyStack)`,
and `armyStack` is the number of units per occupied tile. An army parked in
big stacks therefore reckons that each tower fells a whole stack with every
shot. siegeNeed grows to 700-8000, `bigEnough` is never true, and the army
stays in the arming phase (armUp) for hundreds of rounds.

## Variants (on trial, off by default)
- `nearTowers`: skip towers farther than towerRange + 3 + siege band (8)
  from the target.
- `spreadSiege`: compute tower kills for a marching stack of 3 instead of
  the parked stack size.

## Measurements (1000 rounds, r40, slots 1 and 3 on trial, paired with the null run)
Share of cities held by the trial side, in percentage points:

| run | n | dShare | SE |
|---|---|---|---|
| NS (both), all | 32 | +0.7 | 1.3 |
| NS, fog, seeds 1-12 | 24 | -0.5 | 1.6 |
| NS, no fog, seeds 1-4 | 8 | +4.4 | 1.3 |
| NS, vs hard | 16 | -2.7 | 2.0 |
| nearTowers only, fog, seeds 1-6 (../siege_near) | 12 | +0.4 | 3.0 |

- Decided games: 15 with NS, 13 in the null run.
- With fog, 6 of 24 games end the same in both arms: a three-player
  alliance wins early.
- Result: no gain with fog or against hard, so it is not merged.
  nearTowers may also underrate the defender.

Evaluate with `python3 pair.py tool/siege_ns` after replacing the arm name
'A' with 'NS' (or 'T' for siege_near).

## Next idea
Count the towers within reach of the target and those along the approach
route, each with its real kills per shot against a marching column, and add
a safety margin (for example x1.3) instead of dropping distant towers.
