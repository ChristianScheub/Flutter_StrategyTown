# Towers fall by damage

Game logic only (`packages/game_core`); no option, it applies to every game, old saves may be discarded.
Towers, fortresses and flak towers ("towers" below) are no longer taken by touching them. They lose health
to every combat unit, are **in breach** below a quarter of their health, and are then taken over by an
adjacent melee unit (at half their levels) or demolished by everything else. Walls, barracks, city centres
and all other buildings keep their rules.

## Rules

1. **Damage.** Every combat unit that can reach a tower (melee next to it, ranged units, siege, ships and
   aircraft by their range) hurts it with its full attack: `attack x (1 + technology bonus + mastery bonus)`
   (`ResearchRules.attackBonus`), the sword of the events included. Units with a building factor keep it
   (battering ram and cannon 5, warship, cruiser, galleon 3, bomber 4, maritime patrol bomber 2), and only
   they get the siege line's extra against buildings (`MasteryRules.buildingDamageBonus`). The rank of a unit
   does not count (as for any building). Units standing on the tower's tile are attacked first, the building
   takes nothing until the tile is empty. One function: `CombatRules.damageToBuilding(state, unit)`.
2. **Breach.** A tower is in breach while its health is **below** 25 % of its maximum
   (`CombatRules.inBreach`; at exactly 25 % it is not).
   * Health at or above the threshold: every attack only reduces health. A **melee** attack (a unit that can
     capture and is not ranged) that would bring the health to 0 or below leaves it at **1**: nobody
     demolishes with melee.
   * Health below the threshold: an adjacent **melee** unit that attacks the tower **takes it over**: the new
     owner gets it with its **level halved** (rounded down, at least 1), the **maximum health worked out again
     for that level** (base health, mastery of the new owner, x1.2 per level, as if it had been built and
     upgraded) and **half of that maximum as health**; no garrison (units on the tile stay with their owners),
     the self-repair of the old owner is switched off. The glory for the capture (`5 + level`) counts the
     **original** level (`ScoreService.handleBuildingCapture` runs before the level is halved).
   * **Siege units, ranged units, ships and aircraft** (everything that cannot capture or is ranged) take the
     health down to 0 and the tower is **demolished** (as a ram demolishes today).
3. **No capture by touch.** Stepping onto a hostile tower, fortress or flak tower is not possible any more
   (`MovementRules.moveUnit` answers `ActionError.occupied`, the path finder treats them like walls, the
   map scan likewise); the same for every other path that used to end in a capture (the attack command, the
   move-to-attack of the computer players, `CombatRules.canAttack`). Other buildings (city centres, barracks,
   farms, ...) are still taken by walking onto them or by a melee attack.
4. **Garrison.** Tower, fortress and flak tower garrison up to **50** units of their owner (the first 50 of
   the tile in the order of the unit list) with a defence bonus of **+3 per level** (`GarrisonRules.of`; the
   tower had +3 and room for 2 before; fortress and flak tower had none, +3 is the tower's value, the code
   suggests no other). The 5 % per defence point rule with its 80 % cap, and the stack overflow of tower
   shots, are unchanged (tests with 50 units). Barracks (+2 a level, 3 + level units) and walls unchanged.
5. **Repair** is unchanged: a tenth of the maximum health a round, once per building and round, not
   restricted. **Health growth** stays x1.2 per level (fortress base 400, tower and flak tower 150). **The
   knob for later is `TowerBalance.healthGrowth` (1.2): at 1.25 a level 25 tower has 31,800 health instead
   of 11,900** (level 30: 96,900 instead of 29,700, level 40: 902,000 instead of 184,000).
6. **Bombers** hit towers freely (towers do not shoot at aircraft: intended); flak towers and flak units
   are the counter.

All numbers are in `TowerBalance` (`breachShare` 0.25, `garrisonRoom` 50, `garrisonDefencePerLevel` 3,
`captureLevelDivisor` 2, `captureHealthShare` 0.5, `healthGrowth` 1.2).

## API for the screens (later)

| What | Where |
| --- | --- |
| What would this attack do to the building (damage, capture, demolish; health before and after, maximum health after, level before and after, in breach before and after) | `CombatRules.buildingAttackPreview(state, unit, targetPosition)` returns a `BuildingAttackPreview` (`kind` `BuildingAttackKind.damage / capture / demolish`, `damage`, `healthBefore`, `healthAfter`, `maxHealthBefore`, `maxHealthAfter`, `levelBefore`, `levelAfter`, `breachBefore`, `breachAfter`, `captures`, `demolishes`); null when units stand on the tile (they are hit first), the building is no tower, fortress or flak tower, or the unit cannot attack there. It is exactly what `CombatRules.attack` does |
| Health bar, breach marker | `Building.currentHealth / maxHealth`, `CombatRules.inBreach(b)`, `TowerBalance.breachShare` |
| "Capture" button | enabled when `buildingAttackPreview(...)?.captures` (a melee unit next to a tower in breach) |
| Which buildings fall by damage | `CombatRules.fallsByDamage(b)` |
| A building as it would be after a capture | `CombatRules.takenOver(state, building, newOwner)` |
| Garrison room and bonus | `GarrisonRules.of(building)` (bonus, room), `GarrisonRules.bonus(state, unit)` |
| Damage of one unit against buildings | `CombatRules.damageToBuilding(state, unit)` |
| Errors | the attack command keeps `ActionError.outOfRange`, `nothingToAttack`, `cannotAct`, `cannotCaptureAtRange` (other buildings); entering a tower: `ActionError.occupied`. No new error was needed: a melee attack on a tower never fails, it only damages or takes it |
| Report lines (one per tower and round) | none are written by the rules; a screen compares the buildings before and after a command (owner changed: captured, building gone: demolished, health down: damage), or calls the preview before the attack |

## What 100 tanks and 100 cannons do (`dart run tool/tower_scenario.dart --breach-only`)

One tower without garrison, 100 units, round 0 is the approach (they stand in reach and are shot once before
they strike). "stack": all on one tile, "scatter": one on each tile that reaches the tower (tanks: the 4
tiles next to it; cannons: the 40 tiles within range 4, the rest in reserve). Repair: a tenth of the maximum
health a round. "breach" is when a melee unit could take the tower (counted for tanks); "gone" is health 0
(cannons). "lost" is units shot by the tower until then (all 40 rounds if it does not come to that),
"dead": the army died out first, "-": not within 40 rounds.

| unit | placed | repair | level | health | hit round 1 | breach after | lost | gone after | lost |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|
| tank | stack | no | 10 | 775 | 0 | 1 | 0 | - | 0 |
| tank | stack | no | 15 | 1928 | 0 | 1 | 2 | - | 2 |
| tank | stack | no | 20 | 4798 | 2160 | 2 | 21 | - | 21 |
| tank | stack | no | 25 | 11940 | 1104 | dead | 100 | dead | 100 |
| tank | stack | no | 30 | 29712 | 0 | dead | 100 | dead | 100 |
| tank | stack | no | 40 | 183966 | 0 | dead | 100 | dead | 100 |
| tank | stack | yes | 10 | 775 | 0 | 1 | 0 | - | 0 |
| tank | stack | yes | 15 | 1928 | 0 | 1 | 2 | - | 2 |
| tank | stack | yes | 20 | 4798 | 2160 | 3 | 32 | - | 32 |
| tank | stack | yes | 25 | 11940 | 1104 | dead | 100 | dead | 100 |
| tank | stack | yes | 30 | 29712 | 0 | dead | 100 | dead | 100 |
| tank | stack | yes | 40 | 183966 | 0 | dead | 100 | dead | 100 |
| tank | scatter | no | 10 | 775 | 96 | 7 | 2 | - | 2 |
| tank | scatter | no | 15 | 1928 | 96 | 16 | 24 | - | 24 |
| tank | scatter | no | 20 | 4798 | 96 | dead | 100 | dead | 100 |
| tank | scatter | no | 25 | 11940 | 96 | dead | 100 | dead | 100 |
| tank | scatter | no | 30 | 29712 | 96 | dead | 100 | dead | 100 |
| tank | scatter | no | 40 | 183966 | 96 | dead | 100 | dead | 100 |
| tank | scatter | yes | 10 | 775 | 96 | 28 | 14 | - | 14 |
| tank | scatter | yes | 15 | 1928 | 96 | - | 60 | - | 60 |
| tank | scatter | yes | 20 | 4798 | 96 | dead | 100 | dead | 100 |
| tank | scatter | yes | 25 | 11940 | 96 | dead | 100 | dead | 100 |
| tank | scatter | yes | 30 | 29712 | 96 | dead | 100 | dead | 100 |
| tank | scatter | yes | 40 | 183966 | 96 | dead | 100 | dead | 100 |
| cannon | stack | no | 10 | 775 | 775 | 1 | 2 | 1 | 2 |
| cannon | stack | no | 15 | 1928 | 1928 | 1 | 15 | 1 | 15 |
| cannon | stack | no | 20 | 4798 | 3080 | dead | 100 | dead | 100 |
| cannon | stack | no | 25 | 11940 | 0 | dead | 100 | dead | 100 |
| cannon | stack | no | 30 | 29712 | 0 | dead | 100 | dead | 100 |
| cannon | stack | no | 40 | 183966 | 0 | dead | 100 | dead | 100 |
| cannon | stack | yes | 10 | 775 | 775 | 1 | 2 | 1 | 2 |
| cannon | stack | yes | 15 | 1928 | 1928 | 1 | 15 | 1 | 15 |
| cannon | stack | yes | 20 | 4798 | 3080 | dead | 100 | dead | 100 |
| cannon | stack | yes | 25 | 11940 | 0 | dead | 100 | dead | 100 |
| cannon | stack | yes | 30 | 29712 | 0 | dead | 100 | dead | 100 |
| cannon | stack | yes | 40 | 183966 | 0 | dead | 100 | dead | 100 |
| cannon | scatter | no | 10 | 775 | 775 | 1 | 2 | 1 | 2 |
| cannon | scatter | no | 15 | 1928 | 1928 | 1 | 3 | 1 | 3 |
| cannon | scatter | no | 20 | 4798 | 2800 | 2 | 6 | 2 | 6 |
| cannon | scatter | no | 25 | 11940 | 2800 | 4 | 16 | 5 | 20 |
| cannon | scatter | no | 30 | 29712 | 2800 | 8 | 40 | 11 | 55 |
| cannon | scatter | no | 40 | 183966 | 2800 | dead | 100 | dead | 100 |
| cannon | scatter | yes | 10 | 775 | 775 | 1 | 2 | 1 | 2 |
| cannon | scatter | yes | 15 | 1928 | 1928 | 1 | 3 | 1 | 3 |
| cannon | scatter | yes | 20 | 4798 | 2800 | 2 | 6 | 2 | 6 |
| cannon | scatter | yes | 25 | 11940 | 2800 | 5 | 20 | 7 | 28 |
| cannon | scatter | yes | 30 | 29712 | 2800 | dead | 100 | dead | 100 |
| cannon | scatter | yes | 40 | 183966 | 2800 | dead | 100 | dead | 100 |

What the table says (it confirms the review of the concept):
* **Melee cannot work a tower from level ~20**: four tiles next to it, 96 damage a round for tanks, a stack
  dies from the shot overflow (docs/tower-fire.md). Tanks bring a tower down up to level 15 without repair
  (7 rounds at level 10 with 4 tanks on the tiles next to it, 16 rounds at level 15 for 24 lost) and only up
  to level 10 against its repair; a stack of 100 tanks breaches levels 10 to 20 in 1 to 3 rounds and dies
  against level 25.
* **Scattered cannons are the tool**: they lose about as many units a round as the tower has shots. A level
  25 tower (11,900 health, worth ~100k in resources) is gone after 5 rounds for ~20 cannons (2,400 food), after
  7 rounds for ~28 against its repair; a level 30 tower after 11 rounds for 55 cannons without repair, while
  with repair 100 cannons die before it falls. Level 40 (184k health) resists 100 cannons. A stack of cannons
  does not work above level 15 (the shot overflow kills it).
* **A tower costs the defender far more than it costs the besieger** (docs/tower-fire.md). That is the
  owner's decision for this PR; `TowerBalance.healthGrowth` is the knob if towers fall too easily.

## Computer players

Before, they took towers by touching them (`towerCapture`, `siegeTower`, `staging`, `avoidTowers`, a ram
"useless" from level 15). What they do now (`agents/rule_based`, all in the improved logic switches
`towerCapture`, `breachSiege`, `towerGarrison`; Medium and below only get the cheap parts, marked *):

* **Estimates** (`AiView`): `damagePerRound(tower)` (siege and ranged units in full, melee the four hardest
  hitters), `roundsToBreach`, `roundsToDemolish` (repair of a tenth a round counted, null = never),
  `canBreak(tower)` (breach within 5 rounds and the expected losses `rounds x towerKills(tower)` at most a
  third of the army), `siegeOpens`, `siegeGathered`, `siegeUnitsFor(tower, unit type)`.
* **What to attack** (`MilitaryModule._engage`)*: a tower is only hit when the army can break it
  (`canBreak`), else it is left alone (and the army does not stand in front of it being shot at pointlessly:
  `avoidTowers` as before); a tower in breach is taken by a melee unit within reach (score 9, above the
  city centre), siege and ranged units leave a breached tower to melee units that are near (else they demolish it).
* **Siege units** (cannon, ram) and ranged units go for the nearest breakable tower, gather at the edge
  of its reach until enough of them stand there to open it in two rounds, then go in together and keep
  firing hurt or not (their attack does not shrink with their health); the melee units wait outside the
  reach while the siege opens the tower, then take it from the breach (`_towerGoal`, `_holdForSiege`).
* **Training** (`TrainingModule._siegeType`): siege units for the toughest tower of the target owner
  (`siegeUnitsFor`: enough to bring it into breach in four rounds against repair), at most 24.
* **Plan** (`AiPlan`): an army that can break every known tower of the enemy does not hold back
  (`avoidTowers` false). Air groups (`AirModule`) leave a tower alone that they cannot wear down within
  eight rounds (replaces "siege useless from level 15").
* **Repair** (`UpgradeModule`): up to 12 buildings a round (was 6).
* **Garrison** (`MilitaryModule._garrisonTowers`): a tower or fortress of mine with an enemy melee unit
  within 6 tiles gets up to 4 fighters on its tile: units on the tile are hit first, they have the tower's
  defence bonus, and nobody takes the tower while one stands on it.
* Not touched: `agents/neural` (the net sees no towers: its inputs are numerically unchanged),
  `tool/train_es.dart`, `tool/saves`.

### Not done

* No new plan phase "siege the tower belt": the army still marches for a campaign target (a city), and
  works on towers on the way when its siege units are near; a long belt of unbreakable towers around a city
  is met by `avoidTowers` (small armies) or walked through (big ones), as before.
* Fortresses are not in `AiView.knownEnemyTowers` (as before): they are attacked when in reach, not planned for.
* No planning of the stand tiles for siege units ("scatter" like in the table above); they take the
  nearest tile in range, so towers with several shots kill a few more of them than the best scatter would.
* No defence against a breach beyond repair and the garrison: no counter-attack sent to a tower in breach.
* Walls: unchanged; `findBreach` does not plan a tower on a choke point as a breach.
* The estimate is a model, not a simulation; the expected losses (`towerKills`) do not know a garrison.
