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
| upgrade old units | - | - | - | rare | rare |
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
  (old types among them). Recruits a round limit the army, so richArmy takes the strongest unit; upgrades only work within 2 tiles of a
  trainer and hardly ever happen.
- **Landmarks** need a city of level 5 and hardly any are built beyond the granary.
- **Offers.** In Europe 2020 the human country receives about one offer a round from the computer countries, and nine of ten offers between
  computer countries are refused.
