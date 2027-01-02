# Veterans: experience, ranks, bonuses in fights

Fighting units earn experience (XP) in fights and rise from Recruit to Veteran
and Elite. All numbers are in one place:
`packages/game_core/lib/src/rules/veteran_rules.dart` (`VeteranRules`). There is
no option and no classic mode: everything applies to all players and all
computer players. This change is game logic only; the screens follow later.
Old saves are not migrated (see "Saves").

## Ranks and bonuses

| Rank | XP | Attack | Defence |
| --- | --- | --- | --- |
| Recruit | 0 | - | - |
| Veteran | 8 | +8% | - |
| Elite | 32 | +15% | +1 defence point |

There is no Hero rank: the commander and the magic sword of the events already
play that role and stay separate and unchanged. Commanders have no rank at
all. There is no drill ground building; the technology Drill is unchanged.

The thresholds are 8 and 32 (the measurement report of the epochs study
recommends Elite 32 or 40; with 24 up to 19% of an army were Elite at round
150 in Medium against Medium). See "Measurements" for our own check.

## How experience is earned

| Event | XP |
| --- | --- |
| Hit on a combat-capable unit | +1 (attacker) |
| Kill of a combat-capable unit | +3 more (so a killing blow is 4) |
| Defender that survives a hit | +1, at most once per round, only while it has less than 8 XP |

- **Combat-capable** (`VeteranRules.isCombatCapable`): a unit that has an attack
  value. Civilians (settlers, workers, architects), boats and planes without
  an attack (scout boat, fishing boat, minelayer, transport plane, scout plane)
  and buildings are not.
- **A target that cannot hit back gives nothing** (`VeteranRules.retaliates`):
  the target must be combat-capable and its attack must reach the attacker's
  layer, so aircraft attacking ground troops that cannot shoot at the sky earn
  no XP. (Combat has no counter-attack in this game: whoever strikes deals
  all the damage. "Cannot retaliate" is therefore a property of the kinds of
  unit, not of the range, otherwise archers and cannons could never rise.)
- **No XP for attacks on buildings and walls**: they are not unit combat.
  Towers earn nothing (they are not units); a unit hit by a tower or any
  attacker still gets the defender XP.
- **Defender XP**: once per round (`CombatCapability.guardRound` holds the
  round), up to the Veteran threshold only. A guard in a tower or barracks
  becomes a Veteran by standing there, never an Elite.
- **Farming**: a unit attacks once per round (an attack uses up all actions),
  so no pair of units can trade hits more than once a round, and the defender
  XP is capped per round and rank. A per-pair cap would never apply and is not
  built. Commanders earn nothing.
- **Healed units keep their rank** (XP is part of the combat capability, which
  healing, research upgrades and moves copy); a unit that dies is gone with its
  XP. The unit keeps its XP when it changes tile, is embarked, garrisoned or
  moved. Nothing in the game merges or splits units; for the day something does,
  `VeteranRules.mergedXp` (health-weighted average, rounded down: nobody rises
  by merging) and `VeteranRules.splitXp` (every part keeps the XP) are the rules.
- **Score and glory**: kills and captures already give glory
  (`ScoreService`, +5 per kill); ranks give no points of their own and the
  army strength of the score (`StatsService`) ignores them, so nothing is
  counted twice. A veteran army wins more fights and so more kills.

## Order of the bonuses in a fight

`CombatSystem.performAttack` and `CombatSystem.breakdown` work in this order
(the breakdown has a test that it equals the real fight for every pair, rank
and garrison):

1. Base attack of the attacker.
2. Less 5% per defence point of the defender (its own, plus garrison, era gap,
   and +1 of an Elite), never more than 80% less (`GarrisonRules.maxReduction`).
   The Elite point is one of the points, so the cap holds.
3. Times 1 + the technology bonus of the attacker (research and military mastery together, `ResearchRules.attackBonus`, at most +150%).
4. Times the rank factor of the attacker (1.08 / 1.15): a separate factor after
   step 3, so rank and technology multiply and the cap of step 3 stays.
5. Times the kind factor, divided by 1 + the technology defence of the defender.
6. Times the magic sword; rounded, at least 1, at most 999.

**Rounding.** Damage is a whole number, so +8% would vanish on small hits. A rank
bonus that adds at least 0.3 before rounding is worth at least one point
(`VeteranRules.roundWithRank`; a test runs attacks of 4 to 24). Towers and
buildings are not affected (their shots are not boosted by ranks of the
target's side, and a tower shot kills at high tower levels whatever the rank).

Walls and buildings are damaged as before (the rank bonus is for fights between
units).

## API for the screens

| What | Where |
| --- | --- |
| Rank of a unit, XP, XP missing to the next rank | `VeteranRules.rankOf(unit)`, `xpOf`, `xpToNext` (null for Elite), `UnitRank.label/next`, `Unit.xp` |
| Bonuses of a rank | `attackFactorOfRank`, `defencePointsOfRank`, `attackFactor(unit)`, `defencePoints(unit)` |
| Army overview of a player | `VeteranRules.armyRanks(state, playerId)`: `ArmyRanks.total` and `byGroup` (`ArmyGroup`: infantry, ranged, cavalry, siege, armour, navy, air), each a `RankCounts` (recruits, veterans, elites, total, share) |
| The fight preview line by line | `CombatSystem.breakdown(state, attacker, defender)`: `AttackBreakdown` with `lines` (`BreakdownLine`: key base / defence / garrison / era / defender_rank / cap / tech / rank / kind / defender_tech / sword, label, points, factor, value), `raw`, `damage`, `attackerRank`, `defenderRank`. The preview of `CombatOdds` already shows the real numbers because it asks the attack rule |
| Promotions for the round report | `GameEvents.promotions` (`Promotion`: round, unitId, unitType, owner, rank, x, y), `VeteranRules.promotionsOf(state, round)`; the newest 200, in the view JSON only (not in the checksum) |
| Combat-capable, can have a rank | `VeteranRules.isCombatCapable(unit)`, `canRank(unit)` |

`tool/play.dart` shows the rank and XP of the own units, the rank of seen
foreign veterans, the army ranks, and a preview line before an attack.

## Computer players

- The damage estimate of the tactics (`Tactics.damage`) uses both ranks (they are
  part of its cache key), so it equals the real fight.
- Force and threat estimates use `AiView.powerOf` (mastery factor, now also the
  rank factor on the attack part, plus the Elite's defence point). An Elite
  counts about 11% more than a Recruit, a Veteran about 4% more. There is no
  XP-seeking behaviour.
- `AiView.strengthOf` is unchanged and still used by the neural network's
  inputs and by the score, so the network sees nothing new
  (a test holds the observation vector equal with and without ranks). The
  network files and `tool/train_es.dart` are untouched.

## Saves

`xp` and `guardRound` are written to a unit's JSON only when above 0 and are part
of the checksum only then, so a game without fights has the checksums it had.
`UnitFactory.fromJson` now also restores attack, defence, health and maximum
health of a fighting unit (before, a loaded fighter was a new one of its type
with full health); a save without the fields loads as before. Old saves are not
migrated.

## Measurements

(see STATUS.md, section Veterans)

## Upgrading an experienced unit

Select a rested unit within two tiles of an owned building that trains its
researched successor. The upgrade keeps its identity, experience, rank and
health proportion. It consumes all actions for this round. The cost is half
the positive difference in the two list prices per resource, rounded up.
Training discounts do not apply. Unload a galley before upgrading it. All lines and exceptions: [unit-upgrades.md](unit-upgrades.md).

The training lists usually hide a predecessor once its direct successor is researched. The army overview can show available upgrades via
the optional Upgradeable units reminder.
