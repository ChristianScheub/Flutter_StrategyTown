# What the computer players use

Counted in played games with `packages/game_core/tool/mechanics_count.dart` (every accepted command, every unit and building that ever
stood), not read from the code. State of 24 Dec 2026, **before** the richArmy change.

Runs: every slot on the same level, fog of war, normal events. Very easy to Medium: 4 players, 400 rounds, 2 games. Hard and Very hard: 6 players,
radius 70, 450 rounds, 2 games (with 4 players their games end by conquest around round 100 and the late content never shows).
The two groups are therefore not comparable in numbers, only in "used or not". Europe 2020 and medieval Europe were counted once on Hard.

`yes` used, `rare` less than one per player and game, `-` never.

| Mechanic | Very easy | Easy | Medium | Hard | Very hard |
|---|---|---|---|---|---|
| settle, farm, mine, lumber, harvest | yes | yes | yes | yes | yes |
| repair walls, towers | - | - | yes | yes | yes |
| move the capital | rare | - | rare | rare | rare |
| towers | yes | yes | yes | yes | yes |
| walls | rare | - | rare | yes | yes |
| fortress, warehouse | - | - | - | - | - |
| research | - | yes | yes | yes | yes |
| mastery, era gifts | - | yes | yes | yes | yes |
| mill, sawmill, mason | - | yes | yes | yes | yes |
| market trade | - | yes (very often) | rare | yes | yes |
| harbour, dam | - | rare | rare | yes | yes |
| granary | - | rare | yes | yes | yes |
| great library | - | - | - | rare | rare |
| arena, lighthouse, space centre, Manhattan project | - | - | - | - | - |
| laser defence | - | - | - | - | - |
| missile silo and defence, ballistic missiles, ICBM | - | - | rare | yes | yes |
| data centre, hack, steal technology | - | - | - | rare | rare |
| upgrade old units | - | - | yes | yes | yes |
| air: fighters, bombers, airships, scout planes | - | - | yes | yes | yes |
| carriers, stealth aircraft, paratroopers, attack helicopter | - | - | rare | yes/rare | yes/rare |
| sea: warships, galleons, destroyers, submarines | - | - | rare | yes | yes |
| transport over water (embark, disembark) | - | - | rare | yes | yes |
| marines, nuclear submarine, stealth bomber, cruise missile, sea drone | - | - | - | - | - |
| minelayer, minesweeper, lay mine, demolish | - | - | - | - | - |
| motorized infantry, armoured car, anti-tank gun, catapult, mercenary, gas artillery | - | - | - | - | - |
| siege: rams, cannon, howitzer, self-propelled gun | - | yes | yes | yes | yes |
| war, peace | yes | yes | yes | yes | yes |
| pacts, alliances | - | yes | yes | yes | yes |
| deals, technology trade | - | - | yes | yes | yes |
| answers to random events | yes | yes | yes | yes | yes |

## Leads seen on the way (not yet changed)

- **Hoarding.** In a 4 player Hard game the stores reach millions of food and iron by round 250 while the army stays at 300 to 450 units
  (old types among them). Recruits a round limit the army, so richArmy takes the strongest unit. Since then outdated units are called
  home to be upgraded (see "Upgrading" below).
- **Landmarks** need a city of level 5 and hardly any are built beyond the granary.
- **Offers.** In Europe 2020 the human country receives about one offer a round from the computer countries, and nine of ten offers between
  computer countries are refused.

## Upgrading

`UnitUpgradeModule`, from Medium (`ArsenalSkill.upgradesUnits`). It runs before the army moves, because only a rested unit can be
upgraded, and not while the player defends.

- **At a trainer:** up to eight units a round, or one in twelve of a large army (four for a profile without a strategic army); the most
  experienced first, then those that gain most.
  150 food, 120 wood and 80 iron stay in the store, and the farms must feed the new unit.
- **On the way home:** up to half as many outdated land units within 14 tiles of a trainer (6 during an attack) walk there, as long as no enemy
  is near the land and the upgrade can be paid. The army leaves them alone.
- **Not every time:** against the army in sight the successor must do at least as well, so pikes stay pikes while horse comes. With nobody in
  sight only a successor that shoots less far must be no weaker, a tile of range counted as two points: a machine-gun team keeps
  its four tiles. A galley
  stays a ferry, and what a mission counts is never touched.

From Medium too, a city hires the newest infantry when the player is attacked and has no barracks
(`TrainingModule._hire`).

Measured with `AiExperiment.offFor['unitUpgrade']`, two players, one with and one without, seats swapped, 250 rounds:

| Level | Games | Won with | Won without | Open | Army with / without | Outdated units with / without |
|---|---|---|---|---|---|---|
| Medium | 158 | 41 | 25 | 92 | 9370 / 7488 | 49 / 88 |
| Hard | 158 | 56 | 55 | 47 | 7895 / 7769 | 31 / 40 |

Most games on Hard end before the first generation is old. Of the 3 player games on Hard with the seeds 1 to 12, three stay open
after 250 rounds. (The table was measured before the musketeer's range rose to 3.)
