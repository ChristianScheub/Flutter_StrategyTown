# Research eras: six eras, era costs and durations, catch-up, technology trade

The technologies are spread over six eras (three in the first design, five later, six since the arsenal concept). The 59 technologies of the first five eras are
what the measurements below were made with (stage 1 of the arsenal concept added four to them: `pike_formations` in era II, `machine_guns` in IV, `anti_tank_weapons` and `rotorcraft` in V; stage 2 added `submarines` in IV and `sonar` in V; stage 12 added `heavy_armour`, `rocket_artillery`, `naval_aviation` and `amphibious_warfare` in V; stage 13 adds `jet_engines` and `strategic_bombing` in V, so the current table is derived as 12 / 15 / 11 / 13 / 20 and the thresholds that open eras II to VI are 9, 10, 8, 11 and 12); the sixth era is described in "The sixth era" after them. What an era
costs and how long it takes, what a player who is behind gets (catch-up, a
bonus in defence) and how technologies change hands in deals is defined in one
place: `packages/game_core/lib/src/rules/era_rules.dart` (`EraRules`, the
numbers) and `rules/tech_trade_rules.dart` (`TechTradeRules`, the rules of a
technology deal). There is no option and no classic mode: everything applies to
all players and all computer players. This change is game logic only; the
screens follow later. Old saves are not migrated (see "Saves").

## The eras

| Era | Name | Technologies | Key technology | Cost factor | Time band (rounds) |
| --- | --- | --- | --- | --- | --- |
| I | Antiquity | 12 | `bronze_weapons` | 1 | 3 - 6 |
| II | Middle Ages | 15 | `ironworking` | 3 | 6 - 9 |
| III | Gunpowder Age | 11 | `engineering` | 20 | 8 - 12 |
| IV | Industrialisation | 13 | `electricity` | 200 | 10 - 14 |
| V | Modern | 20 | `radar` | 150 | 12 - 16 |
| VI | Digital Age | the Digital Age technologies (ten in stage 3, 41 at the end of the arsenal concept) | none: there is no era after it | 1500 | 14 - 18 |

(The sixth era is the row `EraInfo(6, 'VI', 'Digital Age', costFactor: 1500, tradeFactor: 75, minTurns: 14, maxTurns: 18)` of `EraRules.eras`; the constant that
reserved its factor, `plannedCostFactorVI`, is gone. A Stone Age before era I is not built. The era of a technology is just its
`era` field and everything that depends on it is read from the table `EraRules.eras`, so an era is one more row and its
technologies. Era VI opens like every other era: 60 % of the technologies of era V and its key technology, `radar`. It has no key
technology of its own, because no era follows it.)

- **Assignment.** Every technology keeps its effect and its prerequisites; only
  `era` changed (12 / 14 / 11 / 11 / 11). No technology needs one of a later era
  (test). The era keys moved: `TechTree.eraKeys` is `EraRules.keyTechs`.
- **Opening.** As before: the next era opens at 60% of the technologies of the
  current one plus its key technology (`TechTree.eraProgress`,
  `ResearchRules.eraUnlocked`), now four times instead of twice. With 14 technologies in era II the
  gate to era III is 9 of them (ceil of 60%) plus `ironworking`.
- **The era of a player** is the highest era that is open to it:
  `EraRules.eraOf(state, playerId)` (cached per set of researched technologies).
  The score, the era gap in defence, trade, the events and the computer players
  all use this one function.
- **Cost.** `Technology.cost` = the base cost of the tree times the factor of
  its era (`EraRules.costOf`; the base values are `baseCost`). Amounts stop at the
  store limit (999,999,999, `EraRules.scaledAmount`); the biggest cost of the tree
  is 127,500 for all three resources together (era V).
- **Duration.** `Technology.turns` = the old time of the technology placed
  linearly in the time band of its era (the shortest of the era becomes the
  lower end of the band, the longest the upper one, rounded to a whole round;
  order kept). Writing's "one round faster for everything, never below 2"
  (`researchTurnsSaved`) and the great library / neighbourhood savings work as
  before (`ResearchRules.turnsFor`).
- Only the technologies of `TechTree.standard` are scaled; a tree of your own
  (scenarios, tests) keeps the literal values.

| Era | mean base cost per technology (all resources) | mean cost now | mean time (rounds) | sum of all times |
| --- | --- | --- | --- | --- |
| I | 120 | 120 | 4.8 | 58 |
| II | 302 | 906 | 7.6 | 107 |
| III | 329 | 6,580 | 10.1 | 111 |
| IV | 574 | 114,727 | 12.7 | 140 |
| V | 723 | 108,409 | 14.3 | 157 |

### The sixth era

The Digital Age is the row `EraInfo(6, 'VI', 'Digital Age', costFactor: 1500, tradeFactor: 75, minTurns: 14, maxTurns: 18)` (stage 3 of the arsenal concept,
`docs/concept/arsenal/ConceptArsenal.md`, 6.2.4). It opens like every other era, with 60 % of the technologies of era V and `radar`, and
has no key technology of its own. Its cost factor is ten times that of era V and its band is two rounds above era V's. The technologies of the
era are in `models/research/techs_digital_age.dart` and arrive stage by stage (ten in stage 3, 41 at the end of the concept); they are appended at the end of
`TechTree.standard`, so `EraPresets.techsFor` picks the technologies of the older eras in the order it always did. Nothing about the five older eras
changes: their technologies keep their costs and times (`era_rules_test` derives every count and threshold from the tables).

**The ten of stage 3** (branch, requirements, effect; the effects use fields that exist, no technology is a placeholder):

| Technology | Branch | Requires | Effect |
| --- | --- | --- | --- |
| `computers` | science | `radar` | every research one round shorter (at least 2) |
| `networks` | science | `computers` | the Internet: one more round shorter |
| `artificial_intelligence` | science | `networks` | +10 % output of farms, lumber camps and mines |
| `automation` | economy | `computers` | units trained in barracks cost 10 % less |
| `precision_agriculture` | economy | `automation`, `crop_rotation` | +10 % food |
| `smart_grid` | economy | `automation`, `electricity` | +10 % wood and minerals |
| `smart_logistics` | economy | `automation`, `modern_logistics` | units eat 10 % less |
| `additive_manufacturing` | economy | `automation`, `deep_mining` | upgrades cost 10 % less |
| `vertical_farming` | economy | `precision_agriculture` | mills give 10 % more food |
| `robotics` | land | `automation` | every armed land unit +10 % health |

Times and costs: the base times are 11 to 14 rounds, placed in the band 14 to 18 (`automation` takes 14 rounds before any saving, the shortest, `artificial_intelligence` 18, the longest), and a
technology of a later stage keeps its base time inside 11 to 14 so that none of these moves. The base costs are 10 to 17 per resource, about a nineteenth of those of era V (about
280 / 240 / 220) and a twentieth of the first design of the concept (about 270); with the factor ten times higher a technology of the era costs **about half** of a technology of era V:
about 21 000 wood, 18 000 stone and 16 500 iron for a plain one at the factor 1500, against about 41 000, 35 000 and 32 000 in era V at 150. The AIs can afford them: in ten seeded three-player games started with `--start-era 5` (Hard, Medium, Easy;
`tool/ai_duel.dart`, which prints when a player enters an era, every technology of the last era it completes and what each costs in rounds of its income) the first player opens
era VI between rounds 76 and 110, and **17 of 20** Hard and Medium players complete three technologies of the era within 60 rounds of reaching it; a plain technology costs
2 to 5 rounds of the income of the scarcest resource, iron (`docs/concept/arsenal/analysis/era-six-pace-stage-3.md`, decisions D-45 and D-46 of the concept). At a base cost ten times as high (28 / 24 / 22, which was already a tenth of the first design) it was 7 of 20.

**Trade.** A technology is worth its time times the *trade factor* of its era times 20 (see "Price" below). For eras I to V the trade factor is the cost factor; era VI has `tradeFactor: 75`, one twentieth of
its 1500, because its base costs were cut by that much after the first design: at 1500 a technology was worth 8 times the price of its research (450 000 for `computers`, which costs 55 500) and a computer
player offered 720 000 for it. At 75 the worth is 0.39 to 0.43 of the price, the band of eras IV and V (`era_rules_test`, "what a technology is worth in a trade").

The computer players rank the ten at the end of `ResearchModule.priority`: `computers` first (it opens the era), then the economy, then `networks` and `artificial_intelligence`, then
`robotics`; `research_priority_test` pins the order and that every technology of the tree is on the list or on a written list of those left to the default. The free level of an era
of the military mastery is given for the eras II to V only: era VI opens no level of the main range (`MasteryRules.giftEras`, `docs/military-mastery.md`). The neural network does not see the era or its technologies
(`agents/neural/legacy_techs.dart`: the 59 legacy technologies and the legacy era; `neural_new_techs_test`).

**The cyber branch of stage 4** (`CyberRules`, arsenal concept 6.2.5; the three technologies are in the same file, all in the science branch):

| Technology | Requires | Effect |
| --- | --- | --- |
| `cryptography` | `networks` | `hackResistance` 500: a hack on your research is half as strong, and you see who did it |
| `cyber_warfare` | `networks` | `enablesHack`: the command `Hack`, from a data centre |
| `firewalls` | `cryptography` | `hackResistance` 250 on top of cryptography |

`computers` also opens the **data centre** (a `CityBuilding` on a tile of an own city; `buildingRequiresTech`), the building a hack is made from. A hack (`Hack(playerId, target)`) stores one value,
`PlayerResearch.hackedUntil` of the target (ten rounds from now), and next to it the author, `PlayerResearch.hackedBy` (written to the save only when set); while it runs the target's universities skip some of their research ticks: **300 per mille** without resistance (3 ticks of 10), **150** with
`cryptography` (1 or 2 of 10), **75** with `cryptography` and `firewalls`. The skipped ticks are spread by an integer pattern (`CyberRules.skipsTick`), no random number is drawn, and the drag never exceeds 300.
Only the research of technologies is slowed: a level of military mastery that a university works on ticks as before. The target must have `networks`, must not be the actor or an ally, and must not have been hacked in the
last 8 rounds (per target, so two hackers do not stack and one victim is not hacked by everybody at once); a hack that is still running is refreshed and nothing else. One hack costs **5 % of `cyber_warfare`** in each of its
resources (1 125 wood, 975 stone and 900 iron: base costs 15 / 13 / 12 times the factor 1500, of which a twentieth). Only a victim with `cryptography` is told who did it, **in every game, with or without deep diplomacy** (`CyberRules.culpritSeenBy`, while the hack
runs: a third player and a victim without `cryptography` are not told); the incident `cyberAttack` (-10, 30 rounds) is recorded in addition for such a victim, **with deep
diplomacy only**. The Cyber panel shows the running hack on a target and the research of that target to the player that made the hack only, and with fog of war it lists only
the rivals the player sees (`CyberRules.knownRivals`). A data centre that is destroyed stops new hacks and does not recall a running one.

**The computer players** (`CyberModule`, `ArsenalSkill`): the three stand after `robotics` in `ResearchModule.priority`; from Medium up (`guardsResearch`) `cryptography` and then `firewalls` jump the list while a rival that the AI sees has `cyber_warfare`; Hard and up (`hacks`) research `cyber_warfare` right after the economy of the era, build the data centre as one more project of their architect once it is done and, once a round at most, hack the enemy that leads in research (the most technologies, among those with research running; an enemy is a player at war, or one that hacked them and was named by their `cryptography`: 30 rounds; they look only at the players they know, which with fog of war are those in sight, and do not pay for a hack while their posture is `defensive`). Very easy and Easy never hack. The measurement of the window is `tool/cyber_window.dart` (`docs/concept/arsenal/analysis/cyber-window-stage-4.md`).

### The dam in era II

`hydraulics` (architects build dams on shore water tiles: land units cross,
boats do not; the dam is also a bridge) is an era II technology, so it is
available around rounds 60-80 instead of 90-110. As `shipbuilding` (its old
prerequisite) is era III, its prerequisites are now `masonry` and
`mathematics` (both era I; a dam needs no ships) and it moved from the naval to
the defence branch (naval 10 -> 9, defence 5 -> 6 technologies; the tech tree
screens only read the table). Cost and time follow the era: 480 / 600 / 180
instead of 1,600 / 2,000 / 600 and 9 rounds instead of 12; the other era II
technologies keep their cost and time (only `fortification` is one round
shorter, as the longest of the band is now `hydraulics`). Computer players
have no dam logic and no priority for hydraulics: they research it as one of
the technologies without a priority, so they get it earlier as a side effect.

### Calibration of the cost factors

The factors 1 / 3 / 20 / 200 / 150 follow a measurement of when the eras open
(single-player economy tool, 4 seeds, and 2-player computer games, 700 rounds;
median round in which the era opens, before = factors 1 / 3 / 10 / 120 / 150,
measured with the dam in era II). The aim: later eras last longer, the gates
near the model of a "gemaechlich" human (II 42, III 79, IV 165, V 274;
computer players earlier).

| Source | II | III | IV | V | tree done | length of IV | length of V |
| --- | --- | --- | --- | --- | --- | --- | --- |
| single `f2` | 58 -> 58 | 97 -> 97 | 147 -> 152 | 270 -> 314 | 412 -> 467 | 122 -> 162 | 138 -> 154 |
| single medium | 36 -> 36 | 71 -> 71 | 125 -> 125 | 168 -> 181 | 235 -> 252 | 45 -> 57 | 67 -> 74 |
| single mediumEnhanced | 35 -> 35 | 68 -> 68 | 109 -> 109 | 142 -> 159 | 200 -> 214 | 34 -> 50 | 55 -> 52 |
| single hardRules | 47 -> 47 | 72 -> 72 | 126 -> 130 | 172 -> 195 | 226 -> 252 | 47 -> 69 | 54 -> 53 |
| 2 players medium | 56 -> 56 | 95 -> 95 | 167 -> 167 | 219 -> 230 | 295 -> 311 | 49 -> 60 | 82 -> 83 |
| 2 players mediumEnhanced | 51 -> 51 | 87 -> 87 | 159 -> 167 | 194 -> 221 | 253 -> 271 | 40 -> 58 | 57 -> 66 |
| 2 players hardRules | 51 -> 51 | 87 -> 87 | 154 -> 163 | 192 -> 202 | 254 -> 259 | 40 -> 60 | 69 -> 62 |

How often the order of the lengths still breaks (players, before -> after):

| Source | IV shorter than III | V shorter than IV |
| --- | --- | --- |
| single f2 | 0/4 -> 0/4 | 1/4 -> 3/4 |
| single medium | 3/4 -> 1/4 | 0/4 -> 0/4 |
| single mediumEnhanced | 4/4 -> 1/4 | 0/4 -> 2/4 |
| single hardRules | 3/4 -> 0/4 | 0/4 -> 3/4 |
| 2 players medium | 7/8 -> 5/8 | 0/8 -> 1/8 |
| 2 players mediumEnhanced | 7/8 -> 4/8 | 1/8 -> 3/8 |
| 2 players hardRules | 6/8 -> 4/8 | 0/8 -> 2/8 |

Era II and III open in the same rounds before and after (the factors 1 and 3 do not matter to the computer players, who are limited by research time and universities). With the dam in era II (14 technologies there, 11 in III) era III is long (50 to 80 rounds), so era IV is still shorter than III in many 2-player games; the new factors lower the number (before -> after in the second table) but do not remove it, and era V is now sometimes shorter than IV (factor V stayed 150, it mostly moves the end of the tree). A strictly rising order needs a larger factor for IV and later gates (the measurement report names about 350). More detail: `STATUS.md`, "Research eras".

### What the eras do to the existing rules

| Where | Change |
| --- | --- |
| `ResearchModule` (computer players) | none needed: the priority list works with the new eras (era locks do the ordering), `_affordable` waits for the money, and the number of universities is unchanged. Measured with the single-player economy tool (below): the key technologies come at about the same rounds as in the estimate. |
| `Doctrine` | "Sky and sea" at 40 technologies instead of 30 (`EraRules.skyAndSeaTechs`): the air opens with the last era now, about ten technologies later than with three eras. The number is derived (the technologies of eras I to III plus 3), so it moves with the early eras and not with the content that later stages add to them. |
| Score (`StatsService`) | 15 points per technology and 50 per era as before, so a player could earn up to 200 era points with five eras instead of 100, and 250 with the sixth. `StatsService.maxEra` is the top era of the tree (read from the tree, not typed). |
| Events | "Drought" and "flood" are full from round 60 or once the player has the means: that was "era 2" of three, where trade (market) and hydraulics (dam) were researched. Trade is in era III, so `EraRules.remediesEra = 3` stays (`EventRules.remediesOpen`, the forecast text); hydraulics (the dam) was moved to era II (see "The dam in era II"), so the flood remedy can be researched before the events turn full, and the drought remedy (the market) arrives with the events. "Find" (a technology of the best era researched, gaps allowed) works on the eras of the table; the materials of a find are still 150 / 100 / 50 times the era. |
| Neural network | untouched. It still sees the share of the 59 legacy technologies that are completed and the same observation; it was not retrained. Since the arsenal concept (stage 0) what it reads about research is frozen to those 59 technologies and the thresholds of the five eras (`agents/neural/legacy_techs.dart`), so technologies that are added later change none of its research inputs. Its score inputs are frozen only for the player's own total (`_frozenTotal`, 15 points per legacy technology and 50 per legacy era, D-43); the rivals' scores, the rank by score and the trends read the recorded history, which counts every technology of the tree, so in a game in which technologies outside the 59 are researched the own side reads slightly behind (15 points per such technology, 50 for era VI): an accepted limitation of the unretrained network (Q-05). |
| App | only the minimum: the two tech tree screens read the era names and the number of era tabs from `EraRules.eras` (no new screens or widgets). |

## Catch-up

- A technology that a rival you can **see** already has takes 30% less time (a
  share of the rounds, rounded, **minimum 2 rounds**; a technology that is
  shorter than 2 keeps its length). The cost does not change.
- A technology that an **ally** has takes 50% less (an alliance is the research
  agreement; no new dialog). The better of the two counts, they do not add up.
- Applied after the other savings in `ResearchRules.turnsFor`, so the running
  research is started with the shortened time (`ActiveResearch.turnsLeft`).
- **Seen** (`EraRules.visibleRivals`): without fog of war every other player
  who is still in the game. With fog of war only players whose research is
  shared with you (allies, partners of a running deal to share sight) and
  players one of whose units or buildings is in your sight right now
  (`Vision.of`). So the discount cannot give away what is not in sight.
- `EraRules.catchUpOf(state, player, techId)` says which of `none`, `rival`, `ally`
  applies, for the screens ("a rival knows it").

### Era gap in defence

A defender on the land of one of its own cities (the core of the city,
`CityArea.ownerAt`) gets **+1 defence point for each era its attacker is
ahead**, at most +3. A point is the usual 5% less damage, and the cap of 80%
holds (`CombatSystem.extraDefence` = garrison + era gap, used by
`rawDamage`). The fight preview (`CombatPreview` asks the game's own attack)
and the computer players' damage estimate (`Tactics.damage`) use the same
function, so the numbers match real fights (tests). Nothing for the one who
is ahead, nothing outside the own city area.

## Technology trade

A deal (deep diplomacy only; the classic mode has no deals) may carry one
technology: `DealTerms.techGive` (the proposer gives it) or `techGet` (the
other gives it). It changes hands at once when the offer is accepted, like a
payment, and the receiver can use it as if it had been researched (health
bonuses reach the units, `ResearchRules.grant`). JSON: `"tech": {"give": id}`
or `{"get": id}`, written only when there is one.

Valid (`TechTradeRules.problem`, `DealRules.check`, again at the answer;
`ActionError.techTradeInvalid` for the commands):

| Rule | Reason text |
| --- | --- |
| one technology per deal | a deal carries one technology only |
| it exists and can be researched | there is no such technology |
| the giver has it | the giver does not know X |
| the receiver lacks it and is not researching it | X is already known |
| the receiver has a library | no library to keep the technology in |
| its era is the receiver's era or an earlier one | era too high: X belongs to era IV, the receiver stands in era III |
| time window | time window not over yet (n more rounds) |
| resale | X was bought lately and cannot be sold on for n more rounds |

- **Windows** (`EraRules`): between two **computer players** one technology in
  `aiWindow` = 10 rounds for each of them, given or taken, counted with any
  other computer player (so computer players cannot trade among themselves all
  the time and block the human); with a **person** one technology in
  `humanWindow` = 3 rounds for the pair. Trades with a person do not use up the
  ten rounds of a computer player.
- **Resale**: a technology that came by a trade cannot be given on for
  `resaleBan` = 20 rounds. Mastery levels (not built yet) are not tradable.
- Records of transfers are kept in `Diplomacy.techTransfers` for 20 rounds
  (`TechTransfer`; written to the save only when there are any).
- **Price.** A technology is worth `duration x trade factor of its era x 20`
  value points (`EraRules.valueOf`; the points are units of resources like the
  payments of a deal; the trade factor is the cost factor of the era, except in
  era VI where it is 75 and not 1500, so that the worth stays about 0.35 to 0.95
  of the price of the research in every era): about 100 for era I, 460 era II,
  4,000 era III, 51,000 era IV, 43,000 era V and 24,000 era VI on average. The
  price is for the two to agree on in the other terms (a payment, a trade,
  shared sight); payments are capped by the rules as ever (10% of a store).

### Computer players (`deal_policy.dart`, `diplomacy_module.dart`)

- Easy and below do not trade technologies ("this computer player does not trade technologies").
  Medium and above weigh the term in the points of the deep-diplomacy answer:
  a technology they get counts its value points x 0.1 like a payment of that
  size (`Technology to them`), one they give counts `techSellFactor` = 1.5
  times as much (`Technology from them`). With the opinion of the asker and
  the other terms the sum must be above zero.
- The reasons of a no (`DiplomacyAnswer.why` / vetoes): the rule texts above,
  and `price too low: the technology is worth more to them` when the sum is
  not enough; the answer says how much more payment would turn it into a yes
  (`paymentUnits`).
- They offer too: from round 30 on, with a library, to a player it thinks well
  of (opinion >= 0) and can see, it **buys** the dearest technology it lacks
  that the other has and may take, at `techBuyPrice` = 1.6 times the value
  (above what a seller wants), paid from its fullest stores (at most half of a
  store and the rules' cap). At most one such offer per player in
  `techOfferEvery` = 24 rounds; a no is not repeated before that (the usual
  rule that an offer turned down is not made again soon), and between computer
  players the ten-round window limits it anyway.

## What the screens will need from the logic

See the end of the pull request description; in short: `EraRules.eras`,
`EraRules.eraOf`, `Technology.baseTurns/baseCost` vs `turns/cost`,
`ResearchRules.turnsFor(..., visibleRivals:)`, `EraRules.catchUpOf`,
`EraRules.visibleRivals`, `EraRules.gapDefence` / `CombatSystem.extraDefence`,
`TechTradeRules.problem` (reason text) and `EraRules.valueOf` (price),
`DiplomacyModule.prognosis` for the computer players' answers.

**Drone technologies (stage 6)**

| Technology | Branch | Requires | Unlocks |
| --- | --- | --- | --- |
| `drone_warfare` | Air | `networks`, `flight` | Recon drone and combat drone at airfields |
| `autonomous_vessels` | Naval | `robotics`, `networks` | Sea drone and unmanned submarine at harbours |
| `drone_swarms` | Air | `drone_warfare`, `artificial_intelligence` | Drone swarm at airfields |
| `laser_defence` | Defence | `computers`, `anti_air` | Laser defence in cities |

Laser defence reduces drone damage to its owner's units within three tiles. Missile interception uses the same range in stage 7. The five autonomous units cost one food in upkeep per round.

## Measurement

Tools: `tool/tournament.dart` (now also prints the average era per slot and
the technologies traded in deals), the single-player economy tool of the
economy work with the same human-like upgrade policies (not part of the
repository), `tool/play.dart` (`techs` lists era, time with catch-up, cost).
The tables are in `STATUS.md` ("Research eras").

## Saves

New fields are only written when they are not empty (`DealTerms` "tech",
`Diplomacy` "techTransfers"). The research state is the ids of the finished
technologies as ever, so an old save loads; but its eras, costs and times are
those of the new tree, and the running researches keep the rounds they were
started with. Old saves may be discarded.
