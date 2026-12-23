# Computer player levels: one brain, a few dials

Status: design (phase 1). Nothing is built yet; the code changes wait for the two rule changes
"towers fall by damage" and "cities fall by damage" to be merged.

## Goal

Today the levels are made of switches that turn whole parts of the logic on or off
(`researches`, `handicap`, `diplomacy`, `doctrines`, `advanced`, `next`, `neural`). The lower levels
therefore play with an older, weaker brain, and every fix lands behind `plan.advanced` or
`profile.doctrines` and only reaches the upper levels.

From now on there is **one** rule AI for every level. Everything that avoids a mistake is always on.
The levels differ only by seven dials a person can feel at the table:

| # | Dial (`AiProfile` field) | Type | What a player notices |
|---|---|---|---|
| 1a | `reactionDefence` | rounds, 0..1 | how long it takes to defend its own cities when they are attacked |
| 1b | `reactionChance` | rounds, 0..3 | how long it takes to seize a chance: attack, counter-strike, field war, a rising threat |
| 2 | `ambition` | 0..1 (Very hard may test above 1) | how big the army, how early the attack, how fast it settles, how much it puts into towers |
| 3 | `coordination` | `Coordination` enum | whether it attacks in loose groups, small waves, gathered waves, or on all fronts at once |
| 4 | `researches` | bool | library, universities, technologies (as today) |
| 5 | `style` | `StyleMode` enum | a fixed play style, or one that adapts to the game |
| 6 | `handicap` | `AiHandicap` | a head start: extra settler and start resources (Very hard also one tile more sight) |
| 7 | `tactics` | `TacticsLevel` enum | how finely its units fight: plain, focused fire, or the full battlefield arithmetic |

An eighth dial came with the arsenal concept (stage 0 added it, stage 1 reads it first): `arsenal` (`ArsenalSkill` enum, `none` for Very easy and Easy, `basic` for
Medium, `advanced` for Hard, Very hard and the Adaptive AI). It says how well a level uses the content of that concept. In stage 1 it sets the weight of the counter
table in the unit picker and in the strength comparisons (`ArsenalSkill.counterWeight`: 0, 0.5, 1.0; `docs/ai/counter-picker.md`); at `none` a level chooses
exactly what it chose before. Later stages add the readings of detectors, covert crossing, missiles and so on.

A ninth, `coalitions` (bool; on for Hard, Very hard and the Adaptive AI), says whether it joins a coalition against a runaway leader in a game that has the
match option ([decision](decisions/2026-12-23-coalition-against-the-leader.md)).

No dial gives the AI knowledge of the map or income it would not have, and no dial makes it do
something stupid on purpose (walk units into tower fire, leave a city empty, waste resources).

`diplomacy` (`DiplomacyLevel`) stays a field, because the network's training environment sets it;
the level table sets it in step with `coordination` (see below).

## The ladder

| Level (enum name, unchanged) | Label | reaction defence / chance | ambition | coordination | researches | style | handicap | diplomacy | tactics | coalition |
|---|---|---|---|---|---|---|---|---|---|---|
| `veryEasy` | Very easy | 1 / 3 | 0.2 | `loose` | no | fixed | none | basic | basic | no |
| `easy` | Easy | 1 / 2 | 0.4 | `waves` | yes | fixed | none | full | basic | no |
| `medium` | Medium | 0 / 1 | 0.6 | `gathered` | yes | fixed | head start | smart | standard | no |
| `hardRules` | Hard | 0 / 0 | 1.0 | `full` | yes | adaptive | none | smart | full | yes |
| `mediumEnhanced` | Very hard | 0 / 0 | 1.0 | `full` | yes | adaptive | head start + sight | smart | full | yes |
| `hard` | Adaptive AI | 0 / 0 | 1.0 | `full` | yes | adaptive + network | none | smart | full | yes |
| `mediumNext` | (not offered) | as Hard, plus the parts on trial (`next`) | | | | | | | | |

The enum names stay as they are: saves and settings store them (`GameState.aiLevels`,
`GameSetup.levels`). Only `profile`, `description` and `allowsPlaystyle` change.

Head start (Medium) = `AiHandicap(resourceFactor: 2, extraSettlers: 1)`, without extra sight.
Head start + sight (Very hard) = the same and `visionBonus: 1`, as the current `mediumHandicap`
(decided: Very hard keeps the full head start, Medium gets it without the sight).

Hard = the old `hardRules` brain unchanged (all improvements on, no delay, adaptive doctrines).
This is on purpose: the built-in network was trained on top of it, and it is the anchor of the
ladder. Very easy, Easy and Medium get every fix of Hard and are made weaker only by the dials.

## One place for all level values: `ai_levels.dart`

Every value of every level lives in one file, `lib/src/agents/rule_based/ai_levels.dart`, as a
readable table (level → all dials). Nothing else holds a level value: `AiDifficulty.profile` reads
its row from there, `AiProfile` only defines the dials (fields, documentation, defaults), and the
modules read the dials (through named getters on `AiPlan`), never a level.

The file also holds what the dials switch on: the two ambition packages as readable entries
(threshold, name, what comes with it), the wave sizes per `coordination`, the two head starts.
Tuning the ladder means editing this one file. Who gets which package:

| Package (from ambition) | Very easy 0.2 | Easy 0.4 | Medium 0.6 | Hard / Very hard / Adaptive 1.0 |
|---|---|---|---|---|
| strategic army (0.5) | | | yes | yes |
| plays to win (0.8) | | | | yes |

```dart
/// The computer player levels: every value of every level, in one table.
/// Each column is a dial of [AiProfile]; see its documentation there.
class AiLevels {
  AiLevels._();

  /// Head start of Medium: a second settler, twice the start resources.
  static const headStart = AiHandicap(resourceFactor: 2, extraSettlers: 1);

  /// Head start of Very hard: as [headStart], and one tile more sight.
  static const headStartWithSight = AiHandicap(resourceFactor: 2, extraSettlers: 1, visionBonus: 1);

  //                    reaction    ambition coordination tactics                research style              diplomacy             handicap
  //                    def chance
  static const veryEasy = _row(1, 3, 0.2, Coordination.loose,    TacticsLevel.basic,    false, StyleMode.fixed,    DiplomacyLevel.basic, AiHandicap.none);
  static const easy     = _row(1, 2, 0.4, Coordination.waves,    TacticsLevel.basic,    true,  StyleMode.fixed,    DiplomacyLevel.full,  AiHandicap.none);
  static const medium   = _row(0, 1, 0.6, Coordination.gathered, TacticsLevel.standard, true,  StyleMode.fixed,    DiplomacyLevel.smart, headStart);
  static const hard     = _row(0, 0, 1.0, Coordination.full,     TacticsLevel.full,     true,  StyleMode.adaptive, DiplomacyLevel.smart, AiHandicap.none);
  static const veryHard = _row(0, 0, 1.0, Coordination.full,     TacticsLevel.full,     true,  StyleMode.adaptive, DiplomacyLevel.smart, headStartWithSight);
  /// The Adaptive AI: Hard, and a network sets the dials of ambition and style on top.
  static final adaptive = hard.copyWith(neural: true);

  // ---- what ambition switches on, and from which value ----
  // The continuous part: attack eagerness 0.3 + 0.3·ambition, settling tempo 0.7 + 0.3·ambition.
  // The packages below come on whole; a module asks `plan.has(AiLevels.strategicArmy)`.

  /// Strategic army, from 0.5 (Medium and up): wealth turned into soldiers (army cap ×2),
  /// up to 10 recruits a round, two barracks per step, architects for towers, towers at every
  /// city (DefenceModule), upgrades by payback (UpgradeModule; below it: surplus up to level 3).
  static const strategicArmy = AmbitionPackage(0.5, 'strategic army');

  /// Plays to win, from 0.8 (Hard and up): settles past ten cities (two settlers when rich),
  /// more towers (at the library, at rich works, when rich, catch-up at threatened cities),
  /// keeps up with the largest rival army, war aims (no peace while winning or with the last
  /// rival, keeps a truce to build up).
  static const playsToWin = AmbitionPackage(0.8, 'plays to win');

  /// Smallest attack wave per coordination.
  static const waveSize = {Coordination.loose: 3, Coordination.waves: 6, Coordination.gathered: 6, Coordination.full: 6};
}
```

(`_row` builds an `AiProfile` from the balanced base; the exact form is settled in the code.)

## The dials in detail

### 1. `reactionDefence` and `reactionChance` (int, rounds)

Two delays, because a computer player that does not defend its own city looks broken, while one
that is slow to seize a chance only looks careful:

* `reactionDefence` (0..1): entering `defend` when enemies stand near one of its cities. At most
  one round: it notices next round. Very easy and Easy 1, Medium and up 0.
* `reactionChance` (0..3): entering `attack` (`attackReady`, `_counterStrike`, `fieldWar`) and the
  posture rising (`ThreatModel`: arming because a neighbour grows dangerous). Very easy 3, Easy 2,
  Medium 1, Hard and up 0.

The plan answers a change only after it has lasted that many rounds. A small helper in `AiMemory`:

```dart
/// Whether [cond] has held for at least [rounds] rounds in a row (true at once for 0).
bool held(String signal, bool cond, int turn, int rounds)
```

`mem.threatLevel` itself stays the true level (the network's observation reads it); the posture
follows the level of `reactionChance` rounds ago.

Leaving a phase, and everything the units do on their own (hitting an intruder in reach,
retreating when hurt, holding near the city), is not delayed: a slow commander, never sleeping
soldiers, so even Very easy is never defenceless. (The doctrine check of an adaptive style
already runs only every 10 rounds; it gets no extra delay.)

### 2. `ambition` (double 0..1)

One number for how much the AI wants. It sets:

| What | Formula / band | VE 0.2 | E 0.4 | M 0.6 | H 1.0 |
|---|---|---|---|---|---|
| attack eagerness (`aggressiveness` base) | `0.3 + 0.3·A` | 0.36 | 0.42 | 0.48 | 0.60 (as now) |
| settling tempo (`citiesTarget` factor) | `0.7 + 0.3·A` | 0.76 | 0.82 | 0.88 | 1.0 |
| strategic army (wealth into soldiers, cap ×2, 10 trained per round, 2 barracks per step, architects for towers) | `A ≥ 0.5` | no | no | yes | yes |
| towers per city (`DefenceModule`), upgrades by payback (`UpgradeModule`) | `A ≥ 0.5` | no | no | yes | yes |
| land grab past ten cities (`expandMore`, `expandMax`, `expandAll`, two settlers when rich) | `A ≥ 0.8` | no | no | no | yes |
| more tower investment (`libraryTower`, `libraryWalls`, `ecoTowers`, `richTowers`, `holdCities`), extra architects | `A ≥ 0.8` | no | no | no | yes |
| keeps up with the largest rival army (`matchArmy`) | `A ≥ 0.8` | no | no | no | yes |
| war aims: no peace while winning or against the last rival, keeps a truce to build up (`pressOn`, `holdLead`, `lastFoe`, `truce`) | `A ≥ 0.8` | no | no | no | yes |

Below 0.5 the AI upgrades with its surplus up to level 3 (today's Very easy / Easy routine).
The bands keep Easy and Medium close to what they are today, so the ladder starts from a known point.
The network still bends `aggression`, `caution`, `armySize`, `expansion` etc. through `StrategyKnobs`
on top of this (Adaptive AI: "the network sets ambition and style").

### 3. `coordination` (enum)

```dart
enum Coordination { loose, waves, gathered, full }
```

| What | loose | waves | gathered | full |
|---|---|---|---|---|
| smallest attack wave (fighters) | 3 | 6 | 6 | 6 |
| gathers at the edge of tower reach before the assault (`staging`) | | | yes | yes |
| one city of the rival as the goal of the whole army (`campaign`, with `localDefence`, `defenceFloor`, `stickyCampaign`) | | | yes | yes |
| siege towers to break walls (`SiegeModule`, `siegeTower`) | | | yes | yes |
| splits the army into defenders and attackers (`allocate`) | | | yes | yes |
| one group per attacking enemy group (`concentrate`) | | | | yes |
| field war, counter-strike at a hovering army (`fieldWar`, `counter`) | | | | yes |
| bigger siege crews (`siegeCrew`, `siegeMore`), siege army sized to breach every tower (`breachSiege`), air power when rich (`airPower`) | | | | yes |
| joins its allies' wars, allies first with 3+ players (`allies`, `allyFirst`) | | | | yes |
| diplomacy set by the level table | basic | full | smart | smart |

### 4. `researches` (bool)

As today (`plan.wantsResearch`). With research on, these always come with it (they are how
research is done well, not a strength switch): more universities (`universities`), the market and
trading idle stock (`trade`), the architect walking to the site while saving up (`architects`),
the guard at the library (`library`, `libraryGuard`, `libraryTarget`).

### 5. `style` (enum)

```dart
enum StyleMode { neutral, fixed, adaptive }
```

* `fixed`: a doctrine at the start (the start rule of `DoctrineChooser`, or the one the player
  picked). Until round 30 the start rule picks by the surroundings (`RuleBasedAgent.fixedStyleFrom`);
  from then on the doctrine is kept all game.
* `adaptive`: re-chosen every 10 rounds from the situation, as Medium does today (with `warFooting`).
* `neutral`: no doctrine; the dials are set from outside (the network's training environment, tests).
  This is the default of the plain `AiProfile` constructor, so `AiProfile.balanced` and the
  training environment keep their meaning.

`allowsPlaystyle` becomes "every rule level" (Very easy to Very hard); the Adaptive AI still adapts
by itself. The old `fixedDoctrine == 'turtle'` special case (`FortifyModule`) becomes "a fixed style
whose doctrine is turtle", whoever plays it (an adapting turtle does not fortify, as before). How the
turtle walls itself in is in [turtle-walls.md](turtle-walls.md).

### 6. `handicap` (`AiHandicap`)

Unchanged class. Only used for Medium and Very hard, and for test opponents (`mediumRich`).

### 8. `arsenal` (enum)

```dart
enum ArsenalSkill { none, basic, advanced }
```

| What | none | basic | advanced |
|---|---|---|---|
| the unit picker orders the candidates by the counter table (`CounterPicker`; `counterWeight`) | no (the lists of before, the input order) | half (0.5) | fully (1.0) |
| the strength of an army in the threat model and in the defender allocation is weighed by the matchups (`AiView.matchupPower`) | no (the plain sums) | half | fully |
| the fleet may train the cruiser, the flak cruiser, the submarine and the destroyer, the air force the attack helicopter (two, once enemy armour is seen) | no | yes | yes |

Very easy and Easy play `none` (the golden choices of `ai_counter_picker_test` are their record), Medium `basic`, Hard, Very hard and the Adaptive AI `advanced`.

### 7. `tactics` (enum)

```dart
enum TacticsLevel { basic, standard, full }
```

How finely the units fight. Every step avoids mistakes; the lower ones simply have less polish.

| What | basic | standard | full |
|---|---|---|---|
| retreats when badly hurt, hits intruders in reach, takes a tower in breach (`towerCapture`) | yes | yes | yes |
| does not walk a single unit into the reach of a stronger group (`guard`, `Tactics.safeAdvance`) | yes | yes | yes |
| focused fire: kills first, then the most dangerous target (`Tactics.attackValue`); otherwise the nearest enemy in reach | | yes | yes |
| free hits on any enemy in reach, near a city or not (`strikeAll`) | | yes | yes |
| closes in so it strikes first next round (`charge`) | | yes | yes |
| evades a stronger group before it strikes (`evade`), hit and step back (`kite`) | | | yes |
| reckons who moves before its next turn (`turnOrder`) | | | yes |

Very easy and Easy play `basic`, Medium `standard`, Hard and above `full`. In code the `Tactics`
object is built for every level (`guard` needs it); `MilitaryModule` asks `plan.tactics` for the
parts above instead of `plan.advanced`.

## Every old branch and where it goes

"Always" means: on for every level from now on (a fix, or the absence of a mistake).

| Place | Branch today | New |
|---|---|---|
| `ai_difficulty.dart` `profile` | level → flag set | level → its row in `ai_levels.dart` |
| `ai_difficulty.dart` `of()` | decodes the flags | finds the level whose dials match (ignoring `fixedDoctrine`, `noise`) |
| `ai_difficulty.dart` `allowsPlaystyle` | medium, hardRules, mediumEnhanced | every rule level with `style != neutral`, not the Adaptive AI |
| `rule_based_agent.dart:87` | `handicap.visionBonus` → `AiView.visionBonus` | stays (0 unless a handicap says so) |
| `rule_based_agent.dart:89-105` | `doctrines`: doctrine + network offset | `style != neutral` (fixed: chosen once; adaptive: every 10 rounds) |
| `rule_based_agent.dart:97` | `improved: profile.advanced` (warFooting) | always |
| `rule_based_agent.dart:139` | `advanced` → `TradeModule` | with `researches` (needs the market) |
| `rule_based_agent.dart:141` | `doctrines` → `DefenceModule` | `ambition ≥ 0.5` |
| `rule_based_agent.dart:142` | `fixedDoctrine == 'turtle'` → `FortifyModule` | fixed style and doctrine turtle |
| `rule_based_agent.dart:148` | `advanced` → `SiegeModule` | `coordination ≥ gathered` |
| `rule_based_agent.dart:163` | `doctrines` → `UpgradeModule`, else surplus to level 3 | `ambition ≥ 0.5` |
| `ai_plan.dart:161` | `busyTarget` | always |
| `ai_plan.dart:164-170` | `expandMore`/`expandMax`/`expandAll`, `next` → `expandHuge` | `ambition ≥ 0.8`; `expandHuge` stays `next` |
| `ai_plan.dart:177-179` | `campaign`, `stickyCampaign` | `coordination ≥ gathered`; sticky always with it |
| `ai_plan.dart:223,225,243` | `doctrines` → wealth bonus, army cap, barracks ×2 | `ambition ≥ 0.5` |
| `ai_plan.dart:232` | `matchArmy` | `ambition ≥ 0.8` |
| `ai_plan.dart:270` | `remember` (army out of sight is not gone) | always |
| `ai_plan.dart:295` | `fieldWar` | `coordination == full`, through `reactionChance` |
| `ai_plan.dart:361` | `researches` → `wantsResearch` | stays |
| `ai_plan.dart:362,366,367` | `plan.doctrines`, `plan.advanced`, `plan.next` | replaced by the dials on `AiPlan` (`plan.ambition`, `plan.coordination`, `plan.next`) |
| `ai_plan.dart:365` | `settleInWar` | always |
| `ai_plan.dart:382` | `stickyAttack` | always |
| `ai_plan.dart:420` | `counter` | `coordination == full`, through `reactionChance` |
| `ai_plan.dart:449-470` | `aggressiveness`, `caution`, `mine.length >= 6` | aggressiveness from `ambition`; wave size from `coordination` |
| `ai_threat.dart` | (none) | posture follows the level of `reactionChance` rounds ago |
| `doctrine.dart:49` | `improved` → `warFooting` | always |
| `training_module.dart:30,100,107` | `doctrines` → 10 per round, shortfall up to 8 | `ambition ≥ 0.5` |
| `training_module.dart:129` | `siegeCrew` | `coordination == full` |
| `training_module.dart:137` | `expandMax` → two settlers when rich | `ambition ≥ 0.8` |
| `training_module.dart:146-150` | `doctrines`/`architects` → architects | `ambition ≥ 0.5` / `ambition ≥ 0.8` |
| `military_module.dart:37` | `library` guard | always (with research) |
| `military_module.dart:38` | `garrison` | always |
| `military_module.dart:39` | `allocate` | `coordination ≥ gathered` |
| `military_module.dart:292` | `concentrate` | `coordination == full` |
| `military_module.dart:367` | `advanced` → `Tactics` (focus fire, evade, kite, charge, guard, turn order) | `tactics` dial (guard always; focus fire, charge `≥ standard`; evade, kite, turn order `full`) |
| `military_module.dart:415,633` | `strikeAll` | `tactics ≥ standard` |
| `military_module.dart:435` | `rally` | always |
| `military_module.dart:750` | `towerCapture` (melee takes a tower in breach) | always |
| `military_module.dart:596` | `staging` | `coordination ≥ gathered` |
| `military_module.dart:140` | `towerGarrison` (fighters onto a threatened tower, inside `garrison`) | always |
| `ai_plan.dart:349`, `training_module.dart:225`, `military_module.dart:693` | `breachSiege` (siege units enough to breach every known tower; no holding back then; melee waits for the breach) | `coordination == full` (the dear part; Medium and below keep the cheap parts, as PR 122 intends) |
| `defence_module.dart:52` | `holdCities` | `ambition ≥ 0.8` |
| `defence_module.dart:73-75` | `libraryTower`, `libraryWalls`, `ecoTowers` | `ambition ≥ 0.8` |
| `upgrade_module.dart:66-67` | `holdCities` catch-up, `richTowers` | `ambition ≥ 0.8` |
| `siege_module.dart:94` | `siegeCrew` | `coordination == full` |
| `fleet_module.dart:269` | `draftFew` | always |
| `air_module.dart:70` | `airPower` | `coordination == full` |
| `research_module.dart:90` | `universities` | always (with research) |
| `research_module.dart:109` | `trade` → market | always (with research) |
| `research_module.dart:397` | `architects` walk ahead | always |
| `diplomacy_module.dart:41-42` | `diplomacy` basic/full/smart | stays (set by the level table) |
| `diplomacy_module.dart:277` | `smart` and `aggressiveness > 0.5` | stays (aggressiveness now from `ambition`) |
| `diplomacy_module.dart:333,354,369,726` | `holdLead`, `lastFoe`, `pressOn`, `truce` | `ambition ≥ 0.8` |
| `diplomacy_module.dart:605,739,748` | `allyFirst`, `allies` | `coordination == full` |
| `ai_profile.dart` `dealPolicy`, `diplomacyMemory` | by `diplomacy` | stays |
| `AiExperiment.on(...)` | off-switches for tournaments | stay, so each part can still be measured; the dial decides who has it |
| `AiExperiment.trial(...)` | parts on trial under fog | untouched (owned by other work) |
| `flutter_app/.../diplomacy_forecast.dart:47` | `profile.doctrines` | `profile.style != StyleMode.neutral` (or a `doctrines` getter kept on `AiProfile`) |

`AiPlan.advanced` and `AiPlan.doctrines` go; modules read `plan.ambition` and `plan.coordination`
through named getters on `AiPlan` (for example `plan.strategicArmy`, `plan.landGrab`,
`plan.gathersWaves`, `plan.allFronts`), so a module reads what it does, not which level it is.
`AiProfile.advanced` and `AiProfile.doctrines` go; `next` stays for the tournament-only level.

## What the network relies on (must stay unchanged)

`lib/src/agents/neural/` is not touched. It uses:

* `NeuralAgent` builds `RuleBasedAgent(profile: p)` and sets `inner.knobs` and `inner.dialOffset`
  every turn, reads `inner.memory` and `inner.lastPhase`. With a style other than `neutral` the agent
  adds `dialOffset` to the doctrine's dials; with `neutral` it plays `knobs` as given (today:
  `doctrines` on / off).
* `StrategyKnobs`: 14 dials, their order (`fromList`, `toList`, `count`) and what each derives.
* `Observation.encode(state, me, AiMemory, AiPhase?)`: reads `mem.threatLevel` and the order of
  `AiPhase`. `threatLevel` stays the true level (the delays is kept separately).
* `episode.dart`: `AiDifficulty.veryEasy/easy/medium/hard.profile`, `AiProfile.copyWith(handicap:,
  noise:, fixedDoctrine:)`, `AiHandicap(resourceFactor:, visionBonus:, extraSettlers:, resourceFloor:)`,
  `AiHandicap.none`, `isNone`, `applyAtStart`.
* `game_env.dart`: `AiProfile.balanced.copyWith(researches:, diplomacy: DiplomacyLevel.smart,
  neural: true)`, `AiDifficulty.easy`, `opponent.profile`, `externalKnobs`.
* `turn_orchestrator.dart`: `profile.neural` picks the `NeuralAgent`.

So `copyWith` keeps these parameter names, `AiProfile.balanced` keeps `style: neutral`, and
`AiDifficulty.hard.profile` keeps `neural: true` and no handicap.

Effect on the network (behaviour, not interface): Hard's brain stays the same, so the Adaptive AI
plays on the same base. The training opponents built from `AiDifficulty.medium` (`Opponent.medium`,
`mediumRich`, `erratic`, `turtle`, `rusher`) change with the new Medium; the built-in weights are kept
and the Adaptive AI is measured again in the ladder.

## Tests

* `difficulty_ladder_test`: rewritten around the dial table (order, names, `of()` round trip,
  `allowsPlaystyle`, Hard = old `hardRules` dials, Very hard = Hard + head start, the Adaptive AI = Hard + network).
* `medium_next_test`: the comparisons "Very hard does X, Medium does not" become "with dial value
  ≥ band it does X, below it does not", and the "always" parts are checked for Easy too.
* New `ai_dials_test`: `held()` (delay 0 answers at once, 2 answers in the third round, a broken
  signal starts again); a city under attack is defended after at most one round on every level; the threat level stays true while the posture lags; each `ambition` band and
  each `coordination` step switches exactly its parts; each `tactics` step switches exactly its parts (basic: nearest target, no evade; standard: focused fire; full: evade and turn order); `style: fixed` keeps its doctrine past round
  10, `adaptive` changes it; `neutral` leaves `knobs` as set from outside.
* `ai_test`, `game_setup_test`, `doctrine_test`, `neural_test`, `diplomacy_*` and the app's level
  tests stay green (adjusted only where they assert old flag names).

## Measuring (phase 3)

Tool: `tool/tournament.dart` gets `--shard i/n` (plays every n-th game from i) and `--jsonl file`
(one line per game: seed, levels, slots, winner, rounds, fog), so games can be spread over helpers
and summed.

Pairs, two players, fog of war on (main weight), slots swapped each game, `medium` distance,
deep diplomacy off, 250 rounds, a game without a winner scored by `standing()` at the end (≥ 0.2 one
way counts as a win, else a draw at ½):

1. Very easy – Easy, Easy – Medium, Medium – Hard, Hard – Very hard, Hard – Adaptive AI
   (Hard – Very hard is measured on its own: Very hard must be clearly better, same 70–80 % target)
2. Medium – Hard is also checked: Medium (with its head start) must not beat Hard.
3. Control: a smaller run without fog (≈ 20 % of the games) to see the ladder holds there too.

Target: each level wins 70–80 % against the one below.

Plan: a pyramid. Each pair first 100 games, then 300, then up to 1000. After each stage the win rate
p and its standard error SE = √(p(1−p)/n) are computed against the 75 % mark; a pair stops early when
|p − 0.75| > 2.5·SE (clearly outside: tune the dial, then measure again), or when it sits inside
70–80 % with |p − 0.75| < 2.5·SE at 1000 games. Up to 4 helper sessions run the shards (pure
computing, results pushed as `.jsonl` to their own branches), then are archived.

If Very hard is not clearly ahead of Hard, candidates for Very hard are tried, each measured
against Hard and taken over only when the measurement shows it is better (a bigger army alone was
not better on the current rules in earlier measurements, so nothing is assumed):
ambition above 1 (1.2: attack eagerness 0.66, settling 1.06), a larger head start (resources ×3),
then two settlers instead of one.

Tuning order when a step is off: first `ambition` of the lower level (continuous), then
`reactionChance`, then the head start (`reactionDefence` stays at most 1); `coordination` steps are coarse and only moved if the others do
not reach.

## First screening (phase 3, 13 Dec 2026)

Two players, fog of war, seats swapped every game, `medium` distance, 250 rounds, 100 games per
pair (seeds 1000–1099). A game without a winner counts by `standing()` at the end (≥ 0.2 a win,
≤ −0.2 a loss, else half). The share is the upper level's, ± one standard error.

| Pair (upper vs lower) | upper wins | decided games | mean rounds | target 70–80 % |
|---|---|---|---|---|
| Easy vs Very easy | 60.0 % ± 4.9 | 2 / 100 | 250 | too close |
| Medium vs Easy | 87.0 % ± 3.4 | 15 / 100 | 244 | too far apart |
| Hard vs Medium | 66.5 % ± 4.7 | 16 / 100 | 242 | slightly close; Medium does not beat Hard |
| Very hard vs Hard | 70.5 % ± 4.6 | 44 / 100 | 197 | on target |
| Adaptive AI vs Hard | 60.5 % ± 4.9 | 26 / 100 | 227 | the network adds a little |

Next: Easy a bit stronger (ambition 0.5 or `reactionChance` 1), measured against Very easy and
against Medium before it is taken over.
