# Computer player levels: one brain, a few switches

There is **one** rule AI. The levels differ only by the switches in
`packages/game_ai/lib/src/dials/ai_levels.dart`: one row per level, one column per switch. Nothing else
holds a level value, and the modules read the switches, never a level. `AiProfile` (`ai_profile.dart`) defines the
fields.

No switch gives the AI knowledge of the map or income it would not have (the head start is the one open exception), and
none makes it do something stupid on purpose.

## The table

In the order of the columns in `ai_levels.dart`.

| Switch (`AiProfile` field) | Very easy | Easy | Medium | Hard | Very hard |
|---|---|---|---|---|---|
| `reactionDefence` (rounds) | 1 | 1 | 0 | 0 | 0 |
| `reactionChance` (rounds) | 3 | 2 | 1 | 0 | 0 |
| `ambition` | 0.2 | 0.4 | 0.6 | 1.0 | 1.0 |
| `coordination` | `loose` | `waves` | `gathered` | `full` | `full` |
| `tactics` | `basic` | `basic` | `standard` | `full` | `full` |
| `researches` | no | yes | yes | yes | yes |
| `style` | `fixed` | `fixed` | `fixed` | `adaptive` | `adaptive` |
| `diplomacy` | `basic` | `full` | `smart` | `smart` | `smart` |
| `arsenal` | `none` | `none` | `basic` | `advanced` | `advanced` |
| `coalitions` | no | no | no | yes | yes |
| `handicap` | none | none | head start | none | head start + sight |

The names differ between the code and the menu, because saves and settings store the enum names:

| Menu | `AiDifficulty` | Row in `AiLevels` |
|---|---|---|
| Very easy | `veryEasy` | `veryEasy` |
| Easy | `easy` | `easy` |
| Medium | `medium` | `medium` |
| Hard | `hardRules` | `hard` |
| Very hard | `mediumEnhanced` | `veryHard` |
| Adaptive AI | `hard` | `adaptive`: `hard` with `neural` |
| (not offered) | `mediumNext` | `hardNext`: `hard` with `next` |

## The switches

### `reactionDefence` and `reactionChance`

Rounds a signal has to hold before the AI answers it (`AiMemory.held`).

- `reactionDefence` (0 or 1): defending its own cities against enemies at their door.
- `reactionChance` (0 to 3): seizing a chance (attack, counter-strike, field war) and arming because a neighbour grows
  dangerous.

Only the plan is delayed. What units do on their own (hitting an intruder, pulling back when hurt) is not, and the threat
level itself stays the true one.

### `ambition`

How much it wants. It works in two ways.

Continuously: attack eagerness is `0.3 + 0.3 x ambition` (`aggressivenessFor`), the pace of settling `0.7 + 0.3 x
ambition`.

In two packages that come on whole:

| Package | From | Levels | What comes with it |
|---|---|---|---|
| `strategicArmy` | 0.5 | Medium and up | wealth turned into soldiers (army cap doubled, up to 10 recruits a round, twice the barracks), architects for towers, towers at every city, upgrades by payback (below it: surplus, up to level 3) |
| `playsToWin` | 0.8 | Hard and up | see below |

`playsToWin`:

- **Growth:** settles past ten cities, two settlers at a time when very rich.
- **Towers and walls:** more of them (at the library, at rich works, when rich, at threatened cities).
- **Army:** keeps up with the largest rival army, turns a hoard of food into extra soldiers, and when rich trains the strongest units instead of the cheapest for their strength.
- **Harvest:** its farmers, lumberjacks and miners no longer go out for a resource of which the buildings already bring 100 times what one of them could harvest in a turn. A worker that stays may be put to building instead; at round 500 such a player had about 6 % fewer farms, mines and lumber camps (32 games, within the noise).
- **War aims:** no peace while winning or against the last rival, keeps a truce to build up.
- **War when it sees its chance:** after a long peace or when a city of a rival lies open; it attacks a city without a
  covering tower however long the breach takes.
- **Idle army** (`idle_army.dart`): prefers enemies the army can walk to; shut off from a war by a third country, it asks
  that country for a right of passage or offers the enemy peace; with most of the army out of reach of any enemy, it
  declares war on a clearly weaker neighbour and trains no more soldiers than its neighbours justify.

### `coordination`

How well the army acts together.

| What | `loose` | `waves` | `gathered` | `full` |
|---|---|---|---|---|
| smallest attack wave (fighters, `waveSize`) | 3 | 6 | 6 | 6 |
| one city as the goal of the whole army (campaign) | | | yes | yes |
| waits at the edge of tower reach before the assault (staging) | | | yes | yes |
| siege towers | | | yes | yes |
| splits the army into defenders and attackers | | | yes | yes |
| one group per attacking enemy group | | | | yes |
| field war, counter-strike at a hovering army | | | | yes |
| bigger siege crews and a siege army sized to breach every tower | | | | yes |
| air power when rich | | | | yes |
| joins its allies' wars, agrees targets with them | | | | yes |

### `tactics`

How finely the units fight. No step walks into a mistake.

| What | `basic` | `standard` | `full` |
|---|---|---|---|
| pulls back badly hurt units, hits intruders in reach, takes a tower in breach | yes | yes | yes |
| does not walk a single unit into the reach of a stronger group | yes | yes | yes |
| focused fire: kills first, then the most dangerous target | | yes | yes |
| hits an enemy beside the unit (2 tiles), also far from its own buildings [^1] | yes | yes | yes |
| free hits on any enemy in reach | | yes | yes |
| closes in so that it strikes first next round | | yes | yes |
| evades a stronger group, hits and steps back | | | yes |
| reckons who moves before its next turn | | | yes |

[^1]: On `basic` it takes a step for it only outside the reach of enemy towers, and not off a city. A badly hurt unit goes
home instead. With fog of war, on every level, a lookout strikes from its post
without leaving it, however badly hurt, and a scout walks on.

### `researches`

Whether it builds a library and universities, researches technologies, trains the units they unlock and trades idle
stock at the market.

### `style`

Where the strategy dials (`StrategyKnobs`) come from, see [the styles](ai/levels-and-styles.md).

- `fixed`: one doctrine. It may still change until round 30, then it is kept all game.
- `adaptive`: chosen anew from the situation every 10 rounds.
- `neutral`: no doctrine, the dials are set from outside (tests, the network's training). No level uses it.

A style the player picks holds for the whole game. Every level of the rule AI takes one; the Adaptive AI does not.

### `diplomacy`

| | `basic` | `full` | `smart` |
|---|---|---|---|
| war and peace | yes | yes | yes |
| pacts and alliances, distrust of traitors | | yes | yes |
| remembers | nothing | conquests and betrayal | everything, also reputation |
| deals (`DealPolicy`) | none | takes payments and tribute | takes and offers all |
| picks partners by strength, may betray an ally when that wins | | | yes |

### `arsenal`

How well it uses the content of the [arsenal concept](concept/arsenal/ConceptArsenal.md). The units, technologies and
buildings exist for everybody.

| What | `none` | `basic` | `advanced` |
|---|---|---|---|
| weight of the [counter table](ai/counter-picker.md) in choosing units and comparing armies | 0 | 0.5 | 1.0 |
| trains the newer ships and the attack helicopter | | yes | yes |
| answers what it sees: detectors against stealth, air defence against aircraft and drones | | yes | yes |
| uses missiles | | yes | yes |
| protects its research against hacks | | yes | yes |
| treats the leader of the research race as a threat | | yes | yes |
| upgrades old units | | | yes |
| [covert moves](ai/covert-module.md), spies, partisans | | | yes |
| hacks the research of rivals | | | yes |
| gas, carriers | | | yes |
| missile submarines; nuclear weapons, only to retaliate | | | yes |

### `coalitions`

Whether it stands with others against a player who pulls ahead: it offers an alliance to the others who trail that
player, gives the leader no agreement and, with an ally, goes to war against it
([decision](decisions/2026-12-23-coalition-against-the-leader.md)). It needs `diplomacy` `full` or `smart`: a `basic`
level makes no alliances.

### `handicap`

A head start (`AiHandicap`), for Medium and Very hard only.

| | Start resources | Extra settlers | Extra sight |
|---|---|---|---|
| `headStart` (Medium) | x 2 | 1 | none |
| `headStartWithSight` (Very hard) | x 2 | 1 | 1 tile |

### `neural` and `next`

Not columns of the table; they are set on a copy of the `hard` row.

- `neural`: a trained network makes the big decisions (doctrine, target, research, unit mix, diplomacy) and the rule AI
  carries them out. The Adaptive AI.
- `next`: parts still on trial, for comparison in tournaments. At present only a higher ceiling on cities. Not offered
  to the player.

## Not level switches

- `aggressiveness` follows from `ambition`; `caution` is 0.6 on every level (`AiLevels.caution`).
- `noise` and `fixedDoctrine` on `AiProfile` are for test opponents and the player's style choice.
- `AiExperiment` switches single parts of the logic off in tournaments, to measure them. In play all are on.
- Units of one kind on one tile march as one (`stackMarch`): what the first of a stack decided to do with its order
  (go there, or stay) the others do without deciding again; a strike, or a weak unit, is decided one by one.

## Changing a level

Edit its row in `ai_levels.dart`, or the package thresholds below the table. `difficulty_ladder_test`, `ai_dials_test`
and `coalition_test` state what each level has, so they change with it. A change in how a level plays shows in the
`determinism` check.

The network (`packages/game_ai/lib/src/agents/network/`, `packages/game_ai/lib/src/learning/`) relies on the parameter names of `AiProfile.copyWith`, on `AiProfile.balanced`
keeping `style: neutral`, on the Adaptive AI having `neural` and no handicap, and on the order of `StrategyKnobs`.

## Measured

Gaps between the levels: [levels and styles](ai/levels-and-styles.md). The first screening (13 Dec 2026, before the
arsenal and the coalition; two players, fog of war, seats swapped, 250 rounds, 100 games per pair; the share is the upper
level's, a game without a winner scored by standing):

| Pair | Upper wins | Decided games | Mean rounds | Target 70-80 % |
|---|---|---|---|---|
| Easy vs Very easy | 60.0 % +/- 4.9 | 2 / 100 | 250 | too close |
| Medium vs Easy | 87.0 % +/- 3.4 | 15 / 100 | 244 | too far apart |
| Hard vs Medium | 66.5 % +/- 4.7 | 16 / 100 | 242 | slightly close; Medium does not beat Hard |
| Very hard vs Hard | 70.5 % +/- 4.6 | 44 / 100 | 197 | on target |
| Adaptive AI vs Hard | 60.5 % +/- 4.9 | 26 / 100 | 227 | the network adds a little |
