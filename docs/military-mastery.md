# Military mastery: repeatable research per line of units

Mastery is research that can be bought again and again, per line of units. Every level makes the units of
the line stronger (attack and health); the highest level a player can reach grows with its era; a late
tail of small levels without an era cap turns resources into strength in long games. It is one rule set for
everybody (human and computer players): there is no option and no classic mode, and old saves are not
migrated. This change is game logic only; the screens follow later. All numbers are in
`packages/game_core/lib/src/rules/mastery_rules.dart` (`MasteryRules`), the research state in
`models/research/player_research.dart` and `models/research/mastery.dart`.

## The lines

| Line | Unit types | Base cost of level 1 (wood / stone / iron) | Takes the cost of |
| --- | --- | --- | --- |
| Infantry | soldier, mercenary, pikeman, marines | 140 / 100 / 110 | Drill |
| Ranged | archer, musketeer, machine-gun team, anti-tank gun, mobile flak | 140 / 100 / 90 | Composite bows |
| Cavalry | rider, knight, dragoon | 150 / 100 / 110 | Lances and saddles |
| Siege | battering ram, cannon, rocket launcher, self-propelled gun | 150 / 110 / 100 | Siege crews |
| Fortification | towers (damage), towers and walls (health) | 150 / 200 / 60 | Fortification |
| Armour | tank, tank destroyer, heavy tank, light tank, mechanised infantry | 300 / 250 / 300 | Armoured warfare |
| Navy | armed ships (warship, cruiser, galleon, flak cruiser, submarine, destroyer, aircraft carrier) | 260 / 200 / 240 | Steel hulls |
| Air | fighter, bomber, patrol bomber, paratrooper, attack helicopter, jet fighter, jet bomber, heavy bomber, strike fighter, ASW helicopter | 280 / 240 / 200 | Flight |

The table unit type -> line is `MasteryRules.lineOf`. Two choices: the **musketeer is ranged** (it shoots with
range 2; the technology Drill counts it as infantry and Sharpshooters as ranged, a unit can only have one
line), the **knight is cavalry** (it rides; Drill counts it as infantry). The commander and the civilians have
no line. All eight lines can be bought. A row of the table can still be closed (`MasteryLineInfo.available`
false, with a `lockedReason`), but none is at the moment; only units with a combat value belong to a line: the
unarmed boats and planes (scout boat, fishing boat, minelayer, minesweeper, scout plane, transport plane) have
none, a level would do nothing for them and the screens and the autopilot count the units of a line to
recommend it.
The tower that shoots in a fight (`UnitType.virtualTower`) belongs to the fortification line, which is why
the tower damage runs through the same attack sum as everything else.

## Effect

| | Level 1 to 10 | Level 11 to 30 (tail) |
| --- | --- | --- |
| Infantry, ranged, cavalry | +8% attack and +8% health per level | +2% per level |
| Siege | the same, and +8% damage against buildings per level | +2% |
| Fortification | +8% tower damage, +8% tower health, +8% wall health per level (existing and new) | +2% |
| Armour, navy, air | the same as infantry: +8% attack and +8% health of the units of the line | +2% |

Level 10 = +80%, level 30 = +120%. The bonus is **additive** with the technology bonuses and goes into the same
sum (`ResearchRules.attackBonus`, `healthBonus`); the attack of technologies and mastery together is capped at
**+150%** (`MasteryRules.attackCap`). Health has no cap. The fight formula is untouched (5% less damage per
point of defence, rounding, the 80% cap on the reduction): only the sums are bigger.

- Existing units and buildings follow when a level is reached: their maximum health is scaled by
  (1 + share of the new level) / (1 + share of the old level) (current health gains the same), so technologies
  and mastery stay additive. New units and walls/towers start with the sum (`shapeNewUnit`,
  `shapeNewBuilding`). Towers that are upgraded keep the bonus (their health grows by the usual 20%).
- The siege bonus against buildings is added to the attack sum of every unit with a building factor (ram and
  cannon, but also warships, cruisers, galleons, flak cruisers and bombers) in
  `CombatRules.damageToBuilding`: damage = attack x building factor x (1 + attack bonus + building bonus). Towers
  that shoot at buildings use the same tower factor as against units (`ResearchRules.towerDamage`).
- Mastery is stored **apart from the technologies** (`PlayerResearch.mastery`), never as ids in `completed`:
  the neural net still sees `completed.length / 59` and the same inputs, the doctrine check (`techs >= 40`) and
  the score (15 points per technology) are unchanged. It survives the loss of the library; only what is running
  at a university is lost, and nothing can be bought without a library. It is **not tradable** (deals carry
  technologies only).

## Levels, caps and the era gift

- **Cap**: level 1 to 10 is the main range; the highest level reachable is **2 x the era** reached
  (`EraRules.eraOf`): 2 / 4 / 6 / 8 / 10. Level n belongs to the era ceil(n / 2). The sixth era (the Digital Age) opens no
  level of the main range: the cap stays 10 there, and the tail (levels 11 to 30) is where a late player goes on.
- **Tail**: levels 11 to 30 only for a line already at level 10, no era cap, each +2%. Levels never decay.
- **Era gift**: on entering era II, III, IV or V for the first time (the eras that carry the levels of the main range,
  `MasteryRules.giftEras`; **not** era VI, which opens no level) a player gets **one free level** in a line of
  its choice (the line is the only choice; it must be bought, below its era cap, inside the main range and not
  running). Instant, needs no library and no university. `PlayerResearch.giftsPending` counts the free levels
  waiting (a jump over eras gives one for each; the player can choose later), `giftEra` the highest era that
  was counted (it never falls: losing the library and finding the era again gives nothing twice). Computer
  players choose in their next turn.
- One level of a line at a time. A purchase uses **one free university** like a technology (shared slots,
  `PlayerResearch.busy`, `masteryActive` next to `active`), the first free one in building order; it starts
  when paid and finishes at the end of a round (`ResearchRules.advance`). A lost university loses its work.

## Costs and durations

Cost of level L of a line with the base b: `b x 3^(tier - 1) x 1.25^(L - 1)` for L = 1 to 10, with tier =
ceil(L / 2) (base x 3 per era, x 1.25 per level); tail levels: previous level x **1.08**. Amounts stop at the
store limit (they come nowhere near it: level 30 costs under 600,000 of a resource).

Why 1.08 and not 1.35: with 1.35 level 30 of infantry costs 85 million (about 500 rounds of the total income
of a computer player at round 500, which is 160,000), and the sum for the tail 330 million: a line could never
be finished. The target was "level 30 a few rounds of late income"; 1.08 gives about one million. The factors
per era (3) and per level (1.25) were kept: level 10 costs 211,000 (2.9 rounds of a computer player's income
of 73,000 at round 226, 10 rounds of a human-like player's 20,000 at round 275, 1.3 rounds at round 500).

Infantry (all resources together; the other lines are within 10% of it, fortification 17% more):

| Level | Wood / stone / iron | Total | Rounds | = rounds of income: computer player round 226 (73k) | computer player round 500 (160k) |
| --- | --- | --- | --- | --- | --- |
| 1 | 140 / 100 / 110 | 350 | 5 | 0.005 | 0.002 |
| 2 | 175 / 125 / 138 | 438 | 6 | 0.006 | 0.003 |
| 3 | 656 / 469 / 516 | 1,641 | 7 | 0.02 | 0.01 |
| 10 | 84,490 / 60,350 / 66,385 | 211,225 | 14 | 2.9 | 1.3 |
| 11 | 91,249 / 65,178 / 71,696 | 228,123 | 12 | 3.1 | 1.4 |
| 20 | 182,409 / 130,289 / 143,321 | 456,019 | 12 | 6.2 | 2.9 |
| 30 | 393,808 / 281,284 / 309,421 | 984,513 | 13 | 13.5 | 6.2 |

Sum for one line: levels 1 to 10 = 483,000 (infantry; ranged 455,000, cavalry and siege 497,000, fortification
566,000), tail 11 to 30 = 10.4 million (12.2 million for fortification). A human-like player earns about
20,000 a round at round 275 and 70,000 at round 800, so level 10 of one line costs it 10 rounds at round 275
and level 30 14 rounds at round 800: a real late-game sink, not trivial and not impossible.

Duration: levels 1 to 10 take 5, 6, 7, 8, 8, 10, 10, 12, 12, 14 rounds (tier 1: 5 to 6 ... tier 5: 12 to 14), tail
levels 12, 13, 14, 12, 13, 14 ... Savings of the technologies (Writing), the great library and a university next
to a library and housing apply as for technologies (never below 2 rounds); catching up does not (nobody else
has your mastery).

## Computer players

`ResearchModule` (rules in `MasteryRules.ai*`):

1. **Gift**: at once (in its next turn), the line with the most units (fortification counts towers and
   fortresses); ties go to the first line of the table.
2. **Purchase**: not before it has **30 technologies or stands in era III**, whichever comes first. At most half
   of the universities work on mastery (`universities ~/ 2`; a single university never, so the tree comes first),
   unless no technology can be started at all (tree finished or waiting for an era): then all may. The line is
   the one with the highest `units / (level + 1)` (lines take turns, weighted by their units); a line without
   units is never bought, fortification takes part from **4 towers and fortresses**; levels of the tail are
   bought like the others (no era cap). **Exception:** Hard and Very hard (ambition from 0.8) in a game with
   research victory buy none in era VI while a technology is open (even if it cannot be paid yet): the universities race to the
   victory research. It pays only with **1.5 times** the price in stock plus the usual
   reserve and the plan's spending check, so training and building go on.
3. The strength estimates of the computer players include mastery: `AiView.powerOf(state, unit)` = raw
   strength with the attack of the line's mastery (technologies are not in it, as before), used for
   `armyPower`, `strengthOfPlayer`, defence of a target, enemy army, `Tactics` (power at a tile, damage via
   `ResearchRules.attackBonus`), the military module's threat groups, the plan's threat strength, the threat
   check and the opinion / deal strength. `AiView.strengthOf` and `AiView.armyStrength` stay raw: they feed the
   neural net (`observation.dart`), whose inputs are numerically unchanged.

## API for the screens

- Commands: `BuyMastery(playerId, lineName, {level})` (`level` must be the next one when given),
  `ChooseEraGift(playerId, lineName)`; JSON `buyMastery` / `chooseEraGift`; `AgentSession.buyMastery`,
  `chooseEraGift`.
- Query: `MasteryRules.status(state, player, line)` / `overview(state, player)` -> `MasteryStatus` (name, level,
  `eraCap`, `nextLevel`, `nextCost`, `nextTurns` at the best free university, `blocker` (an `ActionError`) and
  `reason` text, `running` level with rounds left, `waitRounds` until a university is free, `units`, `effect`,
  `nextEffect` and `effectText`); `MasteryRules.giftLines`, `info(line)` (name, base cost, `available`,
  `lockedReason`: only for a closed row, none at the moment), `costOf(line, level)`, `baseTurnsOf(level)`, `turnsFor`, `shareAt`, `eraCap`, `lineOf`,
  `unitsOf`. State: `PlayerResearch.mastery`, `masteryActive`, `giftsPending`, `busy(universityId)`,
  `busyCount`, `levelOf(line)`.
- `ActionError`: `masteryLocked`, `masteryCapReached`, `masteryMaxLevel`, `masteryTailNeedsTen`,
  `masteryRunning`, `masteryWrongLevel`, `noUniversity`, `noEraGift`; and the existing `noLibrary`,
  `universityBusy`, `notEnoughResources`.
- JSON (`PlayerResearch.toJson`): `mastery` {line: level}, `masteryActive` {university: {line, level,
  turnsLeft}}, `giftEra`, `giftsPending`; each written only when not the default.
- Terminal client: `dart run tool/play.dart` has `mastery`, `buy LINE`, `gift LINE`.
- The two tech tree screens only use `PlayerResearch.busy` / `busyCount` so that a university that works on
  mastery does not count as free.

## Where mastery works and where it does not (measurement of PR 0)

- **Towers**: a tower shot grows twice with the level (damage per shot is capped at 999); from tower level 8
  to 10 every shot kills any unit, whatever its health. So mastery of the army changes nothing against towers
  of that size, and the **tower damage** of the fortification line is already at the cap there. Its use is
  the **health of towers and walls** (a wall breaks in a time that scales with 1/(1 + bonus)) and the damage of
  towers below level 8. The values were left as decided (+8% tower damage and health, wall health; no range or
  shots) and the screens must show a benefit only where it works.
- **Siege bonus against buildings** works on walls and ordinary buildings (and mechanically on towers, which
  shoot a ram dead long before; it is tested against a barracks and a tower).
- **Rounding**: the fight rounds the damage to whole numbers (unchanged, as decided). For a weak hit +8% and
  +16% can give the same damage (a soldier with 8 damage: 8.6 and 9.3 both round to 9), which is what the
  measurement saw. The damage never falls with the level (test) and ten levels are clearly more (test); a
  small bonus is real in the sum of many hits (50 against 50 units of one kind: +8% wins every duel).
- Level 30 (+120% health, attack capped with technologies at +150%) is big against armies and nothing against
  towers of level 8 and more; whether the late game still stalls is in the long-game check below.

## Measurements

See STATUS.md, section "Military mastery".

## Not done

A screen for any of it, veterans (separate work),
retraining of the neural net (inputs are unchanged; it plays against computer players that have mastery and was
not trained for that), points for mastery in the score.

## Modern formations and hangars

Marines use infantry mastery. Light tanks, heavy tanks and mechanized infantry use armour mastery. Rocket launchers and self-propelled guns use siege mastery. Aircraft carriers use navy mastery. Each carrier starts with five seats and gains one per two completed navy levels. Aircraft already within friendly airfield range need no seat. Aircraft with only one carrier in range are assigned first in ID order. Others use the nearest available carrier, breaking distance ties by carrier ID. Missing a seat leaves the aircraft subject to normal fuel attrition.
