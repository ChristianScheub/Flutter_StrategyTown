# Cities fall by damage, loot and a growing city radius

All rules below apply to every game (human and computer players); there is no
option. Old saves are not migrated (a city keeps its level and simply follows
the new tables).

## 1. City radius and sites (`CityGrowth`)

`packages/game_core/lib/src/rules/city_growth.dart`. The radius of the core
of a city of level `L`:

* `L <= 2`: 2, `L = 3, 4`: 3
* `5 <= L <= 10`: `3 + ceil((L - 4) / 2)` (L5-6: 4, L7-8: 5, L9-10: 6)
* `L > 10`: `6 + ceil((L - 10) / 4)`
* never more than 20 (reached at level 63; the highest city level is 63)

Minimum building sites (`minSitesFor`): 4 per radius step (8 / 12 / 16 for
radius 2 / 3 / 4 as before, 80 at radius 20). The core is the diamond of that
radius, filled up with the nearest grass (two more rings at most) when it has
fewer sites than that.

Table of levels 1..70 (the radius changes only at the listed first level):

| Level | Radius | Min. sites |
| --- | --- | --- |
| 1-2 | 2 | 8 |
| 3-4 | 3 | 12 |
| 5-6 | 4 | 16 |
| 7-8 | 5 | 20 |
| 9-10 | 6 | 24 |
| 11-14 | 7 | 28 |
| 15-18 | 8 | 32 |
| 19-22 | 9 | 36 |
| 23-26 | 10 | 40 |
| 27-30 | 11 | 44 |
| 31-34 | 12 | 48 |
| 35-38 | 13 | 52 |
| 39-42 | 14 | 56 |
| 43-46 | 15 | 60 |
| 47-50 | 16 | 64 |
| 51-54 | 17 | 68 |
| 55-58 | 18 | 72 |
| 59-62 | 19 | 76 |
| 63-70 | 20 | 80 |

The countryside reach (3 beyond the radius) and the countryside bonus cap
(+20 %, reached at level 5) are unchanged. Only the capital goes above level
7 (existing rule), so a city that is not the capital stays at radius 5.

Tiles between cities: the nearest city owns a contested tile whoever owns it
(the older city on a tie). Before, the older city kept all tiles it wanted, so
a big city would have swallowed the land around a younger neighbour; a city
centre always stands on its own core.

Cost of the area: the core is worked out once per list of buildings and kept;
it is worked out again only when a city appears, changes owner or level. A
full rebuild for 28 cities at level 63 (cores of about 7,800 tiles in total)
takes about 17 ms against about 4 ms at level 1 (measured on a saved game of
round 150, 3 computer players).

## 2. Upgrade costs

Levels 1 to 5 keep the old price (`base x 1.5 x (1 + 0.2 x (L - 1))`, base
wood 100, stone 100, food 50). From the upgrade of level 5 on (5 -> 6):

    cost(L -> L+1) = 1500 x 1.8^(L - 5)  x  1.5 if the radius grows at L+1

(total over all resources, split wood : stone : food = 2 : 2 : 1, each clamped
to twice the store limit so that the upgrade counts as impossible; this is the
point where `atMaxLevel` is true, about level 30).

A city level reaches many more farms, camps, mines and building sites, so the
growth is steeper than for other buildings (1.8 per level, the economy curve
uses 1.32). The surcharge x1.5 sits on the upgrades that make the radius
grow. Reference incomes (docs/economy-balanced.md): about 40k yield per round
at round 200, about 130k at round 400 and 160k at round 600 for computer
players.

| To level | Upgrade | Total from level 1 |
| --- | --- | --- |
| 5 | 600 | 1,950 |
| 8 | 4,860 | 12,360 |
| 10 | 15,746 | 41,228 |
| 12 | 51,018 | 134,762 |
| 15 | 446,308 | 838,203 |
| 20 | 5,622,201 | 14,380,414 |
| 25 | 106,235,302 | 257,154,228 |
| 30 | 2,007,388,268 | 4,706,849,590 |

Level 10 costs in total about one round of income at round 200; level 15 about
6 rounds at round 400; level 20 about 90 rounds at round 600 (the totals above
in all resources); everything above 25 is out of reach by design.

Every upgrade, in resources together:

| Upgrade | Cost |
| --- | --- |
| 1 -> 2 | 375 |
| 2 -> 3 | 450 |
| 3 -> 4 | 525 |
| 4 -> 5 | 600 |
| 5 -> 6 | 1,500 |
| 6 -> 7 | 4,050 |
| 7 -> 8 | 4,860 |
| 8 -> 9 | 13,122 |
| 9 -> 10 | 15,746 |
| 10 -> 11 | 42,515 |
| 11 -> 12 | 51,018 |
| 12 -> 13 | 91,833 |
| 13 -> 14 | 165,299 |
| 14 -> 15 | 446,308 |
| 15 -> 16 | 535,570 |
| 16 -> 17 | 964,026 |
| 17 -> 18 | 1,735,247 |
| 18 -> 19 | 4,685,167 |
| 19 -> 20 | 5,622,201 |
| 20 -> 21 | 10,119,961 |
| 21 -> 22 | 18,215,930 |
| 22 -> 23 | 49,183,010 |
| 23 -> 24 | 59,019,612 |
| 24 -> 25 | 106,235,302 |
| 25 -> 26 | 191,223,543 |
| 26 -> 27 | 516,303,567 |
| 27 -> 28 | 619,564,280 |
| 28 -> 29 | 1,115,215,704 |
| 29 -> 30 | 2,007,388,268 |
| 30 -> 31 | 5,419,948,322 |

Health: a city starts with 200 and gains x1.2 per level (existing rule).

## 3. A captured city

When a city is taken (`CityFall.take`, called by `CombatRules.captureBuilding`):

1. Level: halved, rounded down, at least 1. Health: half of the new maximum
   (the maximum of a city of the new level).
2. Buildings of the former owner inside the new, smaller core go to the new
   owner (towers and fortresses too: enemy towers must not stand in the middle
   of the captured city). Everything of the former owner outside the new core
   stays with him and nothing is demolished (see
   docs/concept/borders/ConceptBorder.md, D-13, D-19). What claims land of its
   own (farms, mines, lumber camps, towers, fortresses, harbours) keeps the land
   it claims where no city of the taker reaches and holds only its own tile
   inside the taker's land; a wall, barracks or warehouse is such an enclave of
   one tile. The self-repair setting of changed buildings is dropped.
3. Loot: the taker gets `floor(store / N)` of every resource, N = the number
   of cities the former owner had before; the former owner loses exactly that
   amount; the taker's stores are capped at the store limit. With his last
   city the former owner loses everything.
4. Glory (25 + the old level) and the diplomacy record (city taken) as before;
   the named capital of the former owner is dropped (the capital rules that
   fall back to a level 8 city stay), and a player without a city, settler,
   barracks or fighter is eliminated as before.
5. A `CityCapture` record (round, name, old and new level, new radius, loot,
   number of buildings that changed hands) is added to
   `GameEvents.captures` (kept: the newest 50, saved with the game, not part
   of the checksum).

The UI helper `CityFall.preview(state, cityId, taker)` returns a
`CityFallPreview` (new level, radii, new health, `gainedBuildings`, `loot`,
`citiesBefore`); `take` produces exactly that result.

## 4. The city centre falls like a tower

The mechanism of docs/tower-breach.md (`CombatRules.fallsByDamage`,
`inBreach`, `buildingAttackPreview`, `takenOver`) now covers city centres:

* Every combat unit hurts a city with its full attack (`damageToBuilding`:
  siege, ships and bombers with their building factor, ranks do not count).
  Units standing on the city tile are attacked first.
* A city centre is never demolished: every attack, by any unit, leaves it at
  1 health at least.
* Below 25 % of its maximum health (`TowerBalance.breachShare`) the city is in
  breach: an adjacent melee unit that can capture takes it by attacking it
  (`CityFall.take`: half the level, half of the new maximum health, the
  buildings inside the new core change owner, loot, record). Ranged, siege,
  ships and aircraft only damage it.
* Entering or touching a hostile city tile no longer captures it
  (`MovementRules.moveUnit` answers `occupied`, the path finder treats it as
  a wall, `canAttack` allows the attack). `PathFinder.path` to a hostile city
  ends next to it (for the computer players' route checks); `reachable` never
  contains it.
* Garrison: up to 50 units of the owner on the city tile, +2 defence per city
  level (`GarrisonRules.of`); the 5 % per point rule with its 80 % cap holds.
* Health: 200 at level 1, x1.2 per level (so a level 21 city has about 7,700),
  as the towers; the maximum of a captured city is that of its new level.
* A city is repairable now like any building (a tenth of the maximum a round,
  `BuildRules.repair`, self-repair): it has to be able to recover from a siege.
* Preview for the UI: `CombatRules.buildingAttackPreview(state, unit, target)`
  works for cities (kind damage or capture, health and level before and
  after, breach before and after), `CityFall.preview` adds what the capture
  would cost the former owner.

## 5. Computer players

* Siege: `TrainingModule` counts enemy cities of the target like towers
  (`siegeUnitsFor`, up to 24 siege units, repair counted); `AiView.towerKills`
  is 0 for a city (it does not shoot), so `canBreak` only asks whether the
  army brings the city into breach within 5 rounds against its repair.
* Attack: the goal logic of the towers (`MilitaryModule._towerGoal`) also
  applies to enemy cities at every level, so siege and ranged units open the
  city and melee units take it from the breach; nobody walks in to touch it.
* Garrison: idle melee soldiers of a computer player stand on the tile of a
  frontier city (no calm posture, safety below 20, up to 40 per city).
* City growth: a city is only chosen to grow when its upgrade is in reach of
  the stores.

Not done: no extra planning of a joint assault on a city (it uses the tower
logic), no use of `CityFall.preview` to weigh the loot against the losses of
the former owner, and a city that the army cannot break (very high level,
fast repair) is left alone rather than ground down by melee units alone.
