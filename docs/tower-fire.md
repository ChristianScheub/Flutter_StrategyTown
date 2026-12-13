# Tower fire on stacks

Game logic only (`packages/game_core`); no option, it applies to every game. Old saves may be discarded.

## What changed

1. **A shot hits a tile, not one unit.** The damage of a shot runs through all enemy ground units on the
   targeted tile (at war with the tower's owner, not embarked). Order: fighters before workers, then the
   lowest health first, then list order (`CombatSystem.stackOrder`). Each unit takes the attack by its own
   defence (garrison, research, era gap, as in any fight). A unit that falls passes the rest of the shot
   on: the share of the shot left shrinks by `health / damage it would have taken`, and the next unit
   takes `its own damage x share left` (`CombatSystem.stackHits`, deterministic, rounded).
2. **Each shot picks another tile** than the shots before it in the same round. Tile choice is as before
   (a tile with a fighter first, the nearest, then the first unit in the list). With fewer occupied tiles
   than shots, the remaining shots go to the best tile again; with no unit in range, to a building as before.
3. **No damage cap.** The clamp at 999 is gone from `CombatSystem.performAttack` (now
   `CombatSystem.attackDamage`), `CombatCapability.calculateDamage` and `Tactics.damage`. Only
   `Resource.maxAmount` bounds a damage value (integer overflow). Other 999 values checked: the nominal
   health of the tower's virtual attacker (now `Resource.maxAmount`), `GameState` build action costs
   (`?? 999`, not damage) and two UI flex values (not damage). The attack bonus caps of research and mastery
   are not changed.
4. **One growth of the attack.** `attack(level) = 10 x 1.3^(level - 1)` (was: `upgrade()` multiplied the base
   by 1.3 and the getter multiplied again by `1 + 0.3 x (level - 1)`; level 25 = 45,264, now 5,428). Shots per
   round `1 + (level - 1) ~/ 7` and health x1.2 per level are unchanged. A tower rebuilt from a save (level only)
   now has the same attack as the upgraded one; a fortress fires like a tower of its level, so it follows
   the same curve.
5. **Upgrade cost** from level L to L+1: `0.147 x 1.4 x base x 1.36^(L-1)` per resource (stone 60, wood 30,
   iron 20 are the build cost and the proportions), i.e. `0.147 x 154 x 1.36^(L-1)` in all
   (was `1.4 x base x 1.25^(L-1)`). Build cost unchanged. There is no level cap: the exponential cost is the limit.
   Walls are unchanged (+15 % per level).

All numbers sit in `TowerBalance` (`lib/src/rules/tower_balance.dart`): `baseAttack` 10, `attackGrowth` 1.3,
`costGrowth` 1.36, `costShare` 0.147. **If towers prove too strong or too weak after measuring, turn
`costShare`** (the price scale; it moves every level by the same factor) and, for the slope, `costGrowth`.

## Cost per point of damage

Damage per round = shots x attack. Cost = build cost + all upgrades (no research discount). A tank costs 200
food for 24 attack: 8.33 per point and round (upkeep ignored). The tower is immobile, so it is priced at about 60 % of
that (mean 5.0 over levels 10..40). Output of `dart run tool/tower_scenario.dart`:

| Level | Total cost | Damage/round | Cost per point | vs tank (8.33) | Total cost before the PR |
|---:|---:|---:|---:|---:|---:|
| 5 | 262 | 29 | 9.03 | 1.08 | 999 |
| 8 | 587 | 126 | 4.66 | 0.56 | 2,431 |
| 10 | 1,046 | 212 | 4.93 | 0.59 | 4,084 |
| 15 | 4,702 | 1,182 | 3.98 | 0.48 | 13,500 |
| 20 | 21,712 | 4,386 | 4.95 | 0.59 | 42,236 |
| 25 | 100,847 | 21,712 | 4.64 | 0.56 | 129,936 |
| 30 | 469,037 | 100,770 | 4.65 | 0.56 | 397,575 |
| 35 | 2,182,066 | 374,150 | 5.83 | 0.70 | 1,214,340 |
| 40 | 10,152,078 | 1,667,022 | 6.09 | 0.73 | 3,706,908 |

Damage per round grows by about 1.36 per level on average including the shot steps (levels 8, 15, 22, 29), the
same factor as the cost, so the cost per point stays flat. Before the PR the raw numbers looked far larger
(level 25: 181,056 per round) but a shot was cut at 999 and hit one unit, so a tower could not fell more than
its shots in units per round. Rationale: tanks are built when needed and are lost; a tower stays where it is
built but is permanent, has health (x1.2 per level) and no upkeep.

## Effect on an approaching stack

`tool/tower_scenario.dart`: 100 tanks (160 health, defence 12) march up to one tower at speed 3, starting at
distance 11, so the tower fires in 2 rounds before they arrive. Tanks lost (per firing round):

| Tower | Before: one stack | Before: 2 stacks | After: one stack of 100 | After: 2 stacks of 50 | After: 100 single tiles |
|---|---|---|---|---|---|
| L10 (2 shots) | 4 | 4 | 1 | 0 | 0 |
| L15 (3 shots) | 6 | 6 | 5 | 4 | 1 |
| L20 (3 shots) | 6 | 6 | 21 | 21 | 4 |
| L25 (4 shots) | 8 | 8 | 100 | 100 | 5 |
| L30 (5 shots) | 10 | 10 | 100 | 100 | 6 |

Stacks are punished hard from level 20 on, a lone unit per tile hardly (a shot cannot use more damage than the
unit has health). Towers up to about level 10 are now weaker than before (a tank with 160 health and defence
12 survives a 106 shot); the old numbers were far above what a tank can take only at high level.

## Computer players

`AiView.towerKills(tower)` replaces the assumption "a tower kills a unit every round": expected kills per
round = shots x min(damage per shot / mean health of my fighters, mean stack size of my army). It feeds
the siege size and need (`siegeSize`, `siegeNeed`), the path cost under tower fire (`findBreach`), the
campaign target cost and the defence value of towers (`defenceOf`). The upgrade module follows the new cost
automatically; nothing else changed. `Tactics.damage` has no cap.

## Fortification mastery

The +8 %/level of PR 113 still flows through the same sum (`ResearchRules.attackBonus` of the virtual tower
unit, used by `attackDamage` for every unit of a stack, and `ResearchRules.towerDamage` against buildings).
Its tests pass unchanged.

## Measurements (short)

Tournament comparison, `tool/tournament.dart` (now prints a `towers:` line per game with count, mean and max
level and the resources spent on towers), 4 games per seat order (seeds 1-4 and 11-14), 3 players 4 games:

| Pairing | Wins before | Wins after | Games without winner (before / after) | Towers before (mean level, max level, resources per seat) | Towers after |
|---|---|---|---|---|---|
| Medium vs Easy, 250 R (Medium wins) | 6 of 8 | 6 of 8 | 2 / 2 | 4.6, 7, 7,318 | 4.7, 8, 1,932 |
| mediumEnhanced vs Medium, 300 R (mediumEnhanced wins) | 2 of 8 | 6 of 8 | 4 / 1 | 12.7, 21, 297,594 | 16.8, 22, 363,368 |
| hardRules vs Medium, 300 R (hardRules wins) | 2 of 8 | 2 of 8 | 5 / 3 | 13.0, 22, 338,257 | 14.1, 25, 254,006 |
| 3 players (mediumEnhanced, Medium, hardRules), 300 R, 4 games | 2 / 0 / 2 (2 undecided) | 4 / 1 / 2 (all decided) | 2 / 0 | 15.8, 22, 414,386 | 17.0, 27, 422,938 |

Games end earlier or more often decided with equal opponents (fewer undecided games), the average tower
level rises a little (cheaper upgrades at the low and middle levels), and the resources spent on towers
fall in the early pairings and stay about equal in the long ones. No sign of towers becoming too strong at
this length; towers above level 30 were not reached.

Samples are small (4 games per row). **Not measured yet:** permanent war and stalemate, the distribution of
tower levels over 1,000 rounds, tower count and resources for towers over time, army sizes in long games.

## Follow-up candidates

* Units attacking a tile still hit one unit (no overflow for player attacks); the fight preview shows what a
  single attack does. `DefensiveTower.previewShot` gives the per-unit result of a tower shot on a tile.
