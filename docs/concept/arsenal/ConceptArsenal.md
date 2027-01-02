# Arsenal and research extension: counter units, stealth, cyber warfare, the Digital Age, a historic unit ladder and the research victory

> **ACCEPTED** for autonomous implementation (2026-12-21): this is a concept, not a specification. Stages 0, 1 and 3 are implemented; the status line at the end of section 16 says which stages have merged.

| | |
|---|---|
| **Status** | **Accepted** (2026-12-21). Accepted for autonomous implementation: the owner pre-approved the implementation on 2026-12-20/21; reviews: Haiku 1 and 2, Opus 1 to 6, one Fable pass (all incorporated) |
| **Created** | 2026-12-20 |
| **Last updated** | 2026-12-21 |
| **Implementation** | Approved for autonomous implementation by the owner (2026-12-20/21): stages 0 to 16 in the default numeric order (any order that respects the dependency graph of 12.7 is allowed, section 16), the implementing agent merges its own pull requests under the rules of section 16; the stages merged so far are named on the status line at the end of section 16 |
| **Scope** | Game rules in `packages/game_core` (units, research, combat, fog of war, borders, diplomacy incidents, commands, the end of the game), the rule-based computer players (`agents/rule_based/`), the 3D app (unit panel, tech tree, 3D models, the set-up options), a historic unit ladder so that the scenarios of the scenario engine have a plausible roster (no scenario file changes, D-24), the research victory AGI with its game option (D-29), the carrier hangar and the transport runway (D-30, D-31), the exoskeleton stride of the land units (D-34), strategic missiles (the missile submarine and the ICBM, D-32), the units taken from the owner's reference list (D-33) and the upgrade path of the older units to their successors (D-37). **Not** in scope: training or adapting the Adaptive AI or the neural network (section 3) |
| **Related** | [Territory and borders](../borders/ConceptBorder.md) (ConceptBorder D-23 is the crossing rule, its section 6.8 names stealth aircraft), [Scenario engine](../scenario_engine/ConceptScenarioEngine.md) (works in parallel, has priority, section 3), `docs/era-research.md`, `docs/tech-tree-proposal.md`, `docs/air-plan.md`, `docs/military-mastery.md`, `docs/ai/README.md` |

## Table of contents

1. [Summary](#1-summary)
2. [Background and motivation](#2-background-and-motivation)
3. [Goals, non-goals, constraints and principles](#3-goals-non-goals-constraints-and-principles)
4. [Requirements](#4-requirements)
5. [Glossary](#5-glossary)
6. [The concept](#6-the-concept)
7. [Visuals: mockups and screenshots](#7-visuals-mockups-and-screenshots)
8. [Where the content of this document lives](#8-where-the-content-of-this-document-lives)
9. [Design decisions](#9-design-decisions)
10. [Alternatives considered](#10-alternatives-considered)
11. [Software architecture](#11-software-architecture)
12. [UML and other diagrams](#12-uml-and-other-diagrams)
13. [Impact analysis](#13-impact-analysis)
14. [Risks and mitigations](#14-risks-and-mitigations)
15. [Open questions](#15-open-questions)
16. [Implementation plan](#16-implementation-plan)
17. [Test and validation plan](#17-test-and-validation-plan)
18. [Review log](#18-review-log)
19. [History](#19-history)
20. [References](#20-references)
21. [Appendix](#21-appendix)

## 1. Summary

### 1.1 In short

The game has five research eras, 59 technologies and 31 unit types, but almost no *unit-against-unit*
relations: damage depends on attack, defence, health and a factor per **domain** (land, water, air). There is no
reason to build a pikeman against cavalry or a destroyer against a submarine, nothing is hidden, the last era
(Modern, era V) ends with the radar, and the game can be won only by conquest. The unit list also has holes for the periods that the scenario engine starts games in:
no legionary or war elephant for antiquity, no gas, airship or motorised infantry for the First World War, no light or heavy tank, jet,
heavy bomber, V2 rocket or aircraft carrier for the Second, no landing helicopter for Vietnam, no main battle tank for the wars of the
2000s and no strategic missile for the modern powers (the gap list is in 6.10). This concept proposes one coherent extension. It is designed completely in this document.

1. **A counter system.** Every combat unit gets a `CombatRole`; one table (`CounterTable`) holds the factor of
   every role against every other role. The combat rules, the attack preview and the AI all read the same table.
   New counter units (pikeman, machine-gun team, anti-tank gun, tank destroyer, mobile flak, destroyer, attack helicopter) make the
   table matter. The table has 19 roles: the 18 of the first design and `gas` (6.2.8).
2. **Stealth.** A unit may be *concealed* (submarine, missile submarine, stealth aircraft, special forces, partisan). A concealed unit is not
   seen by the enemy, and because it is not seen it **may cross a closed border at peace without declaring war**
   (the exception ConceptBorder section 6.8 reserved). A detector (sonar, radar, adjacent units, counter-intelligence) can
   *detect* it; it is *exposed* for a short time when it attacks, hits a mine or bumps into another unit. Detecting an
   intruder costs it a diplomatic incident and an expulsion, never an automatic war.
3. **Era VI, the Digital Age, complete (D-25).** A sixth era of **41 technologies in all six research branches** (economy,
   science, land, air, naval, defence), larger than the other eras on purpose because it is the last one: the Internet,
   cryptography and cyber warfare (a hack that slows the research of an enemy), artificial intelligence, autonomous drones and
   boats and drone swarms, stealth technology, nuclear propulsion, cruise, ballistic and intercontinental missiles, missile defence and a laser,
   nuclear weapons, a main battle tank, a space programme and the two AGI technologies. The ideas of section 6.8 are decided (D-26): the committed ones
   (sabotage by special forces, spies, swarms, the space centre, a rogue-AI event, exoskeletons, the missile submarine) are part of the stages, the rest
   are "not built" with a reason each; there is no fallout. The **exoskeleton** (D-34) lets every land unit, from the settler and the farmer to the soldier, walk at least twice as far.
4. **The research victory (D-29).** The research path gets an end: **AGI** is two technologies at the end of era VI (`agi_1` and `agi_2`) that
   together cost **three times the whole chapter** (the sum of the 39 other technologies of era VI: `agi_1` costs 1 x that sum and `agi_2` 2 x, D-36), and completing the second ends the game: the player(s) who completed `agi_2` win; their allies do not (D-36); several players that complete it in the same round all win. It is the only new victory condition and it is **derived** in `GameState.isGameOver` like the conquest ending (ADR-011): no stored winner, no
   new command, no new building. The race is public (`ResearchRules.raceOf`), the library and the university stay the weak spot of the leader (a player who
   loses the library forgets every technology, the mastery levels stay), and the cyber hack, sabotage and missiles are the counters. The victory is a **game option** like fog of war
   (default on, switchable only in the free game, always on in every scenario; C-14), not a feature flag (D-17).
5. **A historic ladder and the aircraft ladders (D-24, D-28).** The roster grows by **51 unit types** in all (31 today + 51 = 82) and 22 technologies of the eras I to V
   open the units of their time: legionary, war elephant, catapult, galley and partisan for antiquity to the early modern age; motorised infantry, armoured
   car, howitzer, gas artillery and airship for the industrial wars; light tank, heavy tank, mechanized infantry, self-propelled gun, tank destroyer,
   marines, rocket launcher and the aircraft carrier for the world wars; the jet fighter, jet bomber, strike fighter, heavy bomber, anti-submarine helicopter
   and transport helicopter in the air, with the V2 rocket, the drone swarm and the main battle tank. Fighters and bombers climb three
   generations with a growing range (propeller, jet, stealth; 6.3). **Nothing is unlocked or locked per scenario**: every unit exists in every
   game, a scenario only chooses its start era and seeded research, and a unit that does not fit a scenario simply stays (6.10).
6. **Carriers, transports and strategic strikes (D-30, D-31, D-32).** A carrier supports **5 aircraft by default** and more with the navy mastery (the
   hangar, D-30). A transport helicopter carries 2 and sets troops down anywhere; a transport plane carries 4 but needs a runway, that is an airfield
   (D-31). The **missile submarine** strikes from hiding with its own attack and the **ICBM** strikes a rival 20 to 44 tiles away from a silo (D-32, proposed);
   missile *units* still never move or board.
7. **Computer players that use all of it** without a new kind of AI: one capability-driven `CounterPicker`, one
   concealment filter that the computer players share with the UI (the perception, no filter of their own), one difficulty
   dial (`AiProfile.arsenal`, added in stage 0), three small modules (`CovertModule`, `CyberModule`, `StrikeModule`) and, from stage 16, the `UnitUpgradeModule`
   in the existing turn pipeline and an eye on the research race. No training, no new neural inputs, no new `StrategyKnobs` (section 3, C-04, C-05).
8. **An upgrade path for the older units (D-37, decided by the owner on 2026-12-21).** Every older unit of eight chains gets a **successor**
   (legionary, musketeer, motorised infantry, mechanised infantry; catapult, cannon, howitzer, self-propelled gun; galley, warship, galleon (shown as "Battleship");
   propeller fighter, jet fighter, stealth fighter; propeller bomber, jet bomber, stealth bomber; tank, heavy tank, main battle tank; rider, dragoon; armoured car, light tank).
   A unit is upgraded at an own building that trains the successor, **for half of the price difference** of the two types; it keeps its rank and its
   share of health, and the training list hides a type once its successor can be trained (6.2.12). The unit types are **not** merged (A-37): `UnitSpecs` stays
   a constant table with one new field, `successor`, and the upgrade is one new command, `UpgradeUnit`, with nothing new stored.
9. **A staged plan** (stages 0 to 16, section 16) with **one pre-approval for the whole concept** (section 16), in which every stage ships on its own after the
   stages it depends on, and goes straight into the central game: no feature flags, no on/off switches, no compatibility
   layer for old saves (there are none, D-17). A stage brings its computer-player minimum in the same stage; stage 0 is a pure
   refactoring (it also adds the difficulty dial, D-27) that the determinism check must leave identical.

In numbers (proposal; the counts per stage are in Appendix E): **82 unit types** (31 today + 51 new), **122 technologies**
(59 + 63: 22 in the eras I to V and 41 in era VI, two of them the AGI; the eras end at 14, 16, 12, 18, 21 and 41; the thresholds that open the eras II to VI are 9, 10, 8, 11 and 13),
**19 combat roles**, **6 new building types** (data centre, laser defence, missile silo, missile defence, Manhattan Project, space centre) and **17 stages** (0 to 16; stage 16 adds no unit type and no technology).

The design's centre is two small rule objects, `CounterTable` and `StealthRules`, and a capability model on
`UnitSpec` (`role`, `stealth`, `detects`, `expendable`, `splash`, `hangar`, `runway`, `amphibious`) so that adding a unit stays what the code
already promises ("one `UnitType`, one `UnitSpecs` entry, its research, where it is trained"). Everything else
(tech rows, buildings, AI wishes, 3D models) hangs on that.

### 1.2 In plain words

Today a soldier is a soldier: a stronger one beats a weaker one. After this change a pikeman holds off a cavalry
charge, a machine gun chops infantry down but loses to a tank, an anti-tank gun kills tanks but dies to infantry,
a destroyer hunts submarines, and a submarine hunts everything else that floats. Submarines and stealth jets can
slip through a neutral country's land unseen. If the neighbour has a sonar ship or a radar, it sees you, the
neighbour's opinion of you drops and you are shown the door, but nobody is at war unless somebody chooses so.
In the last era you can hack an enemy's laboratories, send drone swarms, launch missiles that the enemy may shoot
down (from a silo, or from a submarine that nobody sees), and use the bomb, which every other player will hold against you. With the exoskeleton every land unit, from the settler to the soldier, walks twice as far.

At the very end of research stands the AGI: two long and very expensive technologies that together cost three times the whole chapter (the 39 ordinary technologies of the last era).
Whoever finishes the second one wins the game; even a close ally gets no share (and if several players finish it in the same round, all of them win). The race is in the open, so the others can see who is ahead, and they can stop
it only the hard way: by taking or burning the leader's library or university, by hacking the research, or by turning the world against the leader.
Whoever does not want this ending switches it off when setting up a free game; every scenario plays with it on.

The roster also reaches back into history, so that a game that starts in an old time zone has the right toys. A game that
starts in Rome's time can field legionaries, war elephants and catapults against archers and pikemen; one that starts in
1914 gets motorised infantry, armoured cars, poison gas and airships; one in 1942 light and heavy tanks, rocket launchers, jet fighters and bombers,
V2 rockets, marines and aircraft carriers (five aircraft each, more with the navy mastery); one in the Vietnam years transport helicopters (two soldiers, landing
anywhere) and partisans; and the wars of the
2000s a modern main battle tank beside drones and stealth bombers. Nothing is switched on or off for a scenario: all of these units
exist in every game, and a unit that does not fit a scenario simply stays unused there.

Old armies no longer turn into dead weight: every unit of the eight chains has a successor (a legionary becomes a musketeer, then motorised infantry, then mechanised infantry; a rider
becomes a dragoon; a propeller fighter a jet fighter and a stealth fighter). At one of your own bases that trains the successor you pay half of the price difference, the unit keeps its
experience and the same share of its health, and it rests for the round. Once you can train the newer type the older one disappears from the training list, so the list stays short. The
types stay separate units with their own numbers; nothing changes by itself with the era.

## 2. Background and motivation

### 2.1 Current state

All facts were checked in the repository at `origin/main` (commit `ca573ce`) on 2026-12-20 by reading the code; nothing was
measured for this concept. Line numbers and counts of the code are those of that commit and will drift; each stage re-reads the place it touches. Paths are under `packages/game_core/lib/src/` unless noted.

| Piece | Where | What it does today |
|---|---|---|
| Unit types | `models/units/unit.dart`, `unit_spec.dart`, `unit_factory.dart` | `enum UnitType` has 31 values, each with one row in the constant list `UnitSpecs._byIndex`, **indexed by `UnitType.index`**: a new type is appended at the end of both. `UnitSpec` carries name, `foodCost` and `upkeep`, `domain` (land, water, air), `capacity`, `attack`, `defense`, `health`, `range`, `strongAgainst` (a map from `UnitDomain` to a factor), `hitsAir`, `vision`, `fuel`, `dropRange` and others. The class comment states the recipe: "To add a unit: add a `UnitType`, one entry in `UnitSpecs`, its research and where it is trained." Types are saved **by name** (`Unit.toJson`, `UnitFactory.fromJson`); an unknown name throws on load. The costs of the other resources of a barracks unit are a per-type table in `models/buildings/barracks.dart:12-50`, so a new unit also needs a row there. |
| Counters | `models/combat/combat_system.dart` (`CombatSystem.attackDamage`, line 48), `models/combat/attack_breakdown.dart` (line 117: the preview **re-implements** the formula), `agents/rule_based/tactics.dart` (line 226: the AI's kill estimate, with its own damage cache) and `agents/rule_based/air_module.dart` (line 229: air target scoring) | Only the domain counts: `strongAgainst[defender.spec.domain]` is read in these **four** places, and `hitsAir` decides which units can shoot at aircraft (`CombatSystem.canHit`). Combat has **no counter-attack**: whoever strikes first deals all its damage (`tactics.dart:19`). Two existing classes are involved and both keep their names: `CombatSystem` (`models/combat/`, the damage formula) and `CombatRules` (`rules/combat_rules.dart`, the attack, capture and building rules, which call `CombatSystem`). Examples: fighter vs air x2.0, flak cruiser vs air x2.5, patrol bomber vs water x2.5. There is **no relation between land unit types**: a rider, a mercenary and a musketeer differ in numbers only. |
| Research and eras | `models/research/technology.dart`, `rules/era_rules.dart`, `docs/era-research.md`, `docs/tech-tree-proposal.md` | 59 technologies in five eras (12/14/11/11/11) and six branches (`TechBranch`: economy, science, land, defence, naval, air). A technology can add yields, discounts, per-unit bonuses, unlock units and more. `EraRules` holds the cost factors (1/3/20/200/150), the research time bands, and `keyTechs` (`bronze_weapons`, `ironworking`, `engineering`, `electricity`, `radar`): the technology that must be researched **to leave** each era; the next era opens at 60 % of the current era's technologies plus its key technology (`TechTree.eraProgress`). The class comment says "an era can be added (a Stone Age before the first, a Digitalisation after the last) by one more row and its technologies"; `plannedCostFactorVI = 1500` is reserved. Era V ends with `radar`, `flight`, `fighters`, `bombers`, `anti_air`, `air_transport`, `paratroopers`, `maritime_patrol`, `air_defence_at_sea`, `armoured_warfare`, `modern_medicine`. A technology with `implemented: false` is visible but not researchable (`rules/research_rules.dart:440`, `ActionError.notAvailableYet`). A building needs a technology through the map `buildingRequiresTech` (`models/buildings/building.dart:173`, for example `airfield: 'flight'`, `flakTower: 'anti_air'`). |
| Mastery | `rules/mastery_rules.dart` (merged 2026-12-20, pull request 241) | Eight mastery lines (infantry, ranged, cavalry, siege, fortification, armour, navy, air) bought at the university. `MasteryRules.lineOf(UnitType)` maps a unit with combat value to its line; an existing test requires that every armed unit has a line, so a new armed unit must be added there. |
| Borders | `rules/territory.dart`, `territory_rules.dart`, `border_crossing.dart`, `territory_expulsion.dart`; [ConceptBorder](../borders/ConceptBorder.md), implemented 2026-12-20 | The land of a player at peace or in a pact is *closed* to everybody else unless there is a right of passage. **Territory claims water as far as land** (`territory.dart:22`), so ships and submarines are closed out of a neighbour's waters like land units out of its land. One rule for every unit (ConceptBorder D-23): crossing at peace needs `DeclareWar` first; `MoveUnit` never declares war by itself. `TerritoryRules.closedLand(state, player)` returns a `ClosedLand` (an owner set plus the territory); `TerritoryExpulsion.settle` moves out units that stand on land they have no right to. ConceptBorder 6.8 says: "Stealth aircraft: an exception per unit type that crosses at peace without declaring war (ConceptBorder D-23). What detects them and what an incident does to opinion is designed with the unit; the crossing rule itself does not change." This concept is that design. |
| Fog of war | `rules/fog_of_war.dart` | `Vision.sight` is one constant range per state and distances are Manhattan (`Vision.sees`, line 170). `Perception.of(state, player)` returns the state itself when fog is off (`fog_of_war.dart:182-185`) and otherwise a filtered copy; `PerceptionTracker.of` returns the real state when fog is off (around line 350); `PerceptionTracker` keeps the filtered state up to date incrementally (performance critical, has a self-check flag). `AgentSession.state` is the player's perception; commands go to the real state. The game screen bypasses fog the same way (`game_screen.dart:266`), and the REST `getState` returns the full real state (a trusted interface). A concealed unit has no concept today; the one hidden thing is the sea mine (`GameState.mines`, hidden by the UI, not by `Perception`). |
| Diplomacy and the round end | `rules/diplomacy_rules.dart:344`, `models/game/diplomacy.dart`, `models/game/game_state.dart:1070` | `IncidentKind` is an enum of events with an opinion weight and a decay (`cityTaken`, `warDeclared`, `treatyBroken`, `borderViolation`, ...). `DiplomacyRules.endOfRound` (called by `GameState.withDiplomacyAged()` in the new-round chain) settles deals, then runs `TerritoryExpulsion.settle`, then records incidents; **incidents exist only with deep diplomacy** (`state.diplomacyDeep`). `FogRules.endOfRound` runs later (`services/game/turn_service.dart:96`). |
| Commands | `commands/` | `sealed class GameCommand` (26 subclasses) with one switch in `executeCommand`, a JSON codec (`CommandCodec`), an event log and a recorder. Every change to the game, from the UI, the REST API and the AI, goes through it. The backend decodes with `CommandCodec.fromJson` (`backend_service/lib/api/handlers/command_handlers.dart:29`) and keeps no list of its own. |
| Computer players | `agents/rule_based/` (about 40 files; 30 files under `agents/` read the world through `AiView`) | `RuleBasedAgent._playTurn` runs a fixed pipeline of modules (diplomacy, plan, air and fleet set-up, research, defence, training, expansion, economy, siege, explore, events, military, air flight, upgrades). All modules read the world through `AiView` (2332 lines). Difficulty is an `AiProfile` per level (`AiLevels`), made of enums such as `DiplomacyLevel`, `TacticsLevel`, `Coordination` and an `AiHandicap` (start resources, vision, settlers). Levels as the player sees them: Very easy, Easy, Medium, Hard, Very hard, Adaptive AI (the code names differ: `AiDifficulty.hardRules` is "Hard", `mediumEnhanced` is "Very hard", `hard` is the "Adaptive AI"; `AiLevels` holds one row per level and the modules read the dials, never a level). Behaviour is also shaped by fourteen `StrategyKnobs` (`StrategyKnobs.count`) **that the neural network sets**. |
| Neural network | `agents/neural/observation.dart:55`, `features.dart:159-182` | The inputs depend on the tables: `era / 5`, the share of completed technologies of the player's current era (`TechTree.standard`), and `completed.length / 59`. |
| Scenario start | `scenario/presets/era_presets.dart`, `scenario/scenario_start.dart:175`, [ConceptScenarioEngine](../scenario_engine/ConceptScenarioEngine.md) D-03, D-81 | A scenario is data: it names a start era and `ScenarioStart._seedResearch` writes `EraPresets.techsFor(era)` as the research of each faction: all technologies of the lower eras and, from the start era, a part in tree order, closed under `requires`, one short of the share that opens the next era (so `EraRules.eraOf` of the start is its era). The scenario concept decides "no bans" (D-03) and lists "no per-scenario units, buildings, tech tree or era table: they are central" among its non-goals (section 3 of that concept). **The rosters are therefore the central game's rosters**: whatever unit or technology exists, exists in every scenario. |
| Game end and set-up options | `models/game/game_state.dart` (`isGameOver :959`, `_gameOver :989`, `winnerIds :1025`), `models/game/game_setup.dart`, `scenario/setup_option.dart`, `scenario/setup_policy.dart`, `scenario/start/setup_options.dart`, `scenario/start/start_options.dart`, `services/game/game_state_notifier.dart:121`, `flutter_app/lib/screens/start/game_options_panel.dart` | `GameState.isGameOver` is true when at most one player is still in, when one alliance is left (it wins together, `winnerIds`) or when no human is left; there is no other ending. The answer is a last value keyed by the round, the roster, the homeless counts, the diplomacy, the buildings and (if asked) the owners of settlers and fighters (`_lastGameOver`, `:984`), because it is asked before every command. The options of a set-up are fields of `GameSetup` (fog of war, city spacing, diplomacy, events, sky and more), one value of the enum `SetupOption` each (with its copy function) and one row of `GameOptionsPanel`; `GameState` stores what it needs (`fogOfWar` is written to JSON only when true, `:1347`); `GameStateNotifier.setFogOfWar` and `SetupOptions.apply` put them into a game. A scenario hides options (`Scenario.hiddenOptions`; a hidden option keeps the value of the set-up) or fixes them (`SetupPolicy.fixed`: the preset's value wins). |
| Cargo, airfields and mastery | `rules/naval_rules.dart:118-175`, `rules/air_rules.dart:36-51`, `rules/mastery_rules.dart` | `NavalRules.embark` lets a land unit next to any own unit with `capacity > 0` step on board and `disembark` sets it down on a free, walkable, open tile within the **passenger's** `dropRange` (1; paratrooper 4); **no rule asks for an airfield**, so the transport plane (capacity 4, fuel 10) can already unload anywhere. An aircraft must end the round within its `fuel` of an own airfield (`AirRules.fuelSlack`, `inFuelRange`; an airfield level adds `level ~/ 2`; **there is no cap on the aircraft one airfield supports**); beyond it the aircraft loses half of its health per round (`outOfFuelDamage`). `MasteryRules` has eight lines with levels 1 to 30 (`PlayerResearch.levelOf(line)`) and `MasteryRules.effectText(line, level)` words what one level adds. |
| Movement and actions | `models/units/unit.dart:157` (`resetActions`), `models/game/game_state.dart:1141`, `rules/movement_rules.dart` (`:38`, `:51`, `:83`, `:144`), `rules/path_finder.dart` (`reachable :56`, `path :239`), `rules/border_crossing.dart` | A unit has a stored `maxActions` and an `actionsLeft` that is refilled at the start of every round. **`actionsLeft` is one pool for walking and for work**: a step costs one action (`MovementRules.moveUnit` deducts the cost of the path, the reach is `PathFinder.reachable(state, unit, unit.actionsLeft)`), and building (`spec.actionCost`, `build_rules.dart:430`), harvesting (`harvest_rules.dart:40`) and engineering (`engineering_rules.dart:42`, `:95`) spend it too; an attack ends the unit's round (`combat_system.dart:178`, `:188`). The reach is read as a budget in about 25 places (the rules, the AI's `tactics.reachOf`, the app's autopilots and previews). No technology changes the pool: `Technology` has no movement field. |

### 2.2 Problem

1. **Flat combat.** Because only the domain counts, the best land unit is simply the most expensive one. Armies are
   piles of numbers; scouting what the enemy fields never changes what you build. There is no rock-paper-scissors, so
   no reason to react, no reason for the AI to be cleverer.
2. **Almost no hidden information.** Everything within sight is visible. There are no submarines, no spies, no stealth; the
   fog of war is only about distance. The one hidden thing is the sea mine (hidden by the UI, a useful precedent, 6.2.2 rule 11).
3. **Borders without exceptions.** The border system (ConceptBorder) closes land to everybody at peace. Intended exceptions
   (stealth) were named but never designed. Without them the border rule makes covert play impossible.
4. **The last era ends without spectacle.** After `radar`, era V has 11 technologies and then nothing: no missiles, no
   drones, no nuclear weapons, no information warfare, and nothing that beats the tower walls which the endless-round analysis
   names as one cause of stalled games (`docs/ai/endless-rounds/findings.md`: the recruit cap of the AI, towers raised for
   ever, peace that never ends). Research running out is **not** a documented cause; whether a late research sink would help
   is a separate hypothesis to measure, not an argument of this concept (a repeatable "future technology" is on the "not built"
   list of 6.8, D-26).
5. **Research is never contested.** The only interaction with an enemy's research is catch-up and trade. Nothing can slow
   or steal it.
6. **The roster has holes for the scenarios.** A scenario starts in an era, and the units of that era are the central ones
   (see "Scenario start" in 2.1). Looking at the periods that the scenario engine and its next scenarios start in, the
   central game lacks: heavy infantry, war elephants and ranged siege in antiquity and the Middle Ages (the catapult), any
   ship before the warship of era III, any irregular fighter (guerrilla), motorised or mechanical land units between the
   musketeer and the tank, a fast light tank and a heavy one, mobile anti-armour and self-propelled artillery, artillery tiers, poison gas,
   airships, jets and a jet bomber, a heavy bomber, helicopters for transport and for hunting submarines, a mobile radar, marines, aircraft carriers,
   early rockets (the V2), strategic missiles (from a submarine and over a very long range) and a modern main battle tank. A scenario of 1914, 1942 or Vietnam
   would be played with units that do not belong to it. The user decision is to close the gaps in the central game and not to unlock units per scenario
   (D-24, D-28, D-32, D-33, 6.10).
7. **The game can be won only by conquest.** `GameState.isGameOver` knows the last player, the last alliance and "no human left"
   (`game_state.dart:989-1015`). A player who has researched everything has nothing to aim for, and a peaceful economy cannot win; the owner wants the end of
   the research path to be a goal of its own (D-29).
8. **A carrier and a transport are not yet different from an airfield and a plane.** An airfield supports any number of aircraft, so a carrier as a plain
   airbase would be a free, mobile airfield without a limit; and the transport plane unloads troops anywhere (2.1, "Cargo, airfields and mastery"), so a
   transport helicopter would be a plane with other numbers. The owner decided how they differ (D-30, D-31).
9. **Land units are as slow in the last era as in the first.** A settler, a farmer and a soldier walk as far in era VI as in era I; no technology changes movement (2.1, "Movement and actions"). The owner wants the exoskeleton to change that for every land unit (D-34).

### 2.3 Why now

* The border concept just merged and explicitly left the covert-crossing design open (6.8); designing stealth now avoids
  patching the border rule later.
* The mastery lines are merged and made armour, navy and air visible; the counter system and the new units give them
  content (every new combat unit must map to a line).
* `EraRules` was prepared for one more row; adding it now, before more code depends on "five eras", is cheap.
* The scenario kit seeds research from the era tables (`EraPresets`, merged with the scenario engine): the sooner the
  eras I to V hold the units of their time, the sooner scenarios in those eras are plausible, and the thresholds that move
  when technologies are added (K-19) are announced to the scenario session before any content lands.
* The user wants the topic final: era VI complete and the ideas decided in this document (D-25, D-26), not a
  partial era and a list of "later" items.
* The owner decided on 2026-12-20 how the research path ends (AGI and the research victory, D-29), how a carrier and the two transports behave (D-30, D-31) and posted a
  list of units from a game the owner values for its balanced counters (D-32, D-33); the roster, the counts and the plan of this concept are final only with these in.
* The scenario engine (another session, priority) reshapes the start and the map, not the rules of units, research and
  fog. The work here lives in the areas that session declared free (section 3, "Parallel work"), so the two can run in parallel if the
  coordination items in section 13 are observed.

## 3. Goals, non-goals, constraints and principles

**Goals**

- Give combat depth: every combat unit has a role, at least one natural counter and is the counter of something.
- Make hidden information a rule: concealed units, detection, and the border exception that follows from it.
- Give every research branch a payoff in the last era and a *counter* to every new offensive tool in the same or the next
  era, so that no tool dominates.
- Add a sixth era (Digital Age) **complete now, in one design (D-25)**: 41 technologies in all six branches (the other eras end at
  12 to 21 after this concept) that contain the iconic late-game tools: stealth, drones and swarms, autonomy, missiles (also from a submarine and over a very long range), missile
  defence, laser defence, cyber warfare, nuclear weapons, a main battle tank, a space programme and the AGI.
- **End the research path with a victory (D-29, R-25).** Two technologies at the end of era VI cost three times the whole chapter together; completing the second
  ends the game: the player(s) who completed `agi_2` win, their allies do not, and several players that complete it in the same round all win (D-36). It is the only new victory condition, it is public (the race), it has counterplay (library, university, sabotage, hack,
  diplomacy), and it is a game option that is on by default and can be switched off only in the free game.
- Give every scenario a plausible roster without switching anything per scenario (D-24): the 51 new unit types and the 22 technologies of the
  eras I to V that the historic ladder, the aircraft ladders and the strategic units need (D-28, D-32, D-33, 6.10) are added to the central game, and every unit that
  does not fit a scenario simply stays.
- Make carriers and transports mean something (D-30, D-31, R-26): a carrier supports a limited number of aircraft (5 by default, growing with the navy mastery), a transport
  helicopter lands troops anywhere but carries two, a transport plane needs a runway.
- Fit strategic missiles into the rule that missile units never move or board (D-32, R-27): the missile submarine strikes with its own attack, the ICBM crosses the map from a silo.
- Let the exoskeleton make every land unit walk at least twice as far, the settler and the farmer included, without doubling the work of a round (D-34, R-29).
- Let the older units grow into their successors (D-37, R-30): a unit keeps its experience and its share of health when it is upgraded at an own base for half of the price difference, and the
  training list hides the types that the newer ones replace, so that investments are kept and dead units do not clutter the list.
- Decide every idea of 6.8 (D-26): each is committed with a design and a stage, or "not built" with its reason; no list stays open.
- Make the computer players from Medium upwards use and answer each new mechanic at a basic competent level, in the same stage
  that introduces it (the two lowest levels are deliberately not extended, 6.5).
- Describe exactly where the code changes, in which order, with which tests, so that each stage can be built and merged after
  the stages it depends on and no others (the 17 stages 0 to 16 and their graph are in section 16 and 12.7).

**Non-goals** (explicitly out of scope, so nobody has to ask)

- **Training, tuning or adapting the Adaptive AI or the neural network** (`agents/neural/`, `tool/train_es.dart`,
  `tool/saves/*`, `StrategyKnobs` weights). New content is reachable for the network only through existing inputs (section
  11.4); a retrained network is a later, separate project.
- A fifth resource (oil) or any other change of the economy model. Listed as an alternative (A-08) and a future item only.
- New map content, new `TileType` values, scenario changes, the Europe scenarios (the other session). In particular **no
  scenario file, no per-scenario roster and no per-scenario unlock or ban** is built here (D-24): the scenario session is only told
  the ids of the new units and technologies (K-19).
- Multiplayer protocol work beyond the three new commands (`Hack`, `StealTechnology` and `UpgradeUnit`; `MoveUnit` only gains the optional field `covert`, and `LeaveAlliance` exists today), and any victory condition other than the research victory (D-29): a "space race" or an
  orbital victory is "not built" in 6.8 (D-26; the space centre only reveals the map); the research victory has no command of its own and no stored winner (ADR-011); no scenario
  gets a victory objective (ConceptScenarioEngine D-03).
- **Merging unit types** into one unit that evolves with the owner's era (D-37 asks for an upgrade path, not for that): the types stay separate rows of the constant `UnitSpecs` table, because
  every reader (combat, the counter table, the AI's per-type caches, the recorder hash, the scenario roster, D-24) assumes that a spec is a constant of its type (A-37).
- Feature flags, on/off switches, gating technologies and compatibility with old saves (user decision 2026-12-20, D-17): new
  content is simply part of the game. The research-victory option is a game option the owner asked for, like fog of war, and not a flag for unfinished content (C-14).
- Final balance numbers. Every number in this document is a starting point marked "(proposal)"; balancing is a stage
  exit criterion (section 16, 17), not a part of this text.
- Art: 3D models are listed as a need per unit (51 new units and 6 new buildings, 13.2); their production is not planned here.
- Anything on the "not built" list of 6.8 (EMP and further hack kinds, propaganda, embargo, pandemic, orbital strike, missile *units* that move or board
  and launches from surface ships and carriers, privateers, railways, climate and oil, mercenary companies, doctrine forks, future technologies, eureka boosts,
  fallout): each needs a mechanism that belongs in a separate concept (D-26).
- What was **not taken from the owner's reference list** (D-33, with the reasons in 6.3 and 6.8): an amphibious combat vehicle (a land unit that crosses water would change
  the path finder, the movement rules, stealth and the AI: A-34), a helicopter gunship (the attack helicopter is the armour hunter), a national guard (this game has no army-base rule), a corvette,
  a frigate, a naval AWACS and naval variants of the fighters (any aircraft bases on a carrier, D-30), a theatre-defence unit (the missile defence and laser buildings are that), a second stealth strike fighter;
  **chemical payloads for the ICBM** (gas stays a land artillery weapon, 6.2.8) and **missile units as cargo of a ship** (A-33, ADR-012).

**Hard constraints** (things that must stay true; each with its source)

| ID | Constraint | Source |
|---|---|---|
| C-01 | `package:game_core/game_core.dart` is never imported inside `packages/game_core/lib/src` | repository rule (import rules, ConceptScenarioEngine 11.6) |
| C-02 | The same rules for the human and the AI: no AI-only unit, ability or discount; difficulty acts through `AiProfile`/`AiHandicap` only | existing design (`AiHandicap`, `docs/ai/README.md`) |
| C-03 | Determinism: no new random draw in a rule; same state and command give the same result. The pull requests of stage 0 (pure refactoring, including `ArsenalSkill`, `AiProfile.arsenal` and the `AiLevels` column, D-27) leave `packages/game_core/tool/determinism_base_vs_head.sh` identical; content pull requests change the game on purpose, say so in their description and keep two runs of head identical (D-17, ADR-007, section 16 exit criteria) | `packages/game_core/tool/determinism_base_vs_head.sh`, `.github/workflows/tests.yml` (job `determinism`) |
| C-04 | The neural network's input and output shapes do not change: no new `StrategyKnobs` field (the network sets the knobs, `StrategyKnobs.count`), no new feature in `agents/neural/features.dart`, no change of `observation.dart` sizes; the technology and era inputs keep their meaning of today: they are computed over the 59 legacy technology ids with the legacy thresholds (8, 9, 7 and 7 to open eras II to V) and an era of at most 5, although the game has 122 technologies and six eras (frozen in stage 0, 11.4) | user decision 2026-12-20 (training is out of scope); `strategy_knobs.dart` ("what the neural network sets") |
| C-05 | Stored AI parameter files in `tool/saves/` stay loadable and keep their meaning | same as C-04 |
| C-06 | `UnitType` values are only appended; `UnitSpecs._byIndex` keeps the same order as the enum; no existing entry moves | `unit_spec.dart` (indexed by `index`), save compatibility |
| C-07 | ~~Old saves load unchanged.~~ **Withdrawn**: there are no saves to keep compatible, so no migration, no compatibility code and no save-compat test are built (D-17) | user decision 2026-12-20 |
| C-08 | Parallel-work rules: new files in free areas are always safe; a change to a conflict zone (`game_state.dart`, `tile_map.dart`, `TileType`, `models.dart` exports, start and setup files, `GameSetup` fields, `pubspec.yaml`, workflows) follows the coordination rule of section 16 (minimal, additive, rebased, nobody waits) | user instruction 2026-12-20 (section 3) |
| C-09 | No new callers of `EuropeStartService`, `NationView`, `nationIndexAt`, `europe_*`, `TileMap.scenario`, no new direct `TileMap(...)` calls, no change of what a start draws from `GameRng` | same |
| C-10 | The attack preview in the UI and the real damage use the same function (no second implementation of a combat factor) | `attack_breakdown.dart` / `combat_system.dart` today |
| C-11 | `PerceptionTracker` stays consistent with `Perception.of` for every state (its `check` mode is the test oracle) | `fog_of_war.dart` |
| C-12 | The rules code is written in English with comments in English; a new public API has a doc comment; `dart analyze` stays clean on the touched files. The repository runs no analyzer in CI today and the root `analysis_options.yaml` includes `flutter_lints`, which the packages may not resolve (Appendix C): stage 0 records what `dart analyze` says for `packages/game_core` as the baseline; adding an analyze step to CI is a separate, coordinated change (workflows are a conflict zone) | repository convention |
| C-13 | **Scenario neutrality.** No unit, technology or building is unlocked, locked or changed for a scenario; no scenario file changes in this concept; a scenario only chooses its start era and its seeded research (`EraPresets`), and the era thresholds it relies on move as content is added (K-19) | user decision 2026-12-20 (D-24); ConceptScenarioEngine D-03 ("no bans") and D-81, its section 3 non-goals ("no per-scenario units, buildings, tech tree or era table") |
| C-14 | **The research victory is a game option, not a feature flag.** The two AGI technologies and every rule around them exist in every game; `GameSetup.researchVictory` (default true) decides only whether completing `agi_2` ends the game. It can be changed only in the free game; every scenario hides it and plays with it on, so ConceptScenarioEngine D-03 ("victory, defeat and scoring exactly as in the free game") stays true. The value is stored in the game state only when false, so a default game saves and hashes as today (ADR-011) | owner decision 2026-12-20 (D-29); D-17 (a requested option like fog of war); ConceptScenarioEngine D-03 |

**Parallel work** (classification of the areas this concept touches, from the instruction of 2026-12-20). Another session rebuilds
the map and the scenarios (the scenario engine) and has priority. "Free" means this work may edit the files; "Coordinate" means a
change is kept minimal and additive and follows the coordination rule of section 16 (nobody waits).

| Area | Files (examples) | Class | How this concept deals with it |
|---|---|---|---|
| Units, buildings, technologies, resources | `models/units/**`, `models/buildings/**`, `models/research/**` | Free | All new content lives in **new files**; edits to shared tables are one-line appends (51 unit types appended to `UnitType` and `UnitSpecs`, 63 technologies appended to `TechTree.standard`, 6 building types; new fields with defaults on `UnitSpec` and `Technology`). A new `TileType` is **not** used. |
| Combat, economy, research, diplomacy, healing, air, fog, mastery, score | `rules/**`, `models/combat/**` | Free | New rule files; small edits to `combat_system.dart`, `attack_breakdown.dart`, `fog_of_war.dart`, `research_rules.dart`, `era_rules.dart`, `mastery_rules.dart`, `movement_rules.dart`, `naval_rules.dart`, `air_rules.dart`, `tech_trade_rules.dart`. |
| Border code | `territory_rules.dart`, `territory_expulsion.dart`, `path_finder.dart`, `border_crossing.dart` | Free, but merged 2026-12-20 | Small additive changes (one unit-aware variant of the closed land, one cache dimension in the path finder), announced to the other session (6.2.3, Appendix A); in stage 14 `path_finder.dart` and `movement_rules.dart` also carry the stride in the budget, the cost and the cache keys (D-34, ADR-013). |
| Alliance checks in `diplomacy_rules.dart` (lines 181, 287), `terrain_events.dart` (197-200), `city_area.dart` (name part) | | Coordinate | Not touched; the one exception in `leaveAlliance` (`:324`, stage 15, the lock does not apply while an ally runs `agi_2`) is a one-line additive change under the coordination rule of section 16. |
| AI | `agents/rule_based/**` (not neural) | Free | New modules in new files; the stable `AiDifficulty`, `AiProfile.fixedDoctrine`, `AiHandicap`, the façade `InitGameForGuiService`, `GameSetup` and `StartDistance` stay; `AiProfile` gets one field with a default (`arsenal`, D-20), added in **stage 0** together with the `AiLevels` column (D-27). |
| 3D view, HUD, research views, `ui_scene`, balance tools, `backend_service` | `flutter_app/lib/ui3d/**`, `tool/**` | Free | Widgets in new files. |
| Start and setup | `init_game_for_gui_service.dart`, `game_setup.dart`, `scenario/setup_option.dart`, `scenario/start/setup_options.dart`, `scenario/start/start_options.dart`, `scenario/scenario.dart`, `screens/start/*` (`game_options_panel.dart`), `settings_service.dart` | Coordinate | **One option, in stage 15 only (D-29, K-22):** `GameSetup.researchVictory`, the enum value `SetupOption.researchVictory` with its copy function, one line each in `SetupOptions` and `StartOptions`, one row of `GameOptionsPanel` and the hiding of the option for every scenario (`Scenario.hiddenOptions`). Each is a one-line additive change made under the coordination rule of section 16 (minimal edit, rebased, nobody waits). Nothing else of the start is touched. |
| Game screen | `flutter_app/lib/screens/game_screen.dart` | Coordinate | **One line** in stage 2: `_known` (line 266) skips the perception when fog is off and must call it (D-18), under the coordination rule of section 16. |
| Map and world | `tile_map.dart`, `world_gen.dart`, `europe_*`, `models.dart` exports, `assets/` | Coordinate | `models.dart` export lines are one-line additive changes, merged first thing in each stage; new 3D models are new files in `assets/models/`, entries appended to `manifest.json` (Q-08). |
| Game state | `game_state.dart`, `game_state_notifier.dart` | Coordinate | `GameState._buildFromJson` has an exhaustive `switch` on `BuildingType` without a default, so **each new `BuildingType` (stages 4, 6, 7, 8 and 14: `dataCentre`, `laserDefence`, `missileSilo` and `missileDefence`, `manhattanProject`, `spaceCentre`) needs one appended case there**, added under the coordination rule of section 16 (Q-17). `nextTurn` is never edited (no per-round hook). **One new field, `GameState.researchVictory`** (bool, default true, written to JSON only when false), one more branch in `GameState._gameOver`, `winnerIds`, a derived `victoryKind` and a wider cache key of `isGameOver` (stage 15, D-29, ADR-011, K-22): under the coordination rule of section 16. There is no fallout (D-26), so no other new field. **Stage 16 (the unit upgrade) touches neither file**: `UpgradeUnit` goes through the existing `GameStateNotifier.dispatch` and `GameController.dispatch` (D-37, 6.2.12 rule 9). |
| Scenario presets and scenario files | `scenario/presets/era_presets.dart`, `scenario/scenario_start.dart`, the scenario definitions | The other session's code | **No file is edited** (D-24). `EraPresets.techsFor` derives start sets from the technology counts of the eras, so every technology added to eras I to V changes the sets and the thresholds (6.2.4 rule 6, Appendix E, K-19): the other session is told **before** the stages that add such a technology merge (stages 1, 2, 7, 9, 10, 11, 12 and 13) and before PR 1.2. The scenario-fit test of 6.10 reads the preset, it does not edit it. |
| Tests and build | `test/support/**`, Europe and scenario tests, `.github/workflows/**`, `pubspec.yaml` | Coordinate | New tests are new files; the pinned technology counts in `era_rules_test.dart` are changed in the PRs that change the count (announced). No workflow change, no dependency. |
| Country/faction display | `NationView`, `world_image.dart`, `world_overview.dart`, `mini_map_3d.dart`, `ExploredArea`, zoom floor | Coordinate | **Not touched.** |

Rules kept: no import of `package:game_core/game_core.dart` inside `game_core/lib/src` (C-01); no new callers of
`EuropeStartService`, `NationView`, `nationIndexAt`, `europe_*`, `TileMap.scenario`; no new direct `TileMap(...)`; nothing that
changes what the start draws from `GameRng`; work on branches from `main`; new tests with `initAITestGame` or `ProviderContainer`
are fine.

**Guiding principles**

1. **Data before code.** A new unit, technology or detector is a table row. A rule is written once and reads the
   table; it never switches on a `UnitType`.
2. **One predicate, many consumers.** Concealment is decided by `StealthRules` alone; counters by `CounterTable` alone.
   The perception, the target selection, the tower fire, the expulsion and the UI call these and never recompute.
3. **Every offence has an answer.** No new tool without a counter (a unit, a building or a technology) of lower or equal
   cost that exists no later than the tool's era plus one.
4. **No new kind of AI.** The AI reads capabilities and counter factors from the same tables as the rules; a new unit
   needs a table row, not a new module, whenever possible.
5. **A mechanic ships with its AI minimum.** From Medium upwards the computer player must at least build, defend against and
   (where it is cheap) use the mechanic in the stage that adds it (lesson of `docs/air-plan.md`); the two lowest levels stay
   simple on purpose (6.5).
6. **No switches.** New content goes straight into the central game when its pull request merges: no feature flags, no on/off
   options, no gating technology, no compatibility layer for old saves (D-17). A stage is cut into small pull requests so that
   each can be reviewed and reverted as a whole.
7. **No double counting.** Existing domain factors stay; a role factor and a domain factor are multiplied and the product
   is capped (6.2.1).
8. **Scenario-neutral content.** A unit, technology or building is added to the central game or not at all; a scenario never
   unlocks or locks one, and a unit that does not fit a scenario stays (D-24, C-13). New roles are added only where an existing
   row cannot express the unit (`gas`, 6.2.8; A-29).
9. **Decided, not parked.** Every idea of this concept is either built in a named stage or "not built" with a reason (D-26);
   there is no "later" list and nothing that comes after the plan (D-25).

## 4. Requirements

| ID | Requirement | Priority | Stage | Source / decision |
|---|---|---|---|---|
| R-01 | Every unit has a `CombatRole`; units without combat value have `CombatRole.none`. | MUST | 0 | D-01 |
| R-02 | One `CounterTable` gives the damage factor of an attacker role against a defender role; combat, the attack preview, the AI's kill estimate and the air target scoring read it through one function. | MUST | 0, 1 | D-01, C-10 |
| R-03 | At least seven new counter units exist in stages 1 and 2 (pikeman, machine-gun team, anti-tank gun, tank destroyer, mobile flak, attack helicopter, destroyer) and every combat role of the table of 19 (6.2.1, the role `none` excepted) has at least one counter and counters at least one other role (no unit that is strong against everything). The historic ladder (R-18) and the units of D-32 and D-33 add units to existing roles and only one role, `gas`. | MUST | 1, 2 | 6.2.1, D-28, D-33 |
| R-04 | A unit can be *concealed*; a concealed unit is not part of the perception of a viewer who has not detected it: the UI, every agent (hence `AiView`) and the perception tracker see a state without it, **also with fog of war off**. The REST `/state` stays the real state of a trusted interface (Q-19). | MUST | 2 | D-03, D-18 |
| R-05 | A stealth unit moved with the covert flag (`MoveUnit(covert: true)`) may move through the closed land of a player at peace without `DeclareWar`, except onto tiles that hold a building of that player; it may not attack at peace; every move without the flag keeps today's border rule. | MUST | 2 | D-04, D-23 (this document), ConceptBorder D-23 |
| R-06 | A detected intruder is expelled (with or without deep diplomacy) and, with deep diplomacy only, causes at most one incident per directed pair of players and window (proposal: 3 rounds, 6.2.3 rule 3) and the opinion malus; it causes no war. | MUST | 2 | D-04, D-23 (this document) |
| R-07 | Detection comes from data (range per stealth medium on units and buildings, raised by technologies); adjacent units always detect. | MUST | 2, 5 | D-06 |
| R-08 | A concealed unit that attacks is exposed for a number of rounds (proposal: 2). | MUST | 2 | D-03 |
| R-09 | Era VI exists as one row in `EraRules` (stage 3) plus its 41 technologies in all six branches, each added in the stage that gives it content (stages 3 to 8, 14 and 15); all code that counts eras or technologies derives from the tables (the neural features excepted: frozen). | MUST | 3, 4, 5, 6, 7, 8, 14, 15 | D-07, D-25 |
| R-10 | A `Hack` command lets a player with a data centre slow the research of another player for a number of rounds; it has a cost, a per-target cooldown and a counter (cryptography, firewalls). | SHOULD | 4 | D-21 |
| R-11 | Missiles are `expendable` units used with the existing `Attack` command; missile defence reduces their damage. | SHOULD | 7 | D-22 |
| R-12 | Nuclear weapons exist behind a very expensive chain (research, a wonder, a silo) and cause a world-wide diplomatic incident. The blast is instant: there is **no fallout** (D-26, which resolves Q-04) and no new `TileType` or game-state field. | SHOULD | 8 | D-10, D-26 |
| R-13 | Computer players from Medium upwards: pick units by counter value (`CounterPicker`), cannot target what they do not see (the perception), research and build detectors when threatened by stealth, use submarines and missiles; at the `advanced` skill also covert crossing at peace, hacking, spies, poison gas (only at war), the missile submarine, the upgrade of idle units (R-30) and (last resort) nuclear use; they also weigh the research race (R-25). Each stage that adds a mechanic brings this minimum in the same stage. | MUST | 1 to 16 | D-11, D-20 |
| R-14 | The unit panel shows a unit's role, what it counters and is countered by, its stealth and detection values; for a covert-capable unit the border prompt offers a covert move with a detection risk hint. | SHOULD | 1, 2 | 6.4 |
| R-15 | Every stage can be merged on its own after the stages it depends on and no others, and is live when merged; there are 17 stages (0 to 16), one dependency table and **one approval gate** for the whole concept; the pull requests of stage 0 (pure refactoring, including `ArsenalSkill`, `AiProfile.arsenal` and the `AiLevels` column) leave the determinism check identical; every stage has measurable exit criteria (section 16; the numeric order is the default and any order that respects the dependencies is allowed, so a count pin is relative to its base). | MUST | 0 to 16 | section 16, 12.7, D-14, D-17, D-27 |
| R-16 | Every idea of 6.8 is decided: either committed with a concrete design and a stage (sabotage, espionage and the spy, drone swarms, the space centre, the rogue-AI event, exoskeletons, the missile submarine) or "not built" with its reason; no idea waits for a separate decision and nothing comes later. | MUST | 4, 5, 6, 8, 9, 14 | user request, D-26, D-32 |
| R-17 | **Scenario-neutral content.** Every unit type, technology and building of this concept exists in every game; none is unlocked, locked or changed per scenario and no scenario file changes; a unit that does not fit a scenario stays. | MUST | 10 to 15 | D-24, C-13 |
| R-18 | **The historic ladder and the aircraft ladders** (6.10, 6.3): the unit types and the 22 technologies of the eras I to V (D-28, D-32, D-33) exist, so that for each scenario of 6.10 (Rome and Hannibal, medieval Europe, Napoleon, the American Civil War, the First and the Second World War, Vietnam, the Iraq war of 2003, modern Europe, modern world powers) every role the scenario needs is covered by a unit that exists in the central game; the scenario-fit test of section 17 checks each row. The fighters and bombers have the ranges of the ladder (fuel, proposal: propeller fighter 8 and bomber 10, jet fighter 12 and jet bomber 14, stealth fighter 14 and stealth bomber 18; the heavy bomber, fuel 12, and the airship, fuel 14, stand beside the ladder). | MUST | 5, 7, 10, 11, 12, 13 | D-24, D-28, D-32 |
| R-19 | **Era VI is complete**: exactly 41 technologies in the six branches (economy 6, science 9, land 7, defence 6, naval 6, air 7), none a placeholder; the era sizes (14, 16, 12, 18, 21, 41) and the thresholds that open the eras II to VI (9, 10, 8, 11, 13) are derived from `TechTree.standard` by a test and pinned by no typed number. | MUST | 3 to 8, 14, 15 | D-25, Appendix E |
| R-20 | **Chemical weapons** (6.2.8): a `gas` unit (the gas artillery) hurts every unit of the players the attacker is at war with within one tile of the target; it is strong against every infantry role and weak against armour; every attack books a world incident (deep diplomacy only); `protective_equipment` is the counter technology; the AI uses gas only at `advanced` and only at war. | SHOULD | 11 | D-28, D-35 |
| R-21 | **Carriers** (6.2.9): the owner's carriers are an anchor for the fuel of aircraft (`AirRules.fuelSlack`, `AirRules.inFuelRange`), like an airfield without healing and training, but only for as many aircraft as they have seats (R-26); a sunk carrier leaves its aircraft to the existing out-of-fuel attrition; no new movement rule. | SHOULD | 12 | D-28, D-30 |
| R-22 | **Espionage** (6.8 idea 2): a spy on foreign land within reach of a city centre steals at most one technology of the target; a detected spy causes an incident and is expelled; `counter_intelligence` and the city centres are the counters. | SHOULD | 9 | D-26 |
| R-23 | **Space programme and rogue-AI event** (6.8 ideas 6 and 7): the space centre (a wonder, once per player) reveals the map to its owner every 20 rounds (proposal, 6.8 idea 6) and does nothing else; the rogue-AI event hits only a player with `artificial_intelligence` and a data centre and costs a small, temporary loss of output; neither adds a victory condition (the research victory of R-25 is the only one). | SHOULD | 14 | D-26, D-29 |
| R-24 | **Roster integrity**: every unit type has a combat role, a trainer (a building class that trains it) and a technology that unlocks it; every armed unit that is neither expendable nor exempt has a mastery line and a veteran group; every unit type is drawn: with a manifest entry when there is one, otherwise as the coloured capsule or the generic figure of Q-08, which counts (**models are optional and never a gate**, section 16 criterion 5). `unit_roster_test` in `game_core` fails when a new type lacks one of the first three or the line or the group; no test fails for a missing model entry: the existing `flutter_app/test/ui3d/models_test.dart` (it draws every unit type except the virtual tower) and `model_icon_test` (every type has an icon) already prove that a type without an entry is drawn. | MUST | 1 to 15 | 6.9, K-18 |
| R-25 | **Research victory** (6.2.10, D-29): `agi_1` and `agi_2` are two technologies of era VI (branch science); together they cost three times the sum of the 39 ordinary technologies of era VI per resource (one share plus two shares, D-36), derived by `EraRules.costOf` from `Technology.chapterCostShare`, each payment at most `Resource.maxAmount` (999 999 999); with `GameState.researchVictory` true the game is over when a player who is still in has `agi_2` completed, and only the victor wins, an alliance does not share it, and several players that complete `agi_2` in the same round all win (D-36); the victory, the winners and the race (`ResearchRules.victors`, `raceOf`) are derived, nothing is stored; neither technology can be traded, stolen or found (`Technology.tradable`, read by `TechTradeRules.problem` and `EventRules.pickFind`); the option is `GameSetup.researchVictory` (default true, offered in the free game only, hidden and true in every scenario, C-14). | MUST | 15 | D-29, C-14, ADR-011 |
| R-26 | **Carrier hangar and transport runway** (6.2.9, D-30, D-31): a carrier supports `UnitSpec.hangar` aircraft (5) plus `MasteryRules.hangarBonus` (one per two levels of the navy mastery); an aircraft takes a seat only when no own airfield is within its fuel range, at the nearest carrier in range that still has a free seat (the aircraft with only one carrier in range first, then in unit-id order; `AirRules.carrierSeats`, derived, computed only for an owner with a carrier); an aircraft without a seat is out of fuel range and takes the existing attrition (`AirRules.outOfFuelDamage`). The `transportHelicopter` (capacity 2, fuel 6) loads and sets troops down anywhere; the `transportPlane` (`UnitSpec.runway`) loads and unloads ordinary troops only on a tile with an own airfield (`ActionError.noRunway`); a paratrooper still jumps within its drop range. | MUST | 12, 13 | D-30, D-31 |
| R-27 | **Missile submarine and ICBM** (6.2.6, D-32): the `missileSubmarine` (stage 8; stealth; range 12; `missileClass` cruise) strikes with its own attack, the `icbm` (range 50; ballistic class; conventional only) is trained and fired at a silo; there is no cargo, no launch command and no new state; missile units still never move or board; the missile submarine never fires a nuclear warhead. | SHOULD | 8 | D-32, ADR-012 |
| R-28 | **The units of the owner's reference list** (D-33): `tankDestroyer` (stage 1), `mobileRadar` (5), `marines`, `mechanizedInfantry`, `selfPropelledGun` (12), `aswHelicopter`, `strikeFighter` (13) and `samLauncher` (14), and the technology `amphibious_warfare` (12); every one uses an existing role (the role count stays 19) and meets R-24; the `marines` keep their actions after a landing (`UnitSpec.amphibious`, D-36 answer 5, Q-34). | SHOULD | 1, 5, 12, 13, 14 | D-33 |
| R-29 | **Exoskeleton stride** (6.2.11, D-34): with `exoskeletons` every land unit of the owner (settler, farmer, lumberjack, miner, architect, commander, spy, all infantry, cavalry, siege and armour including the new units, the partisan, special forces) pays one action per two steps (`ceil(steps / 2)`), so it walks at least twice as far when one command moves it along the whole leg (the stride is charged per command: `ceil(steps / 2)` actions per command, 6.2.11 rule 8, so two commands of one tile pay two actions); building, harvesting and engineering cost what they cost today; boats, aircraft, missiles, drones and the virtual tower are unchanged; the stride is derived from the owner's research (`Technology.landStride`, `ResearchRules.landStride`), applied where paths are found and where a reach budget is compared (`MovementRules.strideOf`, `reachBudget`) and never stored; a player without the technology, or one that has lost the library, plays exactly as before. | MUST | 14 | D-34, ADR-013 |
| R-30 | **Unit upgrade path** (6.2.12, D-37; widened by D-120, today's table: `docs/unit-upgrades.md`): 16 unit types have a successor (`UnitSpec.successor`, eight chains); the command `UpgradeUnit` turns an own unit into its successor at an own building that trains the successor (a barracks, the fortress for the musketeer, a harbour or an airfield) within 2 tiles, for **half of the difference of the list prices** (per resource, rounded up, never below 0, no discount), when the owner may train the successor, the unit has all its actions left, carries no more passengers than the successor holds and the owner can pay; the unit keeps its id, its experience (so its rank) and its **share of health** and uses up its actions for the round; the training lists hide a type once the successor can be trained at the same building (the rule `TrainUnit` still accepts it); the unit types are not merged (D-24, A-37); the AI upgrades only at `advanced`; nothing new is stored and no random draw is made. | MUST | 16 | D-37, ADR-014 |

Non-functional requirements (determinism, performance, saves, web build, accessibility):

| ID | Requirement | Priority |
|---|---|---|
| N-01 | Determinism: detection, hacking, interception, theft by a spy, the gas and blast incidents, the carrier seats, the research victory and the unit upgrade (its price and its result are pure functions, it draws no id) use no new `GameRng` draw; a hack has a fixed strength and duration (no random chance). Replays record the three new commands (`Hack`, `StealTechnology`, `UpgradeUnit`) through the codec. The one new event kind (the rogue-AI event, stage 14) uses the existing event draw as today and no draw of its own (11.4). | MUST |
| N-02 | Performance: a game without any stealth unit on the map pays one O(units) scan per *new* unit list (every command makes a new list), or a per-list stealth count kept through `ListChanges`, and nothing else (fast path); the concealed set is a last-value cache with one slot per side (like `Territory.of`, 11.4 (2)). **The performance gate (the one rule; every other place cites it; review pass 4, finding 3, and pass 5, finding 2).** Exact work counters decide, they are compared **on a fixed input** and not on games that the change itself moves, and wall-clock time only advises. (1) **Counters.** The bench harness of `tool/bench` records work counters in its profile run (`sim.dart:277-283`, printed next to the baseline by `report.dart`: today `pathCalls`, `reachCalls` and `idCalls`). PR 0.3b adds, all static integers counted only while their measure flag is on, so the normal path pays one boolean test: `PathFinder.pathNodes` (tiles expanded by `PathFinder.path`; declared at `path_finder.dart:47` and never incremented today) and `PathFinder.reachNodes` (tiles reached by `PathFinder.reachable`, **the start tile included**: a walk of `r` steps on an open field gives `2r(r + 1) + 1`), both in `packages/game_core/lib/src/rules/path_finder.dart` beside `pathCalls` and `reachCalls`, and `GameState.gameOverRuns` (recomputations of `GameState._gameOver`, the cache misses of `isGameOver`; `models/game/game_state.dart`, behind a new `GameState.measure`). `pathCalls` and `reachCalls` count the searches that were computed (a hit of the route or reach memo counts nothing). Stage 2 adds `Perception.perceptionScans` and `Perception.concealTiles` (concealed-set computations past the fast-path check, and the tiles they examine; `rules/fog_of_war.dart`), stage 15 adds `ResearchRules.victorsRuns` (`rules/research_rules.dart`). (2) **The fixed input.** After a change that moves the AI or the fights on purpose, head and base play different games, so the totals of a played game measure the trajectory: one more war raises them and fewer units hide a slower search. The gate therefore runs a fixed set of calls on a fixed save, with no computer player. PR 0.3c adds the scenario kind `Kind.calls` to `tool/bench/scenarios.dart`, the program `tool/bench/fixed_calls.dart` (the pattern of `engine_ops.dart`) and the scenarios `calls-mid` and `calls-late` on the committed stealth-free saves `mid_r125` and `late_r300` (stage 2 adds `calls-stealth` on the save of `save-stealth`, stage 5 `calls-stealth-air` on that of `save-stealth-air`, stage 14 `calls-stride` and `calls-stride-off`). The program loads the save with `GameState.fromJson`, switches the measure flags on, sets every counter to 0 and makes these calls in this order, which depend on nothing but the save: (a) `PathFinder.reachable(state, unit, unit.maxActions)` for the first 200 (proposal) land units of the save in id order that are not embarked; (b) `PathFinder.path` for the same units to the position of the nearest building of another owner (Manhattan distance, ties by building id); (c) for the first 100 (proposal) of those units that have a valid move, `executeCommand` of a `MoveUnit` to the first tile of `MovementRules.validMoves` (the state it returns goes on to the next call), each followed by one `Perception.of(state, owner)` and one read of `state.isGameOver` (the game asks both before every command). It counts `calls` (the reach and path queries of (a) and (b)) and `commands` (the commands of (c), refused ones included) and prints one JSON object per scenario with every counter and these two numbers; `bench.dart run --suite full --only calls-mid,calls-late,save-mid,save-late --out <side>.json` runs it on each side (`--suite full` is required: `save-late` and the new scenarios are not in the quick suite, `bench.dart:130-131`) and `bench.dart compare base.json head.json` prints the ratios of (3) (PR 0.3b extends `compare` in `report.dart` to print them; today it prints raw counters only). (3) **The gate: per-call ratios on the fixed input** (bounds are proposals; `base` is the value of the same scenario on the base branch): `reachNodes / reachCalls` and `pathNodes / pathCalls` (tiles per computed search) at most `1.05 x` base `+ 1`; `(reachCalls + pathCalls) / calls` (the share of queries that miss the memos, where a cache key that breaks shows) at most base `+ 0.05`; `gameOverRuns / commands` at most base `+ 0.01`; `GameRng.idCalls` equal to base (the fixed calls draw no id); from stage 2 `perceptionScans / commands` at most 1 on the stealth scenarios and exactly 0 on `calls-mid` and `calls-late`, and `concealTiles / perceptionScans` at most `S x (2r^2 + 2r + 1)` (N-02b); from stage 15 `victorsRuns` 0 on every scenario whose save has no `agi_2` (N-09). **A pull request that adds no rule or AI behaviour these saves can reach** (every slice of stage 0, and every UI, model, tool, test and document slice) shows **every counter equal to the base**, on the fixed-call scenarios and on the totals of the game scenarios `save-mid` and `save-late` (15 and 10 rounds, four AIs). For every other pull request those game totals are **printed and advisory**, because the games differ, and the ratios decide. A ratio above its bound blocks the merge and the fix is in the code; the bound written in a stage row (N-02b, the stride of stage 14) replaces the default for the ratio it names. A bound is never raised to let a run pass: when the documented intended work costs more per call (a wider window, one more context bit), the agent writes a Proposed decision row (autonomous execution, rule 3) before the merge that names the ratio, the measured value, the new bound and the code that causes it. In PRs 0.3b and 0.3c themselves the three existing counters (`pathCalls`, `reachCalls`, `idCalls`) of the game scenarios equal the base and the new counters and scenarios are printed, because the base has no program for them; from the pull request after 0.3c on everything above is compared (until then criterion 4 of section 16 holds in its early form). (`tool/perf_bench.dart` defaults to `tool/saves/big.json`, which is not in the repository; the gate does not use it.) (4) **Wall-clock is advisory:** the scenarios of (2) and the game scenarios run five times per side (`--reps 5`), the medians are compared, and a head median more than 10 % above the base median is a warning in the pull request description; it never blocks alone. No speed-up is demanded: the speed-up guard of the first draft is dropped from content pull requests (K-08). | MUST |
| N-02b | Performance with stealth units, on a seeded era IV start with submarines on both sides. **Counters decide (the gate of N-02):** the concealed set is computed outward per new unit list and last-value cached (11.4 (2)), so in one played round `perceptionScans` is at most the number of distinct unit lists that round made (one scan per list), and every scan examines at most `S x (2r^2 + 2r + 1)` tiles (`concealTiles`; `S` the stealth units, `r` the largest detection range of their media), both asserted by a unit test on the saved state and printed per command by the fixed-call scenario `calls-stealth` of the same save (N-02 (2)); **a second case alternates two viewers on one state** and asserts one scan for each on the first pass, no scan on the second and identical list identities on the second pass (the one-slot-per-side cache of 11.4 (2); a single slot would pass the first case and fail this one). **Advisory:** an AI turn at most 10 percent above the same game without stealth units (proposal; median of five runs). The save comes from `tool/ai_duel.dart --save-at` with `--start-era 4` (PR 0.3e) **plus `--tech submarines`**, because a start in era IV gets only a part of the era in tree order and `submarines`, appended at the end of the tree, is not in it; stage 2 stores it gzipped under `tool/bench/saves/` (recipe in that folder's README) and adds the bench scenarios `save-stealth` and `calls-stealth` (new scenarios: no existing one is changed, `tool/bench/README.md`); Appendix C. | MUST |
| N-03 | Saves: no compatibility with old saves is required or built (there are none, D-17). New fields have defaults so that existing code and tests need no change, and the hand-written `props`, `copyWith`, `toJson` and `isEmpty` of each changed class name the new fields (`CombatCapability.exposedRound`, `PlayerResearch.hackedUntil`; there is no generic `toJson`; the five touch points of `exposedRound` are in 11.2). A new value is written only when it differs from its default (above it, or, for `GameState.researchVictory` whose default is true, when it is false), so a game without it serialises and hashes as today. | SHOULD |
| N-04 | Web build: no `dart:io`, no isolates, no new dependency in `game_core`. | MUST |
| N-05 | The neural network keeps working: its input shapes and the meaning of its technology and era inputs are frozen: a constant list of the 59 legacy technology ids, the legacy thresholds (**8, 9, 7 and 7 to open eras II to V**: the 22 new technologies of the eras I to V would otherwise move them) and an era clamped to at most 5 for the own era (`features.dart:159`), the era input (`:182`) and every rival era (`:305`, `:316`); the **own** score total that two inputs read (`empire[0]` and the own total inside the trend ratio against the best rival) counts its research points, 15 per technology and 50 per era, with the **legacy rule too** (`features.dart` `_frozenTotal`: the 59 legacy technologies and `LegacyTechs.eraOf`; found in stage 1, D-43: the golden state exactly at the era V threshold moved by one era point when the live threshold rose from 7 to 8). **That freeze is partial (review of stage 1, D-43):** every other score the network reads comes from the recorded history (`state.history`, written by `StatsService` with the live rule: 15 per technology of the whole tree, 50 per era up to VI), so the best rival's score inside the trend ratio, the rank by score (`empire[1]`, the rival's rank), the own score trend and the rival's score and score trend are **live**. In a game in which players research technologies outside the 59 (`pike_formations`, `machine_guns`, `anti_tank_weapons`, `rotorcraft`, the technologies of the later stages) or reach era VI, the own total is short by 15 points per such technology and by 50 for era VI against the live scores of the rivals, so two equal players read as the own side "behind" in the trend ratio (the input is `squash(log2((best + 1) / (total + 1)))`: four such technologies at a score of 1000 move it by about 0.08); the golden-vector test cannot see it, because its saves carry the stored history of the time they were made. This is an **accepted limitation of the unretrained network** (Q-05, K-05, D-13), not a defect to repair before a retraining; other inputs (army strength, air force size, units in sight, the other parts of the score) keep their definition and **do change value** when the game holds era VI technologies or new units, which is intended; the golden-vector states hold legacy content only and include one exactly at an era threshold and one at the V to VI boundary (7 of the 11 legacy era V technologies with `radar` reads as era 5), so that test stays valid in every stage. Saved weights stay valid (C-05). It plays on and does not understand the new content (documented limitation, Q-05). | MUST |
| N-06 | Accessibility of the UI additions: a concealed or exposed state is not shown by colour alone (icon plus text); new texts are in the existing localisation approach. | SHOULD |
| N-07 | Tests: every rule file gets a test file; every stage adds tests listed in section 17; the test time of `dart test -x slow` is **advisory** (the medians of three runs on the base and on the head of the pull request, a head more than 10 percent above the base is a warning), and the **hard rule** is that the CI duration of the jobs `game-core` and `flutter-app` on the last green run stays at most half of their `timeout-minutes` (criterion 1 of section 16; the cumulative growth over about 75 pull requests is what that rule catches, review of 2026-12-21, finding 12); a criterion written "in N seeded games" is a tool run attached to the pull request, and a test case that takes more than 5 seconds carries `@Tags(['slow'])` (review pass 4, finding 19). | SHOULD |
| N-08 | The computer players' research choice scales to 122 technologies: every new technology has an entry in `ResearchModule.priority` or a documented default (an unlisted technology scores `1000 + cost`), and `research_priority_test` (stage 3) shows that a Medium-or-higher player researches a defence, a detector and an economy technology within the rounds that its situation asks for (K-20). | SHOULD |
| N-09 | The research victory is derived and cheap: no stored winner, no new command; `GameState.isGameOver` stays a last-value cache whose key gains the identity of the research map (it changes when a research starts or ends, not per move), `ResearchRules.victors` looks only at players with `agi_2`, and `AirRules.carrierSeats` is computed only for an owner with a carrier; the performance gate of N-02 holds in stage 15: no counter above its bound, and `victorsRuns` is 0 on a save in which nobody holds `agi_2` (11.4 (7)). | MUST |

## 5. Glossary

| Term | Meaning in this concept |
|---|---|
| Combat role (`CombatRole`) | The class of a unit for the counter table: footman, pikeman, ranged, cavalry, siege, **gas** (the gas artillery, an area weapon), armour, anti-armour, machine gun, warship, escort, submarine, fighter, bomber, helicopter, drone, missile, infiltrator (special forces, spies and partisans), and `none` for units without combat value (**19 values**; `gas` is the only role the historic ladder adds, D-28). The 31 units of today and the 51 new ones get theirs in the table of 6.3; the war elephant is a `cavalry` unit and the airship a `bomber` (D-35). |
| Counter table (`CounterTable`) | One constant table: attacker role x defender role -> damage factor of one strike (default 1.0; there is no counter-attack, 6.2.1). |
| Counter | A unit or building that is strong against another (factor > 1) at equal or lower cost. |
| Domain | `UnitDomain` land, water, air; the existing level of `strongAgainst`. Stays. |
| Stealth (`Stealth`) | A unit property: a *medium* (submerged, low observable, infiltrator) and a *signature* (how hard it is to detect). |
| Medium (`StealthMedium`) | What hides the unit: `submerged` (below the surface: submarines, the unmanned submarine), `lowObservable` (stealth aircraft and drones), `infiltrator` (a person among civilians: spy, special forces, partisan). |
| Detector | A unit or building with a detection range for one or more media (sonar, radar, counter-intelligence). |
| Detection range | The distance at which a detector finds a stealth unit: `base range of the detector + technology bonus of its owner - signature of the target`, but at least 1 (a unit next to the target always detects it). 6.2.2. |
| Side | The player, its allies and, with deep diplomacy, the partners of a sight-sharing deal (`Vision.sideOf`); detection is shared by the side. |
| Concealed | A unit with stealth that no unit or building of the viewer's side has detected and that is not exposed. A concealed unit is not part of the viewer's perception. |
| Exposed | A stealth unit that attacked, hit a mine or bumped: while `state.turn < exposedRound` (set to the current round plus N, proposal N = 2: the round of the event and the next one) it is not concealed and is visible to everybody with normal vision. `exposedRound` 0 means never exposed. |
| Stealth strike | The flat damage bonus (proposal x1.25) of a stealth unit that is **not exposed** when it attacks; the attack exposes it, so it gets the bonus at most every second round. It is defined on public state, so the preview never leaks a detector (6.2.2 rule 9; called "ambush" in earlier drafts). |
| Covert unit | A unit with `spec.stealth != null` (a static property of its type): it *can* move covertly. Only a move that carries the flag `covert: true` treats closed land as closed on the tiles that hold a building of the land owner (D-23 of this document; ConceptBorder D-23 is the crossing rule for every other move). |
| Covert crossing | A covert move of a covert unit through closed land without `DeclareWar` (D-04, D-23 of this document). |
| Intruder | A covert unit standing on closed land. |
| Closed land | The land of a player at peace or in a pact with the unit's owner, without a right of passage, **including the water that is claimed with the land** (`Territory`, `TerritoryRules.closedLand`). |
| Reputation weight | The part of an incident that counts against its actor in the opinion of *every* player (`repWeight`), not only in that of the victim. |
| Incident | An entry in the diplomacy log (`IncidentKind`) that shifts opinion. |
| Expendable | A unit that is consumed by its attack (missile, warhead). |
| Splash (`UnitSpec.splash`) | The radius, in tiles, of an area attack: the aimed target and every unit within the radius that belongs to a player the attacker is at war with (the nuclear blast hits everybody); used by the gas artillery, the rocket launcher, the drone swarm and the nuclear warhead (6.2.1 rule 10). |
| Gas weapon | An attack with a unit of the role `gas`: strong against every infantry role, weak against armour, and it books a world incident (deep diplomacy only); `protective_equipment` is its counter technology (6.2.8). |
| Interception class (`UnitSpec.missileClass`) | The class `cruise` or `ballistic` of a missile; each missile defence battery near the target multiplies the damage of a missile of the class it answers; the nuclear warhead has none (6.2.6). |
| Autonomous | A unit without a crew (combat and recon drone, sea drone, unmanned submarine, drone swarm). It is an ordinary unit with a low food upkeep that is a number in its `UnitSpec`: there is no `autonomous` field and no rule treats it specially (6.2.7). |
| Hack | The command `Hack`: spends resources at a data centre to slow the research of one other player for a number of rounds. |
| Hack drag | The slow-down of a hacked player's research while a hack is active: 300 per mille (proposal) times (1 minus the victim's resistance), a share of research ticks that are skipped. Derived from `PlayerResearch.hackedUntil`; the drag itself is not stored. |
| Era VI / Digital Age | The sixth era: cost factor 1500 (proposal), **41 technologies in all six branches** (economy 6, science 9, land 7, defence 6, naval 6, air 7), opened by 13 of the 21 technologies of era V plus its key technology `radar` (thresholds in Appendix E); it has no key technology of its own, because no seventh era is planned (6.8, A-31). |
| Wonder | A landmark building that each player may build once (the existing `landmarkTypes` rule: great library, arena, granary, lighthouse); the Manhattan Project (6.2.6) and the space centre (6.8 idea 6, stage 14) are two more. |
| Carrier / airbase | A `carrier` is a ship that anchors the fuel of its owner's aircraft, but only for its **hangar** seats (`UnitSpec.hangar`, `AirRules.carrierSeats`); it does not heal, train or carry land units (6.2.9). |
| Capability | A field of `UnitSpec` (role, stealth, detects, expendable, splash, missile class, hangar, runway, amphibious) that rules and AI read instead of switching on a type. |
| `ArsenalSkill` | The one new difficulty dial of the rule-based AI (`none`, `basic`, `advanced`; `AiProfile.arsenal`): Very easy and Easy `none`, Medium `basic`, Hard, Very hard and the Adaptive AI `advanced`, and so does the development profile `AiLevels.hardNext` (`AiDifficulty.mediumNext`, not offered to the player) (6.5); a difficulty gradient like `TacticsLevel`, not a feature switch; added in stage 0 (D-27). |
| Historic ladder | The unit types and the 22 technologies of the eras I to V that make the scenarios plausible (legionary to main battle tank, with the aircraft ladders, 6.10, D-28, D-32, D-33). |
| Chapter | The sum, per resource, of the scaled costs of the 39 ordinary technologies of era VI (all of era VI except `agi_1` and `agi_2`); the AGI costs three times it: `agi_1` 1 x and `agi_2` 2 x (D-29, D-36). |
| AGI (`agi_1`, `agi_2`) | The two technologies at the end of era VI (branch science, display names "AGI I" and "AGI II"). `agi_1` requires the 39 other technologies of era VI, `agi_2` requires `agi_1`. Their cost is not a table row: it is a share (`Technology.chapterCostShare`, 1 and 2) of the sum of the era's ordinary technologies, so together exactly three times the chapter. `agi_1` also saves 2 rounds of every research; `agi_2` has no stat effect, its effect is the research victory. Neither can be traded, stolen or found (`Technology.tradable`). |
| Research victory | The ending of a game when a player who is still in has completed `agi_2` and the option `GameSetup.researchVictory` is on (default; switchable only in the free game; always on in a scenario). The player(s) who completed `agi_2` win; their allies do not (an alliance does not share the research victory, D-36, unlike the conquest ending); several players that complete it in the same round all win. It is derived in `GameState.isGameOver`, never stored; `GameState.victoryKind` names it (`research`, against `conquest`) for the game-over dialog. |
| Research race | `ResearchRules.raceOf(state)`: per player the AGI stage reached and the rounds left of a stage that runs; derived, not fogged (like the score), shown in the HUD and read by the AI. |
| Hangar seat | One place of a carrier for an aircraft that has no land airfield in its fuel range (`UnitSpec.hangar`, 5 for the carrier, plus one per two levels of the navy mastery, `MasteryRules.hangarBonus`). Seats are handed out to the nearest carrier in range that has one free, the aircraft with a single carrier in range first and then in unit-id order (`AirRules.carrierSeats`); an aircraft without a seat is out of fuel range. Nothing is stored. |
| Runway | The property `UnitSpec.runway` (true for the transport plane): the unit loads and unloads ordinary troops only on a tile with an own airfield (`ActionError.noRunway`). The transport helicopter has no runway and sets troops down on any free walkable tile within the passenger's `dropRange`. |
| Amphibious unit (marines) | A unit with `UnitSpec.amphibious`: stepping ashore from a boat costs it one action instead of all of them (`NavalRules.disembark`), so it may attack on the round it lands. |
| Missile submarine | The stealth submarine `missileSubmarine` with a long-range strike of its own (range 12, `missileClass` cruise): the strike is its ordinary attack, with the interception of 6.2.6 and the two rounds of exposure after it; it carries no missile units, never fires a nuclear warhead and needs no launch command (D-32, ADR-012). |
| ICBM | The `icbm` missile unit (range 50, ballistic class, conventional): trained and fired at a missile silo like the other missiles; the longest strike: range 50 reaches a rival at the near and the medium start distance (20 and 44 tiles) and not at far (80) (D-32). |
| Aircraft ladder (propeller, jet, stealth; strategic bomber ladder) | The generations of fighters and bombers by range (`UnitSpec.fuel`, proposal): fighter 8, jet fighter 12, stealth fighter 14; bomber 10, jet bomber 14, stealth bomber 18; the heavy bomber (the strategic bomber, fuel 12) and the airship (era IV, fuel 14, the number of the jet bomber by coincidence) stand outside both the ladder and the upgrade chain (6.3, 6.2.12). |
| Stride (`Technology.landStride`) | The number of steps a land unit walks for one action: 1 normally, 2 with `exoskeletons` (D-34). A unit with `a` actions walks `2a` tiles, an odd last step costs a whole action, and building, harvesting and engineering are not affected. Derived from the owner's research (`ResearchRules.landStride`, the greatest value of the completed technologies), never stored; applied by `PathFinder`, `MovementRules.moveUnit` and the helper `MovementRules.reachBudget` (ADR-013). |
| Successor (`UnitSpec.successor`) | The next generation of a unit type in its chain (the musketeer is the successor of the legionary), or null. 16 types have one (6.2.12); it is a constant of the table, not a property of the owner's era. |
| Upgrade path | A chain of unit types joined by `successor` (eight chains, 24 types, 16 links). A unit moves along it with `UpgradeUnit` for half of the difference of the list prices and keeps its id, its experience and its share of health; the older types are hidden from the training list once the successor can be trained there (D-37). |
| List price | The per-resource cost of a unit type as its trainer's table gives it (`Barracks._unitTypeCosts`, `Harbour._costs`, `Airfield._costs`), before the level, technology, housing and lighthouse discounts; the upgrade price is half the difference of two list prices (`UnitUpgradeRules.listCost`, `price`). |
| Scenario-neutral content | The rule that every unit, technology and building exists in every game: a scenario only chooses its start era and seeded research, never unlocks or locks a unit, and a unit that does not fit a scenario stays (D-24, C-13). |
| Scenario fit | The check of 6.10 that a scenario's era, seeded research and the central roster together give every role the scenario needs; tested by `scenario_fit_test` (section 17). |
| Free area / conflict zone | The parallel-work classification of files (section 3). |

## 6. The concept

### 6.1 Overview

The concept has **seven building blocks** that stack on each other. Each block is a separate set of tables and one small
rule object, so each can ship on its own (section 16).

```
 Block A  Counter system   CombatRole + CounterTable        -> combat, preview, AI estimates
 Block B  Stealth          Stealth/detects + StealthRules    -> fog filter, border exception, expulsion, AI view
 Block C  Era VI           EraRules row + 41 technologies    -> content gate for blocks D, E; drones, autonomous vessels, spies; AGI I and II and the research victory
 Block D  Cyber            Hack command, hack drag, data centre, cryptography
 Block E  Strike           expendable missiles (V-2 to ICBM), the missile submarine, missile defence, nuclear weapons
 Block F  Historic ladder  the scenario units and 22 technologies of eras I to V, gas, carrier hangar, transport runway, marines, the aircraft and tank ladders   -> scenario fit (6.10); uses A, B
 Block G  Upgrade path     UnitSpec.successor + UnitUpgradeRules  -> UpgradeUnit, hidden training lists, UnitUpgradeModule: old armies stay useful (6.2.12); uses F
```

The **capability model** is the one structural idea. Today `UnitSpec` describes numbers; the new fields describe what a
unit *is* for the rules. Rules and AI read the fields and never switch on a `UnitType`:

| Field on `UnitSpec` | Type | Read by |
|---|---|---|
| `role` | `CombatRole` | `CounterTable` (damage, preview), `CounterPicker` (AI), the unit panel; `MasteryRules.lineOf` stays a table per type (a test ties the two together) |
| `stealth` | `Stealth?` (`medium`, `signature`) | `StealthRules` (concealed set, used by `Perception`), `TerritoryRules` (covert crossing: only whether it is set) |
| `detects` | `Map<StealthMedium, int>` (range) | `StealthRules` (detector sources) |
| `expendable` | `bool` | `CombatRules.attack` (the attacker is consumed by its attack), `MasteryRules` test (no line needed) |
| `splash` | `int` (radius, default 0) | `CombatRules` (area damage; nuclear warhead, drone swarm, rocket launcher, gas artillery) |
| `missileClass` | `MissileClass?` (`cruise`, `ballistic`; default none) | `StrikeRules.interceptionFactor` (6.2.6): the five missile units and the missile submarine's own strike |
| `hangar` | `int` (default 0; 5 for the carrier) | `AirRules.carrierSeats`, `AirRules.fuelSlack` and `AirRules.inFuelRange`: a unit with `hangar` above 0 is an airbase with that many seats, plus the mastery bonus (6.2.9, D-30); it **replaces** the earlier bool `carriesAircraft` |
| `runway` | `bool` (default false; true for the transport plane) | `NavalRules.embark` and `NavalRules.disembark`: the aircraft loads and unloads ordinary troops only on a tile with an own airfield (`ActionError.noRunway`, 6.2.9, D-31) |
| `amphibious` | `bool` (default false; true for `marines`) | `NavalRules.disembark`: the unit keeps `actionsLeft - 1` after stepping ashore instead of 0 (6.2.9, D-33) |
| `successor` | `UnitType?` (default null; 16 rows, stage 16) | `UnitUpgradeRules` (the upgrade, its price, the hidden training entries), the unit card and the army overview, `UnitUpgradeModule` (6.2.12, D-37); a plain table value, never derived from the owner's era (A-37) |

Defaults make every existing unit unchanged (`CombatRole` set per type in stage 0, `stealth` null, `detects` empty, `expendable`
false, `splash` 0, `missileClass` null, `hangar` 0, `runway` false, `amphibious` false, `successor` null). There is **no** `autonomous` field: the drones, the sea drone and the unmanned submarine are ordinary units
with a low upkeep number in their spec (6.2.7), and no committed idea needs the field (the EMP and `blackout` are not built, 6.8). Detection also comes from
**buildings** (a table keyed by `BuildingType`) and from **technologies** (`Technology.detectionBonus`). `Technology` gets three fields for the cyber
and detection rules (`detectionBonus`, `hackResistance`, `enablesHack`) one for the exoskeletons (`landStride`, 6.2.11) and two for the research victory (`chapterCostShare` and `tradable`, 6.2.10).

**Eras after the change** (proposal; the technologies are in 6.3; **31 + 51 = 82 unit types and 59 + 63 = 122 technologies** in the end; the number
in brackets is the size of the era, and `ceil(0.6 x size)` of it opens the next one: 9, 10, 8, 11 and 13):

| Era | Name | Content of this concept |
|---|---|---|
| I (14) | Antiquity | legionary, galley (with the harbour of `seafaring`) |
| II (16) | Middle Ages | pikeman (counter to cavalry), war elephant, catapult |
| III (12) | Gunpowder Age | partisan (guerrilla) |
| IV (18) | Industrialisation | machine-gun team, submarine (first stealth unit), spy, motorised infantry, armoured car, howitzer, gas artillery with its counter technology, airship |
| V (21) | Modern | anti-tank gun, tank destroyer, mobile flak, mobile radar, destroyer and sonar, attack, ASW and transport helicopter, V-2 rocket with the first missile silo, light tank, heavy tank, mechanised infantry, self-propelled gun, rocket launcher, marines, the jet generation (jet fighter, strike fighter, jet bomber, heavy bomber), the carrier with its hangar, the transport plane with its runway |
| VI (41, new) | Digital Age | Internet, cryptography, hacking, AI, drones and drone swarms, autonomous vessels, stealth aircraft, special forces, nuclear submarine, missile submarine, cruise, ballistic and intercontinental missiles, missile defence, nuclear weapons, main battle tank, SAM launcher, space programme, **AGI I and AGI II with the research victory** |

The era of a unit is the era of the technology that unlocks it, and its **stage** is the one in the table of 6.3 (so `gasArtillery` is an era IV unit of stage 11, `mobileRadar` an era V unit of stage 5, the partisan an era III unit of stage 10, and the era VI row spans stages 3 to 15). The 51 new unit types per era are I 2, II 3, III 1, IV 8, V 20 and VI 17; the units that exist today (the rider, dragoon, musketeer, cannon, tank, fighter, bomber and the others) are not listed.

**What the owner's later decisions of 2026-12-20 add to the first design** (all numbers are proposals; the rules are in 6.2, the rows in 6.3):

1. **AGI and the research victory (D-29, 6.2.10).** Two technologies close the science branch of era VI; together they cost three times the
   whole chapter; the second ends the game: the player(s) who completed `agi_2` win, their allies do not, and several players that complete it in the same round all win (D-36). On by default, switchable off in the free game only; every
   scenario plays with it on.
2. **Carrier hangar (D-30, 6.2.9).** A carrier supports 5 aircraft as their fuel anchor; every second level of the navy mastery line adds a seat.
3. **Transport helicopter and transport plane (D-31, 6.2.9).** The helicopter carries 2, flies 6 tiles from its base and sets troops down
   anywhere; the plane carries 4, flies 10 and needs an airfield to load and unload ordinary troops.
4. **Heavy bomber, missile submarine, ICBM (D-32, 6.2.6).** The missile submarine is a stealth submarine with its own strike of range 12 (no cargo,
   no new command, ADR-012); the ICBM is the missile of range 50 for the silo.
5. **Eight units of the owner's reference list (D-33, 6.3):** tank destroyer, mobile radar, marines, mechanised infantry, self-propelled gun, ASW
   helicopter, strike fighter, SAM launcher, with the one new technology `amphibious_warfare`; every other entry of the list is already in the
   catalog or deliberately not built (6.7).
6. **The aircraft and tank ladders** (the owner's wish for a light tank and for propeller, jet and stealth generations; the light tank's 9 actions and the propeller names are decided, D-35):

| Ladder | Rungs (the range of an aircraft is its `fuel`; proposals) | What separates the rungs |
|---|---|---|
| Fighters | `fighter` (propeller, fuel 8) -> `jetFighter` (fuel 12) -> `stealthFighter` (era VI, fuel 14); `strikeFighter` (fuel 11) is the ground attacker beside them | each generation flies farther; the jet is fast (a9), the stealth fighter is hard to detect |
| Bombers | `bomber` (propeller, fuel 10) -> `jetBomber` (fuel 14) -> `stealthBomber` (era VI, fuel 18, the longest reach of any aircraft); `heavyBomber` (propeller, strategic, fuel 12) and `airship` (era IV, fuel 14) stand beside the ladder, outside the upgrade chain (D-38) | tougher (heavy), faster (jet), unseen (stealth) |
| Armour | `armouredCar` (a5, 10/5/80) -> `lightTank` (a9, r2, 15/5/90) -> `tank` (a3, 24/12/160) -> `mechanizedInfantry` (a4, 15/9/120) -> `heavyTank` (a2, 34/13/220, D-60) -> `mainBattleTank` (era VI, a3, r2, 36/13/240, D-95); `tankDestroyer` (a4, r2, 24/8/150) is the mobile anti-armour hunter | speed falls and armour grows up the ladder; the light tank is the fastest land unit of all (9 actions, three times the tank's, D-35) |

The display names `fighter` and `bomber` become "Propeller Fighter" and "Propeller Bomber" so that the three generations read in the unit lists, and the `galleon` is displayed as "Battleship" (data only, ids unchanged; decided by the owner, D-35).

### 6.2 Rules

All numbers in this section and in 6.5 are proposals (the tuning table is 6.3, the method is section 17); the rules are the design.

#### 6.2.1 Counter system

1. Every `UnitSpec` has a `role` (`CombatRole`, **19 values**: `footman`, `pikeman`, `ranged`, `machineGun`, `antiArmour`, `cavalry`,
   `siege`, `gas`, `armour`, `helicopter`, `fighter`, `bomber`, `drone`, `warship`, `escort`, `submarine`, `infiltrator`, `missile`,
   `none`; `none` for civilians, commanders, scouts, transports, the virtual tower, the unarmed detectors). The 31 types of today get
   their role in the table of 6.3 (stage 0); each of the 51 new types gets its role in the stage that adds it (the table of 6.3 has
   one row per type; the only new role of the historic ladder is `gas`, 6.2.8, D-28; the war elephant is a `cavalry` unit and the
   partisan an `infiltrator`, decided by the owner, D-35; the 13 units of the owner's later decisions add no role at all, rule 11). The counter table covers combat units only.
2. `CounterTable.factor(attackerRole, defenderRole)` returns a double, 1.0 by default. The table is one flat list indexed by
   `attacker.index * roles + defender.index`, built once from a short list of entries **named by role** (so the declaration order of the enum carries no meaning, and `counter_table_test` states its expectations by role name, never by index; Appendix D; the repository prefers index lists to hash
   look-ups on hot paths).
3. **No counter-attack.** Combat has no counter-attack: whoever strikes first deals all its damage (`tactics.dart:19`). A factor is
   therefore the damage factor of *one strike*. "A pikeman holds off cavalry" means: cavalry that attacks pikemen deals x0.6, and
   pikemen that strike first deal x1.6 to cavalry. Who comes into range first stays the tactical game; the table makes it matter
   what you meet. `tool/counter_matrix.dart` therefore fights stacks of equal cost with alternating first strikes and averages
   both starting orders.
4. **One function, four readers.** `CombatSystem.attackDamage` multiplies the raw damage today by
   `attacker.spec.strongAgainst[defender.spec.domain] ?? 1.0`. After the change it multiplies by
   `CounterTable.matchup(attacker.spec, defender.spec)`, defined as `min(maxMatchup, domainFactor * roleFactor)` with
   `maxMatchup = 2.5` (proposal). **Existing domain factors stay** (D-02); the cap prevents a double counter such as a fighter
   against a bomber from reaching x3 or more. All four places that read `strongAgainst` today call it (stage 0):
   `CombatSystem.attackDamage` (`combat_system.dart:48`), `AttackBreakdown` (`attack_breakdown.dart:117`, the preview that
   re-implements the formula), the AI's kill estimate (`tactics.dart:226`, whose damage cache key already holds both unit types, so the role pair needs no new part; the stealth strike of 6.2.2 rule 9 adds one bit) and the
   air target scoring (`air_module.dart:229`). With an empty table `matchup` equals today's factor, so stage 0 changes no game
   (determinism script identical); the table values arrive in stage 1 and change today's fights on purpose (D-17).
5. The attack preview shows the matchup as its own line ("Counter: x1.6"). A test asserts that preview and damage agree for every
   pair of unit types; it is new (today the two are separate implementations, C-10).
6. Armour and defence techs, mastery, veteran rank and events stay multiplicative as they are; the matchup is just a replacement
   of the `kind` factor.
7. **No-dominator rule**, checked by a test over the *unit* types (section 17), because the domain factors count as well as the
   role table. **"Armed" is defined once, here, and every other rule and test of this concept uses this definition**: a unit type
   is armed iff `attack > 0`, except `commander` and `virtualTower`, which are named in the test by their type (not by a flag; the
   mastery test of today exempts the commander by name, `test/mastery_test.dart:88`). (a) For every armed, non-expendable
   unit type whose role is not an exempt role there is at least one unit type whose `matchup` against it is at least 1.3 (its counter); (b) no
   unit type has a `matchup` of at least 1.3 against more than half of the other armed unit types. **Exempt roles** (exempt from (a)) are the
   roles `infiltrator`, `missile` and `none` (their counters are detectors and missile defence, principle 3). Roles whose counter
   comes only through a domain factor are named in 6.3 (the fighter is countered by flak, air x2.0 to x2.5; the escort by the patrol
   bomber, water x2.5). The sibling test of 6.3 uses the same definition of "armed" and its own explicit list of **exempt types** (types that the definition leaves out; not the exempt roles above): "armed, not expendable, not exempt implies
   a role other than `none`, a mastery line and a veteran group". The `gas` role (6.2.8) is fragile (defence 2, health 70) and its
   counters are the armour role (x1.3) and the cavalry role (x1.4) in the table of 6.3, so rule (a) holds for it.
8. **Units unlocked by existing technologies where that is natural** (no new technology for them): mobile flak by `anti_air`,
   the catapult by `siege_crews`, the howitzer by `heavy_ordnance`, the transport helicopter and the ASW helicopter by `rotorcraft` (itself
   new, in stage 1), the tank destroyer by `anti_tank_weapons`, the mobile radar by `radar`, the light tank, the mechanised infantry and the
   self-propelled gun by `armoured_warfare`, the jet bomber and the strike fighter by `jet_engines`, the SAM launcher by
   `integrated_air_defence`; every other new unit comes with a new technology of its own (6.3, 6.2.4 rule 1). The owner's later decisions
   add exactly four technologies beside the AGI pair: `strategic_bombing` and `amphibious_warfare` (era V) and, in era VI,
   `submarine_launched_missiles` and `intercontinental_missiles` (6.3); `exoskeletons` and `rotorcraft` belong to the first design and the 20 of D-28, and D-34 only gave `exoskeletons` its effect. Whatever is added exists in every
   game (D-24): a scenario never unlocks or locks a single unit, it only starts in an era with seeded research (scenario concept
   D-81); a unit that does not fit a scenario simply stays available to the player who researched it.
9. **Entries between today's roles** are marked with a dagger in 6.3. They change fights between units that exist today, which is
   the point of the stage: they ship with the table in stage 1 (Q-16 asks whether to keep them all). The entries of the new roles
   come with the stage that adds the role (`gas`, stage 11).
10. **Area attacks (`splash`).** `UnitSpec.splash` (int, default 0) is the radius, in Manhattan tiles, of an area attack. The attack
    is aimed at one target as today (range, line of sight, `CombatSystem.canHit`, the stealth rules of 6.2.2 all apply to the aimed
    target); then every **other** unit within the radius of the target tile that belongs to a player the attacker's owner is
    **at war with** takes `splashShare` (proposal 0.5) of the damage that `CombatSystem.attackDamage` gives for that unit
    (the counter matchup, techs and veteran rank are those of the attacker against *that* unit). Own units, allied units, units of
    players at peace and units that are aboard a boat (`state.isEmbarked`) are never hit (the boat is); buildings are never damaged by `splash`. Concealed enemy units inside
    the radius are hit and exposed (an area effect is not targeted, 6.2.2 rule 8). Three units use it: `droneSwarm` (radius 1,
    6.2.7), `rocketLauncher` (1) and `gasArtillery` (1, 6.2.8). The nuclear warhead (radius 2) has its own flat rule and hits every
    player (6.2.6 rule 3). One function lists the affected units, `CombatSystem.splashTargets(state, attacker, target)`, and the
    attack, the preview line ("also hits 3 units") and the AI's kill estimate all call it (C-10); a test asserts that the preview
    and the damage agree for every splash unit. `splash` changes no existing unit (default 0).
11. **The units of the owner's later decisions use the existing 19 roles** (D-32, D-33; no row of the counter table is added or changed). The
    table is keyed by the pair of roles only (`attacker.index * roles + defender.index`, rule 2), so the *domain* of a unit never enters the
    key; the domain enters through `strongAgainst` and `hitsAir`, which `matchup` multiplies in (rule 4). The assignment is: `tankDestroyer`
    `antiArmour` (the anti-tank gun's row: x1.8 against armour, weak against footmen and machine-gun teams, which is what makes a
    mobile anti-armour unit fragile against infantry); `mechanizedInfantry` `armour` (the tank's row; the anti-tank gun and the attack
    helicopter are its counters); `selfPropelledGun` `siege` (the cannon's row, with range 5 and three actions); `samLauncher` `ranged` with
    `hitsAir` (the mobile flak's row, range 6); `marines` `footman`; `strikeFighter`, `heavyBomber` and `jetBomber` `bomber` (the fighter
    row x1.5 and flak are their counters, as for the bomber); `missileSubmarine` `submarine` (the submarine's row: x1.6 against warships,
    weak against escorts, so the destroyer hunts it); `aswHelicopter` `escort`; and the three that need no explanation: `lightTank` `armour` (the tank's row), `icbm` `missile` (the missile row) and `mobileRadar` `none` (unarmed). That makes the 13. **Honest note on the ASW helicopter:** it is an *air* unit
    with the *sea* role `escort`. Because the key holds no domain, it gets the whole `escort` row in both directions: it deals x1.8 to
    every submarine, and the roles that are strong against `escort` (the `warship` row, x1.1) would hit it by that factor, but only a
    unit that may shoot at aircraft (`hitsAir`: the flak cruiser, the mobile flak, the SAM launcher, the fighters) can hit it at all
    (`CombatSystem.canHit`), and for those the domain factor (x2.0 to x2.5 against air) dominates the x1.1. So the role is right for what it
    does and harmless for what it suffers; the aircraft counters (fighters, flak, SAM) are the domain factors, as for every aircraft.
    **The cap and the SAM launcher:** its `strongAgainst` air is set to **x2.5** in the data (decided here, the same as the mobile flak and equal to `maxMatchup = 2.5` of rule 4, so no number is dead and the cap cuts nothing); against a fighter or a
    helicopter, whose role entry for `ranged` is 1.0, it deals x2.5 like the mobile flak; its edge over the mobile flak is range 6
    against 3 and attack 14 against 8, not a higher factor.

#### 6.2.2 Stealth and detection

1. `Stealth(medium, signature)`: `signature` is a small integer (1 to 4); a higher value is harder to detect. There are three
   media: `submerged` (the four submarine types: `submarine`, `nuclearSubmarine`, `unmannedSubmarine` and `missileSubmarine`; it needs water),
   `lowObservable` (the stealth aircraft, which fly the farthest of all aircraft: stealth fighter fuel 14, stealth bomber fuel 18, 6.3; the reconnaissance and combat drones) and `infiltrator` (spy, special forces and partisan:
   they walk on land, so their detectors are the units next to them and the city centres, rule 13). The detection rule below is
   D-06.
2. A **detector** is a unit with `UnitSpec.detects[medium] = base range`, or a building listed in the building detection table
   (6.3). The technologies of the detector's owner add `bonus(medium)`, the sum of `Technology.detectionBonus[medium]` over its
   completed technologies; the bonus is added to the base range of **every** detector of that owner.
3. A detector at distance `d` from a stealth unit of the same medium detects it iff
   `d <= max(1, baseRange + bonus - signature)` (the distance is Manhattan, the one `Vision.sees` uses). A unit adjacent to the
   stealth unit always detects it. The worked ranges are in the table of 6.3.
4. Detection is **shared by the side** (`Vision.sideOf`: the player, its allies and, with deep diplomacy, the partners of a
   sight-sharing deal).
5. A stealth unit is **concealed from player P** iff P's side did not detect it, its owner is not on P's side, and it is not
   exposed. A unit of P's side is never concealed from P.
6. A stealth unit is **exposed** after it attacks (R-08), after a mine or an area effect hit it, or after it bumped (rule 10):
   `CombatCapability.exposedRound = state.turn + exposeRounds` (proposal `exposeRounds = 2`, so it is exposed in the round of
   the event and in the next one), and it is exposed while `state.turn < exposedRound`. The field sits next to `guardRound`,
   which has the same shape (a round number, default 0 = never, read from JSON with `?? 0`). **An unarmed stealth unit** (the `reconDrone` and the `spy` have no `CombatCapability`) **cannot be exposed**: a mine or an area effect only damages it, and it stays concealed.
7. **One filtered perception.** `Perception.of(state, P)` and `PerceptionTracker.of` return the state **without the units
   concealed from P, whether fog of war is on or off**; when no unit on the map is concealed from P they return what they return today (fast path: the real state itself with fog off, the same fog state as before with fog on). **With fog off the filtered state also carries who is still in** (review pass 4, finding 9): it is `real.copyWith(units: filtered, playersIn: Perception._playersIn(real))`, as the fog path already does (`fog_of_war.dart:236`), because `GameState.isEliminated` trusts `playersIn` when it is set (`game_state.dart:534-535`) and otherwise derives elimination from the units and bases of the state it is asked on; without it a rival whose only forces are concealed units and who has no base would read as eliminated in the AI's view, and `activePlayerIds`, `isGameOver` and `winnerIds` would differ from the real game. Elimination is public (the scoreboard), so hiding it would be wrong. That one call is what everybody reads: the UI (`game_screen._known`, `screens/game_screen.dart:266`, skips it with fog off today:
   one line, a coordination item; the three places of the HUD that read the units of other players on the real state,
   `Stats3D._standing` (`ui3d/hud/stats_3d.dart:612`, the unit and army counts), `ForeignCard3D.objectsAt`
   (`ui3d/hud/foreign_card_3d.dart:51`, the card of a tile) and `Diplomacy3D.fightersOf` (`ui3d/hud/diplomacy_3d.dart:222`, the
   army count of the war question), switch to the filtered state, and PR 2.2 greps the app for any other read of foreign units on the
   real state, Appendix C), every agent (`AgentSession.state`, so `AiView`, the 66 direct `state.units` reads in the
   rule-based modules and the neural features need no change of their own and cannot see a concealed unit), and the tracker
   (C-11). Nothing else filters. Concealment is a detection layer on top of sight, not a part of fog (D-03, D-18). The REST
   `/state` returns the real state of the game (a trusted, omniscient interface like the recorder; a per-player state is Q-19).
8. **Targets and automatic fire.** Rules that choose a target on the *real* state call `StealthRules.isConcealed` for the
   shooter's side: a player cannot target what is not in its perception, so `CombatRules.attack` on a tile where the attacker's
   side sees no unit gives `ActionError.nothingToAttack`. **Tower, fortress and flak fire at round end**
   skips units concealed from the tower owner's side and does not expose them: a tower sees what its owner's side sees, so a
   detector next to the tower is what makes the fire work. `TurnService._processTowerAttacks` only loops over the buildings and calls
   `performAutoAttack`; the targeting lives in the tower classes (`models/buildings/defensive_tower.dart`: `performAutoAttack`,
   `stackAt`, `targetTile`; `flak_tower.dart`: its own target choice), so **the filter goes there**: `performAutoAttack` computes
   `StealthRules.concealedFrom(state, Vision.sideOf(state, ownerID))` once and hands the set to `stackAt` and `targetTile` as an optional
   parameter (default empty); `turn_service.dart`, a conflict zone of the scenario session, is not touched. Area
   effects (mines, splash, nuclear blast) hit concealed units too, since they are not targeted; a unit hit this way is exposed
   (rule 6). A mine hits a boat only at war (rule 11). **Other readers of the real state.** `EraRules.visibleRivals`
   (`rules/era_rules.dart:204-223`) counts a rival as seen when one of its units stands in the viewer's sight; it reads
   `state.units` of whatever state it is given, and on the real state a submarine inside a neighbour's sight would let that
   neighbour research faster (`catchUpOf`) and compare eras with the submarine's owner (`features.dart:304` and `:316`,
   `diplomacy_module.dart:529`, `tool/play.dart:570`). Its loop over the units therefore **skips the units concealed from the
   viewer's side**, computed once per call by the same `StealthRules.concealedFrom` (a rival is still seen through its
   buildings in sight and through the sharing of research, as today); with fog of war off it returns every rival as it does now.
   A grep of the rule code for other reads of `state.units` that decide something for a *player* (not for the game) belongs to the
   review of every stage that adds a stealth unit (6.9).
9. **Stealth strike** (called "ambush" in earlier drafts; renamed because it is no ambush) is defined on public state, so the
   preview cannot leak a detector: a stealth unit that is **not exposed** (`state.turn >= exposedRound`) deals
   `stealthStrikeFactor` (proposal x1.25, flat) with its attack, whether or not the target's side happens to see it, and the
   attack exposes it (rule 6). A unit that attacked in round t is exposed in t and t + 1, so it gets the factor again only for an
   attack in round t + 2 or later: **at most every second round**, and a unit that sits next to a detector gets it just the same.
   The factor is a small, flat reward for the stealth unit that holds fire between its blows; it replaces a rule that would have
   leaked the position of a detector. One line in `CombatSystem.attackDamage` and one in `AttackBreakdown.of` (C-10); the AI's
   damage cache (`tactics.dart`, key built at `:202-206`) gets a "stealth strike" bit. `tool/counter_matrix.dart` models it
   with alternate rounds (a stack that strikes in every round has the factor with its **first** strike only, because every strike exposes it for two rounds
   and renews the exposure; one that holds fire for a round has it again: the tool plays the first kind, the conservative reading, PR 2.0), so the cross-check (a) of 6.3 sees it. A stealth unit may only attack a player it is at war with
   (6.2.3). **Sabotage** needs no rule of its own: `specialForces` (stage 5) has `buildingDamage` 3 and `captures` false (it cannot capture a building), so it is a
   siege unit for `CombatRules.attack` (`unit.isSiege`, `unit.dart:72`) and an attack on an enemy building goes the ordinary way
   (`_ramBuilding`, or `_attackDefensive` for towers, fortresses and city centres, with `CombatRules.damageToBuilding`): war only,
   the attack exposes the saboteur (rule 6), and it needs no new command. A saboteur reaches the building by a covert crossing
   (6.2.3) and by the bump rule; the stealth rules of this section decide whether anyone sees it on the way. The AI modules that
   leave out siege units (`isSiege`) also leave out `specialForces`; only `CovertModule` plays it (6.5).
10. **Bump.** Today only a unit of a player **at war** blocks the path finder, and only inside its layer (an aircraft blocks aircraft,
    everything else blocks the ground and water layer, `path_finder.dart:996-999`); a unit at peace never blocks. The bump keeps exactly
    that scope: **only at war and only inside the layer**. What changes is **which units the path finder lets block**
    (ConceptBorder D-23 reworded: detection never decides which land is closed; it decides only which units block, and the
    round-end consequences):
    - The blocker predicate `blocks(u)` of the `_Context` constructor (`path_finder.dart:980-1000`) also **leaves out a unit that is
      concealed from the mover's side**, `StealthRules.concealedFrom(state, Vision.sideOf(state, unit.ownerID))`. The set is worked out
      once per context and only when a stealth unit of a player at war with the mover and of the mover's layer stands on the map (one
      scan over `state.units` that a game without stealth units answers at once), so ordinary moves pay nothing; a submarine does not
      bump into an aircraft. The searches therefore route through such a tile as through a free one, and `PathFinder.blocked`
      (`:53-54`), which reads the same blocker set, answers **free** for the target tile: `MovementRules.moveUnit` does not refuse the
      move with `ActionError.occupied` (`movement_rules.dart:41-43`), so **no refusal reveals the unit**, and `validMoves` contains the tile (the preview shows it like any free tile: a different preview would reveal the unit; a move that bumps ends on the last free tile, so the unit stops short of the tile it showed).
    - Cache keys: a context whose concealed set is not empty depends on the round (an exposure ends) and on the research of the
      sides (a detection bonus), which `_sameWorld` (`path_finder.dart:907`) does not compare (it compares the unit and building lists,
      the diplomacy and the map by identity). Such a context is therefore also keyed on `state.turn` and on the identity of
      `state.research`, and it does not take over the previous blocker set through `_sameBlockers` (`:1079`); a context with an empty
      set behaves exactly as today. The reach-reuse test (`:961-964`) already compares the blocker sets, so reach searches stay exact.
      The route memo stays keyed without units, today's accepted approximation within one AI turn.
    - `MovementRules.moveUnit` then checks **every tile of the route** for a concealed enemy unit of the mover's layer, the way it
      checks mines (`movement_rules.dart:58-92`): the mover stops on the **last free tile** (if the first tile of the route is
      occupied it stays where it is), its remaining actions are spent, and **both units are exposed** (rule 6), except that **an unarmed concealed unit** (the `spy`, the `reconDrone`: no `CombatCapability`, so no `exposedRound`) **is not exposed by a bump**:
      the mover that stops beside it detects it by adjacency (rule 3), which is all the bump gives it. The move
      **succeeds** (it ends early: no error). The mover learns that something was there only by its own stopping, which costs it
      its move and exposes a concealed mover: it is scouting, not a free scanner, and the only way to learn that an enemy unit is
      there without a detector.
    - On the **perception state** of an AI (`AgentSession.state`) the concealed unit is already absent from `state.units`, so the
      move there is an ordinary move onto free ground; the real state decides when the command is executed.
    - At peace a concealed unit is passed like a visible one, so the bump is **not** a way to find an intruder at peace (detectors
      are, 6.2.4); two concealed enemy units on one tile are the same case (Q-15).
    - Cases of `stealth_attack_test` (section 17): (i) a move onto a tile with a concealed enemy at war is accepted, ends on the last
      free tile and exposes both units; (ii) a move through such a tile ends before it; (iii) `validMoves` contains the tile; (iv) at
      peace the unit is passed like a visible one and nothing is exposed; (v) on the perception state the move is an ordinary move;
      (vi) a cached context is not reused after `state.turn` passes `exposedRound`, and (vi-b) a context with a non-empty concealed set is not reused across a round boundary or a change of `state.research` even when its blocker set is equal; (vii) a first-tile bump leaves the mover where it was
      with no actions left (**found by implementing, PR 2.2: this case cannot arise**: the first tile of a route is next to the mover, and a unit next to a stealth unit always finds it, rule 3, so a unit there is a visible enemy that blocks like any other and the move is refused with `occupied`; the branch stays in `MovementRules.moveUnit` as a guard, and `stealth_attack_test` pins the adjacency instead); (viii) a bump into an unarmed concealed unit (a spy) exposes only the mover, and the mover, now adjacent, sees the spy.
11. **Mines** (`state.mines`, hidden from other players today by the UI, `game_state.dart:69`, the precedent for hidden things)
    hit a naval unit only when its owner is **at war** with the mine layer (`movement_rules.dart:69`), so they are **no counter to a
    covert crossing at peace**; they matter once war has been declared. A submerged unit is then hit like any other boat (proposal)
    and exposed; the mine layer's player learns the position through the existing mine message. At war a mine field is the
    cheapest counter of a submarine in the early game.
12. **No cargo.** Stealth units have `capacity` 0 and cannot be carried (Q-14). The land ones (`spy`, `specialForces`, `partisan`)
    could step on a boat, so `NavalRules.embark` (`naval_rules.dart:118-175`, embark and disembark) refuses them with the existing `wrongUnitType`
    (next to its refusal of ships and aircraft) and `MovementRules.boardableBoat` (`movement_rules.dart:116`) returns null for them
    (a new line in the boardable-boat test): a partisan is not ferried across a closed sea by a galley or a transport, which would
    be a covert crossing without the flag. Two other refusals still name a unit on a tile, `NavalRules.disembark` through `canLandOn`
    (`naval_rules.dart:165`) and the dam and barrier placement of `EngineeringRules` (`engineering_rules.dart:80-82`): they answer
    `occupied` for a concealed unit on the target tile, which is the same information as a probe move and is accepted (6.6).
13. **Infiltrators on land** (`spy`, `specialForces`, `partisan`). The medium is `infiltrator`; the only detectors are a unit
    adjacent to the infiltrator (rule 3), a city centre (base 4) and the owner of `counter_intelligence` (+2 on every detector of
    that owner). With signature 1 the partisan is found by a city centre from 3 tiles away (from 5 with `counter_intelligence`),
    the spy and the special forces (signature 2) from 2 (from 4); an infiltrator in the open country is found only by adjacency. All
    three may cross closed land with the `covert` flag (6.2.3), and a stealth unit standing on such land can always walk out again
    (6.2.3 rule 9). The partisan is the cheap, weak one (stage 10, trained at a barracks of **any** level, role `infiltrator`, mastery
    line infantry): guerrilla warfare for the Napoleonic and the Vietnam scenarios and a resistance for a player that lost its cities;
    it hurts through the covert crossing and through exposure at a bad moment, not through its 8 attack. The AI plays infiltrators
    only through `CovertModule` (6.5). **No infiltrator captures a building** (decided here, review of 2026-12-21, finding 6): the `spy` is unarmed, `specialForces` has `captures` false (rule 9) and **the `partisan` gets `captures` false too**.
    The reason is the research wipe: a library does not fall by damage, it is taken by walking onto it (`movement_rules.dart:93-95`, `city_area.dart:68-70`), and a rival that loses its library forgets every technology at the round end (6.2.10 rule 6). A cheap
    partisan that sits unseen next to each rival library during peace could otherwise take them all on the turn it declares war, for the price of a few era III units, and the border, which gave warning before this concept, would give none.
    With `captures` false `Unit.canCapture` is false, so the path finder does not route the unit onto a hostile building and `MovementRules.moveUnit` does not take one. The partisan stays what this rule says: a nuisance and a resistance
    fighter. **A test pins it** (`partisan_capture_test`, stage 10, section 17): a partisan beside an undefended library of a player it is at war with cannot take it (the tile is not in `PathFinder.reachable`, `moveUnit` refuses it) and a `rider` in the same place can; the partisan twin of
    `light_tank_raid_test` (a partisan 4 tiles from each rival library at peace, war declared, no library changes hands in that turn); and every spec with a `stealth` field and the domain land has `captures` false. Every stage that adds reach or stealth asks what one cheap unit can do to a library in one turn (K-27).
14. **Detectors, shooters and the missile submarine of the owner's later decisions** (D-32, D-33; no new rule, only rows):
    - `mobileRadar` (a land unit, unarmed, 60 health, 3 actions, vision 9) detects `lowObservable` from a **base range of 5** (an airfield and a
      flak tower 5, an AWACS 8); against a stealth fighter or bomber (signature 3) that is 2 tiles, 3 with `radar`, 6 with `radar` and `aesa_radar`.
      It is slow and fragile and an ordinary target; it has no role and no mastery line.
    - `aswHelicopter` detects `submerged` from a **base range of 4** (a destroyer and a patrol bomber 6): 2 tiles against a submarine of signature
      2, 1 (adjacency) against the nuclear and the missile submarine (signature 4) unless `sonar` and `sonar_networks` widen it (6.3).
    - **`samLauncher` and stealth.** The SAM launcher has no `detects` entry of its own. A unit chooses its target on what its side sees (rule 8),
      so it can fire at a stealth aircraft only after a detector of the side has found it: an airfield, a flak tower or an AWACS, a unit next to
      the aircraft, or a `mobileRadar`. Against every other aircraft its range 6 and `hitsAir` work as the flak's do. The mobile radar in front of
      a SAM battery is therefore the intended pair (the radar finds, the SAM shoots); a SAM launcher alone is blind to a stealth bomber that stays out
      of every detector's range, which is the design intent of the stealth branch (principle 3).
    - **The missile submarine** (`missileSubmarine`, stealth `submerged`, signature 4, `missileClass` cruise, range 12) strikes with an ordinary
      attack, so rules 6 and 9 hold without change: the strike **exposes it for two rounds** (`exposedRound = state.turn + 2`), so it is
      visible to everybody in the round of the strike and in the next, and destroyers, ASW helicopters, patrol bombers, the nuclear submarine and
      a mine may hunt it; it deals the **stealth strike** factor x1.25 only when it was not exposed, which means at most every second round; the
      target must be one its side sees (rule 8). It needs no cargo and writes no state beyond `exposedRound` (6.2.6 rule 8, ADR-012).

#### 6.2.3 Covert crossing and incidents

This is the design ConceptBorder 6.8 left open (this concept's mechanism: D-05, replaced by D-19 and then by D-23 of this document, ADR-009). The
crossing rule itself (**ConceptBorder D-23**: one rule for every unit; `MoveUnit` never declares war) is **kept**; what changes is
*which tiles count as closed for a covert move*. Two decisions are called D-23 in two documents; this concept always writes "D-23 (this document)" or "D-23 of this document" for the
covert flag and "ConceptBorder D-23" for the border rule.

1. **A capability of the unit type, used by a flag of the move command** (D-23, this document). `MoveUnit(playerId, unitId, target, {bool covert =
   false})`: the codec writes the field only when it is true and reads a missing field as false; the executor passes it on to
   `MovementRules.moveUnit(..., covert: ...)`. The flag has an effect only for a unit with `spec.stealth != null` (a *covert-capable*
   unit: submarines, stealth aircraft, drones, spy, special forces, partisan); for any other unit it is ignored. A **covert move**
   uses `TerritoryRules.closedLand(state, unit.ownerID, covert: true)`: the closed land of the land owners **reduced to the tiles that
   hold a building of the land owners**, so a covert unit may pass beside a city but never stand on it (6.6). The signature is
   `closedLand(GameState state, String player, {bool covert = false})`: with the default it is today's function (the closed owners
   and the territory). Today's function builds a small `ClosedLand` value per call and has no last-value cache of its own (the
   `Territory` underneath is what is kept, per list of buildings, `territory.dart:92`); the covert variant is the same value with a
   flag, whose `closedAt` answers from the grid of building tiles the `Territory` already keeps (one accessor), so it needs no
   cache either. **Every other move uses the ordinary closed land as today**: the 47 planning calls of the rule-based
   AI (`PathFinder.path`, `reachable`), the travel orders of `flutter_app/lib/services/auto_harvest/` and `march_service`, a patrol of
   the fleet module, every old caller. A stealth unit that one of them sends stops at a closed border like any ship or aircraft, so
   nothing creates an incident by accident: only a caller that asks for `covert: true` (the player after a confirmation,
   `CovertModule` at `advanced`, and the senders of rule 9) can. The rule reads the flag and the unit type, **never detection**:
   whether the unit is concealed at that moment has no effect on **which land is closed**. That keeps hidden information out of the
   land decision (a refusal with `borderClosed` would tell the mover that a detector it cannot see is near). Detection enters the
   path finder in exactly one place, as an input to *which units block* (6.2.2 rule 10), and in the round-end consequences (rules 3
   and 4 below); ConceptBorder D-23 and D-23 (this document) both hold: **detection never decides which land is closed; it decides only which
   units block, and the round-end consequences.** This is the design ConceptBorder reserved: a crossing capability on `UnitSpec` and
   one more cache dimension.
   - **Where the flag goes** (Appendix A). `PathFinder.path` and `reachable` get an optional parameter `covert` (default false) that
     a planning caller sets only when it will issue a covert move; `MovementRules.moveUnit` (the `borderClosed` check),
     `BorderCrossing.closesTheWay` and `ownersToCross` (the prompt of the UI; they use `closedOwners`, `border_crossing.dart:23,53`)
     take the same flag. **Unchanged:** `NavalRules.seaIsClosed` (`rules/naval_rules.dart:45`, called at `training_rules.dart:41`),
     `NavalRules.spawnTile` (`naval_rules.dart:30`) and the closed-land reads of `terrain_events.dart:601-607`: those funnels see
     closed land as they do today. `TerritoryExpulsion.settle` gains one parameter and one skip (rule 3); an *intruder* is a stealth
     unit standing on land that is closed to ordinary units.
   - **Caches.** The path finder keys on the flag that is *effective* (`covert` and `spec.stealth != null`). `_Context.of`
     (`path_finder.dart:919-933`) keeps eight slots per owner instead of four (`layer = (unit.isAir ? 2 : 0) + (covert ? 4 : 0)`, so the layer is 0, 2, 4 or 6 and each layer owns the slots `layer` and `layer + 1`: the pair of contexts it has today); the route key's `kind` (`:244`, today `canCapture + isNaval*2 + isAir*4`) gets `+ 8` for a
     covert query and the reach key's `kind` (`:64-65`, `canCapture + isNaval*2`, values 0 to 3) gets `+ 4`. A context computes `_closed` for the
     first unit it serves (`:982`), so it is never handed to a query with the other flag; the reuse test between two contexts
     (`identical(hit._closed.territory, ctx._closed.territory)`) compares contexts of the same slot pair and stays as it is. The
     fourth cache, `_failedTargets` (`:206`, a static set keyed by target and kind, no owner), needs **no covert bit**: it only chooses
     how hard the next search for that target looks at the target's enclosure, and the enclosures themselves are kept per context
     (`ctx.enclosures`), so a covert and an ordinary query never read each other's answer. A test alternates covert and ordinary
     queries of one owner with `PathFinder.memoize` on and off and asserts the same answers.
2. A covert unit may **move** through closed land. It may not **attack** or **capture** at peace (the attack rule already needs
   war; this concept does not change it).
3. **End of round.** `CovertRules.settle(state, passageEnded)` runs inside `DiplomacyRules.endOfRound`, between `DealRules.settle` and
   `TerritoryExpulsion.settle`. The chain is `TurnService.finishRound` -> `GameState.nextTurn` -> `withDiplomacyAged` ->
   `DiplomacyRules.endOfRound` (verified: `turn_service.dart:81-96`, `game_state.dart:505` and `:1073`, `diplomacy_rules.dart:344`).
   For each stealth unit standing on land that is closed to ordinary units of its owner (an *intruder*; the unit's move flag is not
   stored and does not matter here) it asks whether the **land owner's side detects** the unit (or it is exposed). Undetected:
   nothing happens, no incident, no expulsion. Detected: (a) one incident `IncidentKind.covertIntrusion` (actor: the unit's owner,
   victim: the land owner; `IncidentKind.espionage` for a spy, rule 5). **The one key and the one window of the covert intrusion, cited everywhere else:** the **directed pair of players** (actor, victim) and `incidentCooldown` = **3 rounds** (proposal), so that a squadron
   costs one incident, not five (the existing `recent(kind, a, b, rounds)` of `_incidents` is **symmetric**,
   `diplomacy_rules.dart:408-409`; the covert window is directed, so it is a small predicate of its own over the recorded
   incidents). **An intrusion is recorded once, at this settlement**; the one exception is the pass-through of rule 4, which this settlement cannot see; (b) the unit is expelled. **The owner of the expulsion of stealth units is `CovertRules.settle`**: it decides, and it
   moves the units through `TerritoryExpulsion.expel(state, unitIds)`, the one function that moves stranded units (a submarine to the
   nearest open water, an aircraft to the nearest open tile within fuel range of an airfield or carrier, 6.2.9, a land unit to the
   nearest open land); `TerritoryExpulsion.settle` calls the same function for ordinary units, and `DiplomacyRules.endOfRound` only
   calls the two in order. There is no `CovertIntrusion` type: `CovertRules.settle` returns the new state, the `Incident`
   values (the existing class has actor, victim, kind and round) and the ids of the units it moved, and `endOfRound` hands the
   incidents to `_incidents` with the others. **Incidents exist only with deep diplomacy** (`state.diplomacyDeep`,
   `diplomacy_rules.dart:349`); with it off a detected intruder is only expelled.
   - **A stealth unit that came in by right.** A submarine that entered under a right of passage is not an intruder, and it must
     not stay undetected after the passage ends without the overstay offence an ordinary ship gets. `endOfRound` already knows the
     passages that run out in this round (`ended`, `diplomacy_rules.dart:354-357`; it computes them from the aged diplomacy, so the
     list moves before the call of `TerritoryExpulsion.settle`) and hands their pair keys to both functions.
     `TerritoryExpulsion.settle(state, {passageEnded})` skips a stealth unit **unless it stands on land of a player whose passage with
     the unit's owner ran out in this round**: such a unit is moved out like any ship and counts in the overstay offence
     (`_overstayOf`); `CovertRules.settle` leaves those units to it. Every other stealth unit on closed land is for
     `CovertRules.settle`. A passage cut short by `EndDeal` or by a war is in no set, as it has no offence today; a stealth unit left on
     that land is an intruder from then on, and its owner knows where it stands and can walk it out (rule 9). The call of
     `TerritoryExpulsion.settle` after a command that moves borders (`command_executor.dart:48`, `_bordersSettled`) passes no set.
4. **Passing through.** A covert unit that only crosses closed land during its move and ends on open land would escape the
   round-end check, because it no longer stands on closed land and nothing is stored about the move. For exactly this case `MovementRules` calls `CovertRules.checkPath(state, unit, path)` after a **covert move that crosses closed land and ends outside it**:
   if `StealthRules.seenOnPath(state, unit, path)` (a pure bool on the real state: a tile of the path on closed land lay within the
   detection range of the land owner's side) holds, the incident is recorded there, with the key and the window of rule 3 (deep diplomacy only). The
   move has already succeeded; detection decides only the consequence. A covert unit that **ends** its move on closed land is **not** recorded at move time: it is
   judged once, at the end of the round (rule 3), and may stay as long as nobody finds it (the overstay rule of the right of passage does
   not apply to covert units). `checkPath` runs only for covert moves across closed land, so ordinary moves pay nothing.
5. **Opinion.** `covertIntrusion` weighs -8 and decays in 20 rounds (proposal, the same size as `borderViolation`); it has no
   reputation weight (a detected intruder is a bilateral matter). **A caught spy** (a detected unit that is unarmed and has the role `infiltrator`: the spy; special forces and partisans are armed) books the new `IncidentKind.espionage` **instead of** `covertIntrusion`: weight -6 and 20 rounds (proposal), no reputation weight, the same key (the directed pair of players and the kind, so a spy and a submarine of one pair are two incidents) and the same window of 3 rounds. A theft that succeeds against a victim with `counter_intelligence` books the same kind once (6.8 idea 2). In a pact the same incident is recorded; whether a pact
   violation weighs more is Q-02. There is no escalation: with the pair window an intruder pays -8 at
   most every 3 rounds per victim (the value is a proposal, Q-02). The opinion falls only with deep diplomacy (rule 3).
6. **War.** Nothing here declares war. A human or AI victim may declare war (`DeclareWar`) as usual. Once at war, the border
   is open, stealth only hides the unit from sight (6.2.2).
7. **Border tension** (`IncidentKind.borderTension`, troops at a border) counts only units that are not concealed from the land
   owner.
8. **UI** (6.4): for a covert-capable unit whose path crosses a closed border the UI offers **Go covert** beside the "declare war"
   prompt: a risk hint (`StealthRules.detectionRisk` computed on the player's own perception, so it uses only detectors the player
   can see) and a confirmation the first time; the move is sent as `MoveUnit(covert: true)`. Other units get the prompt as today.
   Notifications are not sent by the rules: the UI derives them from the state difference (`RoundReport.between`).
9. **An intruder can always leave** (the first of the two intruder cases of the review, F12). A unit that crossed covertly stands on
   closed land, and an ordinary move from there finds every neighbouring tile closed (`_enterAt`, `path_finder.dart:1252-1253`) and
   would fail with `borderClosed`; the travel orders and every AI module except `CovertModule` would lose control of it. So **every
   sender of a move of a covert-capable unit that stands on closed land sets `covert: true`**: the UI for any such move (no
   confirmation: the unit is already inside, the prompt of rule 8 is only for a move that *enters* closed land), the travel and march
   services of the app, and `CovertModule`. The test is public to the sender and needs no detection:
   `TerritoryRules.isClosedAt(state, unit.ownerID, unit.position)`. The other AI modules skip a stealth unit that stands on closed
   land (6.5). The covert closed set holds only building tiles, so the unit walks out over the open land between the buildings. A
   partisan, a spy or special forces on foreign land are handled the same way.

#### 6.2.4 Era VI and research rules

1. `EraRules.eras` gets a sixth row: `EraInfo(6, 'VI', 'Digital Age', costFactor: 1500, minTurns: 14, maxTurns: 18)`
   (the factor is the one `plannedCostFactorVI` reserves today; the constant and its pin in `era_rules_test.dart` go, the row
   replaces them; the time band is a proposal; **after the review of stage 3 the row also carries `tradeFactor: 75`**, the factor that
   `EraRules.valueOf` reads for the worth of a technology in a trade, because the base costs of era VI are a twentieth of the first design, D-46 and D-47). Era VI opens like every other era: when a player holds 60 % of the era V
   technologies (13 of the 21 that exist after stage 13) **and era V's key technology `radar`** (the entry `keyTechs[5]` that exists
   today). The new row has no key technology of its own: there is no era VII, and none is planned (the list of ideas that are not
   built is 6.8).
2. **Era VI is one complete tree of 41 technologies in all six branches** (economy 6, science 9, land 7, defence 6, naval 6, air 7; D-25, D-29): no
   first wave and no second one, no technology that is optional, a placeholder or switched off (D-17: no `implemented: false`).
   The technologies are in 6.3 with their stage, branch, requirements and effect or unit. **Each arrives in the stage that gives
   it content**, so no technology exists without an effect or a unit and nothing needs a gate: stage 3 adds ten (science, economy
   and `robotics`), stage 4 three (cyber), stage 5 six (stealth, special forces, nuclear propulsion, detectors, counter-intelligence),
   stage 6 four (drones, autonomous vessels, swarms, laser defence), stage 7 three (`rocketry`, `missile_defence`, `hypersonics`),
   stage 8 three (`nuclear_weapons`, `intercontinental_missiles`, `submarine_launched_missiles`), stage 14 ten (modernisation,
   `main_battle_tank`, `space_programme`) and stage 15 the last two (`agi_1` and `agi_2`, rule 7 and 6.2.10): 10 + 3 + 6 + 4 + 3 + 3 + 10 +
   2 = 41. They live in a new file `models/research/techs_digital_age.dart`, appended to `TechTree.standard` (one
   line); the 22 technologies added to eras I to V (6.3) live in the existing list, **appended at its end**, because
   `EraPresets.techsFor` picks the technologies of a start era in tree order (`scenario/presets/era_presets.dart`) and the
   technologies a start already picks keep their place in that order. "Appended" is about **order only**: the era of a technology is its `era` field (`techsFor` takes `t.era == era` and then walks those technologies in list order), so a technology at the end of the list still belongs to its era; it only comes last when the room of a start era is filled.
3. Everything that counts eras or technologies is derived from the tables: `EraRules.eras.length`, `TechTree.standard`.
   Hard-coded counts are removed from tests and UI in the first stage that changes them (stage 1 for the sizes and thresholds of
   eras IV and V, stage 3 for the era VI row and the tech-tree layout; `era_rules_test` pins). The neural features
   are **not** made table-driven: they are frozen to the technologies and eras of today (section 11.4).
4. **Nothing is deferred.** The complete list is the table of 6.3; there is no second wave, no technology "for a later
   release" and no era VII (AGI is the end of era VI, rule 7). Ideas that were once candidates for such a wave are either built
   (6.8: espionage, the drone swarm, the space programme, exoskeletons, the sabotage of special forces) or **not built, final, with the reason** (6.8).
5. **Technology effects added** (each field arrives in the stage that first uses it; default empty):
   `detectionBonus: Map<StealthMedium, int>` (stage 2: `sonar` +2 submerged; stage 5: `aesa_radar`, `sonar_networks`,
   `counter_intelligence`), `hackResistance` (per mille, fraction of a hack that is absorbed) and `enablesHack` (bool) (stage 4), for the
   exoskeletons `landStride` (int, default 1; stage 14, 6.2.11), and, for the research victory, `chapterCostShare` (int, default 0) and `tradable` (bool, default true) (stage 15, 6.2.10).
   Every other effect of the 41 technologies uses a field that exists today: `yieldBonus`, `researchTurnsSaved`, `trainDiscount`,
   `upkeepDiscount`, `upgradeDiscount`, `bonusBuildingBoost`, `healthBonus`, `attackBonus`, `defenceBonus`, `wallHealthBonus`,
   `wallDiscount`, `towerRange` and `healFraction` (`exoskeletons` sets the absolute value 0.4 (proposal) and `landStride` 2: the field is the share of
   maximum health that **all** units of the player recover per round and the best completed value counts, base 0.2, `medicine`
   0.3, `research_rules.dart:361-368`; it is not a bonus and not per unit type). Units are unlocked as today by `unlocksUnits`,
   buildings by the existing map `buildingRequiresTech` (one entry per new building: `dataCentre`, `laserDefence`, `missileSilo`,
   `missileDefence`, `manhattanProject`, `spaceCentre`). The existing technologies that gain an effect or an unlock are `radar`
   (`detectionBonus[lowObservable] = 1`, proposal; no effect until stealth aircraft exist; and the unlock of `mobileRadar`), `siege_crews`
   (the catapult), `heavy_ordnance` (the howitzer), `armoured_warfare` (the light tank,
   the mechanised infantry and the self-propelled gun) and `anti_air` (the mobile flak). New technologies of this plan with a second unlock, counted once in their introducing stage: `rotorcraft` (the transport helicopter and the ASW helicopter beside the attack helicopter), `anti_tank_weapons` (the tank destroyer beside the anti-tank gun), `jet_engines` (the jet
   bomber and the strike fighter beside the jet fighter) and `integrated_air_defence` (the SAM launcher beside its tower range), 6.3.
6. **Effect on today's eras.** `ResearchRules._eraUnlocked` counts **all** technologies of the previous era (`ceil(previous
   size x 0.6)`, `TechTree.eraProgress`), so each of the 22 new technologies of eras I to V moves a threshold when it merges. After
   stage 13 the eras have **14, 16, 12, 18 and 21** technologies (today 12, 14, 11, 11 and 11), and the numbers that open eras II
   to VI are **9, 10, 8, 11 and 13** (today 8, 9, 7 and 7 to open eras II to V, and a latent 7 for era VI, which does not exist yet; era VI also needs `radar`; 21 x 0.6 = 12.6 rounds up to 13). The values between two
   stages are in Appendix E; a test derives them from `TechTree.standard` and pins none by hand. `EraRules._scaled` places each technology's research time
   inside the band of its era (the minimum and maximum `baseTurns` of that era), so a new technology whose `baseTurns` stays inside
   the band shifts no other time. `scenario/presets/era_presets.dart` (the scenario session's code) derives the start sets from the
   same counts and tests that `EraRules.eraOf` of a preset is its era for every era of the tree; the scenario session is told before
   stages 1, 2, 7, 9, 10, 11, 12 and 13 merge (the stages that add a technology of eras I to V, section 13, K-19). The new technologies belong to the central game and are not gated by any
   scenario (D-24). The pins in `era_rules_test.dart` change in the same pull requests. **The doctrine threshold moves with them unless it is derived** (review pass 4, finding 8): `EraRules.skyAndSeaTechs` (`era_rules.dart:178`) is a raw count, 40 completed technologies, at which `doctrine.dart:75` turns a computer player to sea and sky; it was tuned so that it falls early in era IV (eras I to III hold 37 technologies today), and after stage 10 those eras hold 42, so the AI would turn to sea and sky in late era III, two eras before flight exists, and every AI level would play differently in a game that uses none of the new content. It is therefore **derived in stage 0**: the number of technologies of eras I to III in `TechTree.standard` plus 3 (today 37 + 3 = 40, so stage 0 changes nothing; 41 after stage 1, 45 after stage 10), and `era_rules_test` pins today's 40 and the derivation. The statistics count of `stats_service.dart:194` (`completed.length`) is a display and stays. **The free level of an era** (`MasteryRules.settleGifts`, `docs/military-mastery.md`) is given for the eras that carry levels of the main range (two levels each, ten levels: the eras II to V, `MasteryRules.giftEras`); the sixth era opens no level (the cap stays 10), so it gives none (D-44).
7. **AGI closes era VI and adds no era** (D-29, ADR-011; the rules are 6.2.10). `agi_1` requires every other technology of era VI (39 ids) and
   `agi_2` requires `agi_1`, so the pair counts in the size of era VI (41) and opens nothing: era VI has no successor, so its size feeds no
   threshold and the thresholds above are the same with or without AGI. The cost of the two is **derived** from the era, not typed
   (`Technology.chapterCostShare`, read by `EraRules.costOf`: 1 x and 2 x the cost of the other 39, so a balance change in era VI moves AGI with
   it), and their `baseTurns` equal the longest of the era, so `EraRules._scaled` places them at `maxTurns` (18 rounds, the proposed band of rule 1) and shifts no other time. A
   scenario start never seeds them: the closure of `agi_1` is the whole era, which is larger than any seeded room (24 technologies for a start in
   era VI, 6.10).

#### 6.2.5 Cyber warfare

1. **Preconditions** of `Hack(playerId, target)`: the actor owns a **data centre** (new `BuildingType.dataCentre`,
   unlocked by `computers`, built in stage 4, one per player is enough, more raise nothing); the actor has `cyber_warfare` (read as "a completed technology has `enablesHack`", which is what that field is for); the target has
   `networks` (a player that stayed offline cannot be hacked, and does not get the research bonus of the Internet: the
   trade-off); the target is not the actor and not an ally; the **target** was not hacked within the last `hackCooldown`
   rounds (proposal 8; per target, so one victim is not hacked by everybody at once); the actor can pay the **price** (proposal; review of 2026-12-21, finding 15):
   `CyberRules.priceOf` is `priceShare` percent (5, proposal) of `EraRules.costOf` of `cyber_warfare` in each resource of that technology (wood, stone and iron), a number derived from the era VI table that follows its cost factor of 1500, so the price of a hack is
   a small share of one era VI technology (1 125 wood, 975 stone and 900 iron at the base costs of `cyber_warfare` that stage 4 built, D-46 and D-48; the first estimate of about 20 000 of each resource was a twentieth of a technology of the first design, about 400 000 per resource, which D-46 cut to a twentieth) and not a flat price of a tank in food and iron, which would have been about a thousandth of the research that one hack delays (a hack costs the victim about 3 of the 14 to 18 rounds of a technology): a permanent, nearly free tax with no decision in it.
   The owner's wish "always a malus" stays; only the price is a proposal. A refused
   command returns `ActionError.hackUnavailable` (a precondition of the actor is missing: no data centre or no `cyber_warfare`), `notOnline` (the target has no `networks`),
   `hackCooldown`, `hackTargetInvalid` (the actor itself, an ally or an eliminated player) or the existing `notEnoughResources` (the actor cannot pay); the four new values are the only ones added.
2. **Effect.** The command writes **one stored value**, `PlayerResearch.hackedUntil` of the target (the
   round after which the hack is over: `state.turn + hackDuration`, proposal `hackDuration = 10`; default 0 = never hacked, the same
   shape as `exposedRound` and `guardRound`), and next to it the author, `PlayerResearch.hackedBy` (D-70: the id of the hacker, empty by
   default and written to the JSON only when set; the drag and the length of a hack never read it, it only says whom the victim may name).
   The hack is *active* while `state.turn < hackedUntil`. The drag is **derived**, never
   stored: `drag = baseHack * (1000 - resistance) / 1000` per mille with `baseHack = 300` (proposal) and `resistance` the sum of
   `hackResistance` over the victim's completed technologies, at most 1000. So a hacked player loses at most 30 % of its research
   ticks (the code asserts the bound 300 per mille, the maximum of the formula at resistance 0, so that a tuning mistake cannot freeze research). A tick is the research progress of one university on a technology in one round (a level of military mastery that a university works on ticks as before, D-48); it is skipped when
   `(round * drag) ~/ 1000 > ((round - 1) * drag) ~/ 1000` (`CyberRules.skipsTick`): no random draw, the skipped ticks are spread
   evenly (N-01). A new hack while one is active refreshes `hackedUntil` and nothing else: **hacks do not stack**, nothing decays,
   and no round-end hook is needed. `PlayerResearch.hackedUntil` must survive `ResearchRules.advance` where it rebuilds the
   record for a player without a library (`research_rules.dart:502-505`), otherwise a hack would end at once.
3. **Resistance.** `cryptography` gives `hackResistance` 500 (the drag falls to 150); the `firewalls` technology (stage 4, with the
   rest of the cyber branch) adds 250 **on top of it** (cumulative: resistance 750, drag 75); the drag is 300 with neither, 150 with `cryptography` and 75 with both. A data centre destroyed in war stops its owner's **new** hacks; one that is running is not recalled. The player
   that is hacked sees "research slowed" and, **only if it has `cryptography`**, who did it, **in every game, with or without deep
   diplomacy** (D-70, which amends D-21): the author is stored with the hack (`PlayerResearch.hackedBy`, rule 2) and `CyberRules.culpritSeenBy` gives it
   to the victim while the hack runs and the victim has `cryptography`, to nobody else (the hacker knows whom it hacked, a third player and a
   victim without `cryptography` are not told); the Cyber panel (6.4), the round report and the computer player read that one function. **Only the
   incident needs deep diplomacy**: `IncidentKind.cyberAttack` (-10, 30 rounds) is recorded in addition, for a victim with `cryptography`,
   **with deep diplomacy only** like every incident (6.2.3 rule 3); it carries the diplomatic cost, the name does not depend on it. In a default
   game there is no incident at all, so a hack costs the hacker no reputation, but a victim with `cryptography` knows the author and a computer
   player at `advanced` answers it (6.5). Without `cryptography` nobody is named and the hacker pays nothing diplomatically (the risk the
   technology buys off). **Cyber espionage** (idea 20, committed, stage 4) is not a second effect of the
   hack but a view of what it already touches: while a target's `hackedUntil` is above the round, the Cyber panel of **the player that made
   that hack** (`hackedBy`, 6.4; not of any other player with a data centre) also shows which technology the victim researches and how far it
   has got (the figures `ResearchRules` holds for that player), and the running hack itself shows to that player only; the panel reads the
   victim's `PlayerResearch`, writes nothing, and the view ends with the hack (a later hack of another player replaces `hackedBy` and so the view). The theft of a
   technology is the job of the spy (stage 9, 6.8), not of the hack. With fog of war the panel lists only the players the viewer sees
   (`EraRules.visibleRivals`, the set that already tells which research of the others it knows) and the one that hacked it while it can name it:
   a player that was never met is not named, and whether it is online is not told.
4. **Always a malus, but never a lock.** The duration is fixed, the cooldown is per target and the drag is capped. A hacker that
   pays the price every 8 rounds keeps a victim slowed to about 70 % of its research speed (the player's wish: "always a malus"),
   and it needs a data centre, `cyber_warfare` and a victim with `networks` to do so; the counters are `cryptography` (about 85 %
   speed), a destroyed data centre and staying offline. The permanent variant ("a malus as long as a data centre stands") is
   alternative A-05. **The state "hacked all the time" is part of the balance report of stage 4** (`tool/cyber_window.dart`, PR 4.3): it prints the share of research ticks that a victim loses over 14 to 18 rounds of era VI when it is hacked again at every cooldown, with and without `cryptography`, and the price of one hack as a share of the hacker's income per round, so that the numbers of this rule are tuned with that state and not only with the single 10-round window of the exit criterion. **Measured** (`analysis/cyber-window-stage-4.md`, 50 seeded games, 307 windows): a hack takes exactly 70.0 % of the research ticks (85.6 % with `cryptography`); hacked again at every cooldown a research of 14, 16 or 18 rounds loses 28.5 % of its ticks (14.2 % with `cryptography`, 7.6 to 7.9 % with `firewalls` too) and takes about 19.6, 22.4 or 25.2 rounds; one hack costs a median 18 % of the wood, 32 % of the stone and 76 % of the iron that its author earns in a round at rounds 60 to 100. The numbers are kept.
5. **Internet effect.** `networks` gives its owner the global research bonus of 6.3 (`researchTurnsSaved` +1, like `computers`) and makes
   the owner hackable: a double-edged technology.
6. **One hack effect, final** (D-26; the one timed hack of ADR-005). `Hack` carries **no kind** and the enum `HackKind` is not built. Further effects
   (`blackout`: units and radar of the target down for some rounds; `market`: trade fees up; an electromagnetic pulse) are **not
   built**: each would be a second effect with its own balance, its own counter and its own cases, and the drones, radars and
   missile defence of eras V and VI have counters enough in 6.2.7 and 6.2.6; the reasons are in 6.8.

#### 6.2.6 Missiles, missile defence and nuclear weapons

1. A missile is a `UnitType` with `expendable`: it is trained at a **missile silo** (new building `BuildingType.missileSilo`, stage 7,
   unlocked by the era V technology `liquid_rockets`) and used with the existing `Attack` command **from the silo tile** within its
   `range`. Five missile types exist: `v2Rocket` (`liquid_rockets`, era V, the first rocket of the Second World War), `cruiseMissile`
   (`rocketry`), `ballisticMissile` (`hypersonics`), `icbm` (`intercontinental_missiles`, rule 7) and `nuclearWarhead` (`nuclear_weapons`, rule 3). There is **no flight**: a missile
   has `actions` 1 (the strike), `fuel` 0 (no fuel limit, `AirRules.inFuelRange`) and never moves; a move command for an expendable
   unit is refused. `CombatRules.attack` removes an expendable attacker after its attack, hit or not, at the two points where it
   spends the attacker (the unit branch through `performAttack(..., spentId: unit.id)`, `combat_rules.dart:364-366`, and the common
   tail of `attack`, `:383-389`). **Expendables cannot be attacked**: `CombatSystem.canHit`
   (`models/combat/combat_system.dart:194`, which `CombatRules.targetAt` calls), `stackAt` and `targetTile` of the towers and the flak
   tower skip units with `spec.expendable` (a missile stands inside its silo), so a missile is never a free target for fighters or
   flak; the counters are the silo itself, a building that can be found and destroyed (principle 3), and missile defence.
   **Missile units are launched from a silo only** and never move or board: no ship carries a missile unit, so the nuclear submarine
   carries none. The one sea-launched strike is not a missile unit at all: the missile submarine strikes with its own attack (rule 8). A
   missile has the small food upkeep of every unit.
   - **The silo is a `UnitTrainer` class** (`models/buildings/building_abilities.dart:5`, next to `Barracks`, `Airfield` and
     `Harbour`), because `TrainingRules.trainUnit` refuses every other building with `ActionError.cannotTrain`
     (`training_rules.dart:19`); it has its own cost table of the five missile types (the per-trainer tables of `barracks.dart`,
     `airfield.dart` and `harbour.dart` are the pattern, 6.9), and a trained missile appears on the silo tile (non-naval units spawn
     on the building tile, `training_rules.dart:36-38`).
   - **Silo limits** (proposal): a silo costs about a fortress, at most `siloPerCity` (2) silos stand in one city area, and a player may
     hold at most `missilesPerSilo` (4) missiles per silo it owns. `siloPerCity` is checked where the university and landmark limits
     are, in `BuildRules.zoneError` (`rules/build_rules.dart:219`): the silo joins `CityArea.cityOnly` and the third silo of a city area
     is refused with the existing `ActionError.cityLimit`. `missilesPerSilo` is checked in `TrainingRules.trainUnit`, which counts the
     missiles in `state.units` and the silos in `state.buildings` and refuses with the new `ActionError.siloLimit`
     (`ResearchRules.canTrain` is only the technology predicate), so there is no new state.
   - **A silo that is destroyed or captured takes the missiles standing on its tile with it** (Q-22): destroying or taking the silo
     before the launch is the counter. A missile that stood on a captured silo would otherwise stand on the new owner's building,
     unable to move and still able to fire. The rule is one pure function in `rules/strike_rules.dart`,
     `StrikeRules.withoutMissilesAt(state, position)`, and not a hook in `GameState.withoutBuilding` (`game_state.dart` is a conflict
     zone, C-08). **Every path that removes or hands over a building calls it when the building is a silo**: `CombatRules._ramBuilding`
     (`combat_rules.dart:393`), `CombatRules._attackDefensive` (the demolish branch), `CombatRules.captureBuilding` (`:548`; the walk onto a
     hostile building in `MovementRules.moveUnit`, `movement_rules.dart:93-95`, ends there too), `CityFall.take` (the buildings of the
     fallen city's core that go to the taker, `city_fall.dart:87-93`), the fire of a tower at a building
     (`DefensiveTower._fireAtBuilding`, `defensive_tower.dart:271`) and the owner's own demolition (`build_rules.dart:628`). The nuclear blast needs no call: it
     cuts buildings and never removes one (rule 3), and the missiles inside its radius are units of 1 health that the blast
     removes with the others. As a last line, a missile may **fire only from a tile that holds a silo of its owner**
     (`StrikeRules.siloAt`, checked in `CombatRules.attack` and `canAttack`), so a path that nobody listed cannot leave a usable
     missile on a foreign building.
2. **Missile defence is a damage factor, not a stock.** Every missile has an interception class (`UnitSpec.missileClass`: `cruise`
   for `cruiseMissile` **and for the strike of the missile submarine**, `ballistic` for `v2Rocket`, `ballisticMissile` and `icbm`, none for the nuclear warhead and every other unit).
   Every **missile defence battery** (new building `BuildingType.missileDefence`, `missile_defence`, stage 7) within `defenceRadius`
   (proposal 6) of the target tile multiplies the damage of a *cruise* missile by `0.65` (proposal) and the damage of a *ballistic*
   missile by `0.85` (proposal); at most four batteries are counted. The third and fourth dedicated missile batteries each apply an additional x0.45 to city centres (D-107). A **flak tower** counts as a weaker battery against cruise
   missiles only (x0.85). The factor is the pure function `StrikeRules.interceptionFactor(state, targetPosition, attacker)`; the
   batteries keep no state and nothing is refilled at round end (D-22). A volley is answered in proportion: *numbers and destroying
   the battery first* are the counter of defence, since a battery is a building like any other. The nuclear warhead cannot be
   intercepted (a warhead that always lands is the point of the nuclear branch; Q-18 keeps the option open).
   - **Both damage functions apply it** (F3). `CombatSystem.attackDamage` multiplies by it for a missile attacker (a unit target), and
     so does `CombatRules.damageToBuilding` (`combat_rules.dart:413`) for a building target: the function that works out what an attack
     does to a building and that the attack (`_ramBuilding`, `_planDefensive`) and the preview (`buildingAttackPreview`) both call. It
     gets the target building as an **optional** third parameter (null: no interception), so the callers that ask for the plain damage
     (`ai_view.dart:1303`, the tests of the tower breach) are unchanged. So the batteries cut a missile that strikes a tower, a
     fortress, a city, a silo or a battery just as one that strikes a unit, and **a tower with two batteries in range takes 0.42 (0.65 x
     0.65) of a cruise missile's damage in the preview and in the attack** (the exit criterion of stage 7).
   - The AI's damage cache in `tactics.dart` is bypassed for missiles, as it is for garrisoned defenders (`tactics.dart:219-222`),
     because the factor depends on the batteries around the target, which the cache key does not hold. Fighters, mobile flak
     units and SAM launchers do not intercept a missile (nothing is in flight); only batteries, flak towers and laser defences (rule 6) count.
3. **Nuclear warhead** (`nuclear_weapons`): expendable, range 25 (regional; the ICBM does not carry it, rule 7), `splash` 2, a flat blast that cuts units in the radius to 10 % of their health
   and buildings to 20 % of theirs (proposal; **integer arithmetic, no rounding function**: a unit's new health is `health x 10 ~/ 100` and **a unit that reaches 0 is removed**, so a unit at 9 health dies, one at 10 keeps 1 and a missile of 1 health dies; a building's is `max(1, health x 20 ~/ 100)`, so a building is cut and never removed, a city centre included; review pass 4, finding 21); the blast ignores armour, defence technologies and
   mastery (a flat reduction), so the unit table gives the warhead no attack value. **The blast hits every player's units and
   buildings in the radius, the launcher's own, its allies' and the players at peace included.** This differs from the `splash` of
   6.2.1 rule 10 on purpose: the blast is an *area event* at a position, not an attack on one player, so it has no side to spare, and
   a rule that spared friends would make it a precision weapon and need a diplomatic filter; the deterrent is the pariah incident of
   rule 4, and a player who fires next to its own city pays for it. It needs the **Manhattan Project** (new wonder, **one per
   player** through the existing `landmarkTypes` mechanism of the great library: every nation may reach nuclear parity; "one per
   world" would be a new mechanism, Q-18) to be *trained*; it is trained at a silo and used from there. The Manhattan Project occupies
   a **landmark slot** of a city (`build_rules.dart:243-249`, `CityArea.landmarkSlotsFor`) like the great library and joins
   `landmarkTypes` (`models/buildings/building.dart:166`); `TrainingRules.trainUnit` refuses a warhead with the new
   `ActionError.wonderMissing` while the owner's project does not stand. A destroyed project stops new warheads; warheads already
   trained stay usable (proposal).
4. **World reaction.** With deep diplomacy (`state.diplomacyDeep`; without it no incident is recorded and the blast is the whole
   effect) `IncidentKind.nuclearStrike` (-40 for each victim, that is each player with a unit or building in the radius, and a
   reputation weight of -30 for every player, decaying over 300 rounds, proposal): the player who launched is a pariah. The AI's
   alliances and trade partners react through the existing opinion model, with no special code. The poison gas of 6.2.8 books a smaller incident of the same kind of mechanism (-10, against every player that is not allied with the actor).
5. **No fallout** (decided, D-26; it resolves Q-04). The blast is instant: fallout would need per-tile state in `game_state.dart` (a
   conflict zone, C-08, 13), a movement and upkeep rule for contaminated land and AI handling, for an effect that the 10 % and 20 %
   cut, the lost missiles, the pariah incident and the city-fall rules already carry. Nothing about fallout is planned.
6. **Counters of the strike branch** (principle 3): missile defence batteries and the **laser defence** building (stage 6,
   `laser_defence`: a short-range area defence that counts as a battery in `StrikeRules.interceptionFactor` and answers **both** missile classes with factors of its own, **x0.80 against `cruise` and x0.90 against `ballistic`**, within `defenceRadius` **3** (proposals: weaker and shorter than the missile defence battery's x0.65, x0.85 and 6; it counts among the at most four batteries); it also cuts the damage of attacks by `drone`-role units on targets within its radius by x0.70 (proposal); it is stateless like
   a battery and costs about a fortress, the class of a silo), flak towers against cruise missiles, destroying or capturing the silo
   before launch, the pariah cost of nuclear use, and the existing city-fall and peace rules. **The V2** (`v2Rocket`, stage 7, attack
   45, `buildingDamage` 8, range 14, class `ballistic`) is the first rocket of the Second World War: it needs the era V
   technology `liquid_rockets` and a silo, and until the era VI technology `missile_defence` its only counters are the silo
   and the cost; its damage against buildings is large, and its range (14) lies between the cruise missile's (12) and the ballistic
   missile's (25), so a V2 start reaches the neighbour and not the continent (6.3).
7. **The ICBM** (`icbm`, era VI, stage 8; unlocked by `intercontinental_missiles`, which requires `hypersonics` and `nuclear_weapons`; D-32; the nuclear requirement is a position in the tree, the strategic rocket belonging to the nuclear branch behind the bomb, and not a payload: the unit carries no warhead): an ordinary
   missile unit of rules 1 and 2 with attack 90, `buildingDamage` 16, **range 50**, class `ballistic` (x0.85 per battery), expendable, trained at a
   silo, about 8 tanks (proposal). It is **conventional only**: no chemical payload (D-26) and no nuclear one: `nuclearWarhead` keeps its range of 25
   (a regional weapon, rule 3), and the ICBM does not carry the warhead either, so there is no global nuclear strike (decided by the owner, D-36 answer 4, Q-33). The range is a
   Manhattan distance like every range (`CombatCapability.canAttackAt`, `combat_capability.dart:35`). **What it covers:** in the free game two
   players start `2 x radius` apart (a Manhattan distance, the same measure as every range and as `Vision.sees`), 20 tiles at `near` (radius 10), 44 at `medium` (22), 80 at `far` (40) and 140 at `huge` (70)
   (`StartDistance`, `game_setup.dart:23-27`); the setting called "map size" is only the first view (about 14 x 8 to 35 x 20 tiles,
   `game_setup.dart:8-11`) and bounds nothing. So the ICBM reaches the rival at `near` and `medium`, the ballistic missile (25) only at `near`, and
   at `far` and `huge` nobody is in reach of a silo from the other side; a scenario map has its own scale (6.10). The silo, a
   building that can be found and destroyed, stays the counter (principle 3), together with the batteries.
8. **The missile submarine** (`missileSubmarine`, era VI, stage 8; unlocked by `submarine_launched_missiles`, which requires `nuclear_propulsion` and
   `rocketry`; D-32, ADR-012). It is a **submarine, not a missile unit**: role `submarine`, domain water, 26/8/135, range 12, 3 actions, `buildingDamage`
   6, stealth `submerged` signature 4, `missileClass` cruise, trained at a harbour, about 4 cruisers (640 food, 400 wood and 640 iron, proposal; 6.3). Its strike is the existing
   `Attack` command at range 12: **no cargo, no missile unit on board, no launch command and no new state**. Consequences:
   - `StrikeRules.interceptionFactor` reads the attacker's `missileClass`, so a battery near the target cuts its strike (x0.65 per battery) against a
     unit **and** against a building through `CombatRules.damageToBuilding`, exactly as for a cruise missile (rule 2);
   - it never fires a nuclear warhead (a warhead is a unit of a silo with the Manhattan Project, rule 3) and carries no chemical payload;
   - the strike exposes it for two rounds and the stealth strike factor x1.25 applies only to an un-exposed unit (6.2.2 rule 9), so a missile
     submarine that fires every round is visible to its hunters (destroyers, ASW helicopters, patrol bombers, the nuclear submarine, mines);
   - the submarine row of the counter table applies to its attacks (x1.6 against warships), the war rule applies (it can attack only a player at war,
     6.2.3 rule 2) and the target must be one its side sees (6.2.2 rule 8).
   - **A-28 ("no sea launch") is superseded only for this submarine's own strike** (D-32): missile *units* still never move or board, surface ships
     still have no missile strike, and carriers still carry aircraft, not missiles. Balance: a reusable, stealthy range-12 strike is strong; the
     mitigations are the price, the exposure, the interception and the hunters, `tool/counter_matrix.dart` includes the unit, and its attack of 26 is the
     first number to cut (K-24).

#### 6.2.7 Autonomous units

1. **Drones are ordinary units.** The combat drone, recon drone, sea drone, unmanned submarine and drone swarm are cheap, have lower
   health and a **low food upkeep that is a number in their `UnitSpec`** (proposal 1 per round): no rule treats them specially, there
   is no `autonomous` field (a field with nothing to read would be a field without a mechanism) and no source-grep test. The
   technology `artificial_intelligence` gives the +10 % yield of food, wood and minerals of 6.3 (`yieldBonus`), nothing special to
   drones.
2. **The drone swarm** (`droneSwarm`, stage 6, role `drone`, 9/1/40, range 1, `splash` 1) is the committed form of the old "swarm"
   idea: an ordinary attack with the area rule of 6.2.1 rule 10, so one cheap, fragile unit hits several units at once and loses to
   anything that kills it first. It is **not** a missile: it flies (fuel 8, an airfield), it can be attacked, and it can be shot down
   by flak and fighters.
3. **No switch-off.** Nothing in the game turns drones off: the `blackout` hack and the electromagnetic pulse are **not built**
   (6.2.5 rule 6, 6.8). Their counters are the role table (flak and fighters are strong against drones; escorts against sea drones
   and unmanned submarines), their cost, the `laserDefence` building (6.2.6 rule 6) and, for the stealthy ones, detection (rule 4).
4. They are exposed to the same stealth rules where they have stealth: the unmanned submarine (`submerged`, signature 3) and the
   recon and combat drones (`lowObservable`, signature 1, so any unit next to them, an airfield or a flak tower finds them, and the
   `radar` bonus of +1 and `aesa_radar` of +3 widen that).

#### 6.2.8 Chemical weapons

The First World War is a scenario of this concept (6.10), and poison gas is its signature weapon. It is built as one unit, one role
and one incident, with a technology that counters it.

1. **The unit and the role.** `gasArtillery` (era IV, stage 11, trained at a barracks, unlocked by the new technology
   `chemical_weapons`) is a ranged ground unit of the new role **`gas`** (the 19th role, 6.2.1): attack 10, defence 2, health 70, range 3,
   `splash` 1, no `buildingDamage` and no capture (proposal; 6.3 has the row). It is fragile and slow to reposition (2 actions), so it
   is a tool for a prepared position, not a front-line unit. Mastery line siege.
2. **The area.** `splash` 1 (6.2.1 rule 10): the aimed target and every unit within 1 tile of it that belongs to **a player the
   attacker's owner is at war with**. Own units, allied units and units of a player at peace are never hit, so gas cannot be used to
   hurt a neutral. The nuclear blast is the one area effect that hits everybody (6.2.6 rule 3); gas is an attack, the blast is an
   event.
3. **The counter-table row `gas`** (6.3; proposal): strong against footman x1.5, ranged x1.4, pikeman x1.4, cavalry x1.3 and
   machineGun x1.4; weak against armour x0.3 (a gas cloud does nothing to a tank). The entries *against* `gas` as the defender (the armour
   role x1.3, the cavalry role x1.4: a fragile gun is run down) are in the same table, so the no-dominator rule (6.2.1 rule 7) holds.
4. **An incident.** An attack with a `gas` unit books **one incident** `IncidentKind.chemicalAttack` against its owner, with deep
   diplomacy only (`state.diplomacyDeep`) like every incident (6.2.3 rule 3); without deep diplomacy gas is only a weapon. The
   actor is the attacker's owner and the victim the owner of the aimed target; at most one incident per actor and victim and round (the key of every incident is its kind and the directed pair of players; the window is a property of the kind: gas one round, a covert intrusion 3 rounds, 6.2.3 rule 3), so
   a barrage of five guns is one incident (proposal). The incident has the two-part shape of `treatyBroken` and the nuclear incident:
   the victim's opinion of the actor falls by **10** (fades in 60 rounds), and the opinion of **every player that is not allied with
   the actor** falls by 10 as reputation (fades in 100 rounds; the 10 is decided, the fading rounds are proposals); allies of the actor are left out by one condition in
   `DiplomacyOpinion` (`rules/diplomacy_opinion.dart:125`). It mirrors the nuclear incident of 6.2.6 rule 4 (-40 and -30, 300 rounds)
   at a quarter of its victim part and a third of its reputation part, and it fades faster (60 and 100 rounds), because gas hurts armies and the bomb hurts everything. The size, -10 for every player that is not allied with the actor, is **decided by the owner (D-35)**.
5. **The AI** uses gas only at `advanced` and only against a player it is at war with (6.5): it never gasses a neutral, and a weaker
   level does not train the unit.
6. **The counters.** The technology `protective_equipment` (era IV, stage 11, requires `chemical_weapons`) gives `defenceBonus`
   +10 % to the unit types of the infantry line (decided by the owner, D-35); armour is immune in practice
   (x0.3); a fast unit (cavalry, armoured car) reaches the gun before it fires twice; and the incident is a cost in the opinion
   of every other player.
7. **Not part of it.** Gas leaves nothing on the tile (no lingering cloud, like the nuclear blast leaves no fallout, 6.2.6 rule 5), is
   not a missile (it is not intercepted) and does not hurt buildings.

#### 6.2.9 Carriers, transports and landings

The Second World War ends at sea with the aircraft carrier, Vietnam is fought from helicopters, and a landing is where a campaign by sea meets
the shore. This section holds three small mechanisms. Each is data on `UnitSpec` plus one derived or one-line rule: the **carrier hangar** (D-30), the
**transport helicopter against the transport plane** (D-31) and the **marines** (D-33). The owner decided the number 5 and the shape of D-30 and
D-31; every other number is a proposal.

**Carriers and the hangar.**

1. **The unit.** `carrier` (era V, stage 12, harbour, unlocked by the new technology `naval_aviation`): attack 8, defence 10, health 240, range
   2, 4 actions, vision 4 (proposal; 6.3 has the row). A new `UnitSpec.hangar` (int, default 0; **5 for the carrier**, the owner's number) says that the
   unit is an airbase for its owner's aircraft and how many aircraft it supports. It **replaces** the bool `carriesAircraft` of the first design: "hangar
   above 0" means "is an airbase", so one field says both and no rule needs a second one.
2. **Seats.** The seats of one carrier are `hangar + MasteryRules.hangarBonus(research of its owner)`. `MasteryRules.hangarBonus(PlayerResearch r)` is
   `r.levelOf(MasteryLine.navy) ~/ 2`: **one more seat per two levels of the navy line** (level 2: +1, level 4: +2, level 10: +5 at the end of the main
   range; the tail levels 11 to 30 continue at the same rate, so the seats can keep growing, to 20 at level 30: the price and the time of the levels limit
   it, `MasteryRules.costOf`, and the era caps the main range, `eraCap`). The navy line is the carrier's own (`MasteryRules.lineOf(carrier)`, 6.3). Mastery is
   kept when a library is lost (`ResearchRules.advance` keeps `mastery`), so seats never shrink. The bonus is **derived from the level**, as `shareAt` is,
   so no new `MasteryEffect` field is needed. `MasteryRules.effectText(navy, level)` (`mastery_rules.dart:384`) gains the sentence "+1 hangar seat per
   carrier" on every even level; the mastery panel (`mastery_panel.dart:466`) and the era-gift dialog (`era_gift.dart:96`) read that function and show it
   without a change, and the tests pin only the infantry and air texts (`mastery_test.dart:680-685`; K-23). The line and the rate that raise the hangar (the navy line, one seat per two levels) are decided by the owner (D-36 answer 3, Q-32).
3. **The airbase rule.** `AirRules.fuelSlack` and `AirRules.inFuelRange` (`rules/air_rules.dart:36-51`) also take the owner's carriers as an anchor: for an
   aircraft the slack at a carrier is its **fuel minus the Manhattan distance** to the carrier (there is no `fuelBonus`, which belongs to an airfield level), and the
   best of all airfields and carriers counts, as the best airfield does today. Aircraft need not "land": like today they only have to **end their round within
   fuel range** of a base. The rule concerns every unit with `isAir` and `fuel > 0` (fighters, bombers, helicopters, the AWACS, the drones, the transport plane);
   a missile has fuel 0 and takes no seat.
4. **Seats are derived, never stored** (D-30). An aircraft takes a seat only if it is **not** within fuel range of an own land airfield (airfields have no cap, so
   an aircraft that could use either takes none) and **is** within fuel range of a carrier. `AirRules.carrierSeats(state, ownerId)` returns the allocation: it allocates in **two passes** (review pass 4, finding 22): first the aircraft that have **exactly one** carrier in fuel range, in the order of their ids, each taking a seat there if one is free; then every other aircraft in the order of its ids, each at the **nearest** carrier in its fuel range that still has a free one (ties: the lower
   carrier id). The result is still deterministic and stateless, and an aircraft that could use another carrier is no longer left without a seat by an aircraft that had no other choice. The ids are random UUID-shaped strings of the game's seeded random source (`GameRng.nextId`), so the order is arbitrary but stable while a unit lives
   and the same in a replay. An aircraft that gets **no seat counts as out of fuel range**: `inFuelRange` is false and `fuelSlack` negative, so the existing
   out-of-fuel attrition of `AirRules.endOfRound` applies (`outOfFuelDamage`, half of the maximum health per round); **no new damage rule, no changed movement
   command, no stored state**. The allocation is cached as a **last-value record keyed by the identities of `state.units` and `state.buildings` and by the owner's navy level** (the shape of `_lastGameOver`, not an `Expando` on the unit list: the seats also depend on the
   airfields, whose list changes when an airfield is built, lost or upgraded, `fuelBonus` being `level ~/ 2`, while the unit list stays the same, and on `MasteryRules.hangarBonus`; review of 2026-12-21, finding 9). The cache is a pure function of its key, so the unit card ("Hangar 3/5") and the move preview,
   which exist only in the app, can fill it without making a live game differ from its replay. It is computed only for an owner who has a carrier, so a game without one pays one check (a perf guard in the tests). For a hypothetical place (`fuelSlack(state, unit, at)`, read by
   `TerritoryExpulsion._where` and the autopilot) the carrier part answers only if a seat would still be free for that unit there. **The move preview names a displacement:** when the allocation of the target state (one `carrierSeats` call on the hypothetical state, the same call) leaves another aircraft without the seat it holds now, the preview of the move shows "takes the seat of <unit>" (the displaced aircraft would take half of its maximum health at round end), so nothing happens silently.
5. **What a carrier does not do.** No healing (`AirRules.endOfRound` heals only at distance 0 from an airfield, which stays as it is), no training of aircraft (it is
   not a `UnitTrainer`), no `fuelBonus`, and it carries **no land units** (its `capacity` is 0, it is not a transport). It is a base, not a harbour.
6. **A carrier that sinks or sails away** takes its seats with it at once (the allocation is derived): the aircraft that have no airfield and no other free seat in
   reach are out of fuel range and take the existing attrition at round end. Two carriers share the load in the order of rule 4. `TerritoryExpulsion._where`
   (`territory_expulsion.dart:119`) already asks `fuelSlack`, so a stranded aircraft may be moved to a tile where a seat is free, and the file needs **no change**.
7. **What the player and the other readers see.** The unit card of a carrier shows **"Hangar 3/5"** (seats used / seats; the second number includes the mastery
   bonus); an aircraft that relies on a carrier shows "Airbase: carrier, seat 2/5, 5 tiles" and an aircraft without a seat the existing out-of-range warning.
   `unified_action_panel.dart:198-215` (the fuel line reads `distanceToAirfield`, `inFuelRange` and `fuelSlack`) gets a small helper
   `AirRules.nearestBase(state, unit)` for the name of the base; `auto_explore_service.dart:334` (which re-implements the fuel test with `fuelBonus`) calls
   `AirRules.fuelSlack(state, unit, p)` instead of its own loop, and its `:260` call of `inFuelRange` needs nothing. The rule-based AI's `air_module.dart` measures the way
   home with its own list of airfields (`_homeDistance`, `_goHome`) and **never plans with a carrier's seats**, so the cap never binds it; at `advanced` it still builds one
   carrier as a fleet unit (6.5). Stage 12 (the carrier, `hangarBonus`, `carrierSeats` and the navy text).

**Transport helicopter and transport plane (D-31).** Verified in the code: `NavalRules.embark` (`naval_rules.dart:118`) lets any own non-naval, non-air land unit within distance 1
of **any** own unit with `capacity > 0` board it (it uses up the passenger's actions), and `NavalRules.disembark` (`:146`) puts a passenger on a free, walkable, not closed
tile within the **passenger's** `dropRange` of the carrier (1 by default, the paratrooper 4); a stealth unit is refused as a passenger (6.2.2 rule 12). **No rule asks for an
airfield today**: a transport plane can already set troops down next to it anywhere, and the AI uses it only for paratrooper drops (`air_module.dart:343-590`; it loads
at home and drops when the land way is shut). The decision gives the two aircraft two clearly different jobs:

| | `transportPlane` (existing) | `transportHelicopter` (new, stage 13) |
|---|---|---|
| Job | strategic airlift between airfields, paratrooper drop | tactical landing anywhere (air cavalry, Vietnam) |
| Capacity | 4 (unchanged) | **2** |
| Fuel (range) | 10 (unchanged) | **6** |
| Loads and unloads ordinary troops | **only on a tile with an own airfield** (a "runway") | **anywhere**: any free walkable tile within the passenger's `dropRange` (1), as today |
| Paratroopers | keep jumping within their `dropRange` (4) from anywhere (a jump is not a landing); they board only at an airfield | the same existing rule, nothing new |
| Unlocked by | `air_transport` | `rotorcraft` (new, stage 1; this unlock is added in stage 13) |

8. **The runway rule** (small, one line in two functions). `UnitSpec.runway` (bool, default false; **true for `transportPlane`**): `NavalRules.embark` refuses **every** passenger when
   the carrier has `runway` and no own airfield stands on its tile, and `NavalRules.disembark` refuses a passenger whose `dropRange` is 1 under the same condition, both with the new
   `ActionError.noRunway` (text "Needs an airfield"). A paratrooper (`dropRange` above 1) is exempt on unloading and boards only at an airfield, so the AI's airlift is unchanged
   (its plane waits at an airfield until the force is aboard, `air_module.dart:404-440`; a refused `Embark` in `load()` is simply tried again). No change to `MovementRules`, no state.
   The helicopter needs nothing: it is the existing "any unit with `capacity > 0`" machinery with smaller numbers; this closes the question of the first design (decided by the owner, D-31).
9. **Where it shows.** The unit-action panel (`unified_action_panel.dart`) disables the load and unload buttons of a plane away from an airfield with "Needs an airfield" (a small pure
   predicate `NavalRules.runwayMissing(state, unit)` that `embark` and `disembark` also call, so the panel never offers what the rule refuses) and the unit card shows "Runway needed"
   for the plane. `ActionError.noRunway` is the refusal for commands that arrive without that check (a tool, a test, a stale client). The autopilot and the AI airlift are unaffected. Stage 13.

**Marines and landings (D-33).** `marines` (era V, stage 12, trained at a barracks, unlocked by the new technology `amphibious_warfare`, role `footman`, mastery line infantry, 12/7/100,
range 1, 3 actions). In this game every land unit may already step ashore from a boat onto any free walkable tile within its `dropRange` (`NavalRules.disembark`; no harbour is
needed, which is why the owner's "naval infantry lands without a port" is already true for everybody). What is new is **what a unit may do after landing**:

10. `UnitSpec.amphibious` (bool, default false; **true for `marines`**) makes `NavalRules.disembark` leave the passenger `actionsLeft - 1` (never below 0) instead of 0: the step ashore costs
    one action, and the marine may move or attack with the rest in the same round (an assault from the sea). Every other land unit lands with 0 and acts in the next round. No new command, no
    new state, no path-finder change. A closed border still refuses the landing (`borderClosed`), so marines land on enemy land at war and never on closed land at peace; they are not a
    covert unit. The owner decided that marines **keep their actions** after landing (D-36, Q-34), not that they may attack from the boat. The AI lands troops as today and takes the bonus only
    when a unit is adjacent to a target after landing (6.5).

**Tests of this section** (named in section 17): `carrier_hangar_test` (5 seats by default; the sixth aircraft in range of one carrier is out of fuel range; two carriers share the load in id
order; an aircraft in range of an airfield takes no seat; navy level 2 gives 6 seats and level 10 gives 10; a sunk carrier frees nothing; a game without a carrier computes nothing),
`transport_runway_test` (a plane refuses to unload an ordinary soldier away from an airfield and accepts it on one; a paratrooper jumps from anywhere; a plane refuses to load away from an airfield;
a helicopter loads and unloads anywhere and carries 2, a third is refused with `boatFull`; a closed border still blocks the unloading) and `marines_landing_test` (a marine attacks on the round it lands,
a soldier cannot, a marine with 0 actions left stays at 0).

#### 6.2.10 AGI and the research victory

The owner's wish (D-29, decided; the words are translated): at the very end of the research path, once the last chapter (era VI) is researched **completely**, the research **AGI** costs
**three times the cost of the whole chapter**, ideally in **two stages**; the last stage is the **research victory**. It is **on by default** and can be **switched off only in the free game**.
Everything below is the design that carries those words; numbers other than "three times", "two stages", "on by default" and "off only in the free game" are proposals.

1. **Two technologies, not an era** (ADR-011). `agi_1` ("AGI I") and `agi_2` ("AGI II"), both `era: 6`, `branch: TechBranch.science`, at the end of the science branch (stage 15). `agi_1.requires` is the
   list of **all 39 other technologies of era VI**, a literal `const` list (the tree is a `const` list) that a test compares with the derived set "every other technology of era VI", so a technology that joins
   the era later is never forgotten; `agi_2.requires` is `['agi_1']`. "The chapter" is therefore era VI, and the era table gets **no** seventh row: a seventh era would drag in a threshold, `eraOf`,
   `EraPresets`, the key technology table and the frozen neural features (6.2.4 rule 7). Era VI has 41 technologies. A scenario start never seeds AGI (the closure of `agi_1` is the whole era, larger
   than any seeded room, 6.10).
2. **Cost: three times the chapter, paid in two stages.** New field `Technology.chapterCostShare` (int, default 0). When it is above 0, `EraRules.costOf(tech)` (`rules/era_rules.dart:85`) is `share x` the
   per-resource sum of the **scaled costs of the technologies of the same era whose `chapterCostShare` is 0** (the 39 ordinary technologies of era VI; neither AGI technology counts, so `agi_1`'s cost never refers to `agi_2` or to itself; their `EraRules.costOf` values, so the cost factor of era VI, 1500, is already in); `baseCost` stays empty. `agi_1` has
   share 1 and `agi_2` share 2 (the split is decided by the owner, D-36, Q-29), so the two together are exactly three times the chapter. The cost is **derived**, so a balance change in era VI moves AGI with it. **The chapter sum is built once, not summed on every call** (review of 2026-12-21, finding 19): `EraRules._scaled` already builds one static table of the scaled costs of `TechTree.standard` (`_table`, `era_rules.dart:98-126`), and the cost of an AGI technology is entered into that same table when it is built, so `EraRules.costOf` of `agi_1` and `agi_2` is a lookup like every other cost; the tech tree screen and the AI's `_affordable` call it often and never add 39 costs.
   Two pins: `agi_1.cost + agi_2.cost == 3 x sum(the other costs)` per resource, and each single payment is at most `Resource.maxAmount` = **999 999 999** (`resource.dart:52`; stated here once, the other places cite it), because `EraRules.scaledAmount` clamps **silently**
   (`era_rules.dart:93-96`): `agi_cost_test` computes both payments from the era VI table and asserts that each is at most that number. **Estimate, marked as such (the one range of this concept; corrected after the review of stage 3, D-46):** the first design took the base costs of an era VI technology to be of the size of era V's. The 11 legacy technologies of era V have base costs of about 280 / 240 / 220 (wood / stone / iron) and cost about 0.45 M wood, 0.39 M stone and 0.35 M iron in all at factor 150 (about 41 000, 35 000 and 32 000 for one technology), so the 39 ordinary technologies of era VI at the factor 1500, ten times as high, came to about 15 M of
   each resource, **AGI I about 15 M and AGI II about 30 M per resource**. That level was **unreachable for any economy of the game**: the iron income of Hard and Medium at round 220 is 3 600 to 9 300 per round, so the 15 M of iron of AGI I alone would need 1 600 to 4 200 rounds of all of it, and the whole path (the chapter and both payments, about 60 M) 6 500 to 17 000. **What is built (D-46):** the ten technologies of PR 3.2 have base costs of 10 to 17 per resource, about **a twentieth of the first design and of era V's base costs** (14 / 12 / 11 for `computers` where era V has 280 / 240 / 220), so a technology of era VI costs about **half** of one of era V (`computers`: 14 x 1500 = 21 000 wood against 280 x 150 = 42 000) and the estimate falls **about 18-fold** (not by half): about 0.85 M wood, 0.75 M stone and 0.7 M iron for the 39 ordinary technologies, **AGI I about the same and AGI II twice that** (about 1.7 M wood, 1.5 M stone and 1.35 M iron); each payment fits the cap by far. The research victory stays a late goal, but a reachable one. Stage 15 recomputes the estimate from the table and runs the balance run (K-21; checklist 15 adds a floor and a ceiling for the round of the first victory); the owner may revisit the cost level before then. `ResearchRules.startResearch`
   (`research_rules.dart:428`) pays at the start of each stage, as it does for every technology; nothing is new there.
3. **Time.** The `baseTurns` of both equal the longest of era VI, so `EraRules._scaled` (`era_rules.dart:100-126`) places them at `maxTurns` (18 rounds, proposal) and no other time moves. The rounds a stage really takes
   are 18 minus the savings of the player (`ResearchRules.turnsFor`: the `researchTurnsSaved` of its technologies, the great library, a university with library and housing; at least 2 remain), so the countdown
   of a leader is shorter than 18. Catch-up (`CatchUp.rival` and `ally`: what an ally or a visible rival already knows takes less time) matters for `agi_1`; it never applies to `agi_2`, because with the option on the game ends as soon as one player has completed it, so no ally or rival can already know it.
4. **Effects.** While known, AGI I grants continuous live sight of terrain, buildings and units, including concealed units, to the normal sight-sharing side with either fog or victory setting. It does not expose private orders or inventories. D-116 follows the owner request. Additional effect of `agi_1`: `researchTurnsSaved` 2 (every research of the player becomes 2 rounds shorter, an existing field; it keeps the invariant that every technology has an effect or an unlock). `agi_2`: no
   stat effect; its effect is the victory. The `tech_effects_test` of stage 3 exempts exactly `ResearchRules.victoryTech`.
5. **The victory is derived, not stored.** `static const String ResearchRules.victoryTech = 'agi_2'`. `GameState.researchVictory` (bool, default true) is stored with the game; with it true the game is over when
   a player **who is still in the game** has `victoryTech` in `completed`. `ResearchRules.victors(state)` lists those players (empty at once when the option is off or nobody has a research record). It is read in
   `GameState._gameOver()` (`models/game/game_state.dart:989`) like the conquest ending: after the existing tests "last player", "last alliance" and "no human left", one more test
   `researchVictory && ResearchRules.victors(this).isNotEmpty`. There is no stored winner. `winnerIds` (`:1025`) returns, for a research ending, **the victors only**: the players that completed `agi_2`, and nobody else.
   **An alliance does not share the research victory** (decided by the owner, D-36, Q-28): the conquest ending keeps its rule that the last alliance wins together, but an ally of a victor **loses**
   when the victor finishes AGI II. `winnerId` returns the victor when it is alone and null
   for a shared win (two or more players that finished in the same round). A new derived getter `GameState.victoryKind` (`conquest`, `research`; null while the game goes on) names the reason; when both a conquest test and the research test hold, `conquest` wins the
   label. **The cache key:** `isGameOver` is asked before every command and keeps its last answer while the round, the roster, the homeless counts, the diplomacy, the buildings and (if asked) the owners are
   the same (`game_state.dart:959-985`); the key gains the **identity of the `research` map**, which changes when a research starts, ends or is granted and not on a move, so the hot path stays cheap and an answer can never
   be stale when only the research changed (today no path grants `agi_2` in the middle of a round: finds and trades skip it, rule 7, and `advance` runs with the round; the key is kept because it is cheap and a future grant path would otherwise return a stale answer, and the test builds that case directly). Several players that complete `agi_2` in the same `advance` call all win (a shared win). The neural
   self-play code reads `isGameOver` and `winnerIds` generically (`agents/neural/game_env.dart:100`, `episode.dart:140`) and needs no change.
6. **Library and university are the kill switch (existing rules, no new code).** Knowledge lives in the library: at the end of a round `ResearchRules.advance` (`research_rules.dart:495`) **forgets every technology** of a player
   without a library (the mastery levels and the free levels not yet chosen stay) and **drops what runs** at a lost university, and it checks the library **first**. So a player who loses the library before `agi_2` finishes loses `agi_1` and every other technology, a destroyed
   university loses its running stage (the payment is gone), and a library lost in the round `agi_2` would finish means no completion. The victory therefore has natural counterplay: conquer or destroy the library or the
   university (siege, the sabotage of `specialForces`, missiles and the nuclear warhead against buildings, `StrikeRules`), slow the research (a hack, 6.2.5, takes up to 30 % of the research ticks), keep the leader
   diplomatically isolated, and, when the leader is an ally, **break the alliance first** (`LeaveAlliance`, rule 10, whose 15-round lock does not apply while the ally runs `agi_2`): an ally's AGI protects nobody. The victory is evaluated on the state after `advance`, so a library lost **after** the completion cannot undo it: the game is over before the next `advance` can forget anything.
7. **Not tradable, not stealable, not found.** New field `Technology.tradable` (bool, default true), false for both AGI technologies; it means "can only be researched". It is read in three places:
   `TechTradeRules.problem` (`rules/tech_trade_rules.dart:76`; a new value of `TechTradeRule`, text "AGI cannot be traded"): the deals (`diplomacy_deals.dart:124` and `:193`), the AI's deal search
   (`diplomacy_module.dart:243` and `:549`) and the spies' theft (6.8 idea 2 reuses `TechTradeRules.problem`, so theft can never give more than a trade could) all go through that one function; the cyber panel shows
   progress only and gives nothing. And `EventRules.pickFind` (`rules/event_rules.dart:1165`): a find site hands a **random technology of the player's era without checking its prerequisites** ("the gap in
   the tree is allowed"), which would otherwise hand `agi_2` out and end the game on the spot. Tools that grant the whole tree (`--alltech` of `tool/tournament.dart` and the `alltech` argument of `ai_sim.dart` and `fort_sim.dart`
   hand over `TechTree.standard.technologies`) must skip `victoryTech`, or every such game ends at once.
8. **The race is public.** `ResearchRules.raceOf(state)` (derived, nothing stored) returns per player still in the game the AGI stage reached (none, `agi_1` done, `agi_2` done) and, for a stage that runs, the rounds left
   (the smallest `turnsLeft` over its universities). It is **not fogged**: like the score, which is computed from the real state (6.6), and unlike the era comparison, which needs a rival in sight
   (`EraRules.visibleRivals`). The reason is fairness: a victory that a player cannot see coming cannot be answered. The UI shows it (6.4) and the AI reads it through `AiView.researchRace` (6.5). With the option
   off the race is hidden and the AI ignores it. In this mode the AI may buy AGI I for global sight under ordinary budget rules and skips AGI II (D-116).
9. **The option** (free game: offered; scenarios: hidden and always on). `GameSetup.researchVictory` (bool, default **true**, written to JSON only when false, like `fogOfWar` the other way round,
   `game_setup.dart:166`), `SetupOption.researchVictory` (one enum line and its copy function, `scenario/setup_option.dart`) and one row in `GameOptionsPanel`
   (`flutter_app/lib/screens/start/game_options_panel.dart`, an `OptionSeg<bool>` like fog of war, "Research victory: On / Off"). The value reaches the game through the one funnel of the options,
   `StartOptions.of(setup)` and `SetupOptions.applyTo` (`scenario/start/start_options.dart`, `setup_options.dart`), so a start, a tool and a test apply it the same way. `GameState.researchVictory` stores it, written to JSON
   only when false (`game_state.dart:1347` is the pattern), so every default save and checksum stays as it is. **Scenarios.** `Scenario.hiddenOptions` (`scenario/scenario.dart:107`) lists the option for **every
   scenario except the free game** and the start takes `true`. Hiding alone is **not enough**: `SetupPolicy.hidden` only does not offer an option and "keeps the value the set-up has" (`setup_policy.dart:6-7`), so a
   remembered `false` of the last free game would leak into a scenario. The start of a scenario therefore also copies `researchVictory: true` after `SetupPolicy.enforce`, the same line that `enforce` is for the options a
   policy fixes (the exact place is for the scenario session, K-22). This keeps ConceptScenarioEngine D-03 ("victory, defeat and scoring as in the free game") true: the scenarios play the free game's default rules.
   It is a game option like fog of war, **not a feature flag** for unfinished content (D-17): the two technologies are in every game, and the option only decides whether `agi_2` ends it. With the option off, `agi_2`
   can still be researched and has no further effect. **Coordination:** `game_setup.dart`, `setup_option.dart`, `game_options_panel.dart` and `scenario.dart` are files of the scenario session; the new field and
   enum value follow the coordination rule of section 16 (one line in each; K-22).
10. **AI** (6.5; no new level and no new type). The `ResearchModule` already ranks everything off its list last, cheapest first, so AGI is automatically the last pick, but `_pick` only takes what it can pay now: once only AGI is
    left the AI keeps the stage cost as a spending **reserve** (derived, `AiPlan.agiReserve`, and read through the one hook `AiPlan.canSpend` that every spending module calls; **it covers economy, training and building**, and it is exempt while the AI defends and for a payment that acts against a research leader, 6.5), otherwise no AI could ever hoard the payments of about 0.85 M and 1.7 M of wood per resource (an estimate, rule 2, D-46).
    A **leader** is a player that holds `agi_1` or runs `agi_2` (`ResearchRules.raceOf`). `DiplomacyModule` ranks **any** player that runs `agi_2`, **an ally included**, as the top threat. **Alliances with a leader** (review of 2026-12-21, finding 7; these are four rules that must agree with the existing ones):
    (a) **The lock does not outlast the race.** `LeaveAlliance` is refused for the first `Diplomacy.allianceRounds` (15) rounds of an alliance (`DiplomacyRules.leaveAlliance`, `diplomacy_rules.dart:324`, `ActionError.allianceLocked`), and `agi_2` runs at most 18 rounds and as few as 2 (rule 3), so the lock could outlast the race
    and shield the leader. **The lock is lifted for a player one of whose allies runs `agi_2`**: `leaveAlliance` skips the `allianceLocked` test then (an ally that holds `agi_1` and starts `agi_2` is that case from the round of the start; derived from `ResearchRules.raceOf`, nothing stored; one added condition in the one function,
    for every player, human or AI). (b) **No new alliance with a leader.** From `basic` on the AI neither proposes nor accepts an alliance with a player that holds `agi_1` or runs `agi_2`, so a human cannot buy the lock of a fresh alliance in the round it starts `agi_2`. (c) **The AI leaves when the ally starts.** At `advanced`
    it leaves the alliance as soon as an ally runs `agi_2`, in the round after the start (the exception of (a) makes it possible at once; the old rule "at most 8 rounds left" could come too late for a race of 2 rounds and is dropped), with `LeaveAlliance` (an **existing** command, `game_command.dart:222`, issued as in `_betrayIfWinning`, `diplomacy_module.dart:670`;
    verified cost: `DiplomacyRules.leaveAlliance` makes peace with **every** ally at once, marks the leaver a traitor and, with deep diplomacy, books `allianceLeft` against each former ally). **Decided here:** in this case the AI **ignores the reputation floor** of `_betrayIfWinning` (`betrayalReputationFloor`) and accepts the traitor mark, because while it is
    allied it cannot stop the research militarily (an ally can be neither attacked nor hunted) and losing the game is worse than the mark; the choice to leave is a proposal and a seeded test pins it (stage 15). **Until it has left, the allied leader is only ranked as the top threat: it is not hacked** (`Hack` refuses an ally with `hackTargetInvalid`, 6.2.5 rule 1; no rule
    changes that), and the hack, the strikes and the other actions against the leader begin after the alliance is left. (d) **Then it declares war.** `LeaveAlliance` leaves the two at peace with no lock and `DeclareWar` is instant (`diplomacy_rules.dart:48-70`, refused only by a `peaceLock`), so the AI declares war on the former ally in the same turn or the next one (a seeded test pins "within one turn of leaving"),
    and `HuntModule` and `SiegeModule` put that player's libraries and universities first among their targets once the two are at war. The reserve and the race awareness are for `ArsenalSkill.basic` and
    `advanced` only. The frozen neural network sees none of it (`_legacyEra` over the 59 legacy technologies).
11. **UI** (6.4): the two AGI cards as a capstone at the end of the science branch with the chain "AGI I, AGI II, victory"; a "Research race" badge and a countdown banner; the game-over title "Research victory" from
    `victoryKind`; the option row. Tech description of `agi_2`: "The research victory: you win the game, your allies do not (if the research victory is on)".
12. **Tests of this section** (section 17): `agi_cost_test` (the 3 x pin per resource and the cap of 999 999 999 per payment), `research_victory_test` (game over and winners with the option on and off, a victor's ally loses, simultaneous completion, a
    library lost in the completion round, an eliminated victor, the cache refreshed when only the research changes (built directly), `victoryKind`), `tradable` tests (a trade, a theft and a find refuse AGI), `setup_option_test` (hidden and
    true in a scenario, a stale false overridden, the free game offers it) and a free-game save without the key that is byte-identical (checksums unchanged). **Why this shape:** the victory reuses the two rules that already
    decide what a player knows (library, university) instead of adding a thing to destroy; it stores nothing that could disagree with the research sets; and tying the cost to the chapter makes the end an
    economy test that scales with every later change of the tree.

#### 6.2.11 Exoskeletons: land units walk twice as far

The owner's wish (D-34, decided; the words are translated): the technology **exoskeleton** should also mean that the land units can all walk **at least twice as far as before**, and yes, **all of them, from the
settler and the farmer up to the soldiers**. The effect is decided; the mechanism below is the design that carries it (ADR-013) and its numbers are proposals.

**What the code does today** (read in the repository):

- A unit stores `maxActions` (set at creation from `UnitSpec.actions`, or by constants in the older unit classes) and `actionsLeft`; `Unit.resetActions` (`models/units/unit.dart:157`) refills it for every unit at the start of a
  round (`GameState._resetUnitActions`, `game_state.dart:1141`).
- **`actionsLeft` is one pool for walking and for work.** A step costs one action (`MovementRules.moveUnit` deducts the path cost, `movement_rules.dart:83`; the reach is `PathFinder.reachable(state, unit, unit.actionsLeft)`,
  `:51` and `:144`), and building (`build_rules.dart:430`), harvesting (`harvest_rules.dart:40`) and engineering (`engineering_rules.dart:42` and `:95`) spend from the same pool. **An attack ends the unit's round**
  (`combat_system.dart:178` and `:188`, `combat_rules.dart:386` set `actionsLeft` to 0), so more actions would not mean more attacks.
- `PathFinder.reachable` is a breadth-first search in which every step costs one (`_reachableWith`, `path_finder.dart:104-190`); its cache key holds the start, the budget and the kind of unit (`_ReachKey`, `:62-67` and `:1298`), and a
  `_Context` is carried over to a new state whenever the units, buildings, diplomacy and map are the same (`_sameWorld`, `:907`), which does **not** compare the research.
- The reach is read as a budget in about 25 places: `MovementRules` (`:38`, `:51`, `:144`), `BorderCrossing` (`border_crossing.dart:46`, `:56`), the AI (`tactics.dart:577`, `:640`, `military_module.dart:680`, `:1136`, `hazard_module.dart:30`,
  `map_scan.dart:153-218`, `passage_exit.dart:47`, `economy_module.dart:171`, `build_helper.dart:23`) and the app (`auto_harvest_service.dart:380-385`, `worker_autopilot.dart:131`, `auto_travel_service.dart:187-205`, `wall_plan.dart:417` and `:486`,
  `army_overview.dart:351`, `game_screen_army.dart:208`, the unit card pips `action_panel_3d.dart:996` and the dots of `ui3d/render/models.dart:796`). The AI also uses `maxActions` as the reach of an **enemy**
  (`tactics.reachOf`, `tactics.dart:105`, used at `:181`, `:183` and `:347`; `military_module.dart:815`).
- No technology changes the pool today: `Technology` has no movement field.

**Design.**

1. **Walking only, not work: a stride.** With `exoskeletons` a land unit **pays one action per two steps** (`ceil(steps / 2)`): a unit with `a` actions walks `2a` tiles (exactly double; an odd last step costs a whole action), while
   building, harvesting, engineering and the founding of a city cost what they cost. The two alternatives are rejected (A-35, A-36): **doubling the pool** would also double building, harvesting and engineering per round, a free economic
   boost the owner did not ask for; **raising the stored `maxActions`** of every land unit when the technology is learned would be a state change across all units that has to be undone unit by unit when the library is lost.
2. **Data, derived, nothing stored.** `Technology.landStride` (int, default 1; **`exoskeletons` 2**). `ResearchRules.landStride(PlayerResearch r)` is the greatest `landStride` of the completed technologies, cached per set of completed
   technologies like `ResearchRules._bonusesOf` (`research_rules.dart:56`). A player who loses the library (all knowledge is forgotten, 6.2.10 rule 6) is at stride 1 again at once: no per-unit undo exists because nothing was stored.
3. **One choke point.** `MovementRules.strideOf(state, unit)` is the `landStride` of the owner's research for a unit of domain land that is not embarked, and 1 for boats, aircraft, missiles, drones (they are aircraft) and the virtual tower.
   `PathFinder.reachable(state, unit, budget)` takes its budget **in actions**: it searches `budget x stride` steps and returns, per tile, the cost `ceil(steps / stride)` in actions; `moveUnit` charges that cost. A caller that hands
   `unit.actionsLeft` (less a reserve) to `PathFinder.reachable` and compares the returned **costs** with actions (`moveUnit`, `validMoves`, `BorderCrossing`, `hazard_module`, `tactics.dart:577` and `:640`, `military_module.dart:680` and `:1136`,
   `fleet_module`, `siege_module`, `auto_harvest_service.dart:380`) gets the doubled reach **without a change**. **A caller that cuts a route, a distance or a reach formula at `actionsLeft` tiles does not** (review pass 4, finding 1; the first draft said
   every caller did, `map_scan` included): the common AI pattern `route[min(route.length, unit.actionsLeft) - 1]` uses the action count as a number of **tiles**, so a stride-2 unit would take a leg of `a` tiles, pay `ceil(a / 2)` actions and leave half of
   its actions unused; the modules move each unit once per turn, so every computer player's land units would walk at stride 1 and D-34 would not hold for them. Each such site reads the steps through
   `MovementRules.reachBudget(state, unit, {reserve})` (steps: `(actionsLeft - reserve) x stride`), `MovementRules.legEnd(state, unit, route, {reserve})` (the tile where a leg along the route ends: `route[min(route.length, reachBudget) - 1]`) or
   `MovementRules.walkCost(state, unit, steps)` (actions: `ceil(steps / stride)`; the three names are proposed here). The sites are a finite list that a grep of 2026-12-21 produced (about 40 places in `agents/`, `flutter_app/lib/services`,
   `ui3d` and `screens`): **Appendix A lists each with file and line and says what it becomes**, PR 14.6 redoes the grep, and the guard test **`reach_budget_audit_test`** (stage 14) greps the sources and fails when a line that uses `actionsLeft` or
   `maxActions` for a route cut, a distance, a reach or a pace is not on its allow-list (Appendix A, the last row of the stride table).
   - **Cache.** The `_ReachKey` gets the stride as a field, because a context survives a change of research (`_sameWorld` does not compare it) and a reach computed at stride 1 must not be returned at stride 2. The route memo `_RouteKey`
     (`:1279`) holds no budget and needs no stride: a route is a list of tiles, its shape does not depend on the stride. The search window is 256 tiles wide (`_window`, `_half = 128`, `path_finder.dart:37`); `budget x stride` must stay inside
     `_half`: the largest budget that is asked is `maxActions x 6` (`passage_exit.dart:47`), so a 9-action light tank at stride 2 asks 108 steps, 20 tiles inside the window; a test asserts `max(maxActions of the land units) x 6 x 2 <= PathFinder.maxReachSteps` (the public name of `_half`, added in PR 14.5).
   - **Callers that pass a distance, not the unit's own actions,** keep the meaning "tiles": `worker_autopilot.dart:131` (`searchRadius`) and `auto_harvest_service.dart:322` (`radius`) ask for the step variant (`PathFinder.reachableSteps`, the function as it is
     today; a name proposed here); `passage_exit.dart:47` (`actionsLeft * 6`) is a number of rounds of walking and keeps the meaning of actions.
   - **The early stops of `moveUnit`** need no conversion: the mine branch (`movement_rules.dart:73`, `used = i + 1`) is for boats only, whose stride is 1, and the bump of 6.2.2 rule 10 spends **all** the remaining actions (`actionsLeft: 0`), so
     neither charges steps as actions; the Manhattan check at `:38` compares with `reachBudget`.
4. **Who.** Every land unit of the owner: settler, farmer, lumberjack, miner, architect, commander, spy, all infantry, cavalry, siege and armour (the new units included: the light tank with its 9 actions walks 18 tiles), the partisan and the
   special forces. Not boats, aircraft, missiles, drones or the virtual tower. A unit that rides a boat or a transport does not walk, as today (`validMoves` of an embarked unit lists only the tiles beside its carrier).
5. **AI.** For its own units the AI reads `MovementRules.strideOf`. For the units of a **rival** it must not read the technology list (hidden information): it assumes **stride 2 for the land units of a rival in era VI** and 1 otherwise;
   the AI reads the era of a rival **only through `EraRules.visibleRivals`** (a rival in sight, which is the owner of every rival unit the AI sees; `ui3d/hud/rival_era.dart` shows the same to a human), and never its research. The assumption over-estimates a rival that has not yet researched `exoskeletons`, which is the safe side for threat ranges.
   `tactics.reachOf` (`tactics.dart:105`) becomes `(maxActions - 1) x stride + attackRange` (one action stays for the attack, which ends the round) and takes the stride, or the state, as a parameter; `military_module.dart:815` the same.
   The first draft's `maxActions x stride - 1` is larger by one stride and also safe. **The copies of this formula** change with it: `tactics.dart:183` and `:348` (`e.maxActions`), `military_module.dart:826`, `:883` and `:957` (`actionsLeft - 1 + attackRange`),
   and in the app `march_service.dart:68` and `auto_travel_service.dart:377` (`maxActions - 1 + attackRange`, the same formula as `tactics.reachOf`) and `auto_harvest_service.dart:413` (`maxActions + range`); the app reads a rival's era only through
   `EraRules.visibleRivals` too (Appendix A lists them).
6. **UI.** The unit card keeps its pips "actions 3/3" (the work pool) and shows the walking distance **"Walks 6"** instead of 3 once the stride is 2 (`actionsLeft x stride`); the movement range overlay is the real reach (it asks `validMoves`,
   which uses the same search; the 18-tile reach of a stride-2 light tank is 685 tiles, so PR 14.6 checks how the overlay is built and, when it makes one node per tile, paints it as one layer, with a widget test on its node count; review of 2026-12-21, finding 18); the travel estimate counts rounds with `maxActions x stride` steps.
7. **The technology.** `exoskeletons` (era VI, branch land, stage 14, `requires` unchanged: `robotics`, `modern_medicine`): `healFraction` 0.4 **and `landStride` 2**. Description: "Units heal faster and land units walk twice as far". The heal
   part is a field **per player** (`ResearchRules.healFraction`, `research_rules.dart:361`, handed to `HealingRules.heal` as `fractionFor: owner`), so it heals every unit of the owner; a heal for land units only would need a rule that does not exist. The heal part is the original effect of the technology in the first design (6.8 idea 12); D-34 added the stride, and the heal stays so that the decided description "units heal faster" still holds (0.4 against 0.3 of `medicine`; K-26 lists it).
   The tech-effects test (6.2.10 rule 4) knows the new field.
8. **Limit that follows from "derived, nothing stored".** The cost is charged per move command: `ceil(steps / 2)`. One command of 2 tiles costs 1 action; two commands of 1 tile cost 2. The doubling therefore holds for one leg per command,
   which is how the player's click, `AutoHarvestService._stepToward` and the travel service already move; **a caller that cuts a route at `actionsLeft` tiles gains nothing until it reads `reachBudget` or `legEnd` (rule 3: `MapScan.stepToward` and the walkers of the hunt, event, build, ruin, research and fortify code are of this kind)**, and a caller that walks tile by tile gains nothing even then. Carrying the odd half step to the next command would remove the
   limit but needs a stored value on the unit, which the design avoids.
9. **Tests (stage 14).** `exoskeleton_stride_test`: a soldier with 2 actions reaches 4 tiles and pays 2 actions; a settler, a farmer and an architect too; 3 steps cost 2 actions; a boat and an aircraft are unchanged; building, harvesting and engineering
   cost the same; after the library is lost the stride is 1 again; `reachOf` for an own unit and for an era VI rival; the `PathFinder` cache does not return a stale reach after the research changes (`PathFinder.memoize` on and off); a
   `border_crossing` reach query with stride; the path costs of an existing save are unchanged without the technology (a player without it plays exactly as before); **the computer player at stride 2** (review pass 4, finding 1): on a state in which the
   owner has `exoskeletons`, one turn of the rule-based agent moves a settler and a soldier of 3 actions **6 tiles** (not 3) along a long route (the hunt walker and `MapScan.stepToward`), and one case per route-cut site of Appendix A with a stride-2 unit. **Every such case has a stride-1 twin** (review pass 5, finding 5): the same unit without the technology gets exactly the leg, tile and decision that today's line gives, byte for byte (equal `Position` lists and equal commands), so a dropped term, such as the `- 1` of `hunt_module.dart:761` and `research_module.dart:421` where the builder stops on the tile before the site, fails at stride 1.
   **`reach_budget_audit_test`** (one file in `packages/game_core/test/` over `lib/src/agents` and `lib/src/rules`, one in `flutter_app/test/` over `lib/services`, `lib/ui3d` and `lib/screens`): every source line that contains `actionsLeft` or `maxActions` must
   match one of the allowed shapes (a comparison with 0, a `copyWith(actionsLeft: ...)` or a deduction of the work pool in `rules/`, an argument of `PathFinder.reachable(state, unit, <actions>)`, a pips or "actions 3/3" display, a sort key or a pick between two units, a full-pool test `actionsLeft >= maxActions`) or be
   an exact trimmed line of the allow-list file `reach_budget_allow.txt` next to the test (each entry with a reason; the file is built from the grep of PR 14.6: every line of the grep that is not a route cut, a distance, a reach or a pace gets an entry with a one-line reason such as display, state diff, work-pool test, harvest amount or tuple of a render key); any other line, a route or budget cut at a raw `actionsLeft`, fails with "use MovementRules.reachBudget, legEnd or walkCost". **The stride's
   performance guard** (N-02): the test builds a state **in which the owner has `exoskeletons`** (the research record of the owner gets the technology by `copyWith`, on an open 60 x 60 field and on `tool/bench/saves/late_r300.json.gz`), counts
   `PathFinder.reachNodes` of `reachable` for every land unit at its full actions once with `exoskeletons` removed from the owner's research (stride 1) and once with it (stride 2), and asserts `nodes(2) <= 4.5 x nodes(1)` (proposal; the area of a diamond of radius `2b` is about four times that of radius `b`)
   and, on the open field, the exact count `2r(r + 1) + 1` for `r = budget x stride` (`reachNodes` counts the start tile, N-02); a state of a player **without** the technology gives the stride-1 counts (hand counts on the open field; equality with the base is decided by the bench gate of the stage row, not by a unit test); the window guard of rule 3 is asserted. `stealth_attack_test` gets one stride case: a
   stride-2 unit that bumps on the third step ends on the last free tile with 0 actions. **`light_tank_raid_test`** (K-27, Appendix C): a light tank of a player with `exoskeletons`, 16 tiles from an undefended library of a rival at war, takes it in one
   round by walking onto it (the capture is the move onto the building's tile, `movement_rules.dart:93`; the light tank captures because `UnitSpec.captures` defaults to true and a library does not fall by damage; 16 tiles are 8 of its 9 actions at stride 2, and a library 18 tiles away takes all 9), and the same raid fails when a tower or a unit covers the approach; the K-21 balance run reports `agi_pace` with and without light tanks (stage 15, PR 15.4).
10. **Risk K-26 (balance and tempo).** Doubling land movement in the last era changes the tempo of attack, defence and expansion: a settler can found far from the capital, a raid crosses a border in one round, the AI's threat ranges grow, and the light tank (9 actions, K-27) walks 18 tiles and can reach a rival's library or university in one round (`light_tank_raid_test`; a captured library ends that rival's AGI race, 6.2.10 rule 6). Mitigation: only from era VI and only once `exoskeletons` is researched (it requires `robotics` and `modern_medicine`), one number (`landStride` 2) in the technology row, the balance tool runs a late-era game with and without it, and the AI
    assumption of rule 5. **ADR-013:** the stride is derived from the owner's research and applied at the path-finding choke point, not stored. Stage 14, with `exoskeletons`; the AGI cost formula is unaffected.

#### 6.2.12 Unit upgrade path

> Widened by D-120 (2027-01-02): 34 links, several types may share a successor, and a few rules below changed. What holds today is in
> [`docs/unit-upgrades.md`](../../unit-upgrades.md); this section is the design of stage 16.

The owner's decision (D-37, 2026-12-21; the words are translated): every older unit gets a successor, for example legionary, musketeer, motorised infantry, in about eight chains; a unit can be upgraded in a suitable city
against the price difference, **cut by the owner to half of the difference**, and keeps its rank and its share of health; outdated types disappear from the training list so that they do not get in the way. The decision is final;
the mechanism below is the design that carries it (ADR-014) and its numbers are proposals. The unit types are **not** merged (D-24 stays, A-37): `UnitSpecs` stays a constant table.

**What the code does today** (read in the repository on 2026-12-21):

- `UnitSpecs` is a `const` list read by `type.index` (`unit_spec.dart:95`, `:100`); no field relates one type to another and **nothing converts a unit**: `MasteryRules._upgradeExisting` (`mastery_rules.dart:532`) only raises the maximum
  health of the units of a line when a level is reached, and the command `UpgradeBuilding` upgrades buildings.
- A unit's **rank is derived**, never stored: `VeteranRules.rankFor(xp)` (`veteran_rules.dart:168`) over `CombatCapability.xp`; the same capability holds the health (`currentHealth`, `maxHealth`) and `guardRound`. The class comment of
  `VeteranRules` already says "research and upgrades copy it" (`veteran_rules.dart:97`); `CombatCapability.copyWith` keeps every field it is not given, and `UnitFactory.fromJson` reads `xp` back (`unit_factory.dart:180`), so a rank survives a save.
- **The per-resource price of a unit is not in `UnitSpec`.** It is a row of the table of the building that trains it: `Barracks._unitTypeCosts` (an *instance* field, `barracks.dart:11`; `getTrainingCost`, `:129`, falls back to `UnitSpec.foodCost`
  plus iron at `:133` for a missing row and takes the level discount off), `Harbour._costs` (`harbour.dart:51`) and `Airfield._costs` (`airfield.dart:51`); `ResearchRules.trainingCost` (`research_rules.dart:60`) adds the technology and housing
  discounts of the barracks and the lighthouse of the harbour. A price that is a function of two specs alone does not exist today: it needs the list prices of the trainers (rule 4).
- A new unit is made by `UnitFactory.createUnit`, which **draws an id from `GameRng`** (`SpecUnit.create`), and `ResearchRules.shapeNewUnit` (`research_rules.dart:124`) gives it the health bonus of technologies and mastery
  (`ResearchRules.healthBonus`, `:112`) and, trained in a city with an arena, the arena's. Training gives no score (`ScoreService.addUnitTrainingPoints`, `score_service.dart:25`, does nothing).
- `maxActions` comes from the spec when a unit is made and `actionsLeft` is refilled each round; an attack sets `actionsLeft` to 0 (6.2.11). Upkeep is derived from the type: `UpkeepRules.upkeepOf` (`upkeep_rules.dart:23`) sums `unit.spec.upkeep`.
- Passengers are the map `GameState.cargo` (boat id to passenger ids, `game_state.dart:67`); a boat carries at most `NavalRules.capacity(type)` (`naval_rules.dart:18`); a unit on board cannot act (`GameState.isEmbarked`, and
  `executeCommand` answers `ActionError.embarked` for the actor of a command, `command_executor.dart:13`).
- `ResearchRules.canTrain` (`research_rules.dart:224`) is the one predicate "may this player train this type"; a player that loses its last library forgets every technology (6.2.10 rule 6).
- **Airfields and fortresses never stand on city tiles** (`CityArea.outsideOnly`, `city_area.dart:84`); barracks and harbours are not city-only either. "In a city with the fitting building" is therefore read as "at an own building that
  trains the successor" (rule 3).
- The training lists are built from `trainer.trainableUnits` in four places: the 3D panel (`action_panel_3d.dart:514`), the classic panel (`unified_action_panel.dart:636`), the autopilot (`training_runner.dart:179`) and the AI
  (`TrainingModule._fighters`, `training_module.dart:179`).

**What was checked against the chains of D-37, and what changed** (the decision says "about 8 chains"; every link was read against the unit table of 6.3 and the technologies):

- **Strength.** A link is a successor only if the unit does not get weaker: the chain test (rule 1) uses `1.5 x attack + defence + health / 10`, the formula of `AiView.strengthOf` (`ai_view.dart:1045`), at the table's values.
- **Bomber chain: the heavy bomber leaves it.** `bomber -> heavyBomber -> jetBomber` fails on the table: the heavy bomber (14/4/140, building damage 8, strength 39, list price about bomber x1.7) is stronger and dearer than the jet bomber
  (16/4/100, building damage 5, strength 38, list price about bomber x1.5), so the jet bomber as its successor would cost 40 health and 3 building damage for a price of 0 (the jet bomber is the cheaper type). The chain is `bomber -> jetBomber -> stealthBomber`;
  the heavy bomber is the strategic specialist with no predecessor and no successor.
- **Cavalry chain: the armoured car leaves it.** `rider -> dragoon -> armouredCar` fails too: the armoured car (10/5/80, a5, strength 28) is weaker than the dragoon (12/6/90, a3, strength 33) in attack, defence and health at about the
  same price. The chain ends at the dragoon. The armoured car heads its own chain to the **light tank** (15/5/90, a9, range 2, strength 36.5; list price about tank x0.7): the eighth chain.
- **Infantry chain: one number moves.** The motorised infantry (13/7/100) was a hair weaker than the musketeer (37.0 against 36.5), so its attack is raised to **14** in 6.3 (strength 38.0); the loss of range (2 to 1) is paid by 4 actions instead of 2.
- **Main battle tank: the price moves.** Its cost class "about heavyTank" would make the upgrade free; it becomes "about heavyTank x1.2" (6.3).
- **Technologies.** The successor of every link has a technology that exists or is added by its stage (the column below); the stealth fighter and bomber need `stealth_technology`, which requires `fighters` and `computers` but **not**
  `jet_engines`, so a player can hold the stealth technology and not the jet one (rule 8 below handles it: the direct successor decides).
- **Builders.** Every type of the table is `builtFromSpec` (the armed ones by the rule of 6.9), so the upgrade can build the new unit from `UnitSpecs` alone; a type made by a hand-written class (soldier troop, archer, knight) is in no chain.

**The chains** (eight, 24 types, 16 links; the order is the order of the upgrades):

| # | Chain, oldest to newest | Trained at | Technology of each successor, in order |
|---|---|---|---|
| 1 | `legionary` -> `musketeer` -> `motorizedInfantry` -> `mechanizedInfantry` | barracks (the fortress also trains the musketeer) | `gunpowder`; `motorisation`; `armoured_warfare` |
| 2 | `catapult` -> `cannon` -> `howitzer` -> `selfPropelledGun` | barracks | `artillery`; `heavy_ordnance`; `armoured_warfare` |
| 3 | `galley` -> `warship` -> `galleon` (shown as "Battleship") | harbour | `navigation`; `naval_supremacy` |
| 4 | `fighter` ("Propeller Fighter") -> `jetFighter` -> `stealthFighter` | airfield | `jet_engines`; `stealth_technology` |
| 5 | `bomber` ("Propeller Bomber") -> `jetBomber` -> `stealthBomber` | airfield | `jet_engines`; `stealth_technology` |
| 6 | `tank` -> `heavyTank` -> `mainBattleTank` | barracks | `heavy_armour`; `main_battle_tank` |
| 7 | `rider` -> `dragoon` | barracks | `cavalry_tactics` |
| 8 | `armouredCar` -> `lightTank` | barracks | `armoured_warfare` |

Every other type has **no successor**: the specialists (pikeman, machine-gun team, anti-tank gun, tank destroyer, mobile flak, partisan, special forces, marines, rocket launcher, gas artillery, airship, heavy bomber, strike fighter,
the helicopters, the carrier, the submarines, the destroyer, the drones, the missiles, the spy, the SAM launcher, the awacs, the mobile radar), the units of today outside a chain (knight, soldier troop, archer, mercenary, ram, cruiser,
flak cruiser, patrol bomber, paratrooper, scout boat, fishing boat, minelayer, minesweeper, scout plane, transport plane) and the civilians. The commander, the architect and the settler are not fighters of a chain either.

**The links** (stats as attack / defence / health, `a` actions, `r` range; strength as above, at full health; the price is half the difference of the list prices, rule 4: the two real rows are marked, the others come from the cost classes
of 6.3 and are proposals):

| Link | Successor exists from | Stats | Strength | Price |
|---|---|---|---|---|
| `legionary` -> `musketeer` | today (the legionary: stage 10) | 10/8/100 a2 -> 14/7/90 a2 r2 | 33.0 -> 37.0 | 28 food |
| `musketeer` -> `motorizedInfantry` | stage 11 | -> 14/7/100 a4 r1 | 37.0 -> 38.0 | 19 food, 10 iron |
| `motorizedInfantry` -> `mechanizedInfantry` | stage 12 | -> 15/9/120 a4 | 38.0 -> 43.5 | 30 iron |
| `catapult` -> `cannon` | today (the catapult: stage 10) | 10/2/70 a2 r3 -> 14/2/70 a2 r4 | 24.0 -> 30.0 | 12 food, 12 wood, 9 iron |
| `cannon` -> `howitzer` | stage 11 | -> 20/2/80 a1 r5 | 30.0 -> 40.0 | 30 food, 30 wood, 23 iron |
| `howitzer` -> `selfPropelledGun` | stage 12 | -> 18/6/110 a3 r5 | 40.0 -> 44.0 | 10 food, 73 iron |
| `galley` -> `warship` | today (the galley: stage 10) | 8/4/80 a4 r1 -> 15/6/100 a4 r3 | 24.0 -> 38.5 | 20 food, 25 wood, 12 iron |
| `warship` -> `galleon` | today | -> 22/9/170 a4 r3 | 38.5 -> 59.0 | 40 food, 35 wood, 20 iron |
| `fighter` -> `jetFighter` | stage 13 | 14/6/80 a7 -> 20/6/90 a9 | 35.0 -> 45.0 | 42 food, 30 wood, 30 iron |
| `jetFighter` -> `stealthFighter` | stage 5 | -> 22/8/90 a8 | 45.0 -> 50.0 | 63 food, 60 wood, 60 iron |
| `bomber` -> `jetBomber` | stage 13 | 12/3/90 a6 -> 16/4/100 a8 | 30.0 -> 38.0 | 43 food, 35 wood, 25 iron |
| `jetBomber` -> `stealthBomber` | stage 5 | -> 18/4/100 a7 | 38.0 -> 41.0 | 85 food, 70 wood, 95 iron |
| `tank` -> `heavyTank` | stage 12 | 24/12/160 a3 -> 34/13/220 a2 (D-60) | 64.0 -> 86.0 | 100 food, 80 iron |
| `heavyTank` -> `mainBattleTank` | stage 14 | -> 36/13/240 a3 r2 (D-95) | 86.0 -> 91.0 | 40 food, 32 iron |
| `rider` -> `dragoon` | today | 6/2/50 a4 -> 12/6/90 a3 | 16.0 -> 33.0 | 25 food, 18 iron |
| `armouredCar` -> `lightTank` | stage 12 | 10/5/80 a5 -> 15/5/90 a9 r2 | 28.0 -> 36.5 | 30 iron |

**Stages along a link.** A successor may exist at an earlier stage than its predecessor (the stealth fighter and the stealth bomber are stage 5 units, the jet fighter and the jet bomber stage 13): that is harmless, because the command `UpgradeUnit` is stage 16, when all 82 units exist, and the lists hide a type by the availability of its **direct** successor (rule 8), so a player with `stealth_technology` and without `jet_engines` still trains the propeller fighter. `unit_chain_test` pins both: every successor of a link is one of the 82 types and exists by stage 16, and the hiding of a type follows `canTrain` of its direct successor and nothing else.

An upgrade costs about 8 to 40 % of the successor's list price per resource (proposal values; the iron of the rider's upgrade is 18 of 50, 36 %); it is the owner's intent that an old army is renewed for far less than it costs to rebuild, and it keeps the rank (K-28 watches the number).

**Design.**

1. **Data: one field, constant.** `UnitSpec.successor` (`UnitType?`, default `null`) sits on the row of the older type; 16 rows set it. Nothing is derived at run time and nothing depends on the owner or the era (D-24, A-37). A test, `unit_chain_test`,
   pins the shape: no cycle; a type has at most one predecessor; the successor has the same `domain` and is trained by the same kind of building (`Barracks`, `Harbour` or `Airfield`); every type of a chain is `builtFromSpec` and has a row in
   its trainer's table (so `listCost` is never empty); along every link the strength does not fall and `price(from, to)` is not empty (no free upgrade).
2. **What the rule checks.** `UnitUpgradeRules.check(state, playerId, unitId)` returns the first refusal in this order (null: the unit can be upgraded now) and `canUpgrade` is `check == null`; the panel, the autopilot and the AI ask the same function,
   so a button is enabled exactly when the command would be accepted. A finished game and an eliminated player are refused by `executeCommand` as for every command.

   | Order | Condition | Refusal (`ActionError`) |
   |---|---|---|
   | 1 | the unit exists and is the player's | `unitNotFound`, `notOwner` |
   | 2 | its type has a successor and it can fight (it has a `CombatCapability`) | `wrongUnitType` (the UI shows no button) |
   | 3 | it is not on board a boat | `embarked` |
   | 4 | the player may train the successor: `ResearchRules.canTrain(state, playerId, successor)` | `notResearched` |
   | 5 | an own building that trains the successor stands within `UnitUpgradeRules.baseReach` tiles (rule 3) | **`noUpgradeBase`** (new) |
   | 6 | the unit carries no more passengers than the successor holds: `state.cargo[unit.id].length <= NavalRules.capacity(successor)` | **`cargoAboard`** (new) |
   | 7 | the unit has **all its actions**: `actionsLeft == maxActions` | **`actionsSpent`** (new) |
   | 8 | the owner pays the price (rule 4) | `notEnoughResources` |
3. **Where.** The unit stands within `UnitUpgradeRules.baseReach` = **2 tiles** (Manhattan, proposal; the distance to the base, not a walking reach) of an own building that is a `UnitTrainer` and whose `canTrainUnit(successor)` is true: a barracks (or the fortress, for the musketeer), a harbour or an airfield.
   The unit may stand on the building's tile. The owner's "in a city" is read this way because a city test would exclude the air chains outright (airfields never stand on city tiles, `city_area.dart:84`); the building
   needs no city, no level and no full health. Two tiles hold a boat on the water beside its harbour and an aircraft on its airfield (a unit trained there appears on the building's tile).
4. **The price.** `UnitUpgradeRules.price(from, to)` is a **pure function of two unit types** and reads no state: per resource `max(0, listCost(to) - listCost(from))`, **halved and rounded up** (`(difference + 1) ~/ 2`, integers only); a resource in
   which the successor is cheaper costs nothing. **No discount applies** (not the level of the barracks or the harbour, not the technologies, the housing or the lighthouse of `ResearchRules.trainingCost`): the price is one number per pair of types
   and the unit card can show it before any base is chosen. `UnitUpgradeRules.listCost(type)` is the row of the type in its trainer's table before any discount; stage 16 gives `Barracks`, `Harbour` and `Airfield` a static `listCost` (the `_unitTypeCosts`
   of the barracks becomes a `static const` map, only `getTrainingCost` reads it, `barracks.dart:133`; `getTrainingCost` then calls `listCost` and applies the level discount, so each table keeps one source). **Examples:** a rider (90 food, 15 iron) to a dragoon
   (140 food, 50 iron) costs 50 and 35 more, so **25 food and 18 iron** (17.5 rounded up); a warship (100 food, 150 wood, 60 iron) to a galleon (180, 220, 100) costs 80, 70 and 40 more, so **40 food, 35 wood and 20 iron**; a legionary (about mercenary x1.2:
   75 food, 95 iron; D-97) to a musketeer (130 food, 40 iron) costs 55 more food and 55 *less* iron, so **28 food** and no iron: a resource never goes below 0.
5. **The result.** `UnitUpgradeRules.upgrade(state, playerId, unitId)` returns an `ActionResult`. The unit is **replaced in place** by a `SpecUnit` of the successor type built directly from the table (not by `UnitFactory.createUnit`, which draws an id):
   - the same `id`, `position`, `ownerID`, `creationTurn`, `hasBuiltSomething` and `isSelected`, and the same place in `state.units`, so the selection, `GameState.cargo`, the app's travel and harvest orders and every reference by id stay valid; the one replaced entry is noted with
     `ListChanges.replaced` as `MovementRules.moveUnit` does (`movement_rules.dart:80`);
   - `maxActions` is the successor's `UnitSpec.actions` and **`actionsLeft` becomes 0**: the unit uses up its actions for the round and has the successor's actions with the next round;
   - attack, defence and range come from the successor's spec;
   - the **maximum health** is `round(spec.health x (1 + ResearchRules.healthBonus(state, owner, successor)))`, what `ResearchRules.shapeNewUnit` gives a new unit **without** the arena bonus (the arena rewards training in its city, not upgrading), so the technologies and the
     mastery line of the successor apply at once;
   - the **current health is the old current health times the new maximum over the old maximum** (integer division, at least 1): the **share of health is kept**. A full unit stays full, a unit at half stays at half (a rider with 25 of 50 becomes a dragoon with 45 of 90), the upgrade never heals and never kills;
   - `CombatCapability.copyWith` carries everything else: `xp`, `guardRound` and, from stage 2, `exposedRound`;
   - the price is subtracted with `subtractMultiple`. No score or glory is given (as for training), no promotion is booked (the rank is unchanged), no `GameRng` draw happens and no id is drawn.
6. **Rank and bonuses are derived, so there is nothing to convert.** The rank is `rankFor(xp)` and `xp` is copied; the veteran bonuses (`VeteranRules.attackFactor`, `defencePoints`) and the mastery bonuses (`MasteryRules`, by the unit's type) are read from the type and
   the experience at every fight. The mastery line can change with the type (legionary on the infantry line, musketeer on the ranged line): the bonus of the new line applies at once and the old one stops. The army overview counts the unit in the group of the successor
   (`VeteranRules.groupOf`).
7. **Upkeep** is derived from the type (`UpkeepRules.upkeepOf`): the successor's upkeep applies from the next round end, and the unit card tells the change (6.4). A player who cannot feed the new upkeep meets the existing starvation rule; nothing is added.
8. **The training lists hide replaced types.** `UnitUpgradeRules.replacedIn(state, playerId, trainer, type)` is true when `type` has a successor that this `trainer` can train (`trainer.canTrainUnit(successor)`) and that the owner may train (`ResearchRules.canTrain`). The type is hidden **in that
   trainer's list and only there**: the barracks hides the musketeer once the owner has `motorisation`, the fortress, which cannot train the motorised infantry, still lists it. The **direct** successor decides, not the types after it: a type is hidden exactly when its
   upgrade is possible technology-wise, so no unit of the player is ever left without a path (a player with `stealth_technology` and without `jet_engines` still trains the propeller fighter). The rule is the same for the human and the AI (C-02): the 3D panel, the classic panel, the autopilot
   and the AI's candidate lists call it (6.4, 6.5). **`TrainingRules.trainUnit` and the command `TrainUnit` are unchanged**: a hidden type can still be trained by a command (a REST client, the replay of an older recording), and a lost library makes a type visible again at once, because
   the rule asks `canTrain`.
9. **The command.** `UpgradeUnit(playerId, unitId)` (type string `upgradeUnit`, JSON `unitId`) is a sealed `GameCommand` like `Harvest`: one case in `CommandCodec.toJson` and `fromJson`, one arm in `executeCommand` (`UnitUpgradeRules.upgrade`), the unit as an actor of the
   embarked guard (`command_executor.dart:13`), one explicit case in `GameEventLog.record` ("upgradeUnit rider -> dragoon"; the log has a `default:` at `game_event_log.dart:67`) and one arm in `FogRules._actorPosition` (`fog_of_war.dart:811`) so that the fog memory follows the unit's new sight.
   `AgentSession.upgradeUnit(unitId)` is the AI's wrapper next to `upgrade(buildingId)` (`agent_session.dart:68`). The recorder works through the codec and needs nothing; no id is drawn, so `GameRng.idCalls` is the same before and after.
   The UI sends the command through the existing `GameController.dispatch` (`game_controller.dart:127`), so **`GameStateNotifier` (a conflict zone) is not touched**.
10. **Stored and derived.** Nothing new is stored: the price, the chain, the hidden entries and the list of upgradeable units are derived; an upgraded unit is saved as what it is, a unit of the successor type (`Unit.toJson` writes `type.name`, the health and `xp`; `UnitFactory.fromJson` builds the unit from the type and puts the health and `xp` back, `unit_factory.dart:168-180`; `maxActions` comes from the type again), and
    its checksum is the one of any such unit. **No old-save test** is written (D-17).
11. **UI and AI.** The "Upgrade" button, the filtered lists and the army overview are in 6.4; the `UnitUpgradeModule` (`advanced` only) is in 6.5; the edge cases are in 6.6.
12. **Tests (stage 16).** `unit_chain_test` (rule 1), `unit_upgrade_test` (the price and the worked examples; rank, health share and actions after the upgrade; every refusal of rule 2; the hidden lists; replay and determinism), `command_codec_test` (`UpgradeUnit` round trip) and
    `ai_unit_upgrade_test`; the exit criteria are in section 16 and the list in section 17.

**Risk K-28 (clutter, price, churn)** and **ADR-014** (one field and one command, not an evolving unit). Stage 16, after the stages that add the chain units (12.7).

### 6.3 Numbers and tuning values

Every number is **(proposal)**. The tools of section 17 decide the final values; the stage exit criteria say how. **Spelling:** prose and table columns say "defence"; code identifiers are copied as the repository spells them (`UnitSpec.defense`, `defenseValue`, but `Technology.defenceBonus`), also in the sketches and the class diagram.

**New unit types (51)** (appended to `UnitType` in the order of the stage that adds them, which is the order of this table; section 11.2, stages in section 16).
They fall into three groups: the 20 of the modern arsenal (`pikeman`, `machineGunTeam`, `antiTankGun`, `mobileFlak`, `attackHelicopter`, `submarine`, `destroyer`, `stealthFighter`, `stealthBomber`, `specialForces`, `nuclearSubmarine`, `awacs`, `reconDrone`, `combatDrone`, `seaDrone`, `unmannedSubmarine`, `cruiseMissile`, `ballisticMissile`, `nuclearWarhead`, `spy`); the 18 added in the revision of 2026-12-20 for the
scenarios (D-28: the 15 units of the historic ladder, `legionary`, `warElephant`, `catapult`, `galley`, `partisan`, `motorizedInfantry`, `armouredCar`, `howitzer`, `gasArtillery`, `airship`, `heavyTank`, `rocketLauncher`, `carrier`, `jetFighter` and, with D-31, `transportHelicopter`, in stages 10 to 13, plus `v2Rocket`, `droneSwarm` and `mainBattleTank`), which exist in every game
(D-24) and make the scenarios of 6.10 plausible; and the **13 of the owner's later decisions** of the same day: the light tank, the jet bomber, the heavy bomber, the missile submarine
and the ICBM (the ladders and D-32) and the eight units of the owner's reference list (D-33: `tankDestroyer`, `mobileRadar`, `marines`, `mechanizedInfantry`, `selfPropelledGun`, `aswHelicopter`, `strikeFighter`, `samLauncher`). 20 + 18 + 13 = 51. Stats are attack / defence /
health, range `r`, moves `a` (actions), `bd` = `buildingDamage`, `fuel`, `vision` and `capacity` as in `UnitSpec`, on the scale of the existing
table (tank 24/12/160, musketeer 14/7/90 r2, cannon 14/2/70 r4, warship 15/6/100 r3, galleon 22/9/170 r3, fighter 14/6/80, bomber 12/3/90,
rider 6/2/50 a4, mercenary 11/6/90). Cost classes refer to the existing units ("about X"); exact costs are filled in at the stage. Costs are flat
amounts like those of every existing unit (food and iron at the barracks, plus wood at the harbour and the airfield; only technology costs are
era-scaled, `EraRules.scaledAmount`). Every number is a proposal. The `fuel` of an aircraft is its range (the ladders are in 6.1).

| Unit | Era / stage | Role | Domain | Stats (proposal) | Trained at; unlocked by | Cost class | Mastery line | Notes |
|---|---|---|---|---|---|---|---|---|
| `pikeman` | II / 1 | pikeman | land | 6/9/90 r1 a3 | barracks; `pike_formations` | about mercenary (140: food 100, iron 40) | infantry | holds off cavalry: cavalry deals x0.6 to it |
| `machineGunTeam` | IV / 1 | machineGun | land | 13/5/80 r3 a2 | barracks; `machine_guns` | about musketeer x1.2 (205: food 150, iron 55) | ranged | Gatling and machine gun: shreds infantry; slow, weak against armour |
| `antiTankGun` | V / 1 | antiArmour | land | 20/4/70 r3 a2 | barracks; `anti_tank_weapons` | about cannon (320: food 110, wood 100, iron 110) | ranged | x1.8 against armour; slow and fragile |
| `mobileFlak` | V / 1 | ranged | land | 8/7/110 r3 a4, `hitsAir`, air x2.5 | barracks; existing `anti_air` | about flakCruiser (400: food 140, wood 120, iron 140) | ranged | land twin of the flak cruiser |
| `attackHelicopter` | V / 1 | helicopter | air | 16/5/90 r2 fuel 8 a6 vision 6, no detection since the air bases (it flies no patrol) | airfield; `rotorcraft` | about fighter | air | armour hunter: x1.6 against armour (the sonar row of the detection table below was this unit's) |
| `tankDestroyer` | V / 1 | antiArmour | land | 24/8/150 r2 a4 | barracks; `anti_tank_weapons` (new, stage 1: its second unlock) | about tank x0.85 (310: food 170, iron 140; D-42) | armour | D-33: the **mobile** anti-armour specialist beside the slow gun: x1.8 against armour, weak against infantry (the row of its role) |
| `submarine` | IV / 2 | submarine | water | 18/4/90 r2 a4, stealth submerged signature 2 | harbour; `submarines` | about a cruiser (420: food 160, wood 100, iron 160; D-50, the first draft said x1.3) | navy | covert hunter: x1.6 against big ships; no cargo |
| `destroyer` | V / 2 | escort | water | 13/7/110 r3 a5, detects submerged 6 (base) | harbour; `sonar` | about warship x1.3 | navy | submarine hunter: x1.8 against submarines |
| `stealthFighter` | VI / 5 | fighter | air | 22/8/90 fuel 14 a8, `hitsAir` x2.2, stealth lowObservable signature 3 | airfield; `stealth_technology` | about fighter x2.5 | air | the stealth generation of the fighters (propeller 8, jet 12, stealth 14) |
| `stealthBomber` | VI / 5 | bomber | air | 18/4/100 bd5 fuel 18 a7, stealth lowObservable signature 3 | airfield; `stealth_technology` | about bomber x2.5 | air | breaks buildings through its `buildingDamage`; the B-2 class: the longest reach of any aircraft (fuel 18) |
| `specialForces` | VI / 5 | infiltrator | land | 14/6/70 a4, bd3, `captures` false, stealth infiltrator signature 2 | barracks; `special_forces` | about dragoon x1.5 | infantry | covert crossing by land; **sabotage** is an ordinary attack on a building (war only), no new command (6.8 idea 1) |
| `nuclearSubmarine` | VI / 5 | submarine | water | 20/8/200 r3 a5, stealth submerged signature 4 | harbour; `nuclear_propulsion` | about 3 cruisers | navy | quietest unit; launches no missiles (6.2.6; the missile submarine is a different unit) |
| `awacs` | VI / 5 | none | air | unarmed, hp 70 fuel 10 vision 14, detects lowObservable 8 | airfield; `aesa_radar` | about patrolBomber | none | detector, vision; bases on a carrier through its seats |
| `mobileRadar` | V / 5 | none | land | unarmed, hp 60 def 2 a3 vision 9, detects lowObservable 5 (base) | barracks; existing `radar` (gains the unlock) | cheap | none | D-33: the ground detector of stealth aircraft; slow and fragile; the natural partner of the SAM launcher (6.2.2 rule 14) |
| `reconDrone` | VI / 6 | none | air | unarmed, hp 30 fuel 20 vision 8, stealth lowObservable signature 1 | airfield; `drone_warfare` | cheap | none | scout; an ordinary unit (6.2.7) |
| `combatDrone` | VI / 6 | drone | air | 15/2/40 r1 fuel 10 a8, stealth lowObservable signature 1 | airfield; `drone_warfare` | about rider | air | x1.3 against infantry; flak and fighters x2.5 (domain factor, capped) |
| `seaDrone` | VI / 6 | warship | water | 10/4/60 r2 a6 | harbour; `autonomous_vessels` | about scoutBoat x2 | navy | cheap escort |
| `unmannedSubmarine` | VI / 6 | submarine | water | 12/3/50 r2 a5, stealth submerged signature 3 | harbour; `autonomous_vessels` | about cruiser | navy | cheap scout and mine hunter |
| `droneSwarm` | VI / 6 | drone | air | 9/1/40 r1 a7 fuel 8, `splash` 1 | airfield; `drone_swarms` | about combatDrone x1.5 | air | area attack by a cheap unit (6.8 idea 3); counters: laser defence, flak, fighters |
| `v2Rocket` | V / 7 | missile | air | attack 45 bd8 range 14 a1 fuel 0 hp 1, expendable | missile silo; `liquid_rockets` | about 3 tanks | none | the first ballistic rocket (WW2); interception class ballistic (x0.85 per battery, 6.2.6) |
| `cruiseMissile` | VI / 7 | missile | air | attack 40 bd8 range 12 a1 fuel 0 hp 1, expendable | missile silo; `rocketry` | about 2 tanks | none | interception class cruise (x0.65 per battery); upkeep; silo limit |
| `ballisticMissile` | VI / 7 | missile | air | attack 70 bd12 range 25 a1 fuel 0 hp 1, expendable | missile silo; `hypersonics` | about 4 tanks | none | ballistic class (x0.85 per battery) |
| `nuclearWarhead` | VI / 8 | missile | air | blast (a flat cut, 6.2.6 rule 3), range 25, `splash` 2, a1 hp 1, expendable | missile silo + Manhattan Project; `nuclear_weapons` | about 20 tanks | none | the blast is not an attack value: the table has no attack figure for it; regional (range 25) |
| `icbm` | VI / 8 | missile | air | attack 90 bd16 range 50 a1 fuel 0 hp 1, expendable, `missileClass` ballistic | missile silo; `intercontinental_missiles` | about 8 tanks | none | D-32: the longest strike; conventional only; reaches the rival at the near and medium start distances (6.2.6 rule 7) |
| `missileSubmarine` | VI / 8 | submarine | water | 26/8/135 r12 a3 bd6, stealth submerged signature 4, `missileClass` cruise | harbour; `submarine_launched_missiles` | about 4 cruisers | navy | D-32, ADR-012: the hidden strike platform with its **own** attack, no cargo and no new command; exposed for two rounds after a strike; never fires a warhead (6.2.6 rule 8); the attack of 26 is the first number to cut (K-24) |
| `spy` | IV / 9 | infiltrator | land | unarmed, stealth infiltrator signature 2, vision 6 | city centre; `espionage` | cheap | none | steals a technology (6.8 idea 2); never an AGI technology (6.2.10 rule 7) |
| `legionary` | I / 10 | footman | land | 10/8/100 r1 a2 | barracks; `legions` | about mercenary x1.2 | infantry | disciplined heavy infantry (Rome) |
| `warElephant` | II / 10 | cavalry | land | 15/6/170 r1 a2 | barracks; `war_elephants` | about knight x1.5, upkeep 5 | cavalry | the shock beast (Hannibal); role cavalry (decided by the owner, D-35), so the pikeman (x1.6) and the machine-gun team (x1.4) are its counters |
| `catapult` | II / 10 | siege | land | 10/2/70 r3 bd4 a2 | barracks; existing `siege_crews` (gains the unlock) | about cannon x0.8 | siege | ancient and medieval ranged siege (onager, trebuchet) |
| `galley` | I / 10 | warship | water | 8/4/80 r1 a4 capacity 3 | harbour; `seafaring` | 60 food, 100 wood, 36 iron (D-102) | navy | the first warship and ferry (Rome, medieval Europe); needs the harbour of `seafaring` (below) |
| `partisan` | III / 10 | infiltrator | land | 8/4/60 r1 a3, `captures` false, stealth infiltrator signature 1 | barracks; `guerrilla_warfare` | cheap (about soldierTroop x0.8, D-86) | infantry | guerrilla (Napoleon's Spain, Vietnam, resistance); covert crossing; **never captures a building** (6.2.2 rule 13: a cheap unit must not take a library on the turn war is declared); trained at any barracks level |
| `motorizedInfantry` | IV / 11 | footman | land | 14/7/100 r1 a4 | barracks; `motorisation` | about dragoon x1.2 | infantry | the first motorised infantry (WW1), fast assault troops (WW2); attack 14 (13 in the first draft) so that the strength does not fall from the musketeer along the upgrade link (6.2.12) |
| `armouredCar` | IV / 11 | armour | land | 10/5/80 r1 a5 vision 2 | barracks; `motorisation` | about dragoon | armour | light, fast raider and scout vehicle |
| `howitzer` | IV / 11 | siege | land | 20/2/80 r5 a1 bd7 | barracks; existing `heavy_ordnance` (gains the unlock) | about cannon x1.5 | siege | trench-buster of WW1; long range; one action a round (it moves or it fires) |
| `gasArtillery` | IV / 11 | gas | land | 10/2/70 r3 a2, `splash` 1 | barracks; `chemical_weapons` | about cannon | siege | poison gas: area damage on infantry, useless against armour; every attack books an incident (6.2.8) |
| `airship` | IV / 11 | bomber | air | 6/1/90 r1 bd2 a3 fuel 14 vision 6 | airfield; `airships` | about bomber x0.8 | air | zeppelin and observation balloon: slow, far-seeing, fragile |
| `heavyTank` | V / 12 | armour | land | 34/13/220 r1 a2 (34/18/260 in the first draft: D-60) | barracks; `heavy_armour` | about 2 tanks (720: food 400, iron 320) | armour | slow heavy tank (WW2); at a defence of 16 or more the cap of 80 % on the defence reduction makes a unit immune, so the first draft beat every land type (D-60) |
| `rocketLauncher` | V / 12 | siege | land | 14/1/60 r5 a1 bd3, `splash` 1 | barracks; `rocket_artillery` | about cannon x1.2 (395: food 145, wood 145, iron 105) | siege | Katyusha and Nebelwerfer: area bombardment |
| `lightTank` | V / 12 | armour | land | 15/5/90 r2 a9 vision 3 | barracks; existing `armoured_warfare` (gains the unlock) | about tank x0.7 (250: food 140, iron 110) | armour | the fast reconnaissance and raiding tank (Panzer II, Stuart, BT-7): **9 actions, three times the tank's driving range per round** and the highest walking range of any land unit before the exoskeleton stride (armoured car 5, rider 4, tank 3), and range 2; decided by the owner (D-35), who knows it is far. Weak when caught (defence 5, health 90), so the armour counters hit it hard; it captures like the other combat units, so the rush on an undefended city is the risk (K-27, below). The price is raised from about tank x0.55 to x0.7 to pay for the 9 actions |
| `mechanizedInfantry` | V / 12 | armour | land | 15/9/120 r1 a4 vision 2 | barracks; existing `armoured_warfare` (gains the unlock) | about tank x0.75 (270: food 150, iron 120; D-60, x0.7 in the first draft) | armour | D-33: the tank escort and all-rounder (the armoured fighting vehicle and the mechanised infantry are one unit here); the anti-tank gun and the attack helicopter counter it |
| `selfPropelledGun` | V / 12 | siege | land | 18/6/110 r5 a3 bd5 | barracks; existing `armoured_warfare` (gains the unlock) | about howitzer x1.3 (640: food 200, wood 160, iron 280) | siege | D-33: artillery that moves and fires in the same round (the howitzer must stand still) |
| `marines` | V / 12 | footman | land | 12/7/100 r1 a3, `amphibious` | barracks; new `amphibious_warfare` | about mercenary x1.4 (200: food 130, iron 70) | infantry | D-33: assault from the sea: after the step ashore it keeps `actionsLeft - 1` (6.2.9 rule 10, decided D-36 answer 5); no unit needs a harbour to land |
| `carrier` | V / 12 | warship | water | 8/10/240 r2 a4 vision 4, `hangar` 5 | harbour; `naval_aviation` | about galleon x1.5 (750: food 270, wood 330, iron 150) | navy | mobile airbase with 5 seats plus one per two levels of the navy mastery line (6.2.9, D-30); no cargo |
| `jetFighter` | V / 13 | fighter | air | 20/6/90 r1 a9 fuel 12, `hitsAir`, air x2.0 | airfield; `jet_engines` | about fighter x1.6 | air | jets next to the propeller fighter (fuel 8); fuel 12 is the range of the generation |
| `jetBomber` | V / 13 | bomber | air | 16/4/100 r1 bd5 a8 fuel 14, water x1.5 | airfield; `jet_engines` (new, stage 13: its second unlock) | about bomber x1.5 | air | the jet bomber of WW2, Korea and Vietnam: faster and farther than the propeller bomber (fuel 10), still seen by every radar |
| `heavyBomber` | V / 13 | bomber | air | 14/4/140 r1 bd8 a5 fuel 12, land x1.2 | airfield; new `strategic_bombing` | about bomber x1.7 | air | D-32: the slow strategic bomber (B-17, B-29, B-52): tough, far-reaching, the building and infantry destroyer; counters: fighters, flak |
| `strikeFighter` | V / 13 | bomber | air | 17/5/90 r1 bd3 a8 fuel 11, land x1.2 (D-93) | airfield; `jet_engines` (new, stage 13: its third unlock) | about fighter x1.4 | air | D-33: the ground attacker among the jets; weak against fighters (the bomber row) |
| `aswHelicopter` | V / 13 | escort | air | 10/4/80 r2 a6 fuel 7 vision 5, detects submerged 4 (base) | airfield; `rotorcraft` (new, stage 1; this unlock is added in stage 13) | about attackHelicopter x0.9 | air | D-33: the submarine hunter from the air (x1.8 against submarines through the escort row, 6.2.1 rule 11); bases on a carrier through its seats |
| `transportHelicopter` | V / 13 | none | air | unarmed, hp 70 def 3 a6 fuel 6 capacity 2 vision 4 | airfield; `rotorcraft` (new, stage 1; this unlock is added in stage 13) | about transportPlane x1.2 | none | D-31: air cavalry (Vietnam): carries 2, sets troops down anywhere; the plane needs an airfield (6.2.9) |
| `mainBattleTank` | VI / 14 | armour | land | 36/13/240 r2 a3 (D-95) | barracks; `main_battle_tank` | about heavyTank x1.2 | armour | modern gun tank (Iraq, modern powers); priced above the heavy tank (was "about heavyTank") so that its upgrade link is not free (6.2.12) |
| `samLauncher` | VI / 14 | ranged | land | 14/5/90 r6 a3, `hitsAir`, air x2.5, land x0.5 | barracks; `integrated_air_defence` (new, stage 14, one of the ten; it also unlocks this unit) | about mobileFlak x1.5 | ranged | D-33: the long-range anti-air vehicle; it shoots only at what its side sees, so stealth aircraft need a detector (6.2.2 rule 14); against air the cap makes x3.0 a x2.5 (6.2.1 rule 11) |

**Existing units whose data change** (no new type): `transportPlane` gains `runway` true (D-31, stage 13); three display names change (below). The values `fighter` fuel 8, `bomber` fuel 10, `patrolBomber` fuel 14, `scoutPlane` fuel 12 and
`transportPlane` fuel 10 do not change; the generations above them fly farther (jet fighter 12, stealth fighter 14, strike fighter 11, heavy bomber 12, jet bomber 14, stealth bomber 18, ASW helicopter 7,
transport helicopter 6).

**Transport helicopter, transport plane and the galley.** The cargo rules, and what separates the helicopter from the plane (a runway for the plane, D-31), are in 6.2.9: as data the helicopter is a
transport with capacity 2, fuel 6 and a sturdier body (defence 3, vision 4) that needs no airfield, and the plane keeps capacity 4 and fuel 10 and gains `runway`. The galley (`capacity` 3) is a boat for the
same code, so the AI's sea-lift (`fleet_module.dart`, boats with `NavalRules.capacity > 0`) uses it without a change.

**Display names that change (decided by the owner, D-35; data only, ids unchanged; stage 0).** `UnitSpec.name` is the text the screens show (`unit_spec.dart:144`, `:150`, `:152`); no rule reads it, and
`naval_test.dart:247` only asserts that it is not empty (the 'Fighter' text of `foreign_card_3d.dart:115` is a class label, not this name):

| Id | Shown as | Why |
|---|---|---|
| `galleon` | "Battleship" (German "Schlachtschiff") | it is the heavy gun ship, the capital ship of era IV; "Galleon" misleads |
| `fighter` | "Propeller Fighter" | so that the three generations of the ladder read in the lists: propeller, jet, stealth |
| `bomber` | "Propeller Bomber" | the same for the bomber ladder (propeller, heavy, jet, stealth) |

**Where each unit is trained and priced** (F6 of the Opus review of 2026-12-20). A missing price is a wrong price or a free unit, never a compile
error, so every stage adds the rows with its units and a test pins them (below):

| Trainer | New unit types | What the pull request adds |
|---|---|---|
| `Barracks` (23) | `pikeman`, `machineGunTeam`, `antiTankGun`, `mobileFlak`, `tankDestroyer`, `mobileRadar`, `specialForces`, `legionary`, `warElephant`, `catapult`, `partisan`, `motorizedInfantry`, `armouredCar`, `howitzer`, `gasArtillery`, `heavyTank`, `rocketLauncher`, `lightTank`, `mechanizedInfantry`, `selfPropelledGun`, `marines`, `mainBattleTank`, `samLauncher` | a row in the per-type cost table `_unitTypeCosts` (`barracks.dart:11`) **and** an entry in the hard list `trainableUnits` (`barracks.dart:158`); without a row the price falls back to `UnitSpec.foodCost` plus 20, 30 or 50 iron (`barracks.dart:133-136`), the wrong price for an iron unit. The fortress list (`fortress.dart:54`: archer, soldierTroop, musketeer, knight, priced as a level-3 barracks) stays as it is (proposal: a fortress trains line soldiers, not machines) |
| `Harbour` (8) | `galley`, `submarine`, `destroyer`, `nuclearSubmarine`, `missileSubmarine`, `seaDrone`, `unmannedSubmarine`, `carrier` | a row in `_costs` (`harbour.dart:51`); the keys of that table are the trainable list; the level discount applies |
| `Airfield` (14) | `attackHelicopter`, `stealthFighter`, `stealthBomber`, `awacs`, `reconDrone`, `combatDrone`, `droneSwarm`, `airship`, `jetFighter`, `jetBomber`, `heavyBomber`, `strikeFighter`, `aswHelicopter`, `transportHelicopter` | a row in `_costs` (`airfield.dart:51`); the keys are the trainable list |
| Missile silo (5) | `v2Rocket`, `cruiseMissile`, `ballisticMissile`, `icbm`, `nuclearWarhead` | the silo is a new `UnitTrainer` class (6.2.6) with its own cost table |
| `CityCenter` (1) | `spy` | an entry in `trainableUnits` (`city_center.dart:95`) **and** a food price in the `unitCosts` map of `CityCenter.create`: `getTrainingCost` answers `unitCosts[type] ?? 0`, so a missing price is a free spy |

Stage 0 adds one test that all trainers share: every unit type a trainer lists costs at least one resource above 0, and every one of the 51
types is listed by exactly one trainer (23 + 8 + 14 + 5 + 1). Roles map to mastery lines through `MasteryRules.lineOf` (`mastery_rules.dart:202-212`): `none` has no
line and expendables have no line. Each new type gets its line, its role and its group in the same pull request that adds the type.

**Upgrade chains and the `successor` field (D-37, stage 16; rules in 6.2.12).** `UnitSpec.successor` (`UnitType?`, default null) is set on 16 rows, the older type of each link; it is a plain table value (A-37). The price of a link is
half the difference of the two list prices of the table above, so every type of a chain needs its cost row in its trainer (the stage that adds the type adds it; the cost classes of the table are the proposals the prices of 6.2.12 come from).
Only three links change the role and the mastery line, and with them the counter row the unit fights with (the line moves the mastery bonus at once, 6.2.12 rule 6):

| Chain | `successor` is set on | Role along the chain | Mastery line along the chain |
|---|---|---|---|
| 1 | `legionary`, `musketeer`, `motorizedInfantry` | footman -> **ranged** -> footman -> **armour** | infantry -> **ranged** -> infantry -> **armour** |
| 2 | `catapult`, `cannon`, `howitzer` | siege throughout | siege throughout |
| 3 | `galley`, `warship` | warship throughout | navy throughout |
| 4 | `fighter`, `jetFighter` | fighter throughout | air throughout |
| 5 | `bomber`, `jetBomber` | bomber throughout | air throughout |
| 6 | `tank`, `heavyTank` | armour throughout | armour throughout |
| 7 | `rider` | cavalry throughout | cavalry throughout |
| 8 | `armouredCar` | armour throughout | armour throughout |

**Armed, and the pinned tests.** "**Armed**" is defined once for the whole concept (6.2.1 rule 7): a unit type is armed iff its `attack` is above 0,
except `commander` and `virtualTower`, which the tests name by type. The value is read from the **unit that `UnitFactory.createUnit` makes**
(`CombatCapability.attackValue`, as `VeteranRules.canRank` does, `veteran_rules.dart:209-214`), not from `UnitSpec.attack`: the knight, the
soldier troop and the archer are hand-written classes whose spec row has `attack` 0 (they are not `builtFromSpec`), so the check of today
(`test/mastery_test.dart:86-89`, `spec.attack > 0`) never looks at them. The tests of this concept use the created unit:

- **Role, line and group tie test (new):** "every armed, not expendable, not exempt unit type has a role other than `none`, a mastery line
  and an army group". The exemption list is explicit in the test, and holds only what the definition of "armed" already leaves out;
  a new entry needs a comment that says why. Missiles are expendable and have no line; `none` units are not armed.
- `test/mastery_test.dart:90` pins the ranged line to `[archer, musketeer]`: the stage 1 pull request that adds `machineGunTeam` changes that list on purpose to `[archer, musketeer,
  machineGunTeam, antiTankGun, mobileFlak]` (the order of `UnitType`) and edits the test; stage 14 appends `samLauncher`. `:114-117` pin the navy and the air line with
  `unorderedEquals` to today's types, so the stage that adds the first new armed ship (stage 2, the submarine) and the first new armed aircraft (stage 1, the attack helicopter) edit those two lists in
  the same pull request, and the navy line then also holds the carrier, the galley, the sea drone and the missile submarine. The test of the other new lines is the tie test above.
- `VeteranRules.groupOf` (`veteran_rules.dart:223-231`, `_ => null`) is a **second per-type table**, used by the army overview: a new armed unit
  falls into no group and drops out of the per-group rank counts, so every pull request that adds an armed unit adds its `groupOf` row next to
  its `lineOf` row. The groups follow the lines of the table above (infantry, ranged, cavalry, siege, armour, navy, air).
- **Trainer test (stage 0):** the one above (a price above 0, exactly one trainer, an unlocking technology: without an unlocker
  `ResearchRules.canTrain` is true for everybody, so a test pins that each of the 51 has one).

**Roles of the 82 unit types.** The 31 types of today get their role in stage 0 (with an empty counter table the roles change nothing); each new
type gets its role in the stage that adds it. 19 roles: the 18 of the first design and `gas` (6.2.8). The 13 units of the owner's later decisions use these 19 (6.2.1 rule 11).

| Role | Types of today | New types |
|---|---|---|
| `cavalry` | `knight`, `rider`, `dragoon` | `warElephant` |
| `footman` | `soldierTroop`, `mercenary`, `paratrooper` | `legionary`, `motorizedInfantry`, `marines` |
| `pikeman` | | `pikeman` |
| `ranged` | `archer`, `musketeer` | `mobileFlak`, `samLauncher` |
| `machineGun` | | `machineGunTeam` |
| `antiArmour` | | `antiTankGun`, `tankDestroyer` |
| `siege` | `ram`, `cannon` | `catapult`, `howitzer`, `rocketLauncher`, `selfPropelledGun` |
| `gas` | | `gasArtillery` |
| `armour` | `tank` | `armouredCar`, `lightTank`, `mechanizedInfantry`, `heavyTank`, `mainBattleTank` |
| `helicopter` | | `attackHelicopter` |
| `warship` | `warship`, `galleon`, `cruiser`, `flakCruiser` | `galley`, `seaDrone`, `carrier` |
| `escort` | | `destroyer`, `aswHelicopter` |
| `submarine` | | `submarine`, `nuclearSubmarine`, `unmannedSubmarine`, `missileSubmarine` |
| `fighter` | `fighter` | `stealthFighter`, `jetFighter` |
| `bomber` | `bomber`, `patrolBomber` | `stealthBomber`, `airship`, `jetBomber`, `heavyBomber`, `strikeFighter` |
| `drone` | | `combatDrone`, `droneSwarm` |
| `missile` | | `v2Rocket`, `cruiseMissile`, `ballisticMissile`, `icbm`, `nuclearWarhead` |
| `infiltrator` | | `specialForces`, `spy`, `partisan` |
| `none` (13 + 4) | `settler`, `farmer`, `lumberjack`, `miner`, `commander`, `scoutBoat`, `fishingBoat`, `minelayer`, `minesweeper`, `scoutPlane`, `transportPlane`, `architect`, `virtualTower` | `awacs`, `reconDrone`, `transportHelicopter`, `mobileRadar` |

The new `mobileFlak` and `samLauncher` keep the role `ranged` and so inherit that row (accepted; their own counters are air power and siege). The war elephant is a
`cavalry` unit (decided by the owner, D-35), the partisan an `infiltrator`, the galley, the sea drone and the carrier `warship` units, the mechanised infantry and the light tank `armour` units and the ASW helicopter an `escort`
(an air unit with a sea role: 6.2.1 rule 11): the ladder adds no role but `gas`.
A unit with role `none` that can fight (the commander, the virtual tower) keeps only its domain factor.

**New technologies for eras I to V (22)** (proposals; each arrives in the stage of the unit it unlocks; the ids are appended at the **end** of
`TechTree.standard`, because `EraPresets.techsFor` picks the technologies of a start era in tree order and must keep today's picks):

| Id | Era | Stage | Branch | Requires | Effect / unlocks |
|---|---|---|---|---|---|
| `legions` | I | 10 | land | `bronze_weapons` | unlocks `legionary` |
| `seafaring` | I | 10 | naval | `sawmilling` | unlocks `galley` and the harbour (below) |
| `pike_formations` | II | 1 | land | `bronze_weapons`, `drill` | unlocks `pikeman` |
| `war_elephants` | II | 10 | land | `horseback_riding`, `bronze_weapons` | unlocks `warElephant` |
| `guerrilla_warfare` | III | 10 | land | `gunpowder` | unlocks `partisan` |
| `machine_guns` | IV | 1 | land | `rifled_weapons` | unlocks `machineGunTeam` |
| `submarines` | IV | 2 | naval | `naval_mines`, `steel_hulls` | unlocks `submarine` |
| `espionage` | IV | 9 | land | `cavalry_tactics`, `writing` | unlocks `spy` |
| `motorisation` | IV | 11 | land | `combustion` | unlocks `motorizedInfantry`, `armouredCar` |
| `chemical_weapons` | IV | 11 | science | `mathematics`, `rifled_weapons` | unlocks `gasArtillery` (6.2.8) |
| `protective_equipment` | IV | 11 | defence | `chemical_weapons` | `defenceBonus` +10 % for the infantry-line types (below); the counter of gas |
| `airships` | IV | 11 | air | `combustion` | unlocks `airship` and allows airfield construction (D-87) |
| `anti_tank_weapons` | V | 1 | land | `armoured_warfare` | unlocks `antiTankGun` and `tankDestroyer` |
| `rotorcraft` | V | 1 | air | `flight` | unlocks `attackHelicopter` (and, in stage 13, `transportHelicopter` and `aswHelicopter`) |
| `sonar` | V | 2 | naval | `submarines` | unlocks `destroyer`; `detectionBonus[submerged]` +2 |
| `liquid_rockets` | V | 7 | air | `bombers`, `heavy_ordnance` | unlocks `v2Rocket` and the missile silo |
| `heavy_armour` | V | 12 | land | `armoured_warfare` | unlocks `heavyTank` |
| `rocket_artillery` | V | 12 | land | `heavy_ordnance`, `combustion` | unlocks `rocketLauncher` |
| `jet_engines` | V | 13 | air | `fighters`, `combustion` | unlocks `jetFighter`, `jetBomber` and `strikeFighter` |
| `naval_aviation` | V | 12 | naval | `flight`, `naval_supremacy` | unlocks `carrier` (with its hangar, 6.2.9) |
| `amphibious_warfare` | V | 12 | land | `naval_supremacy`, `armoured_warfare` | unlocks `marines` (D-33) |
| `strategic_bombing` | V | 13 | air | `bombers`, `heavy_ordnance` | unlocks `heavyBomber` (D-32) |

**Existing** technologies (the five that `TechTree.standard` holds today) gain an effect or a further unlock (no new technology for these units): `radar` gets `detectionBonus[lowObservable] = 1` (stage 5; no effect before
stealth aircraft exist) and unlocks `mobileRadar`, `siege_crews` unlocks `catapult` (stage 10), `heavy_ordnance` unlocks `howitzer` (stage 11), `armoured_warfare` unlocks `lightTank`, `mechanizedInfantry`
and `selfPropelledGun` (stage 12), and `anti_air` unlocks `mobileFlak` (stage 1). **Technologies of this plan with more than one unlock** are new, not existing, and are counted once, in the stage that introduces them: `anti_tank_weapons` (stage 1) unlocks `antiTankGun` and `tankDestroyer`, `rotorcraft` (stage 1) unlocks `attackHelicopter` and, in stage 13, `transportHelicopter` and `aswHelicopter`, `jet_engines` (stage 13) unlocks three aircraft, and `integrated_air_defence` (stage 14, one of the ten of era VI) has `towerRange` +1 and unlocks `samLauncher`. Consequences of the 22 new technologies:

1. **Era sizes and thresholds.** Each technology of eras I to V raises the number that opens the next era (6.2.4 rule 6). After stage 13 the
   eras hold 14, 16, 12, 18 and 21 technologies (from 12, 14, 11, 11 and 11), so `ceil(0.6 x size)` opens eras II to VI at **9, 10, 8, 11 and 13**
   technologies (21 x 0.6 = 12.6; era VI needs, as today, the key technology `radar`). The per-stage totals are in Appendix E. Every merge that moves a threshold is
   announced to the scenario session before it merges (K-19); the pins of `era_rules_test.dart` change in the same pull requests.
2. **The harbour needs `seafaring`.** Today `buildingRequiresTech[harbour]` is `shipbuilding` (era III, `building.dart:180`), so an era I galley
   could not be trained before era III. Proposal: `seafaring` takes over the harbour unlock (one value in `buildingRequiresTech`); `shipbuilding`
   gains `seafaring` in `requires` and keeps the scout boat, with its description changed to say so. A harbour then stands two eras earlier in every
   game (D-24: nothing is switched per scenario), and the AI's research table needs `seafaring` ahead of `shipbuilding` (K-20). This is a
   consequence of D-28 that the earlier design did not name.
3. **The unit-type bonus maps.** `Technology.attackBonus`, `defenceBonus` and `healthBonus` are maps keyed by unit type, so a new type gets **no**
   existing bonus unless it is added to the map. Rule: a new type joins the maps of the existing unit it extends, in the pull request that adds
   it, and a test compares each map with the table. Model units: `pikeman`, `legionary`, `motorizedInfantry`, `partisan` and `specialForces`
   follow the `soldierTroop` and `mercenary` entries (`bronze_weapons`, `ironworking`, `drill`, `steel_armour`, `rifled_weapons`); `machineGunTeam`,
   `antiTankGun` and `mobileFlak` follow `musketeer` (`sharpshooters`, `drill`, `rifled_weapons`); `warElephant` follows `knight` (`cavalry_charge`,
   `cavalry_doctrine`, `ironworking`); `catapult`, `howitzer`, `rocketLauncher` and `gasArtillery` follow `cannon` (`siege_crews`, `heavy_ordnance`);
   `armouredCar`, `lightTank`, `mechanizedInfantry`, `tankDestroyer`, `heavyTank` and `mainBattleTank` follow `tank`, each joining every map (`attackBonus`, `defenceBonus`, `healthBonus`) in which `tank` appears, in the pull request of its own stage (`tankDestroyer` stage 1, `armouredCar` 11, `lightTank`, `mechanizedInfantry` and `heavyTank` 12, `mainBattleTank` 14; `armoured_warfare`: its three maps name `lightTank` next to `tank`);
   `selfPropelledGun` follows `cannon`; `marines` follow `soldierTroop` and `mercenary`; `samLauncher` follows `mobileFlak`. Ships and aircraft have no entry in any map today and get none (the missile
   submarine and the carrier gain only what `composite_hulls` and `naval_guidance` give every armed water type). **`robotics` (era VI, stage 3)** lists every armed land type of the unit table in its `healthBonus` map (`era_six_test` compares the list with the table), so a new armed land type joins it too, in the pull request that adds the type, and has `'robotics': 'h'` in its row of the table of `bonus_maps_test`.
4. **Research time.** `EraRules._scaled` places every technology's `baseTurns` inside the band of its era, so a new technology shifts no other time.

**Technologies of era VI: the complete tree (41)** (proposal; **one tree, all six branches, nothing deferred**: the stage says when a technology is
added; there is no technology without an effect or a unit; the data lives in `models/research/techs_digital_age.dart`, 6.2.4 rule 2). A building
is unlocked through a row in `buildingRequiresTech`. Effects that name unit types are literal lists in the data, and a test compares each list
with the unit table (domain, role, `MasteryRules.unitsOf`):

| Id | Stage | Branch | Requires | Effect / unlocks |
|---|---|---|---|---|
| `computers` | 3 | science | `radar` | `researchTurnsSaved` +1 (all research; at least 2 rounds remain, `ResearchRules.turnsFor`); unlocks the data centre (stage 4) |
| `networks` | 3 | science | `computers` | the Internet: `researchTurnsSaved` +1; makes the owner hackable (6.2.5) |
| `artificial_intelligence` | 3 | science | `networks` | `yieldBonus` +10 % food, wood and minerals |
| `automation` | 3 | economy | `computers` | `trainDiscount` 0.10 |
| `precision_agriculture` | 3 | economy | `automation`, `crop_rotation` | `yieldBonus` food +10 % |
| `smart_grid` | 3 | economy | `automation`, `electricity` | `yieldBonus` wood +10 % and minerals +10 % |
| `smart_logistics` | 3 | economy | `automation`, `modern_logistics` | `upkeepDiscount` 0.10 |
| `additive_manufacturing` | 3 | economy | `automation`, `deep_mining` | `upgradeDiscount` 0.10 |
| `vertical_farming` | 3 | economy | `precision_agriculture` | `bonusBuildingBoost` food +0.10 |
| `robotics` | 3 | land | `automation` | `healthBonus` +10 % for every armed land type; prerequisite of `autonomous_vessels` |
| `cryptography` | 4 | science | `networks` | `hackResistance` 500 (halves the hack, 6.2.5); enables attribution of hacks |
| `cyber_warfare` | 4 | science | `networks` | `enablesHack`: the `Hack` command |
| `firewalls` | 4 | science | `cryptography` | `hackResistance` +250 |
| `stealth_technology` | 5 | air | `fighters`, `computers` | unlocks `stealthFighter`, `stealthBomber` |
| `special_forces` | 5 | land | `armoured_warfare`, `computers` | unlocks `specialForces` |
| `nuclear_propulsion` | 5 | naval | `submarines`, `electricity` | unlocks `nuclearSubmarine` |
| `aesa_radar` | 5 | air | `radar`, `computers` | `detectionBonus[lowObservable]` +3; unlocks `awacs` |
| `sonar_networks` | 5 | naval | `sonar`, `networks` | `detectionBonus[submerged]` +2 |
| `counter_intelligence` | 5 | defence | `networks`, `sharpshooters` | `detectionBonus[infiltrator]` +2 (spies, special forces and partisans) |
| `drone_warfare` | 6 | air | `networks`, `flight` | unlocks `reconDrone`, `combatDrone` |
| `autonomous_vessels` | 6 | naval | `robotics`, `networks` | unlocks `seaDrone`, `unmannedSubmarine` |
| `drone_swarms` | 6 | air | `drone_warfare`, `artificial_intelligence` | unlocks `droneSwarm` |
| `laser_defence` | 6 | defence | `computers`, `anti_air` | unlocks the laser defence building (an anti-drone and anti-missile building) |
| `rocketry` | 7 | air | `liquid_rockets`, `computers` | unlocks `cruiseMissile` |
| `missile_defence` | 7 | defence | `radar`, `rocketry` | unlocks the missile defence battery |
| `hypersonics` | 7 | air | `rocketry`, `aesa_radar` | unlocks `ballisticMissile` |
| `nuclear_weapons` | 8 | defence | `rocketry`, `electricity` | unlocks the Manhattan Project and `nuclearWarhead` |
| `intercontinental_missiles` | 8 | air | `hypersonics`, `nuclear_weapons` | unlocks `icbm` (range 50, conventional only, 6.2.6 rule 7; D-32) |
| `submarine_launched_missiles` | 8 | naval | `nuclear_propulsion`, `rocketry` | unlocks `missileSubmarine` (its own strike of range 12, 6.2.6 rule 8; D-32, ADR-012) |
| `exoskeletons` | 14 | land | `robotics`, `modern_medicine` | `healFraction` 0.4 (the absolute value, as `medicine` 0.3: `ResearchRules.healFraction` takes the best value per player, so it heals every unit of the owner) **and `landStride` 2**: every land unit pays one action per two steps, so it walks twice as far (6.2.11, D-34); description "Units heal faster and land units walk twice as far" |
| `hardened_structures` | 14 | defence | `computers`, `fortification` | `wallHealthBonus` +0.20, `wallDiscount` 0.15 |
| `integrated_air_defence` | 14 | defence | `networks`, `anti_air` | `towerRange` +1; unlocks `samLauncher` (D-33) |
| `composite_hulls` | 14 | naval | `computers`, `steel_hulls` | `healthBonus` +10 % for every armed water type |
| `naval_guidance` | 14 | naval | `computers`, `naval_supremacy` | `attackBonus` +10 % for every armed water type |
| `reactive_armour` | 14 | land | `heavy_armour`, `computers` | `defenceBonus` +15 % for the armour-role land types: `tank`, `armouredCar`, `lightTank`, `mechanizedInfantry`, `heavyTank`, `mainBattleTank` |
| `smart_munitions` | 14 | land | `computers`, `heavy_ordnance` | `attackBonus` +10 % for `antiTankGun`, `tankDestroyer`, `machineGunTeam`, `cannon`, `howitzer`, `selfPropelledGun`, `rocketLauncher` |
| `combined_arms` | 14 | land | `armoured_warfare`, `networks` | `attackBonus` +10 % for `tank`, `lightTank`, `heavyTank`, `mainBattleTank`, `motorizedInfantry`, `mechanizedInfantry`, `attackHelicopter` |
| `main_battle_tank` | 14 | land | `heavy_armour`, `computers` | unlocks `mainBattleTank` |
| `space_programme` | 14 | science | `computers`, `rocketry` | unlocks the space centre (a landmark, once per player; reveals the map every 20 rounds, 6.8 idea 6) |
| `agi_1` | 15 | science | all 39 other technologies of era VI (a literal list, tested against the era) | `researchTurnsSaved` +2; `chapterCostShare` 1: costs **1 x the chapter** (the sum of the other 39, estimate about 0.85 M wood, 0.75 M stone and 0.7 M iron, D-46); `tradable` false (6.2.10) |
| `agi_2` | 15 | science | `agi_1` | `chapterCostShare` 2: costs **2 x the chapter** (estimate about twice that, D-46); `tradable` false; **the research victory** for the player(s) who completed it (their allies do not win, several finishers of one round all win, D-36) when the option is on (`ResearchRules.victoryTech`, 6.2.10) |

Era VI holds **9 science** (7 and the two AGI technologies), **6 economy, 7 land, 7 air** (6 and `intercontinental_missiles`), **6 naval** (5 and `submarine_launched_missiles`) and **6 defence**
technologies, **41 in all** (37 of the first design, the two strike technologies of D-32 and the two AGI technologies of D-29). Together with the 22 of eras I to V the tree grows
from 59 to **122 technologies** in six eras (14, 16, 12, 18, 21 and 41). The stage table below sums to the same figures. `protective_equipment` (era IV) names the infantry-line types
`soldierTroop`, `mercenary`, `pikeman`, `legionary`, `motorizedInfantry`, `marines`, `partisan` and `specialForces` (the content of
`MasteryRules.unitsOf(MasteryLine.infantry)` at stage 11; an infantry type added after stage 11 (`marines`, stage 12) joins by the same rule as the bonus maps, 6.3 rule 3); gas also hits ranged units and cavalry, which the technology does not protect. Buildings by
technology: data centre by `computers`, laser defence by `laser_defence`, missile silo by `liquid_rockets`, missile defence by `missile_defence`,
Manhattan Project by `nuclear_weapons`, space centre by `space_programme` (one `buildingRequiresTech` row each, 6.9). The data centre (stage 4, D-48) is a building of the city with no behaviour of its own (a `CityBuilding` like the lighthouse, not a landmark, level cap 1) and costs 300 wood, 250 stone and 150 iron (proposal).

**Base costs of the first ten (stage 3, D-46).** The ten technologies of PR 3.2 cost, in wood / stone / iron before the factor 1500: 14 / 12 / 11 for `computers`, `precision_agriculture`, `smart_grid`, `smart_logistics` and `additive_manufacturing`, 13 / 11 / 10 for `automation`, 15 / 13 / 12 for `networks` and `vertical_farming`, 16 / 14 / 13 for `robotics` and 17 / 15 / 13 for `artificial_intelligence`; their `baseTurns` are 11 to 14 (`computers` 12, `networks` 13, `artificial_intelligence` 14, `automation` 11, the four economy technologies 12, `vertical_farming` and `robotics` 13), which `EraRules._scaled` places in the band 14 to 18, and a technology of a later stage keeps its `baseTurns` inside 11 to 14 so that none of these times moves. The numbers are the measurement of `analysis/era-six-pace-stage-3.md`, not a proposal of the first draft.

**What these base costs are against era V and the first design (corrected after the review of stage 3, D-46).** The legacy technologies of era V have base costs of about **280 / 240 / 220** at the factor 150, so about 42 000 per resource for a technology; the first design of 6.2.10 assumed about **260 to 275** for era VI at the factor 1500, about 400 000 per resource and technology, **ten times** as much as era V. The numbers above are about **a twentieth** of both: a technology of era VI costs 21 000 / 18 000 / 16 500 (`computers`: 14 x 1500 = 21 000 wood against 42 000 for a technology of era V and about 400 000 for the first design), that is **about half of a technology of era V**, and the AGI estimate fell about 18-fold. The measurement of PR 3.3 compared against a base of 28 / 24 / 22, which is already a tenth of the first design (and as dear after the factor as a technology of era V), and then chose 14. The first design was dropped because no economy of the game could pay it (the iron income of Hard and Medium at round 220 is 3 600 to 9 300 per round); the era as a whole still costs about what era V costs once its 39 ordinary technologies are in (39 at about half the price against the 21 of era V), and the two AGI technologies come on top (three times the chapter). The worth of a technology in a trade is not read from the factor 1500 any more: `EraInfo.tradeFactor` is 75 for era VI (D-47).

**Per-stage totals** (derived from the tables above; the same figures as the plan of section 16 and Appendix E; a test derives them from `TechTree.standard` and `UnitType`, 6.2.4 rule 6). The totals are the figures of the default numeric order; another order changes the figures in between (a pull request then pins its base plus its own additions, section 16, "Count pins are relative"), never the final 122 technologies and 82 unit types. Era sizes after the stage are I / II / III / IV / V / VI.

| Stage | Content | New unit types | New technologies | Era sizes after | Technologies / unit types after | Depends on |
|---|---|---|---|---|---|---|
| today | | | | 12 / 14 / 11 / 11 / 11 / 0 | 59 / 31 | |
| 0 | Guardrails (incl. `ArsenalSkill`) | 0 | 0 | 12 / 14 / 11 / 11 / 11 / 0 | 59 / 31 | none |
| 1 | Counter system and land counters | 6 | 4 | 12 / 15 / 11 / 12 / 13 / 0 | 63 / 37 | 0 |
| 2 | Stealth core and submarines | 2 | 2 | 12 / 15 / 11 / 13 / 14 / 0 | 65 / 39 | 0, 1 |
| 3 | Era VI base, economy and science | 0 | 10 | 12 / 15 / 11 / 13 / 14 / 10 | 75 / 39 | 0 |
| 4 | Cyber warfare | 0 | 3 | 12 / 15 / 11 / 13 / 14 / 13 | 78 / 39 | 3 |
| 5 | Stealth air, special forces, nuclear submarine, detectors | 6 | 6 | 12 / 15 / 11 / 13 / 14 / 19 | 84 / 45 | 2, 3 |
| 6 | Drones, autonomous vessels, swarms, laser | 5 | 4 | 12 / 15 / 11 / 13 / 14 / 23 | 88 / 50 | 3, 5 |
| 7 | Rockets and missile defence | 3 | 4 | 12 / 15 / 11 / 13 / 15 / 26 | 92 / 53 | 3, 5 |
| 8 | Nuclear and strategic missiles | 3 | 3 | 12 / 15 / 11 / 13 / 15 / 29 | 95 / 56 | 5, 7 |
| 9 | Espionage | 1 | 1 | 12 / 15 / 11 / 14 / 15 / 29 | 96 / 57 | 2, 5 |
| 10 | Ladder I: ancient to early modern | 5 | 4 | 14 / 16 / 12 / 14 / 15 / 29 | 100 / 62 | 0, 1, 2 |
| 11 | Ladder II: the industrial wars | 5 | 4 | 14 / 16 / 12 / 18 / 15 / 29 | 104 / 67 | 0, 1, 2 |
| 12 | Ladder III a: land and sea of the world wars | 7 | 4 | 14 / 16 / 12 / 18 / 19 / 29 | 108 / 74 | 0, 1 |
| 13 | Ladder III b: aircraft of the world wars | 6 | 2 | 14 / 16 / 12 / 18 / 21 / 29 | 110 / 80 | 2, 12 |
| 14 | Modernisation, main battle tank, space programme | 2 | 10 | 14 / 16 / 12 / 18 / 21 / 39 | 120 / 82 | 3, 4, 7, 12 |
| 15 | AGI and the research victory | 0 | 2 | 14 / 16 / 12 / 18 / 21 / 41 | 122 / 82 | 4, 6, 8, 14 |

The thresholds that open eras II to VI are 9, 10, 8, 11 and 13 (`ceil(0.6 x` the size of the era before); the sizes of era V after stages 1, 2, 7, 12 and 13 are 13, 14, 15, 19 and 21.

**Detection sources** (proposal). The base range is per detector; the technologies of the detector's owner add a bonus to every detector of the
medium; the signature of the target is subtracted; the result is at least 1 (6.2.2). The last four columns are the worked range against a target
of signature 1, 2, 3 and 4 **without** technology bonuses.

| Source | Medium | Base range | Range vs signature 1 / 2 / 3 / 4 |
|---|---|---|---|
| `destroyer` | submerged | 6 | 5 / 4 / 3 / 2 |
| `patrolBomber` (existing) | submerged | 6 | 5 / 4 / 3 / 2 |
| `aswHelicopter` | submerged | 4 | 3 / 2 / 1 / 1 |
| harbour (building) | submerged | 4 | 3 / 2 / 1 / 1 |
| lighthouse (existing building) | submerged | 5 | 4 / 3 / 2 / 1 |
| airfield, flak tower (existing buildings) | lowObservable | 5 | 4 / 3 / 2 / 1 |
| `awacs` | lowObservable | 8 | 7 / 6 / 5 / 4 |
| `mobileRadar` | lowObservable | 5 | 4 / 3 / 2 / 1 |
| city centre (existing building) | infiltrator | 4 | 3 / 2 / 1 / 1 |
| any unit adjacent to the target | all | - | 1 (always) |

Technology bonuses: `sonar` +2 and `sonar_networks` +2 submerged; `radar` (existing) +1 and `aesa_radar` +3 lowObservable;
`counter_intelligence` +2 infiltrator. Worked examples: a stealth fighter (signature 3) is detected by a flak tower from 2 tiles, from 3 with
`radar`, from 6 with `radar` and `aesa_radar`; a recon or combat drone (signature 1) from 4 tiles by a flak tower; a submarine (signature 2) by a
destroyer from 4 tiles, from 6 with `sonar`; the nuclear submarine and the missile submarine (signature 4) from 2, from 6 with `sonar` and `sonar_networks`; the mobile radar finds a stealth fighter or bomber (signature 3) from 2 tiles, from 3 with `radar`, from 6 with `radar` and `aesa_radar`; an ASW helicopter finds a submarine of signature 2 from 2 tiles but a missile submarine only next to it (from 4 tiles with both sonar technologies). The attack helicopter had the same row until the air bases; it flies no patrol and detects nothing now. The **infiltrator**
rows are the ones of the partisan (signature 1), the spy and the special forces (signature 2): a city centre finds a partisan within 3 tiles and a
spy or special forces unit within 2, with `counter_intelligence` within 5 and 4; any unit next to them finds them at once. Pairs that give 1
(adjacency only) are intentional: a harbour (base 4) does not see a nuclear or a missile submarine (signature 4), nor a unit of signature 3, beyond adjacency.

**Cross-checks** (to be computed by `tool/counter_matrix.dart`, section 17; an engagement is a fight between stacks of equal cost with alternating
first strikes, both starting orders averaged, since combat has no counter-attack, 6.2.1): (a) for every counter relation of the table the counter
side wins with at least 60 % of its force left (proposal); (b) no unit type beats more than half of the other armed unit types at equal cost (the
unit-level test of 6.2.1 rule 7, here on whole fights); (c) for every stealth unit there is a detector that finds it from at least 2 tiles and costs
no more than the stealth unit, or is a building that stands anyway (for the partisan: the city centre from 3 tiles; for the stealth aircraft the cheap mobile radar from 2 tiles; for the nuclear and the missile submarine the destroyer from 2 tiles). The model includes the **stealth
strike** (finding 9 of the Opus review of 2026-12-20; 6.2.2 rule 9): in an engagement a stealth unit that starts un-exposed deals x1.25 with its first
strike and is exposed afterwards, so the bonus is not repeated; `tool/counter_matrix.dart` (PR 2.0) plays alternate rounds (side A strikes with all its units, then
side B), and check (a) sees the strike: the destroyer must still win against a submarine that opens the fight, and the detectors win against stealth
aircraft that strike first. Without the model the strike would be a rule that no cross-check could see.

**The reach pass** (review pass 4, finding 11). The engagement model above ignores range and movement, so the units that win by reach or tempo pass it: the missile submarine (range 12 against 2 to 3 for every ship, signature 4), the self-propelled gun, the howitzer and the rocket launcher (range 5), the SAM launcher (range 6) and the 9-action light tank (16 tiles with the stride, then a strike); combat has no counter-attack, so a side that is out of reach takes no damage. `tool/counter_matrix.dart` therefore also runs a one-dimensional **reach pass**: two cost-equal stacks start at the distance `max(reachOf(A), reachOf(B)) + 1` (`reachOf = (maxActions - 1) x stride + attackRange`, 6.2.11 rule 5; run at stride 1 and at stride 2), each round the side to move walks `maxActions - 1` tiles towards the other and strikes if it is then within its `attackRange`, and otherwise walks all its `maxActions`; a unit that struck ends its round and does not move back; the sides alternate and both starting orders are averaged; a concealed unit can be struck only by a hunter that detects it (a stealth unit is exposed after its first strike, 6.2.2 rule 6). The pass reports the force left and the number of unanswered strikes. **Check (d):** (a) and (b) hold again with the reach pass, and for the four groups named above the counter of their role still wins a cost-equal engagement with at least 60 % of its force left (proposal). **The building-strike table** (built in PR 7.0, extended in stage 8): the expected rounds to raze a city centre and a silo per cost of missiles, with 0 to 4 missile defence batteries, against the same cost of ground siege units; proposal threshold: with four batteries a cost-equal missile volley razes a city centre at least 2 rounds later than a ground siege does.

**How the tool reads the checks (PR 1.0; the readings of (a) and (b) decided by D-42).** *Force left* is the share of its starting health that a stack keeps (1: untouched, 0: gone), the winner is the side with more of it, and a stack holds `round(budget / cost)` units (cost: the sum of the amounts of the price at the trainer, budget 6000). A strike is the attack less 5 % per point of defence times the matchup of the table, no research, no rank and no garrison, and it goes through the stack like `CombatSystem.stackHits` (the lowest health first, a fallen unit passes the rest of the shot on). **Check (a)** takes the entries of the table with a factor of at least 1.6, the **hard counters** (pikeman against cavalry, anti-armour against armour, the helicopter against armour, the escort against the submarine, the submarine against the warship; since D-122 also the footman and the pikeman against ranged units): for each unit type of the target role it takes the **best unit type of the counter role** that can hit it (a scout or a siege unit of the same role is no measure of a counter), and the check holds when that best counter keeps at least 60 % of its force on average over the target types; the entries of 1.3 to 1.5 (soft counters) and below 1.3 (tilts) are listed and not gated, because no factor below about 1.25 can give a side 60 % of its force left (at equal strength a side with the factor `f` keeps `sqrt(1 - 1/f^2)`: 42 % at 1.1, 64 % at 1.3, 78 % at 1.6) and what a soft counter does is decided by its body and its price. **Check (b)** counts, for every unit type, the other armed types **of its own domain** that it beats by 25 points of force or more in an engagement (a land unit does not fight a ship in the field), and **gates the types that the stage adds** at **three quarters** of them (`--new a,b,c`; the types of earlier stages are printed as information, because a stage changes no existing stat and the knight and the tank beat 13 of the 15 other land types on stats alone); **a pair in which only one side can hit is no engagement** (a tank cannot hit a fighter: the counter of an aircraft is a unit that shoots at the sky, which rule 7 (a) of 6.2.1 asks for), and such pairs are listed apart. In the reach pass the side to move walks the tiles it needs to bring its target into its attack range (at most `actions - 1` times its stride, never closer than its range needs), strikes when it is then within that range, and otherwise walks all its actions; a volley is *unanswered* when the other side did not strike in its last move.

**Counter table** (non-1.0 entries only; the factor is the damage factor of **one strike** of the attacker role against the defender role, proposal;
no counter-attack, 6.2.1). 19 roles; "countered by" is derived (the roles that list this role as strong) and shown in the UI. A dagger (†) marks an
entry between two roles that exist in the game today: it changes fights that happen now (6.2.1 rule 9, Q-16).

| Attacker role | Strong against (factor above 1) | Weak against (factor below 1) |
|---|---|---|
| footman | siege x1.3†, antiArmour x1.3, ranged x1.6† (D-122) | armour x0.8†, machineGun x0.7 |
| pikeman | cavalry x1.6, ranged x2.0 (D-122) | armour x0.7, machineGun x0.8 |
| ranged | pikeman x1.3, footman x1.2† | cavalry x0.9†, armour x0.6† |
| cavalry | ranged x1.4†, siege x1.5†, footman x1.1†, gas x1.4 | pikeman x0.6, machineGun x0.5 |
| siege | pikeman x1.2, machineGun x1.3 | armour x0.6†, cavalry x0.7† |
| gas | footman x1.5, ranged x1.4, pikeman x1.4, cavalry x1.3, machineGun x1.4 | armour x0.3 |
| machineGun | footman x1.4, ranged x1.3, cavalry x1.4, pikeman x1.2, antiArmour x1.3 | armour x0.5 |
| armour | machineGun x1.3, footman x1.3†, ranged x1.3†, siege x1.2†, gas x1.3 | antiArmour x0.7 |
| antiArmour | armour x1.8 | footman x0.8, machineGun x0.8 |
| helicopter | armour x1.6, footman x1.2, machineGun x1.2 | fighter x0.7 |
| fighter | bomber x1.5†, helicopter x1.4, drone x1.3 | |
| bomber | (the domain factor against ships stays) | fighter x0.7† |
| drone | footman x1.3, ranged x1.2 | armour x0.7, fighter x0.8 |
| warship | escort x1.1 | submarine x0.5 |
| escort | submarine x1.8 | warship x0.9 |
| submarine | warship x1.6 | escort x0.7 |
| infiltrator, missile, none | | |

The no-dominator rule (6.2.1 rule 7) is checked over `matchup` (role and domain factor together, per unit type): flak against aircraft (domain
factor x2.0 to x2.5) is the counter of fighters, drones and helicopters; the patrol bomber (water x2.5) is the counter of the escort; the bomber has
no role entry against ships because its domain factor already holds. The new `gas` role is fragile (defence 2, health 70): cavalry (x1.4) and
armour (x1.3) are its counters, and its own row is strong against five roles but useless against armour (x0.3), so the protective technology and the
tank decide a gas war. The war elephant, the galley, the carrier, the airship and the other ladder units reuse existing roles, so they add no row; neither do the 13 units of the owner's later decisions (6.2.1 rule 11: the tank destroyer, the mechanised infantry, the self-propelled gun, the SAM launcher, the strike fighter, the heavy and the jet bomber, the marines, the missile submarine and the ASW helicopter all take the row of their role, and the ASW helicopter's air domain is not part of the key).
`infiltrator`, `missile` and `none` have no row: infiltrators are countered by detectors, missiles by interception (6.2.6), and units with role
`none` are not armed.

### 6.4 User interface and interaction

(Stages named in brackets.)

- **Unit panel (stage 1).** Role badge (one of the 19 roles), "Strong against" / "Weak against" lists derived from `CounterTable`, the range
  numbers of detection and signature where present (stage 2), "Expendable". For a carrier (stage 12) the line **"Hangar 3/5"** (seats used / seats; the second number includes the navy mastery bonus, 6.2.9); for the transport plane (stage 13) the line "Runway needed"; for marines
  (stage 12) "Amphibious: keeps its actions after landing"; for the missile submarine (stage 8) its strike range and, for two rounds after a strike, the label "exposed".
  One reusable widget; no new screen. There is no "Autonomous" line: the drones are ordinary units (6.2.7).
- **Attack preview (stage 1).** A line "Counter: x1.6" in the existing breakdown, from the same function as the damage. A gas attack (stage 11) adds
  the line "Chemical weapon: players not allied with you think worse of you (-10)" and asks for a confirmation the first time in a game (the size, -10, is decided by the owner, D-35).
- **Tech tree (stage 3).** A sixth era tab/section with the era name from `EraRules`; the layout reads the table (no hard-coded five). New
  technologies appear in their `TechBranch` tab. After stage 15 the eras hold 14, 16, 12, 18, 21 and 41 technologies, so the era VI tab is the longest
  and scrolls; it shows the entries that the stages have added so far (10 after stage 3 and 41 after stage 15; the tab is built from the table, nothing is hidden or announced as "later" and no placeholder is drawn).
- **AGI cards (stage 15).** `agi_1` and `agi_2` (6.2.10) sit as a **capstone row at the end of the science branch** of `ui3d/hud/tech_tree_3d.dart` (the tree has one row per branch and one column per era): the
  costs are shown as "1 x chapter" and "2 x chapter" with the amounts, a small chain **"AGI I -> AGI II -> victory"** joins the two cards, and the requirement of `agi_1` is one label "the whole of era VI" in place of 39
  drawn lines (the tree draws the lines of the selected technology to what it needs). The rule is general (a UI rule, review pass 4, finding 29): a technology whose `requires` equals the set of every other technology of its era is drawn with this one label and no edge per requirement; the widget test `agi_card_test` checks one label and no 39 edges. The description of `agi_2` says "The research victory: you win the game, your allies do not (if the research victory is on)"; with the
  option off the card says that it ends nothing.
- **Research race (stage 15).** A **"Research race" badge** next to the era chip (`ui3d/hud/era_chip.dart`, `game_hud_3d.dart`) lists every player that has reached AGI I or runs AGI II, with the rounds left (the public
  `ResearchRules.raceOf`, 6.2.10 rule 8); for a researching human a **countdown banner** ("AGI II: 9 rounds to the research victory"); the badge and the banner are hidden when the option is off. A notification when a
  rival starts AGI II. Information is not by colour alone (N-06).
- **Game over (stage 15).** The text of the end comes in **two places** that must change together: `GameOverText.of` (`ui3d/hud/game_over_3d.dart:19`) and a copy of it in `_showGameOver`
  (`screens/game_screen.dart:731`). Both read `GameState.victoryKind`: for `research` the title is **"Research victory"** for a human among the winners and "Defeat" otherwise, and the text names the victors and says that
  they finished AGI II in round N (the conquest texts, "all opponents are eliminated" and "you have no city and no settler left", are wrong for a research ending).
- **Free-game option (stage 15).** One row "Research victory: On / Off" in `GameOptionsPanel` (`screens/start/game_options_panel.dart`; an `OptionSeg<bool>` like fog of war) with the help text "On: the player who finishes
  AGI II wins (several finishers of one round all win); an ally does not win with them. Off: AGI II can still be researched and does nothing." A scenario does not offer the row (6.2.10 rule 9).
- **Covert movement (stage 2).** For a covert-capable unit (submarines, stealth aircraft, special forces, partisans, spies) whose path crosses closed
  land, the "declare war" prompt of the border concept (ConceptBorder D-23 is the crossing rule it keeps) gets a second choice, **Go covert**:
  a hint "Covert: you will be detected if a detector of that country is within X tiles, as far as you can see" (the estimate `StealthRules.detectionRisk(perceived, unit, path)`
  on the player's own perception, so it counts only detectors the player can see) and a confirmation for the first time; the command is
  `MoveUnit(covert: true)`. Every other move and every other unit is as today.
- **Detection feedback (stage 2).** A notification "A submarine of Aurora was detected near your coast; it was expelled"
  for the victim; "Your submarine was detected by Borealis and expelled; relations worsened (-8)" for the intruder. A unit's
  state is shown with an icon and a text (concealed, exposed, detected), not by colour alone (N-06). The messages are derived by
  the UI from the state difference (`RoundReport.between`); the rules send no notifications.
- **Mini map and 3D view (stage 2).** Concealed enemy units are simply not drawn (they are not in the perception); own concealed
  units get a translucent look and a small icon.
- **Cyber (stage 4).** A "Cyber" panel on the data centre: target list (only players that have `networks` and, with fog of war, that the viewer
  sees, 6.2.5 rule 3), cost, cooldown, current drag of the player's own research ("Research slowed 30 %") and who did it when attributed (the
  victim has `cryptography`; with or without deep diplomacy, D-70). **Cyber espionage** (idea 20 of the old
  catalogue, folded into the panel): while a hack **of the viewer** against a target runs, the panel adds a line with the target's active research and its progress
  ("Research of Borealis: Hypersonics, 60 %"), the information version of hacking; it shows to the hacker only (a third player with a data centre does not see
  it, nor the running hack) and disappears when the hack ends. No new building.
- **Espionage (stage 9).** The panel of a spy that stands on the land of another player within reach of a city centre lists the technologies it
  could steal (the checks and the reasons are those of a technology trade, `TechTradeRules.problem`, so a refused entry says why), the distance at
  which a city centre would find it (base range 4 minus the signature 2 gives 2 tiles; with `counter_intelligence` 4) and the button "Steal" with a confirmation that
  the spy is used up (6.8 idea 2).
- **Strike (stages 7 and 8).** Missile range ring on selection (the V-2 as well; the ICBM's ring of 50 tiles is drawn clipped to the map and as an **outline only** (a Manhattan range of 50 covers 5 101 tiles and the largest overlay today a few hundred: one node per tile each frame would stutter on the web build; a widget test asserts the node count of the ring for range 50, review of 2026-12-21, finding 18); the missile submarine shows its ring of 12 like any ranged unit), a
  missile-defence warning ("2 batteries cover the target: damage x0.42", also for the missile submarine's strike), a confirmation dialog for a nuclear launch that names the world reaction.
- **Carriers (stage 12).** The fuel card of an aircraft (`flutter_app/lib/widgets/unified_action_panel.dart:198-215`) names its base: "Airbase:
  airfield, 3 tiles" or "Airbase: carrier, seat 2/5, 5 tiles" (the card shows today only the fuel and the distance to an airfield), and an aircraft that gets no seat the existing out-of-range warning. The
  unit card of a carrier shows "Hangar 3/5". `AirRules.inFuelRange` is also read by `services/auto_harvest/auto_explore_service.dart:260`, so the autopilot respects a carrier base without a change there (its own
  fuel loop at `:334` calls `AirRules.fuelSlack`). **Mastery panel:** the navy line's text gains "+1 hangar seat per carrier" on every even level (`MasteryRules.effectText`, read by `ui3d/hud/mastery_panel.dart:466` and the
  era-gift dialog, `era_gift.dart:96`; K-23).
- **Exoskeletons (stage 14).** The unit card of a land unit keeps its pips ("actions 3/3", the work pool, `action_panel_3d.dart:996`) and shows **"Walks 6"** instead of 3 once the owner has `exoskeletons`
  (`actionsLeft x stride`, 6.2.11); the movement range overlay is the real reach, since it asks `validMoves` (the same search); the travel estimate (`AutoTravelService.estimateFor`) counts rounds with the doubled step count;
  the technology card says "Units heal faster and land units walk twice as far".
- **Transport (stage 13).** The load and unload buttons of a transport plane away from an own airfield are disabled with the text **"Needs an airfield"** (the panel asks `NavalRules.runwayMissing` before it offers them;
  `ActionError.noRunway` is the refusal for a command that arrives without the check); a transport helicopter loads and unloads anywhere. Paratroopers jump as before.
- **Unit upgrade (stage 16).** (1) **The card of a unit** whose type has a successor that the player may train gets one more action tile, "Upgrade · Dragoon", in `ActionPanel3D._unitActions` (`action_panel_3d.dart:343`): its cost is
  `UnitUpgradeRules.price`, it is `paid`, and it is enabled exactly when `UnitUpgradeRules.check` is null (the panel asks the rule on the state, as it does for every action). When something fails the tile is **disabled with the reason**: `_why`
  (`action_panel_3d.dart:299`, which ends in `_ => 'Not possible'`) gets "Needs a barracks within 2 tiles" (the building named after the successor's trainer: barracks, harbour or airfield), "Needs all its actions" and "Unload first";
  "Not enough resources", "Research needed" and "On board" exist. A unit whose successor is not researched shows **no tile** (K-28: no clutter before an upgrade is possible). The price is the list price difference of rule 4, **without any discount** (a discount of the barracks or a technology does not apply to an upgrade), and the tooltip says so; it also says "Keeps rank and share of health; the unit rests this round;
  food upkeep +1; walks 4 -> 3" (the numbers are the differences of `UnitSpec.upkeep` and of `UnitSpec.actions`, so a link that lowers the walking range, rider to dragoon, says so). The tile calls an optional callback `onUpgradeUnit` (default null: not offered), wired in `ui3d/widgets/game_3d_screen.dart` as
  `controller.dispatch(UpgradeUnit(me, unit.id))` through `GameController.dispatch`, so **no method is added to `GameStateNotifier`**; the classic panel under "Details" gets no button. (2) **The unit info** (the stage 1 widget) shows "Successor: Dragoon" and
  "Replaces: Rider" as text lines. (3) **The training lists hide replaced types** (6.2.12 rule 8): `action_panel_3d.dart:514`, `unified_action_panel.dart:636` and `training_runner.dart:179` skip a type for which
  `UnitUpgradeRules.replacedIn(state, me, trainer, type)` holds; a hidden type is absent, not greyed out. (4) **The army overview** (`ui3d/army/army_overview.dart`) gets one more need, `ArmyNeedKind.upgradeable` ("4 Riders can become Dragoons for 100 food and
  72 iron", at the proposed list prices), listing the units for which `UnitUpgradeRules.check` is null or `notEnoughResources`, behind a reminder switch of `ArmyReminders` that is **off by default** like `newTroops` (`ArmyReminders.decode` reads a missing key with its default, so stored settings stay valid);
  a tap focuses the first unit. The state is shown with an arrow icon and text, not by colour alone (N-06).
- **Era VI (stage 3).** The era-up message and the era-VI theme of the tech tree.
- **3D assets and how units are drawn (K-18).** Units are drawn by **two renderers, and neither blocks a new unit**. (1) The 2.5D view paints
  every unit procedurally on a canvas: `Models.unit` (`flutter_app/lib/ui3d/render/models.dart:776`) dispatches by domain to `_plane`, `_ship` or
  `_landUnit` (`:807`), whose `switch` ends in a generic `default:` figure with small tables for weapon and hat (`:845`). A new type therefore draws
  with no code change (a generic soldier, ship or aircraft), and `flutter_app/test/ui3d/models_test.dart:31` draws every unit type except the virtual tower,
  so each new type is already exercised by an existing test. The missiles have domain air and would be drawn as planes, so they get their own branch
  in stage 7 (the one place where a drawing change is needed); the carrier, the airship and the galley are better with a silhouette of their own, but do
  not need one; the light tank is a scaled tank body, the jet bomber and the heavy bomber variants of the bomber, the missile submarine a variant of the submarine and the ICBM a variant of the missile branch (K-25). (2) The realistic 3D scene reads `flutter_app/assets/models/manifest.json` (60 entries today: 30 unit entries, one for every unit type
  except the virtual tower, and 30 building entries; `docs/realistic-map/MODELS.md` describes the process, `tools/models/build_*.py` generate the
  draft models); a unit without an entry is drawn as a coloured capsule in its owner's colour (`lib/ui_scene/models/objects_layer.dart:376`), so a
  missing model never blocks a stage (Q-08). The work of K-18 and K-25 is therefore **57 models and icons that are wanted, none that is required** (the optional task after stage 16, section 16, makes them with Blender when it is available): 51 units
  and 6 buildings (`dataCentre`, `laserDefence`, `missileSilo`, `missileDefence`, `manhattanProject`, `spaceCentre`); the buildings need a case in the
  render switches of 6.9 in any case.

### 6.5 Computer players and AI behaviour

The AI is extended by **one shared capability layer and a few small modules**; no existing module is rewritten. All numbers in this section are proposals. Details of the
software design are in 11.1, 11.5 (ADR-003, ADR-004, ADR-008) and 12.3.

**Principles**

1. The AI never switches on a new unit type. It reads `UnitSpec` capabilities (`role`, `stealth`, `detects`, `expendable`, `missileClass`) and
   `CounterTable` (19 roles, 6.3). The fields `hangar`, `runway` and `amphibious` are **never read by an AI decision**: the carrier's seats never bind it, the airlift is unchanged and the
   landing bonus is taken only when it applies (below). A new unit needs no AI code unless it brings a new *verb*; the verbs of the final content are few and each has
   a named module below: the covert crossing (stage 2), the hack (4), the launch (7 and 8), the theft (9), the chemical attack (11), the carrier as
   an airbase (12), the race for AGI (15) and the upgrade of idle units (16). The 51 new unit types are otherwise ordinary armed units for the picker, or unarmed units that the AI builds only through
   one rule (`awacs`, `mobileRadar`, `spy`) or not at all (`reconDrone`, `transportHelicopter`; a proposal, the human player uses them). Two places of today's code do switch on unit types and are the exceptions that stages 1 and 2 remove: the hard-coded `FleetModule` list and the `UnitType` counts of `AirModule` (below).
2. Difficulty acts through `AiProfile` only (C-02): **one** new enum dial `ArsenalSkill { none, basic, advanced }` as
   `AiProfile.arsenal` (default `none`), set per level in `AiLevels` next to `DiplomacyLevel` and `TacticsLevel`; `copyWith` and
   `sameDials` get one line each. The dial is a **difficulty gradient** (how well a level uses the content), not a feature switch:
   the units, technologies and buildings exist for everybody (D-17, D-20). It is **not** a `StrategyKnobs` field (C-04) and
   **not** an `AiHandicap` field (the handicap holds start advantages only). Levels by their names in the game: Very easy and
   Easy: `none` (units are chosen as today); Medium: `basic`; Hard (`AiLevels.hard`), Very hard (`veryHard`), the Adaptive AI
   (`adaptive`) and `hardNext`: `advanced`. The enum and the `AiLevels` column come in stage 0 (D-27: a pure refactoring, every
   level gets its value, nothing reads it yet). The enum carries the getters the modules read, each added by the stage of the module that
   reads it: `counterWeight` 0 / 0.5 / 1.0, `wantsDetectors`, `usesMissiles`, `watchesResearchRace` and `guardsResearch` (stage 4: the counter against a rival's hack, D-49) from `basic`; `crossesCovertly`, `hacks`, `mayLaunchNuclear`,
   `usesGas`, `spies`, `usesCarriers` and `upgradesUnits` only at `advanced`, so a module never compares a level, as the header of `ai_levels.dart` demands. The Adaptive AI's network keeps setting the fourteen
   `StrategyKnobs` (`StrategyKnobs.count`); the modules below carry out its choices with counter awareness.
3. **Concealment is filtered once, in the perception** (D-18), not in the AI. `AgentSession.state` already *is* the perception
   (`Perception.of` and `PerceptionTracker.of`, with fog on or off after stage 2), so `AiView`, the 66 direct `state.units` reads
   in the rule-based modules and the neural features read the filtered state and cannot see a concealed unit; no AI code
   filters anything. The AI still reasons about what it *knows* (it forgets a concealed unit the moment it leaves the perception: Q-12, recommendation adopted for stage 5).

**Components**

- `CounterPicker` (`agents/rule_based/counter_picker.dart`, stage 1) with `rank(view, profile, candidates)`: input is the `AiView`,
  the profile and the units the AI can train now (research, building, resources); output is the candidates, ranked. The score of a
  candidate type `c` is `strength(c) * offence(c) / exposure(c) / cost(c) * diversity(c)` where
  `offence(c) = Σ_r share(r) * matchup(c, r)` (how well `c` hits the visible enemy role mix `share`, taken from `AiView.enemyUnits`
  and the enemy garrisons) and `exposure(c) = Σ_r share(r) * matchup(r, c)` (how hard that mix hits `c`: two-sided because combat
  has no counter-attack). The sums run over the **unit types** of the visible enemy army (as built in PR 1.4: the matchup of a type includes its domain factor, so the flak against aircraft counts with the role row; a unit that cannot hit an aircraft contributes 0 to `offence`), which are the 19 roles of the counter table grouped by the types that stand there; units of role `none` and the commander carry no weight. The enemy mix is `AiView.enemyArmy` (the fighters in sight), the garrisons are in it as far as they are seen. Both
  sums are blended with the neutral value 1.0 by the weight `w = profile.arsenal.counterWeight` (0, 0.5 or 1.0): `offence'(c) = (1 - w) + w * offence(c)` and `exposure'(c) = max(0.1, (1 - w) + w * exposure(c))` (the floor keeps the division defined when every role has matchup 0 against `c`; proposal), so at `w = 0` both are 1 and the score is strength over cost times diversity, and the score above uses `offence'` and `exposure'`; `diversity(c) = 1 / (1 + 0.5 * ownShare(role(c)))` keeps the AI from
  building one unit type only. The picker **reorders only within the class mix the network's knobs have set** (how much army, fleet and
  air): the knobs decide *how much*, the picker *which type*. `TrainingModule`, `FleetModule` and `AirModule` call it where they choose a
  type today.
  **How a new type reaches the picker differs per module (verified in the code).** `TrainingModule._fighters` (`training_module.dart:179`)
  already builds its land candidates from `trainer.trainableUnits`, filtered by `UnitFactory.isCombatUnit` and `ResearchRules.canTrain`, and
  sorts them by strength (the wish list is `_wishlist`, `training_module.dart:66`), so every new armed land type, the partisan included,
  enters without a code change and the picker only reorders that list. The water and air choices are hard-coded: `FleetModule` trains from
  `[galleon, warship]` (`fleet_module.dart:56`), the sea-lift from `[cruiser, scoutBoat]` (`:214`; boats that already exist are found by
  `NavalRules.capacity > 0`, so a galley that stands in the harbour carries), and `AirModule` chooses among fighter, bomber and patrolBomber
  (`air_module.dart:85-95`). The stage that adds the first new ship (stage 2, submarine and destroyer) and the first new aircraft (stage 1,
  attack helicopter) replaces these lists by the harbour's and the airfield's `trainableUnits` with the same two filters, **built as follows (review pass 4, finding 5): the types of
  today's hard-coded list first, in today's order (`galleon`, `warship`; the air options of `air_module.dart:90-95`), then the other trainable combat types of the trainer in table order.** The harbour's own order
  is scoutBoat, fishingBoat, warship, cruiser, minelayer, minesweeper, galleon, flakCruiser (`harbour.dart:51-60`): taken as it is, `warship` and `cruiser` would come before `galleon`, and Very easy and Easy would build warships where they build
  galleons today. The module's own conditions (bombers wanted, enemy aircraft seen, ships to watch) stay as the input order of the picker.
  **`AirModule` counts and wishes by role and capability, not by `UnitType`** (finding 6): `v.unitCount(UnitType.bomber)`, `unitCount(UnitType.fighter)` and `unitCount(UnitType.patrolBomber)` (`air_module.dart:85-93`) become counts of
  `UnitSpec.role == CombatRole.bomber` and `CombatRole.fighter` over the air force (`AiView.roleCount(role)`, stage 1; the patrol-bomber wish counts the aircraft whose water factor `strongAgainst[water]` is at least 2, which today is the patrol bomber alone, and the bomber count leaves them out: the role `bomber` holds the patrol bomber too, and the wish `bombers <= fighters x bomberShare` counted the bomber type only),
  the wishes (`fighters < 2` against enemy aircraft, `bombers <= fighters x bomberShare`, the sea specialist, and from `basic` two attack helicopters once armour is seen) are about roles, and the picker chooses the type of the wished role from the candidate list; **the fall-back after the wishes is the ranked candidate list without the attack helicopter and the sea hunter** (they have a wish and a limit of their own, and a helicopter ranks well against infantry as well: review of PR 1.4, finding 1; the fleet list and the air list rank only the types that the AI can train now). So the jet fighter, the stealth fighter and the
  jet bomber count as what they are, and the propeller types that stage 16 hides never appear in an option; an AI with four jet fighters and no propeller fighter reads `fighters == 4` and does not ask for another one. **A type enters the candidate list
  independent of the level, except the two candidate filters: a `gas` unit is a candidate only when `profile.arsenal.usesGas` (`advanced`, 6.2.8) and a carrier only when `usesCarriers` (`advanced`)**; otherwise the skill only changes how the list is ranked. With `ArsenalSkill.none` the picker returns the input order **and the fleet and air candidate lists are cut to the lists of today** (exactly the galleon and the warship for the fleet; the fighter, the bomber and the patrol bomber for the air force, in the order of today's wishes: not every legacy type that the harbour or the airfield lists, since the cruiser and the flak cruiser were never in today's list and would change the golden choices of a poor state; so every other armed ship and aircraft, the cruiser and the flak cruiser among them, and the new ones, is a candidate from `basic`; PR 1.4):
  Very easy and Easy choose exactly the types they choose now in the same state (the choice rule is unchanged; the games they play are not, see the tests below; the one exception is the hiding of stage 16: when a legacy type is hidden, its successor takes its place in the list at every level, so the cut never leaves a role empty). The land list (`TrainingModule._fighters`) is trainer-driven and sorted by strength today, so a new land type enters it when the AI knows its technology, at every level. Tests and a tool run (review pass 5, finding 1). **`ai_counter_picker_test` is the only frozen record of Very easy and Easy.** Its golden choices pin one behaviour: on a fixed set of states (built with the helpers of `ai_sea_air_test.dart`, at least 12 of them, proposal: a harbour with and without enemy ships in sight, an airfield with and without enemy aircraft, a barracks with and without cavalry on the field, each owner with only legacy technologies and **none of the four legacy technologies that gain an unlock in a later stage** (`anti_air` for `mobileFlak`, `radar` for `mobileRadar`, `siege_crews` for the catapult, `armoured_warfare` for the light tank, the mechanized infantry and the self-propelled gun): the test checks the technology set of every fixed owner against `TechTree.standard` and fails as a test-setup error when one of them unlocks a type outside the 31 legacy types, so no later stage can move a golden row) the `TrainUnit` commands (type and building) that `FleetModule`, `AirModule` and the land list (`TrainingModule._fighters`) issue for a Very easy and for an Easy profile, that is at `ArsenalSkill.none`. The expected values are literals that PR 0.3d records from the unchanged modules, before any change of the AI. The test is a function of a state, not of a played game, so stage 1 cannot move it: at `none` the picker returns the input order, the fleet and air lists are today's lists, the counts by role give the numbers that the counts by type give while only legacy types exist (`ai_air_roles_test`), the land list is sorted by `strengthOf` (unchanged, C-04) and a new land type needs its technology, which these states do not have; neither the counter table nor `matchupPower` is read by any of the three choices at `none`. It is **never regenerated**, and a red one means that a frozen rule moved and the pull request is wrong. The one exception is stage 16 (PR 16.3): a legacy type that its successor hides leaves the list, and the golden rows whose list held it are re-recorded in that pull request, one row of the step-2 table each, the only permitted difference being that type replaced by its successor. **The played unit mix is not a frozen record.** Stage 1 changes how Very easy and Easy play on purpose (the fights between existing roles, Q-16; `matchupPower`; era V opens at 8 technologies instead of 7, Appendix E; research and spending of the new technologies), so a round-by-round comparison would fail by design. It is a **tool run**: `dart run tool/ai_units.dart --mix --games 20 --turns 150 --levels veryEasy,easy` (new in PR 0.3d; 20 games of 150 turns per level, proposal; seeds 1 to 20; it counts the `TrainUnit` commands of the AI by the type they train and prints the share of each of the 19 roles among all trained units). PR 0.3d stores the output of the stage 0 head as `docs/concept/arsenal/analysis/ai-unit-mix-base.json` (stage 0 changes no game, so the record is the same wherever in stage 0 it is made). `--compare docs/concept/arsenal/analysis/ai-unit-mix-base.json` prints both mixes and exits 1 **only if** the share of a role that one of the 31 legacy types has is more than **10 points (proposal)** away from the stored one, or if a Very easy or Easy player trained a ship or an aircraft of a type outside the 31 legacy types (the cut above). Roles that only new types have (`pikeman`, `machineGun`, `antiArmour` and so on) are printed and not gated. The output is attached to the pull requests of stages 1, 2 and 16 and to every other pull request that changes a candidate list or an AI rule that these two levels run. The comparison is always with the stage 0 file, never with the previous stage, so the drift of many stages cannot hide. A run outside the band is read: when the intended change explains it (the share that a new land type takes), the pull request says so with the printed numbers and a new Proposed decision row widens the band (autonomous execution, rule 3); otherwise the code is fixed. Very easy and Easy are deliberately not extended.
- `AiView.matchupPower(mine, theirs)` (stage 1): `powerOf` multiplied by the average matchup against the opposing role mix (the matchup of the table, **without the picker's zero against aircraft**: a unit that cannot shoot at aircraft counts its plain strength against them, D-71; the zero is only in the score of `CounterPicker`, where it ranks the mobile flak first against a bomber); used by
  `ThreatModel.assess` (`ai_threat.dart`: the ratio of the enemy's strength to mine) and `MilitaryModule._allocate` (the defenders sent against a threat; `DefenceModule` compares no strengths) where they compare strengths, **weighted by `ArsenalSkill.counterWeight`**: 0 at `none`, so a level without the dial compares the plain sums as before; the raw `strengthOf`/`powerOf` that the neural
  network sees are **unchanged** (C-04).
- `CovertModule` (`agents/rule_based/covert_module.dart`, stage 2 in a minimal form, extended in stages 5, 9 and 10): its **only distinct verb is
  the covert move**, so that is all it does in stage 2 and only at `advanced`: when `AiPlan` is in the attack phase against a neighbour, it
  moves stealth units next to the target's cities before the declaration (submarines in stage 2; stealth aircraft and special forces from
  stage 5; partisans from stage 10), then declares war and strikes (a first strike from concealment is a *stealth strike*, 6.2.2 rule 9), and it
  retreats a covert unit that is exposed. Patrols of a submarine in open waters (at war or neutral) are not its job: `FleetModule` treats a
  submarine like any ship, the picker ranks it. The module is the **only** AI code that sends `MoveUnit(covert: true)` and plans with
  `PathFinder.path(..., covert: true)` (ConceptBorder D-23 is the crossing rule; D-23 of this document is the flag), and only when
  `StealthRules.detectionRisk` on the AI's own perception is below a threshold or the AI is in `AiPhase` attack. Below `advanced` every module
  plans a stealth unit like any ordinary unit, so Very easy, Easy and Medium never create incidents by themselves (a test in stage 2: a Medium
  AI with a submarine next to a neutral neighbour issues no move that ends or passes on closed land). The later stages add one choice each:
  stage 5 sends the special forces (`buildingDamage` 3, sabotage, 6.8 idea 1) at the towers, silos and data centres of a rival *at war*; stage 9
  adds the spy (below); stage 10 needs nothing for the partisan beyond the picker and the covert advance (a cheap infiltrator is an ordinary
  defender of the own land otherwise).
- Detectors (stages 2, 5, 12 and 13): from `basic`, `FleetModule` wishes for a destroyer (and `AirModule` for an `awacs`, and `TrainingModule` for one `mobileRadar` beside the army
  or a city under air threat: the unarmed units the picker never sees, so a rule of their own asks for them) when a visible enemy has stealth or when the player was the victim of a `covertIntrusion`; the armed
  `aswHelicopter` is ranked by the picker like any escort, and its x1.8 row against submarines raises it when submarines are seen. The research module weights the detection technologies (`sonar`, `radar`, `aesa_radar`,
  `sonar_networks`, `counter_intelligence`) by the same condition (`AiMemory` keeps `stealthSeen`). `mobileRadar` and `aswHelicopter` are **detectors that the covert and hunt modules use like the existing ones** (a
  `detects` entry is all they need, 6.2.2 rule 14).
- **The units of the owner's later decisions** (stages 1, 5, 8, 12, 13, 14; D-32, D-33) need no AI code of their own. `TrainingModule._fighters` builds its land candidates from the trainer's list filtered by `isCombatUnit`,
  so the tank destroyer, the mechanised infantry, the self-propelled gun, the marines, the light tank and the SAM launcher enter the picker by role and counter; the `FleetModule` and `AirModule` lists of the stages that add
  the first ship and the first aircraft already come from the harbour's and the airfield's `trainableUnits`, so the missile submarine, the strike fighter, the jet bomber, the heavy bomber and the ASW helicopter enter the same way.
  The missile submarine is an ordinary submarine to the AI: its strike of range 12 is an ordinary attack that the modules find through `CombatCapability.attackRange` (`tactics.dart:105`,
  `military_module.dart`); it is not a launch for `StrikeModule`. `StrikeModule` fires the `icbm` like any conventional missile at war from `basic` (`usesMissiles`), from the silo list, not from a scan of the
  50 tiles around it; the AI never uses it for a nuclear strike (it cannot, rule 7 of 6.2.6). The AI does not plan marine landings specially: it lands troops as today, and the keeps-its-actions bonus is taken only
  when a unit is adjacent to a target after landing.
- `CyberModule` (`agents/rule_based/cyber_module.dart`, stage 4; as built, D-49): from `basic` (`ArsenalSkill.guardsResearch`) `cryptography` and then `firewalls` come first in the research choice once a rival that the AI can see has `cyber_warfare`; at `advanced` (`hacks`) `cyber_warfare` moves up to just before `robotics`, the data centre is one more project of the architect of the research side once `cyber_warfare` is done (`ResearchModule._nextProject` asks `CyberModule.wantsDataCentre`), and the module hacks, at most once a round (it runs once a turn), the enemy that leads in research (the most completed technologies, then the lowest id) among those that `CyberRules.check` allows and that have a research running (a hack on idle universities slows nothing); an enemy is a player at war with it or a player that hacked it and was seen doing so (`AiMemory.hackedBy`, filled from the author that the hack stores in the victim's research record, which the victim reads only with `cryptography`, with or without deep diplomacy: `CyberRules.culpritSeenBy`, D-70; a grudge of 30 rounds). It hacks only rivals it knows (`CyberRules.knownRivals`: without fog of war every rival, with it those it sees and, while the hack runs, the one that hacked it; the research of a rival out of sight is not looked at) and not while it is threatened (`plan.posture` is `defensive`: the price of 1 125 wood, 975 stone and 900 iron is what the defence and the training that follow in the turn need; D-70). The price is paid after the research module and keeps the usual reserve; the cooldown is the rule's. The research progress that the Cyber panel shows (6.4) is for the human only.
- `StrikeModule` (`agents/rule_based/strike_module.dart`, stages 7 and 8): from `basic` the AI builds a silo once it has `liquid_rockets` and
  fires conventional missiles (`v2Rocket`, then `cruiseMissile`, `ballisticMissile` and `icbm`; a V-2 is an ordinary conventional missile for the
  module) at war when it has a target in range, and a missile defence battery per city under missile threat. It **never launches a nuclear
  warhead in peace or as a first strike**: only at war, when it is losing or answering a nuclear strike, and only at `advanced` (Hard and
  above). Reputation costs are then handled by the opinion model.
- **Gas (stage 11).** `gasArtillery` has no building damage, so `TrainingModule._fighters` would take it for an ordinary ranged unit. One
  condition in the candidate filter closes that: a unit of role `gas` is a candidate only when `profile.arsenal.usesGas` (`advanced`) holds and
  the AI is **at war**. The picker then ranks it by the table (strong against footmen, ranged units, pikemen, cavalry and machine-gun teams,
  weak against armour, 6.3) and the attack code uses it like any ranged unit; the incident of 6.2.8 (-10 with every player not allied with the
  attacker) is weighed by the opinion model like the nuclear one. Below `advanced` the AI never trains gas artillery, so a Medium AI
  makes no chemical incident.
- **Carriers (stage 12).** `AirRules.inFuelRange` takes the owner's carriers as an anchor with a limited number of seats (6.2.9, D-30). **The seats never bind the AI**: `AirModule` flies its aircraft home to the list of
  land airfields (`_homeDistance`, `_goHome`), never parks aircraft at a carrier on purpose and never plans with a seat, and no module of the rule-based agent asks `inFuelRange`, so no AI code changes; an AI aircraft that
  happens to stand near its carrier takes a seat if one is free and otherwise follows the home flight. Only the *building* of a carrier is a skill: at `advanced` (`usesCarriers`) `FleetModule` wishes for one
  carrier once the AI has a harbour and at least four aircraft (proposal) and keeps it with the fleet; below `advanced` the picker may still
  rank a carrier if the AI wishes for ships at all, but no module asks for it. The AI airlift (`air_module.dart:343-590`) names the transport
  plane and is unchanged by the runway rule (its plane loads and waits at an airfield, and paratroopers are exempt on unloading, 6.2.9); the transport helicopter is not used by the AI.
- **The race for AGI (stage 15; `basic` and `advanced` only, `watchesResearchRace`).** (a) `ResearchModule._pick` already puts every technology that is not on its list last, cheapest first, so `agi_1` and `agi_2`
  are the last picks without an entry in `priority`; but `_pick` skips what it cannot pay at once (`_affordable`), and an AI that spends everything it earns would never hold about 0.85 M and then 1.7 M of wood (and the stone and iron of rule 2) at once. Once nothing but AGI is left to research, the AI therefore **keeps the stage cost as a spending reserve** (review pass 4, finding 7: the first draft had `ResearchModule` write a map into `AiMemory`, which `HuntModule` and `TradeModule`, running before it, never saw, and which only some spenders read).
  **Decided shape:** the reserve is **derived, not stored**: `AiPlan.agiReserve(view, profile)` (a static function) returns, per resource, the scaled cost of the next AGI stage while the profile is `basic` or `advanced`, `state.researchVictory` is on, the player has a library and a
  university, no AGI stage is running for it (a running stage is already paid) and every other technology of era VI is known (`agi_1` next) or `agi_1` is known and `agi_2` is not (`agi_2` next); otherwise it is empty, so it is released at once when `agi_2` is done, the library is lost, the
  stage is paid or the option is off, and nothing needs clearing. **One hook:** `AiPlan.canSpend(v, cost, {String? against})` (`ai_plan.dart:488`, which already guards the barracks reserve) also refuses a payment that spends a reserved resource and leaves it below its reserve (D-110), **unless `plan.phase` is `AiPhase.defend`
  or the payment acts against a research leader** (training may dip into the reserve while the AI is attacked, so a racing AI does not stop defending); the research start of the AGI stage itself is exempt (it pays the reserve). **The reserve covers economy, training and building** (review of 2026-12-21, finding 8:
  the first draft stopped every payment, so an AI that was 6 M short of `agi_1` could not pay a hack or a missile against a rival that ran `agi_2`, and a `basic` or `advanced` AI went passive for the whole hoarding period). A payment whose **purpose is an action against a leader** (a player that holds `agi_1` or runs `agi_2`) is **exempt**: the hack of `CyberModule`, the
  missiles that `StrikeModule` trains and fires, sabotage and the missions of special forces by `CovertModule`, and the units that `HuntModule` and `SiegeModule` train for a target whose owner is a leader. The caller names the aimed-at player in `against` (null for economy, training and building) and the reserve is skipped when `AiView.researchRace` says that player is a leader; the barracks reserve of `canSpend` still holds. Because the reserve is a function of the state, **no module has to run first**: the order of the
  pipeline (`rule_based_agent.dart:140-195`: trade, hunt, research, defence, fortify, air.train, fleet, training, expansion, economy, siege, explore, hazard, events, ruin, military, air.fly, upgrade) does not matter. **Every module that pays calls it** (PR 15.4 adds the call where it is missing):
  `TrainingModule` (`training_module.dart:335`; it also keeps the `reserveIron` test of `:316-317`), `AirModule.train` (`air_module.dart:111`, `:366`, `:376`), `FleetModule._trainOne` (`fleet_module.dart:85`), `HuntModule` (`hunt_module.dart:888` and its harbours and dams), `ExpansionModule`,
  `EconomyModule` (calls it today, `:59-76`), `DefenceModule`, `FortifyModule` through `FrontBuilder` (`front_builder.dart:100`, `:110`), `SiegeModule` (`:169`, and the upgrade at `:252`), `EventResponseModule`, `UpgradeModule` (`:108`, `:134`, `:170`, `:197`), `_upgradeWithSurplus`
  (`rule_based_agent.dart:226`), `ResearchModule` for its buildings, landmarks and masteries (`_affordable`, `:215`, `:228`, `:543`) and the `UnitUpgradeModule` of stage 16 (item 4 below, which names `canSpend` already). `ExpansionModule`, `EventResponseModule` and `TradeModule` (it turns idle stock into what is short, so what it sells is a payment) get the plan in their constructor
  (the pipeline has it by then, `rule_based_agent.dart:143`); `DiplomacyModule` runs before the plan is made (the diplomacy comes first) and calls the static `AiPlan.agiReserve` to subtract the reserve from what a deal may give. The test **`ai_agi_reserve_test`**: from a fixed state with only AGI left and a stock below the stage cost, one turn of
  every module leaves each resource at or above the reserve unless the phase is defend or the stage was paid in that turn, **plus the case "a rival runs `agi_2`": the AI pays a hack and trains and fires a missile below the reserve, while an economy payment of the same turn is still refused**; the free games exercise the full economy and the separate payment test isolates research funding (D-118).  (b) `AiView.researchRace` (a reading of
  `ResearchRules.raceOf`) gives the stage and the rounds left of every player: `DiplomacyModule` ranks **any** player who runs `agi_2`, **an ally included** (an alliance does not share the victory, D-36), as the top threat (its existing strength ranking gets one more input; `_planTarget` and `_strengthOf` are the existing hooks),
  and at `advanced` an ally that runs `agi_2` is left with `LeaveAlliance(me)` in the round after it starts (the lock of the first 15 rounds does not apply then, so the AI can always leave; it ignores the reputation floor of `_betrayIfWinning`; decided, 6.2.10 rule 10), after which it declares war within one turn and `HuntModule` and
  `SiegeModule` put that player's **libraries and universities first** among the targets they can reach; from `basic` on the AI neither proposes nor accepts an alliance with a player that holds `agi_1` or runs `agi_2`, because a lost library forgets every technology (6.2.10 rule 6). (c) With the option off (`state.researchVictory`
  false) or at `none` level none of this runs. The AI also hacks (`CyberModule`) the leader at `advanced` once the two are not allied, which slows its research by up to 30 % (its payment is exempt from the reserve).
- **Espionage (stage 9).** At `advanced` (`spies`) `CovertModule` trains a spy at a city centre when a rival that is not allied has a
  technology the AI lacks and `TechTradeRules.problem` for it is empty, sends the spy covertly to land within 3 tiles of that rival's city
  centre, issues `StealTechnology` (6.8 idea 2) and keeps at most one spy per rival at a time (proposal). A spy that is found is lost like
  any unit; `AiMemory` records the theft it suffers (`counter_intelligence` is weighted like the detection technologies above).
- **Exoskeletons (stage 14; every level, no skill gate).** The stride is a rule of the path finder (6.2.11), so every module that asks `PathFinder.reachable` with `unit.actionsLeft` and reads the costs as actions plans with the doubled reach for its **own** land units
  without a change; **every module that cuts a route, a distance or a reach at `actionsLeft` tiles** (about 30 sites in `map_scan.dart`, `military_module.dart`, `hunt_module.dart`, `event_response.dart`, `build_helper.dart`, `ruin_module.dart`, `research_module.dart`, `fortify_module.dart`, `passage_exit.dart`, `economy_module.dart`, `tactics.dart` and `erratic_agent.dart`; Appendix A) reads `MovementRules.reachBudget`, `legEnd` or `walkCost`, because otherwise its land units would take stride-1 legs and keep half of their actions unused (`reach_budget_audit_test`). For **enemy** units it never reads
  a rival's technology list: `tactics.reachOf` (`tactics.dart:105`) assumes stride 2 for the land units of a rival in era VI (read through `EraRules.visibleRivals`, 6.2.11 rule 5) and 1 otherwise, and becomes `(maxActions - 1) x stride + attackRange`, so the threat
  ranges of an era VI rival grow (and the 9-action light tank of any rival reads as a threat of 10 tiles, 18 with the stride: (9 - 1) x stride + range 2). The AI does not pick `exoskeletons` by a rule of its own: it is researched in the default order (K-20).
- **Unit upgrades (stage 16; `advanced` only, `upgradesUnits`).** The existing `UpgradeModule` (`upgrade_module.dart`) is the model for the shape and not the place: it upgrades **buildings** by payback, runs only for a strategic army (`plan.strategicArmy`), keeps a reserve
  map `_keep` (`:34`) and a per-round cap `_perTurn` (`:42`), and is called at the end of the turn (`rule_based_agent.dart:192`) after training (`:170`). New AI behaviour goes into a new module file (11.6 rule 7), so the units get `UnitUpgradeModule`
  (`agents/rule_based/unit_upgrade_module.dart`; constructor `(AgentSession s, AiPlan plan)` and one `run()`, like the other modules), called in the pipeline right after the building upgrades when `plan.profile.arsenal.upgradesUnits` holds (the getter of
  `ArsenalSkill`, true at `advanced` only: Hard, Very hard, the Adaptive AI and the development profile `hardNext`). It does the following. (1) **Never under pressure:** nothing while `plan.phase` is `AiPhase.defend` or `plan.posture` is `Posture.defensive`. (2) **Idle units at a base only:** it asks
  `UnitUpgradeRules.check` of every own combat unit, which is null only for a unit that stands at a base and has all its actions, so a unit that moved or fought this round is skipped by the rule itself; as training comes first in the turn, new recruits are paid first and
  the upgrade spends what is left. (3) **Which first:** by rank (Elite, Veteran, Recruit: the rank is what an upgrade keeps), then by the larger gain in strength, then by unit id (determinism). (4) **A reserve so that training is not starved:** after paying, the stores keep food 150,
  wood 120 and iron 80 (proposal; the shape of `UpgradeModule._keep`), `AiPlan.canSpend` (the barracks reserve) holds and `AiMemory.reserveIron` (the air force saving iron) is respected. (5) **At most 4 upgrades per round** (proposal). (6) **Upkeep:** the food test of
  `TrainingModule._train` (a net food balance that the successor's upkeep would push below 0 is allowed only when the stock lasts 25 rounds). (7) **Never a ferry:** a unit whose `NavalRules.capacity` would fall (the galley) is left to the sea-lift of `FleetModule`. It issues
  `AgentSession.upgradeUnit(unitId)`. **The candidate lists lose the hidden types at every level** (`TrainingModule._fighters`, the lists of `FleetModule` and `AirModule`, and so what `CounterPicker` receives), and the successor of a hidden type stays a candidate at every level, also at `none` (6.5 above): hiding is a rule of the list (C-02), not a skill. Its price is that an AI
  that can train a successor can no longer fall back to the cheaper older type in `_choicesFor`; the cheap line soldiers (archer, soldier troop) still serve as that fallback (K-28). `ai_unit_upgrade_test` shows that Medium issues no `UpgradeUnit`, that Hard upgrades an idle unit at
  a base once the successor is researched, that nothing is upgraded in the defend phase or with spent actions, and that two runs are identical. Very easy, Easy and Medium leave their armies as they are (no other advanced verb either).
- **Scenarios.** No AI code knows a scenario: the picker and the modules work on what the AI can train and research now. A scenario that starts in
  era II hands the AI the units of eras I and II, nothing else (D-24, 6.10).
- **Research (K-20).** `ResearchModule.priority` (`research_module.dart:40`) is a fixed list of 52 ids (of today's 59 technologies; no test pins
  it); `_pick` ranks an available technology by its index, puts every id that is not on the list **last, the cheapest first** (score 1000 plus
  cost), and then shifts the score by posture, the dials (`martialResearch`, `navalAirResearch` act on the branch of a technology, so the new
  technologies follow them without a change) and `urgentTechs`. The 63 new technologies therefore never block the AI (it learns them when
  nothing wanted is left; the two AGI technologies are deliberately left off the list), but without entries it would research the era VI economy and the ladder techs in cost order. Each stage appends the
  ids it adds to `priority` in a sensible place per doctrine: economy first (`computers`, `automation`, `precision_agriculture` ...), then
  science, then the military branches the plan needs; the ladder technologies next to their neighbours (`seafaring` **before** `shipbuilding`,
  which requires it from stage 10; `pike_formations` after `drill`; `machine_guns` after `rifled_weapons`; `anti_tank_weapons` after
  `armoured_warfare`); the detection and counter-intelligence technologies by the condition above. A test lists the technologies that are in
  the tree but not in `priority` and compares it with a written list of those left to the default, so a new technology cannot be forgotten.

**What is explicitly not done** (training and adaptation are out of scope): no new input to the network, no new knob, no update of
`tool/saves/*`, no retraining. The Adaptive AI plays era VI with the same network, which does not see the extra technologies at all (its
features are frozen to the five eras and 59 technologies of today and to the legacy era rule of 11.4, stage 0: `_legacyEra` counts over the 59 legacy technologies) and sees the extra units only as army strength; it does not see the
AGI race at all. A research victory is an ordinary game end for its training and play code (`agents/neural/game_env.dart:100` and `episode.dart:140` read `isGameOver` and `winnerIds` generically). Its blind spot is documented in
Q-05 as a known limitation.

### 6.6 Special cases and edge cases

| Case | Rule |
|---|---|
| Fog of war off, stealth unit | Concealed all the same (D-03, D-18): `Perception.of` and `PerceptionTracker.of` return the filtered state with fog on or off; they return the same state when nothing is concealed from the viewer (fast path). The REST `/state` is the real state (Q-19). |
| A measurement player in `PerceptionTracker.seesAll` (`fog_of_war.dart:312,349`, `tool/acceptance_sim.dart:375-377`) | Sees the real state, so also the concealed units: `seesAll` is a measurement mode (empty in play) that skips the whole perception, fog and concealment alike; the tracker's `check` oracle does not compare such a player. |
| Attack on a tile that holds only concealed units | `ActionError.nothingToAttack`: the attacker's side sees no target (6.2.2 rule 8). |
| Tower, fortress or flak fire at round end | Skips concealed units and does not expose them: a tower sees what its owner's side sees, so a detector near the tower makes the fire work (6.2.2 rule 8; the filter is in `defensive_tower.dart` and `flak_tower.dart`). A tower shot skips a concealed unit in a stack and hits the others. |
| A path through a tile with a concealed enemy unit of the mover's layer | The path finder's blocker predicate leaves out units concealed from the **mover's** side, so the tile counts as free: `PathFinder.blocked` answers free for the target, `MovementRules.moveUnit` does not refuse with `occupied` (nothing reveals the unit), and `validMoves` contains the tile. `moveUnit` checks every tile of the route and performs the bump (6.2.2 rule 10): the move succeeds, ends on the last free tile (on the first tile of the route: the mover stays) and both units are exposed. Only at war and only inside the layer (air with air, ground and water together, as the path finder blocks today); at peace the unit is passed like a visible one. On an AI's perception state the unit is already absent and the move is an ordinary move. |
| Two concealed units of players at war on one tile | The same bump; both are exposed (Q-15). At peace they share the tile as visible units do. |
| Score, army strength, `state.history`, the neural features | Computed from the **real** state: a concealed unit counts (`StatsService.of`, `TurnService.withRoundStats`, the charts and the network read the real state and need no change). The counts and cards of a *foreign* player shown in the UI do not: `Stats3D._standing` (`stats_3d.dart:612-620`), `ForeignCard3D.objectsAt` (`foreign_card_3d.dart:51`) and `Diplomacy3D.fightersOf` (`diplomacy_3d.dart:222`) read the filtered state (PR 2.2). The aggregates leak the existence of strength, not positions; that is accepted as the simplest consistent rule. |
| A concealed unit stands in sight of a rival | `EraRules.visibleRivals` skips units concealed from the viewer's side (6.2.2 rule 8), so a submarine in a neighbour's sight neither lets that neighbour research faster through the catch-up nor lets it compare eras with the submarine's owner; the owner's buildings in sight still count. With fog of war off every rival is visible, as today. |
| A covert unit and a tile with a building of the land owner | The tile stays closed to the covert unit (6.2.3 rule 1): it may pass beside a city but cannot enter a tile with a building of the land owner at peace; at war the normal rules apply. |
| A stealth unit sent by an ordinary order (travel order, auto-harvest, an AI module that plans without the flag) | It is an ordinary move: closed land stays closed and the unit stops at the border. Only `MoveUnit(covert: true)` crosses (6.2.3 rule 1, D-23 of this document; the border rule it keeps is ConceptBorder D-23). |
| A stealth unit that stands on closed land is sent by an ordinary order | An ordinary move from closed land would find every neighbouring tile closed (`path_finder.dart:1252-1253`). So every sender sets `covert: true` for a move of a covert-capable unit that stands on closed land (the UI without a prompt, the app's travel services, `CovertModule`), and the other AI modules skip such a unit (6.2.3 rule 9): an intruder can always walk out over the open land between the buildings. |
| A mine or an area effect hits a concealed unit | The unit takes the damage and is exposed (6.2.2 rules 6, 8 and 11). |
| A `splash` attack has units of an ally, of a player at peace or its own units, or units aboard a boat, within the radius | They are not hit (6.2.1 rule 10); units of a player at war are, concealed ones included, and they are exposed. Buildings are never hit by `splash`. |
| A gas unit attacks | Booked as one incident `chemicalAttack` per actor, victim and round, with deep diplomacy only; without it gas is only a weapon (6.2.8 rule 4). The opinion of every player not allied with the actor falls by 10 (proposal). Gas against armour does x0.3. |
| Special forces attack an enemy building | An ordinary building attack (`buildingDamage` 3, `captures` false): war only, `_ramBuilding` or `_attackDefensive`, it exposes the unit (6.2.2 rule 9). At peace the attack is refused as every attack is. |
| A covert unit's owner declares war while the unit is inside | The border is open; the unit may attack; no incident for the stay. |
| Peace treaty signed while a covert unit stands in the other's land | The land is closed from then on and the unit is an intruder: `CovertRules.settle` expels it at round end if the land owner's side detects it (an incident with deep diplomacy); undetected it stays undetected. `TerritoryExpulsion.settle` after the command skips stealth units. |
| A right of passage runs out while a stealth unit stands on that land | The one case where a stealth unit that came in legally is moved out like an ordinary ship: `endOfRound` hands the pairs whose passage ran out in this round to `TerritoryExpulsion.settle`, which does not skip a stealth unit on such land, and the unit counts in the overstay offence (`borderViolation`, 6.2.3 rule 3). A passage ended early by `EndDeal` or a war is in no set: the unit is an intruder from then on and its owner can walk it out. |
| Ally of the land owner detects the intruder | Detection is shared by the side (6.2.2 rule 4); the land owner receives the incident. |
| A squadron of covert units is found at once | One incident per actor/victim pair and cooldown (6.2.3 rule 3), every detected unit is expelled. |
| Fuel of a stealth aircraft runs out above foreign land | The existing fuel rule applies; the aircraft is lost like today. |
| An aircraft ends its round near a carrier | It is in fuel range if its fuel minus the distance to the carrier is not negative **and it holds a seat** (`AirRules.fuelSlack`, `AirRules.carrierSeats`, 6.2.9); it is not healed there (only at distance 0 from an airfield) and cannot be trained there. |
| A sixth aircraft ends its round in range of a carrier with 5 seats (no mastery) | It gets no seat, so for the rules it is **out of fuel range**: at round end it takes the existing out-of-fuel damage (half of its maximum health, `AirRules.endOfRound`) unless an airfield or another carrier with a free seat is in its reach. No other rule applies; the unit card shows "Hangar 5/5" and the aircraft the out-of-range warning. |
| Two carriers, or an aircraft in range of both an airfield and a carrier | Two carriers share the load: aircraft in the order of their ids, each at the **nearest** carrier in its fuel range that still has a free seat (ties: the lower carrier id). An aircraft within fuel range of an own land airfield takes **no seat** (airfields have no cap). |
| The navy mastery level of the owner changes | The seats follow at once (`hangar + level ~/ 2`, derived, never stored): level 2 gives 6 seats, level 10 gives 10, level 30 gives 20. Mastery is kept when a library is lost, so seats never shrink; a level bought in the middle of a round frees a seat for the aircraft that had none. |
| Which aircraft use seats | Every unit with `isAir` and `fuel > 0` that is not in range of an airfield: fighters, bombers, helicopters, the AWACS, drones and the transport plane alike. A missile (fuel 0) takes none. A hypothetical place (`fuelSlack(..., at)` in `TerritoryExpulsion._where` and the autopilot) counts a seat only if one would be free for that unit there. |
| A carrier sinks or sails away with aircraft in its range | Its seats vanish at once (derived): the aircraft that have no airfield and no other free seat in reach are out of fuel range and take the existing out-of-fuel damage at round end (half of their health); nothing else happens (6.2.9 rule 6). `TerritoryExpulsion` moves a stranded aircraft to a tile in reach of any own base where a seat is free, a carrier included. |
| A transport plane loads or unloads an ordinary soldier away from an own airfield | Refused with `ActionError.noRunway` ("Needs an airfield"); the panel disables the buttons first (6.2.9 rule 8). On an own airfield tile it loads and unloads as today (capacity 4; the unloading goes to a free walkable tile within the passenger's `dropRange` 1, and a closed border still refuses it, `borderClosed`). An allied or foreign airfield is not a runway. |
| A paratrooper and a transport plane | The paratrooper boards only at an own airfield and jumps from anywhere within its `dropRange` 4 (a jump is not a landing), so the AI's airlift (`air_module.dart:404-440`) is unchanged. A plane that carries passengers may fly on and unload them only at an airfield (or by the jump). |
| A transport helicopter loads and unloads | Anywhere, over a field next to a city of its owner included: any free walkable tile within the passenger's `dropRange` (1). It carries 2 and refuses a third with `boatFull`; its fuel is 6, so it must end the round within 6 tiles of an airfield (or a seat). A closed border still blocks the unloading. |
| Marines land from a boat | `NavalRules.disembark` leaves them `actionsLeft - 1` (6.2.9 rule 10): they may move or attack on the round they land; a soldier lands with 0. A marine with 0 actions left stays at 0 and cannot attack. A closed border still refuses the landing (`borderClosed`): marines land on enemy land at war, never on closed land at peace, and are not a covert unit. They may not attack from the boat. |
| A stealth unit is carried by a transport | Not allowed: `capacity` 0 for stealth units, and `NavalRules.embark` and `MovementRules.boardableBoat` refuse a stealth unit (6.2.2 rule 12; Q-14). A partisan is not ferried across a closed sea. |
| A concealed unit stands on a tile a disembarking unit or a dam or barrier order wants | `NavalRules.disembark` (`naval_rules.dart:165`) and `EngineeringRules` (`engineering_rules.dart:80-82`) answer `occupied` for any unit on the tile. That is the information of a probe move and is **accepted** as a leak (a unit that could not move there anyway learns that something stands there). |
| A building is raised on the tile of a concealed foreign unit | Nothing refuses it (the build rules do not look at units). The unit now stands on a building tile of the land owner, which a covert unit may never do (6.2.3 rule 1): if the land owner's side detects it at round end it is expelled with the incident, otherwise it stays. |
| Saving and loading with exposed units or a hack | `exposedRound` and `hackedUntil` are round numbers in the save; `StealthRules` is a pure function of the state, so a loaded game gives the same concealed set. `researchVictory` is in the save only when false; a game that is loaded after `agi_2` was completed with the option on is over at once, because the ending is derived from `completed` (6.2.10 rule 5). |
| Hack on a player that is eliminated, or a team mate | Refused with `ActionError.hackTargetInvalid`; allies cannot be hacked. |
| A second hack on a victim within the cooldown | `ActionError.hackCooldown` (the cooldown is per target); a hack after the cooldown but within the duration refreshes `hackedUntil` and does not stack (6.2.5). |
| A hack on a university without research | No effect (no tick to skip). |
| Library lost (research forgotten) | `hackedUntil` stays, with its author `hackedBy` (D-70): `ResearchRules.advance` carries both through the rebuild of the research record (`research_rules.dart:502-505`). |
| Missile defence battery damaged or destroyed | A destroyed battery no longer counts for `interceptionFactor`; a damaged one counts in full (proposal: no tiers). |
| A missile standing in its silo | It cannot be attacked: fighters, tower fire and flak skip expendable units (6.2.6 rule 1). The counter is the silo. |
| A silo is destroyed or captured, or its city falls | The missiles standing on its tile are lost with it (Q-22): `StrikeRules.withoutMissilesAt(state, position)` is called by every path that removes or hands over a silo, `_ramBuilding`, `_attackDefensive`, `captureBuilding` (also the walk onto a hostile building), `CityFall.take`, the fire of a tower at a building and the owner's own demolition (6.2.6 rule 1). As a last line a missile fires only from a tile that holds a silo of its owner. |
| A missile strikes a tower, fortress, city, silo or battery that batteries cover | `CombatRules.damageToBuilding` applies `StrikeRules.interceptionFactor` as `CombatSystem.attackDamage` does for units: a tower with two batteries in range takes 0.42 (0.65 x 0.65) of a cruise missile's damage, in the preview and in the attack (6.2.6 rule 2). A nuclear warhead is not intercepted. |
| A ballistic missile and a flak tower | A flak tower counts as a battery against cruise missiles only (x0.85); it does not slow a V2 or a ballistic missile. The batteries of `missile_defence` (era VI) are the only answer to a V2. |
| A nuclear blast reaches units or buildings of the actor, an ally or a player at peace | The blast hits **every** player's units and buildings in the radius, the actor's own included: it is an area event, not an attack on one player, and the pariah incident is the deterrent (6.2.6 rules 3 and 4); a warning dialog says so. `splash` units (6.2.1 rule 10) spare their own, allied and peaceful units. The blast leaves no fallout (6.2.6 rule 5). |
| A missile submarine strikes | The strike is an ordinary attack (range 12, war only, a target its side sees) and **exposes it for two rounds** (`exposedRound`): in the round of the strike and the next, every player sees it and destroyers, ASW helicopters, patrol bombers, the nuclear submarine and mines may hunt it. It deals the stealth strike factor x1.25 only if it was un-exposed, so at most every second round. It writes no state beyond `exposedRound` (6.2.2 rule 14, 6.2.6 rule 8). |
| A missile submarine's strike is intercepted | `StrikeRules.interceptionFactor` reads its `missileClass` (cruise): every battery within `defenceRadius` of the target cuts the damage by x0.65 (at most four counted), for a unit and for a building target alike (`CombatRules.damageToBuilding`); a flak tower counts x0.85. The nuclear warhead is never fired by it. |
| A missile submarine in port | No special rule: it stands on a water tile next to its own harbour, heals like any ship in the heal zones of its cities and strikes from there. An enemy harbour finds a submerged unit of signature 4 only next to it (base 4 minus 4, at least 1, 6.3), so a quiet submarine moored two tiles from an enemy harbour is not seen by it. |
| An ICBM is trained, fired or its silo is lost | As any missile (6.2.6 rules 1 and 2): trained only at a silo, fired only from a tile that holds a silo of its owner, range 50 as a Manhattan distance, interception class ballistic (x0.85 per battery); a destroyed or captured silo takes the missiles standing on it. It never carries a warhead (decided by the owner, D-36 answer 4, Q-33). |
| Two players complete `agi_2` in the same round | Both are victors: `ResearchRules.advance` finishes several researches in one call and `victors` lists every player that has `agi_2` in `completed`; **all of them, and only they,** win (a shared win: `winnerIds` has all, `winnerId` is null); their allies do not. |
| The library is lost in the round `agi_2` would finish | `ResearchRules.advance` checks the library first and forgets every technology of a player without one (mastery stays), so there is no completion and no victory; the payment is gone and the player must rebuild the library and research again (6.2.10 rule 6). A university lost in that round drops the running stage the same way. |
| The victor is eliminated in the same round, or was already eliminated | `victors` lists only players still in the game, so an eliminated player's `agi_2` wins nothing; the conquest ending is evaluated first and `victoryKind` names it. |
| The research victory is switched off (free game) | `GameState.researchVictory` is false: `victors` is empty at once, `agi_2` can be researched and has no further effect, the race badge and the banner are hidden and the AI ignores the race. The save carries the key `researchVictory: false`; a default game carries nothing, so its checksum is unchanged. |
| The victor's allies | They **lose**: an alliance does not share the research victory (decided by the owner, D-36, Q-28); `winnerIds` is the victors only, the game-over dialog names the victor(s) and a human ally sees "Defeat". The conquest ending still lets the last alliance win together. A human ally may `LeaveAlliance` (after 15 rounds, as a traitor; **at once while the ally runs `agi_2`**, the lock exception of 6.2.10 rule 10), stop the ally's research (library or university) or race; the AI at `basic` and `advanced` neither proposes nor accepts an alliance with a player that holds `agi_1` or runs `agi_2`, ranks the allied leader as the top threat and at `advanced` leaves the alliance in the round after the ally starts `agi_2` and declares war within a turn (6.2.10 rule 10, 6.5). An alliance formed or left after the completion changes nothing: the game is over. |
| AGI is offered in a trade, stolen by a spy or found | Refused: `Technology.tradable` is false, so `TechTradeRules.problem` answers `notTradable` for a deal, for the AI's deal search and for the spy's theft, and `EventRules.pickFind` skips it (a find site would otherwise grant `agi_2` and end the game, 6.2.10 rule 7). The Cyber panel shows progress only. |
| A scenario and the research victory | Every scenario plays with the victory **on**: `Scenario.hiddenOptions` hides the option and the start copies `true` after `SetupPolicy.enforce`, so a `false` remembered from a free game cannot leak (hiding alone only keeps the remembered value, `setup_policy.dart:6-7`). AGI ends a scenario only if somebody researches all 39 other technologies of era VI and then both stages. |
| A test or a tool grants the whole tree | `--alltech` of `tool/tournament.dart`, `ai_sim.dart` and `fort_sim.dart` hand over `TechTree.standard.technologies` and must skip `ResearchRules.victoryTech`, otherwise every such game ends at the first round (6.2.10 rule 7). |
| `exoskeletons` and the library | The stride is derived from the completed technologies (6.2.11 rule 2): a player that loses its library forgets every technology and is at stride 1 again at once; units keep their `actionsLeft`, only the reach shrinks. Nothing was stored, so nothing is undone unit by unit. |
| A land unit on a boat or a transport, and a boat or an aircraft | An embarked unit does not walk, so the stride does not apply to it; after the landing (`disembark`, marines keep `actionsLeft - 1`) the next move uses it. Boats, aircraft, missiles, drones and the virtual tower always have stride 1 (`MovementRules.strideOf`). |
| An odd number of steps, or a walk in several commands | The cost is `ceil(steps / 2)` per command: 3 steps cost 2 actions, 1 step costs a whole action, and two commands of 1 tile pay 2 actions where one command of 2 tiles pays 1 (6.2.11 rule 8). The reach overlay shows tiles up to `2 x actionsLeft`. |
| A border lies within the doubled reach | `BorderCrossing.closesTheWay` and `ownersToCross` read the same `PathFinder.reachable`, so the prompt of the border rule appears for a target within the doubled reach, and a raid can cross a border in one round (K-26). The closed-land rules are unchanged (ConceptBorder D-23). |
| A land unit builds, harvests, engineers or founds a city after exoskeletons | The costs are unchanged: building (`spec.actionCost`), harvesting, engineering and the 2 actions of the settler's city founding come from the same pool but are not walking, so the stride does not touch them (6.2.11 rule 1). |
| The path finder after a research changes | A `_Context` survives the research change (`_sameWorld` does not compare it), so the reach key holds the stride; a reach computed at stride 1 is never returned at stride 2 (a test alternates the two with `PathFinder.memoize` on and off). |
| The light tank (9 actions) and a rival in era VI | The light tank walks 9 tiles (18 with the stride), range 2, and captures like every combat unit (`UnitSpec.captures` defaults to true and its row does not change it), so a rush on an undefended city is the risk (K-27); the counters are its defence 5 and health 90, the armour row of the counter table and a garrison; the first number to cut is the 9. The AI reads `maxActions` as the reach of an enemy, so it sees a threat of 10 tiles at once (18 with the stride). |
| A partisan, a spy or special forces beside an undefended library of a player at war with their owner | They cannot take it: no infiltrator captures (`captures` false, 6.2.2 rule 13), so the unit that crosses closed land unseen at peace cannot wipe a rival's research on the turn war is declared; special forces can still damage the library as an ordinary building attack (6.2.2 rule 9). |
| Era VI, or any new unit, in a scenario | The scenario engine bans no technology, unit or building (ConceptScenarioEngine D-03), and this concept unlocks or locks nothing per scenario (D-24): every unit and technology exists in every game, so a scenario in era IV can research era VI and a scenario in era I can research legions or elephants. Preset start sets derive from technology counts and move at merge (6.2.4 rule 6; K-19). Units that do not fit a scenario stay. |
| Concealed units and `gameOver`/score | A concealed unit counts for its owner's score as every unit; elimination is evaluated on the real state. |
| An upgrade of a unit on board a boat | Refused with `ActionError.embarked` (the unit is an actor of the guard in `executeCommand`, and `UnitUpgradeRules.check` says the same); the card shows "On board". |
| A boat with passengers is upgraded (the galley to the warship, capacity 3 to 0) | Refused with `cargoAboard` ("Unload first") while it carries more passengers than the successor holds; an empty galley upgrades. An upgrade never loses or moves a passenger; the other boat link (warship to galleon) is 0 to 0. |
| A unit that moved, built, harvested or fought this round | `actionsSpent` ("Needs all its actions"): the rule wants `actionsLeft == maxActions` (a unit with 0 actions shows "No actions left" as for every action). The upgrade itself leaves **0 actions: the upgraded unit cannot move or attack this round**; from the next round it has the successor's `maxActions` (the rider's 4 become the dragoon's 3, the armoured car's 5 the light tank's 9). |
| An upgrade away from a base; an aircraft out of fuel range or on a carrier seat | `noUpgradeBase`: the unit must stand within 2 tiles of an own barracks, harbour or airfield (the fortress for the musketeer) that trains the successor. An aircraft out of fuel range or on a carrier seat is not within 2 tiles of an airfield and cannot upgrade, and a carrier trains nothing. The successor's fuel is never smaller (8, 12, 14 and 10, 14, 18), and the seats are derived from the position and the unit id, which the upgrade keeps. |
| The library is lost (everything researched is forgotten, 6.2.10 rule 6) | `notResearched` for every upgrade at once; the units keep their type, and a type that a list hid shows again when the successor's technology is gone (the hide rule asks `canTrain`). Nothing was stored, so nothing is undone. |
| The owner has a later technology of the chain but not the direct one | Only the direct successor counts: a player with `stealth_technology` and no `jet_engines` cannot upgrade a propeller fighter and still trains it (6.2.12 rule 8). |
| A unit becomes a stealth unit (jet fighter to stealth fighter, jet bomber to stealth bomber) | It is concealed from the next perception on: the unit list is a new list, so the fast path of 11.4 (1) scans it like any new list; `exposedRound` is copied; the upgrade happens at an own base, so no covert rule is involved, and a stealth unit still cannot be carried (6.2.2 rule 12). |
| A wounded unit | The share of health is kept (a rider at 25 of 50 becomes a dragoon at 45 of 90), a unit at 1 point stays at least at 1, and an upgrade never heals. The arena's bonus of the old unit is not kept (it is a training bonus); the technologies and the mastery of the successor's line set the new maximum, so the maximum can fall (a legionary with 100 becomes a musketeer with 90) and the points with it, never the share. |
| Experience and rank | Kept: `xp` and `guardRound` are copied, a veteran stays a veteran, an elite an elite; no promotion is recorded, and the once-a-round guard experience is not given twice. |
| Upkeep | The successor's upkeep applies from the next round end (derived); starvation works as always. |
| A hidden training entry | The list hides the older type only in the trainers that can train the successor; the command `TrainUnit` for a hidden type is still accepted (REST, replays, tests), so a recording from before stage 16 replays. |
| Fog of war | The upgrade is an actor command: `FogRules.afterCommand` remembers what the unit sees now (the light tank sees 3, the armoured car 2). |
| Several units at one base | No limit: every upgrade is its own command with its own price, and a base is not used up. |
| A type with no successor (a civilian, the commander, a missile, a specialist, a unit of no chain) | `wrongUnitType`; the card has no upgrade tile. |

### 6.7 Comparison matrix

| | Today | With this concept |
|---|---|---|
| Damage factor | the domain only (`strongAgainst[domain]`) | `min(2.5, domain x role)` from one table (stage 1) |
| Unit types | 31 | 82 (51 new): 20 of the modern arsenal (counters, stealth, drones, missiles, the spy), 18 for the scenarios (the 15 units of the historic ladder, the V-2, the drone swarm and the main battle tank) and 13 from the owner's later decisions (light tank, jet bomber, heavy bomber, missile submarine, ICBM, and the eight units of the reference list) |
| Technologies and eras | 59 in 5 eras | 122 in 6 eras (14, 16, 12, 18, 21 and 41 technologies): 22 new in eras I to V, the complete era VI of 41 (with AGI I and II) |
| Hidden information | none except sea mines; fog is distance only | concealed units, detectors, exposure, with fog on or off (besides the hidden sea mines of today) |
| Border at peace | closed to every unit, `DeclareWar` first | the same, except a stealth unit moved with `covert: true`: it crosses unseen and costs an incident (deep diplomacy) and an expulsion when found |
| Interaction with enemy research | catch-up and trade | a timed hack (about 30 % slower for 10 rounds, cooldown per target, at most 30 %: the formula's maximum) with cryptography as counter, a Cyber panel that also shows the hacked player's research progress, and the theft of one technology by a spy (stage 9) |
| Last era | ends with the radar; no content after it | era VI, complete at stage 15 (stages 3 to 14 add it in parts, 6.3): computers, drones and swarms, stealth, missiles and missile defence, nuclear weapons, cyber, a space programme, the main battle tank, and AGI as its capstone |
| Victory | conquest only: the last player, the last alliance, or no human left | the same, plus the **research victory** (6.2.10): the player(s) who finish AGI II win (several finishers of one round all win; an ally does not win with them, D-36); on by default, off only in the free game; derived in `isGameOver`, nothing stored; the only new victory condition |
| Historic ladder | no unit between the soldier and the tank; no ship before era III; no gas, airship, jet, helicopter transport or carrier | legionary, war elephant, catapult, galley, partisan, motorised infantry, armoured car, howitzer, gas artillery, airship, light tank, heavy tank, mechanised infantry, self-propelled gun, tank destroyer, rocket launcher, marines, jet fighter, strike fighter, jet bomber, heavy bomber, ASW and transport helicopter, carrier, V-2 (6.10) |
| Aircraft and carriers | propeller aircraft only; airfields have no cap; the transport plane lands troops anywhere | three generations by fuel (propeller, jet, stealth: fighter 8, 12, 14; bomber 10, 14, 18); the carrier has a hangar of 5 seats that grows with the navy mastery (6.2.9); the plane needs a runway and the helicopter lands anywhere with 2 |
| Land movement | a step costs one action for every land unit, and building and harvesting take from the same pool | with `exoskeletons` (era VI) every land unit pays one action per two steps and so walks twice as far; work costs are unchanged (6.2.11, D-34); the light tank has 9 actions (D-35) |
| Strikes | direct fire and tower fire | expendable missiles (V-2, cruise, ballistic, ICBM of range 50), the missile submarine's own strike of range 12, missile defence as a damage factor, a nuclear blast with a world reaction |
| Scenarios | no unit is banned or unlocked per scenario (ConceptScenarioEngine D-03); the roster is what the game has | the same: one roster in every game, enlarged by units that the historic scenarios were missing (6.10, D-24) |
| Old units | a unit stays the type it was trained as; a newer type replaces it only by training a new unit, and the old type stays in every list | eight upgrade chains (`UnitSpec.successor`): an upgrade at an own base for half of the price difference keeps the id, the experience and the share of health; the training list hides replaced types; the AI upgrades at `advanced` (6.2.12, D-37) |
| Computer players | pick units without regard for counters | `CounterPicker`, one skill dial (`ArsenalSkill`), covert, cyber and strike modules, gas, espionage and carriers at `advanced`, a reserve for AGI and the hunt for the leader's libraries (`basic` and `advanced`); the network is unchanged |

**Backlog matrix** (all content in one table, **decided**: every row is either "committed (stage N)" and belongs to the one approval of section 16,
or "not built (reason)" and stays out of this concept; there is no optional or later row). **Value** is for play depth and fun, **Effort** is rough
implementation size of the *item* including its AI minimum (S small, M medium, L large, XL very large; the size of a *stage* in section 16 is the
sum of its items), **Risk** is balance and technical risk, **Zone** is the parallel-work classification (section 3, Parallel work): F free,
C needs coordination, "small C" a one-line coordinated change. The ratings are estimates (proposal).

| # | Item | Value | Effort | Risk | Zone | Decision |
|---|---|---|---|---|---|---|
| 1 | Guardrails (`ArsenalSkill`, neural freeze), role + counter table, preview | High | M | Low | F | committed (stages 0, 1) |
| 2 | Land counters (pikeman, MG team, AT gun, tank destroyer, mobile flak) | High | M | Low | F | committed (stage 1) |
| 3 | Attack helicopter | Medium | M | Low | F | committed (stage 1) |
| 4 | `CounterPicker` for the AI | High | M | Medium (tournaments) | F | committed (stage 1) |
| 5 | Stealth framework + covert crossing | High | L | Medium (perception consistency) | F, small C (`game_screen.dart` one line) | committed (stage 2) |
| 6 | Submarine, destroyer, sonar | High | L | Medium | F | committed (stage 2) |
| 7 | Era VI row + its first ten technologies (economy and science), UI | High | L | Medium | F, small C (`models.dart` export; `era_presets.dart` announced) | committed (stage 3) |
| 8 | Cryptography, hack, data centre, cyber espionage (the target's research progress in the Cyber panel) | High | L | Medium (balance) | F, small C (`_buildFromJson`) | committed (stage 4) |
| 9 | Stealth aircraft, special forces with sabotage (`buildingDamage` 3), nuclear submarine, `awacs`, mobile radar, detectors | High | L | Medium | F | committed (stage 5) |
| 10 | Drones, autonomous vessels, drone swarms, laser defence | High | M | Medium | F, small C (`_buildFromJson`) | committed (stage 6) |
| 11 | V-2, missiles, silo, missile defence | High | L | Medium (balance, AI) | F, small C (`_buildFromJson`) | committed (stage 7) |
| 12 | Nuclear weapons, Manhattan Project, ICBM, missile submarine (D-32) | Medium | L | High (balance, tone; K-24) | F, small C (`_buildFromJson`) | committed (stage 8) |
| 13 | Espionage: spy, steal a technology, counter-intelligence | High | L | Medium | F | committed (stage 9) |
| 14 | Ladder I: legionary, war elephant, catapult, galley, partisan | High | M | Low | F | committed (stage 10) |
| 15 | Ladder II: motorised infantry, armoured car, howitzer, gas artillery (6.2.8), airship | High | L | Medium (gas: balance, tone) | F | committed (stage 11) |
| 16 | Ladder III: heavy tank, rocket launcher, light tank, mechanised infantry, self-propelled gun, marines, carrier with its hangar (stage 12); jet fighter, jet bomber, heavy bomber, strike fighter, ASW and transport helicopter, the runway of the plane (stage 13; 6.2.9) | High | L | Medium (carrier seats in `AirRules`, navy mastery text) | F, small C (mastery files, K-23) | committed (stages 12 and 13) |
| 17 | Modernisation: main battle tank, SAM launcher, exoskeletons (healing and the walking stride, D-34) and the other era VI military technologies | Medium | M | Medium (tempo, K-26; the path finder cache key) | F, small C (`path_finder.dart`) | committed (stage 14) |
| 18 | Space programme wonder (`spaceCentre`) | Medium | M | Medium | F, small C (`_buildFromJson`) | committed (stage 14) |
| 19 | Rogue-AI event (a new `EventKind` row) | Medium | S | Low | F (events) | committed (stage 14) |
| 20 | Electromagnetic pulse and further hack kinds (`blackout`, `market`, `takeover`) | Medium | M | High (`takeover`) | F | not built (one hack kind is enough, ADR-005) |
| 21 | Propaganda (opinion command) | Medium | M | High (balance) | F | not built (a balance risk with no counter) |
| 22 | Embargo and sanctions (deal kind) | Medium | M | Medium | F (diplomacy) | not built (needs a trade system) |
| 23 | Pandemic event and vaccine | Medium | M | Medium | F (events) | not built (needs a health model) |
| 24 | Orbital strike and space victory | Medium | XL | High | C | not built: the **research victory (row 39, D-29) is the only new victory condition** of this concept, and it is a default rule of the free game that every scenario shares (ConceptScenarioEngine D-03); a second one would need a victory concept |
| 25 | Sea-launched and submarine-launched missiles | High | XL | Medium | F | **committed for the missile submarine only** (stage 8, D-32, ADR-012): its own strike of range 12, no cargo, no launch command; A-28 is superseded only for it. Not built: missile units on ships, a launch from a surface ship or a carrier (missile units never move or board, 6.2.6) |
| 26 | Privateers and blockade | Medium | L | Medium | F | not built (needs a trade and sea-lane model) |
| 27 | Railways and logistics | Medium | L | High | C | not built (a new tile and building network: a map concept first) |
| 28 | Oil as a fifth resource, climate and disasters | Medium | XL | High (cross-cutting) | C | not built (A-08; climate touches `TileType`) |
| 29 | Mercenary companies (PMC) | Low | M | Medium | F | not built (the existing `mercenary` unit stays) |
| 30 | Doctrine forks (exclusive technologies) | Medium | M | Medium | F | not built (`Technology.excludes` changes the tree semantics and the era unlock count rule) |
| 31 | Future technologies (repeatable research) | Medium | S | Low | F | not built (a research sink only on measured idle research; none is measured) |
| 32 | Eureka boosts | Low | S | Low | F | not built (a small reward, no need) |
| 33 | Fallout zones | Medium | M | Medium | C (`GameState`) | not built (decided: the blast is instant, no fallout; Q-04) |
| 34 | Mechanised infantry with land transport | Low | L | Medium | C | not built (the motorised infantry covers the verb; land transport is a new rule) |
| 35 | Tank destroyer and self-propelled gun | Low | M | Low | F | **committed** (stages 1 and 12, D-33): reversed by the owner's reference list; the anti-tank gun and the howitzer are slow, and the counter table had no mobile anti-armour unit |
| 36 | Crossbowman | Low | S | Low | F | not built (the role triangle pikemen, cavalry, ranged is complete) |
| 37 | Grenadier and hussar | Low | S | Low | F | not built (the musketeer, rider and dragoon cover the verbs) |
| 38 | Battleship as a new unit | Low | S | Low | F | not built (the `galleon` is the capital ship and is **displayed as "Battleship"**, decided by the owner, D-35) |
| 39 | AGI and the research victory (D-29, ADR-011) | High | L | High (balance K-21, `isGameOver` hot path, setup files of the scenario session K-22) | C | committed (stage 15) |
| 40 | Carrier hangar with mastery growth (D-30) | Medium | S | Low | F, small C (mastery text, K-23) | committed (stage 12) |
| 41 | Transport plane runway, helicopter as the lander (D-31) | Medium | S | Low | F | committed (stage 13) |
| 42 | Marines and the landing rule (D-33) | Medium | S | Low | F | committed (stage 12) |
| 43 | Jet bomber, heavy bomber, strike fighter, ASW helicopter, SAM launcher, mobile radar (D-32, D-33) | Medium | M | Low | F | committed (stages 5, 13, 14) |
| 44 | Unit upgrade path: `UnitSpec.successor`, `UpgradeUnit`, hidden training lists, `UnitUpgradeModule` (D-37) | Medium | M | Medium (price balance, UI clutter, AI churn: K-28) | F (stage 16 touches neither the notifier nor the game screen) | committed (stage 16) |

**What was not copied from the owner's reference list** (the list of a game that the owner values for its balanced units and counters; the owner asked to be inspired and to take more in where it makes sense). Every entry of the list was mapped to the catalog: what exists or is planned is
marked there, and eleven entries are **new units** (they are 11 of the 13 units of the owner's later decisions; the light tank and the jet bomber, which the owner asked for with the ladders, are the other two; D-32: heavy bomber, missile submarine, ICBM; D-33: tank destroyer, self-propelled gun, mobile radar, ASW helicopter, SAM launcher, strike fighter, marines and the mechanised infantry, which merges the armoured fighting vehicle and the mechanised infantry of the list; see 6.3). The rest is
**not built, final, each with its reason**:

| Entry of the list | Why it is not a new type |
|---|---|
| Corvette (a fast, cheap coastal ship) | no new verb: the `warship` (era III) and, in era VI, the `seaDrone` are the cheap fast ship |
| Frigate (fleet air defence) | the `flakCruiser` is the fleet air-defence ship; its display name is unchanged |
| Naval AWACS (carrier-based) | any aircraft bases on a carrier through the hangar seats (D-30), so the `awacs` already flies from one |
| Naval air-superiority fighter, naval strike fighter, stealth strike fighter | a naval variant would be the same unit, because every aircraft bases on a carrier; the `stealthBomber` is the stealth ground attacker, and a second one would repeat its verb |
| Theatre defence system (long-range missile and air defence) | it exists as **buildings**: the missile defence battery (stage 7) and the laser defence (stage 6) (6.2.6), not as a unit |
| Amphibious combat vehicle | it needs a land unit that crosses water (`PathFinder`, `MovementRules`, the stealth rules and the AI would all change); the landing verb is covered by the marines and by boats (6.2.9) |
| Helicopter gunship (anti-infantry) | the attack helicopter is the armour hunter; anti-infantry from the air is the strike fighter, the bombers and the counter table |
| National guard (a cheap defender without an army base) | the game has no army-base rule; the `soldierTroop` and the `partisan` are the cheap defenders |

The cruiser of the list (coastal bombardment) maps to the existing `galleon`, which is the heavy gun ship (displayed as "Battleship", decided by the owner, D-35); the game's own `cruiser` is the transport cruiser. The first part of the list that the owner posted had no
land units, helicopters or fighters; the later messages completed it, so the whole list has been seen (the earlier request to ask the owner for the missing head is closed).

### 6.8 Future scope (named, not forgotten)

**There is no further list.** Every idea that this concept first kept as a "wild" option is decided (D-26, which supersedes D-15 and resolves
Q-04; Q-06 is resolved by D-25). Six ideas of the catalogue are **committed**, each with a concrete design and a stage, and belong to the one approval of
section 16; the seventh committed item of D-26, the missile submarine, comes from the owner's reference list (D-32) and is row 25 of 6.7. Every other idea is **not built**, each with its reason. A reason is always a mechanism that the game does not have (a trade
system, a health model, a second victory condition, a map concept): each of these would need a concept of its own and is not part of this one.
The numbers are those of the original catalogue of twenty ideas; "In 6.7" names the row of the backlog matrix.

**Committed ideas**

| # | Idea | Stage | In 6.7 |
|---|---|---|---|
| 1 | Special forces and sabotage | 5 | 9 |
| 2 | Spies and technology theft, with idea 20 (cyber espionage) folded into the Cyber panel | 9 (panel line: 4) | 13 (8) |
| 3 | Drone swarms | 6 | 10 |
| 6 | Space programme (a wonder) | 14 | 18 |
| 7 | Rogue AI (an event) | 14 | 19 |
| 12 | Exoskeletons: healing and walking twice as far | 14 | 17 |

The designs (all numbers are proposals):

1. **Sabotage by special forces (stage 5).** `specialForces` has `buildingDamage` 3 and `captures` false (6.3). Sabotage is then an **ordinary
   attack on a building**: `CombatRules.damageToBuilding` (`combat_rules.dart:413`) multiplies the attack of every unit with `buildingDamage > 0`
   by that factor, so a special forces unit hits a tower, a silo or a data centre three times as hard as its attack says. There is **no new
   command and no new state**: the old design ("disable a building for 2 rounds") would have needed a field on `Building`. It is war only like
   every attack on a building; the unit gets next to the target with `MoveUnit(covert: true)` (6.2.3), stays concealed until its attack exposes it
   (6.2.2 rule 9) and is found by detection otherwise (a city centre finds it within 2 tiles, 6.3). The price is the unit and the declared war,
   which keeps sabotage from being a free lever. One AI consequence (6.5): `TrainingModule` files a unit with `buildingDamage > 0` under siege
   (`training_module.dart:277`), so the stage 5 test checks that special forces are chosen by `CovertModule` and never fill the siege slot of
   the army.
2. **Spies and technology theft (stage 9; the information line in stage 4).** The `spy` (cheap, unarmed, stealth infiltrator of signature 2,
   trained at the city centre, unlocked by `espionage`) steals one technology with a new stateless command
   `StealTechnology(playerId, spyId, techId)`. It is valid when (a) the spy is the actor's and `canAct`, (b) it stands on land of the target
   within 3 tiles of a target city centre (reaching it at peace needs the covert crossing of 6.2.3), (c) the target is not an ally of the actor
   and (d) `TechTradeRules.problem(state, actor, target, DealTerms(techGet: techId))` returns null (`tech_trade_rules.dart:76`: the target
   knows the technology, the actor lacks it, the era limit of the catch-up rule, the library and the trade window).
   Theft separately checks prerequisites (D-88). Reusing that function means that **theft can never give more than a trade could**. The effect is `TechTradeRules.apply` (`:162`), which also
   records a `TechTransfer`, so the trade window throttles repeated theft without any new state; the spy is used up. Counters: a city centre
   finds an infiltrator of signature 2 within 2 tiles (4 with `counter_intelligence`, 6.3), so a spy that ends its round inside that range is
   found at round end, expelled and costs an incident (`espionage`, 6.2.3 rule 5); a theft that succeeds is reported to the victim **only** if
   the victim has `counter_intelligence` (the new `IncidentKind.espionage`, weight -6 (proposal), the same kind that books a caught spy, 6.2.3 rule 5, and its case in `diplomacy_details.dart:175-186`,
   6.9). This replaces the old design "a spy stands N rounds in a city", which needs a counter per spy. **Cyber espionage (idea 20) is not a
   building**: while a hack against a target runs, the Cyber panel shows the target's active research and its progress (6.4, stage 4).
3. **Drone swarms (stage 6).** `droneSwarm` is an ordinary air unit with `splash` 1 (6.2.1 rule 10, 6.2.7): one attack hits the target tile and the
   units next to it. It is cheap and fragile (9/1/40), flies on fuel from an airfield and is exposed like every aircraft: flak, mobile flak,
   fighters and the `laserDefence` building (6.2.6) answer it. No switch-off exists (EMP and `blackout` are not built).
6. **Space programme (stage 14).** `space_programme` (era VI, science, requires `computers` and `rocketry`) unlocks the wonder `spaceCentre`, a
   landmark (one per player; it uses one of the scarce landmark slots of a city of level 5 or more, 2 in the capital, like the great library or the
   arena, so building it is a real choice; 6.9 lists the rows). It reveals the map to its owner **only** in rounds where `state.turn % 20 == 0` (proposal), and
   does nothing else. The reveal is **stateless**: no field, no command, no countdown; it is one clause in the fog computation (`Vision.of(state, player, {reveal})` in
   `rules/fog_of_war.dart`: with `reveal` such a player sees every tile that round; the shared sight of the side does not include it), and the fog's own
   memory (`FogRules.endOfRound`) keeps the buildings that were seen. **The reveal is perception-only** (review pass 4, finding 15): `reveal` defaults to false, and only the callers that build what the player sees pass true
   (`Perception.of`, `PerceptionTracker`, `FogRules.endOfRound` and the three app readers `game_screen.dart:270`, `foreign_card_3d.dart:194`, `stats_3d.dart:614`); `EraRules.visibleRivals` (`era_rules.dart:214`) and the other rule readers call `Vision.of` without it, so
   a reveal round does not make every rival "seen" for the catch-up rule, the era comparison or the border tension. In a game without fog it changes nothing. The old idea of "+1 range for
   ranged units" is dropped (a range bonus for all ranged units would touch every counter value).
7. **Rogue AI (stage 14).** A free-game event in the existing event mechanism (`rules/event_rules.dart`), **not** a decision dialog: a new
   `EventKind.rogueAi` with a row in each of the three tables (`chanceOf` :197, `_weightOf` :208, `firstRoundOf` :220; proposal: chance 0.35,
   weight 1, first round 60) and one case in each of the four exhaustive switches (forecast value :567, `affected` :595, advice :741,
   `_start` :878); the candidate list (:291) is built from `EventKind.values` and needs nothing; the app adds its icon, colour, title and text in `flutter_app/lib/ui3d/hud/weather_report.dart` (the same six
   places as `fog`). `_start` creates an `ActiveEffect(kind: rogueAi, player, start, end: start + 2, value: 2)` **only** for a player who has
   `artificial_intelligence` and a data centre and **not** `firewalls` (the counter, a technology of stage 4); the check is made **at the event's start**, and the forecast's `affected` flag shows "may affect" for every player who has the first two conditions, because a player can still buy `firewalls` during the forecast rounds. The effect has one reader: `ResearchRules.turnsSaved` (`research_rules.dart:394`) subtracts `value` (never below 0) while
   the effect runs, so the 2 rounds that `computers` and `networks` save are lost for research and mastery started in those 3 rounds
   (`turnsFor` is read when a research starts, `research_rules.dart:461`; the floor of 2 rounds still holds). Example: a research of 10 base rounds takes 8 with `computers` and `networks` and 10 while the effect runs; the effect only takes the savings away, never lengthens a research beyond its base, and no research ever falls below the floor of 2 rounds. If no player qualifies the draw
   is void. It is a small, announced, counterable setback and needs no `ChooseEventOption`.
12. **Exoskeletons (stage 14).** `exoskeletons` (era VI, land, requires `robotics` and `modern_medicine`) sets `healFraction` to 0.4 and `landStride` to 2.
   `ResearchRules.healFraction` (`research_rules.dart:361`) already takes the best value per player (base 0.2, `medicine` 0.3), so the heal part is **data only** and heals every unit of its owner, not only land
   units (a documented simplification, 6.3). The **stride is a rule** (D-34, decided by the owner after the first design called the technology pure data): every land unit pays one action per two steps, derived from the research
   and applied at the path finder (6.2.11, ADR-013).

**Not built (final, with reasons).** None of these is a later part of this concept; each needs a mechanism or a decision outside it. Rows 34, 36, 37 and 38
of 6.7 (mechanised infantry with land transport, crossbowman, grenadier and hussar, battleship as a unit) are the same kind of decision for single units; row 35 (tank destroyer and
self-propelled gun) was reversed by the owner's reference list and is committed (D-33), and the units of that list that were not copied are in 6.7.

| # | Idea | Why it is not built | What would have to exist first |
|---|---|---|---|
| 4 | Electromagnetic pulse | One hack kind is enough (ADR-005); a switch-off of drones and radars would also undo the counter design of 6.2.7 rule 3 | a rule for disabled units |
| 5 | More hack kinds (`blackout`, `market`, `takeover`) | ADR-005; `takeover` needs a unit that changes side for some rounds and a per-unit `hackable` capability, which nothing in the game has | a side-switch rule for units |
| 8 | Propaganda and social media | An opinion command that has no counter is a balance risk for the diplomacy of the AI | an opinion model with costs and counters |
| 9 | Embargo and sanctions | Needs a trade system between players | a trade system |
| 10 | Pandemic and vaccine | Needs a health model (the plague event hits one player at a time) | a health model |
| 11 | Orbital strike and space victory | The **research victory (6.2.10, D-29) is the one new victory condition** of this concept, and every scenario plays with it as a default rule of the free game (ConceptScenarioEngine D-03); a second one, by a space or an orbital strike, would need a victory concept | a victory concept |
| 13 | Sea-launched missile units and launches from a surface ship or a carrier | Missile units never move or board and are launched from a silo (6.2.6); the carrier carries aircraft, not missiles (6.2.9). **The one exception is committed**: the missile submarine's own strike (D-32, ADR-012: no cargo, no launch command), which supersedes A-28 for that unit only | a launch-from-unit rule |
| 14 | Privateers and blockade | Needs a trade and sea-lane model | a trade and sea-lane model |
| 15 | Railways and logistics | A new tile and building network | a map concept (ConceptBorder, scenario territory) |
| 16 | Climate and disasters | Touches `TileType`: not free | a terrain concept |
| 17 | Oil | A-08: cross-cutting (income, upkeep, market, trade, UI, AI, scenario start) | a resource concept |
| 18 | Mercenary companies (PMC) | The existing `mercenary` unit stays | - |
| 19 | Doctrine forks | `Technology.excludes` is new tree semantics and would change the era unlock count rule (6.2.4) | a tree concept |
| - | Fallout | **Decided: there is no fallout**; the blast is instant (D-26, resolves Q-04) | - |

**General extensions of the research system:**

| Idea | Why | Decision |
|---|---|---|
| Counter technologies per era | Every offence gets an answer (principle 3) | committed, built into the stages (6.3) |
| Future technologies (repeatable, +1 percent stacking, rising cost) | A research sink for the late game, but only if measurements show idle research (the documented stall causes are the recruit cap, towers raised forever and a peace that never ends, 2.2; the research sink is a hypothesis) | not built (row 31 of 6.7): no idle research is measured |
| Technology forks (exclusive pairs) | Replayability, doctrine identity | not built (row 30) |
| Espionage, stealing and sabotaging technology | Makes research interactive | stealing: committed (stage 9, idea 2); sabotaging a technology is not built, the hack already slows research (6.2.5) |
| Wonders per era (one per player, `landmarkTypes`) | Goals, the great library as a model | committed for the space centre only (stage 14); a race (one per world) would need a new mechanism, not built (the research victory of 6.2.10 is a race too, but it needs no wonder: it reuses the library and the university) |
| Research tied to buildings of the branch (institutes) | Specialisation beyond the university | not built |
| Unit upgrade lines (musketeer to motorised infantry) | Value of old armies | committed (stage 16, D-37, 6.2.12): reversed by the owner's decision of 2026-12-21; the existing `UpgradeModule` upgrades buildings and stays as it is, units get the `UnitUpgradeModule` (row 44) |
| Eureka boosts (use a unit to speed its technology) | Rewards play, small | not built (row 32) |
| Event-driven discoveries (ruins give technologies today) | Already exists for ruins | not extended |

### 6.9 How to extend it later

Recipes (each is a few rows, no new rule). Every one of the 51 units and 6 buildings of this concept is added with them, so the lists name what an
editor misses most often (F6 of the Opus review of 2026-12-20): a missing row is usually a wrong or a free price, a crash at run time or a silent
mistake, not a compile error; the places where the compiler does help are marked "exhaustive".

**Add an armed unit** (for example the `legionary`):

1. `UnitType` (`models/units/unit.dart:8`): append the value **at the end** of the enum.
2. `UnitSpecs._byIndex` (`models/units/unit_spec.dart:100`): one `UnitSpec` row **at the same index**. The rows are looked up by `type.index` (`:95`), so
   a row in the wrong place silently gives the unit the numbers of another one (the comment `// UnitType.x` above every row is the only help
   today; a stage 0 test that pins the name of every row against a written list is proposed). Set `builtFromSpec: true`, the numbers, the role
   and the capability fields (`stealth`, `detects`, `expendable`, `splash`, `missileClass`, `hangar`, `runway`, `amphibious`); the default `hangar` 0 means no carrier, and `unit_roster_test` pins the three non-zero values that rules read (`carrier` hangar 5, `transportPlane` runway, `marines` amphibious), so a missing value is a test failure and not a silent zero.
3. `UnitFactory.createUnit` (`unit_factory.dart:24`, exhaustive): add `case UnitType.x: throw StateError('built from the unit table');`. The
   `builtFromSpec` branch at the top makes the unit through `SpecUnit.create`, so the case is never reached; it only keeps the switch
   exhaustive. `UnitFactory.isCombatUnit` (`:88`) is true for every `builtFromSpec` type.
4. The unlock: one technology lists the type in `unlocksUnits`. Without an unlocker `ResearchRules.canTrain` is **true** (everybody may train it);
   the stage 0 test of 6.3 finds a type that has neither an unlocker nor a documented reason.
5. The trainer and its price (the table of 6.3): `Barracks._unitTypeCosts` **and** the hard list `trainableUnits` (`barracks.dart:11`, `:158`),
   `Harbour._costs` (`:51`), `Airfield._costs` (`:51`), the silo class, `CityCenter.trainableUnits` **and** the `unitCosts` map in
   `CityCenter.create` (`city_center.dart:95`; `getTrainingCost` answers `unitCosts[type] ?? 0`, so a missing price is a free unit). Decide
   explicitly whether `Fortress.trainableUnits` (`fortress.dart:54`) lists it; the default is no.
6. Roles and lines: the role in the row; `MasteryRules.lineOf` (`mastery_rules.dart:202-212`) and `VeteranRules.groupOf` (`veteran_rules.dart:223-231`).
   Both end in a default (`null`), so a missing row is silent: the role, line and group tie test of 6.3 catches it.
7. The bonus maps: if a technology's `attackBonus`, `defenceBonus` or `healthBonus` (maps of `UnitType`) names the unit this type is modelled on,
   name the new type there as well, or the unit never gets the bonus (the test of 6.3 compares the maps).
8. The counter table decides how it fights; a new row only for a new role. The AI picks an armed land unit by `CounterPicker` with no code
   (6.5); an air or water unit joins the candidate list of its module.
9. The picture: nothing is required (the generic figure of `ui3d/render/models.dart`, K-18); a draft model and a `manifest.json` entry are optional (section 16, criterion 5).
10. A unit that replaces an older one: set `successor` on the **older** row (6.2.12). Both types need a cost row in the same kind of trainer, the new price must exceed the older one in at least one resource (a resource in which it is lower costs nothing, 6.2.12 rule 4), and `unit_chain_test` checks the shape (strength does not fall, the price is not empty).

**Add an unarmed unit** (`spy`, `awacs`, `mobileRadar`, `reconDrone`, `transportHelicopter`): the same, except: no `attack`, `builtFromSpec` stays false, and the case
in `createUnit` joins the unarmed group that builds a `CivilianBoat` (it already serves `scoutPlane` and `transportPlane`; the class name is misleading, it
builds from the table). `isCombatUnit` stays false, so the type is not counted as army (the AI view, `stats_service.dart:178`,
`diplomacy_rules.dart:494`, `territory_expulsion.dart:104` and the neural features read it), it has no role, line or group (the tie test exempts
unarmed types), and with no `CombatCapability` it cannot be exposed (11.2); detection is the only thing that finds it.

**Add a technology:** one `Technology` row. The technologies of eras I to V are **appended at the end** of `TechTree.standard`
(`models/research/technology.dart:133`, a `const` list): `EraPresets.techsFor` picks in tree order, so an insertion in the middle would change
which technologies a seeded scenario start gets (K-19); era VI sits in the new file `models/research/techs_digital_age.dart`. Every `requires` id
must exist (a test); `unlocksUnits` names the unit; a building is unlocked through `buildingRequiresTech`, not here; the AI's `ResearchModule.priority`
gets the id (K-20); the era thresholds are derived by `era_rules_test`, never typed.

**Add a building:**

1. `BuildingType` (append), and its `BuildingSpecs._specs` row (`building_spec.dart:21`; `_specs[type]!` **crashes at run time** for a missing row).
2. `Building.create` (`building.dart:444`, exhaustive) and `GameState._buildFromJson` (`game_state.dart:1452`, exhaustive; Q-17): one case each.
3. `TerritorySource.claimFor` (`rules/territory_source.dart`: `claimFor` at `:76`, its exhaustive switch at `:78-105`): what the building claims (`SourceTier.site` with radius 0 for the
   new buildings).
4. `baseBuildingCosts` (`building.dart:62`) and, for a building behind a technology, `buildingRequiresTech` (`:174`); `maxBuildingLevels` only
   for a building that levels up.
5. Who builds it: a row in `_buildSpecs` (`rules/build_rules.dart:58`: the builder, the action cost and `create`), and in the `Architect`'s lists of
   buildable types and action costs (`models/units/civilian/architect.dart:55-85`); where it may stand: `CityArea.cityOnly` or `outsideOnly`
   (`rules/city_area.dart:68`, `:84`), and a per-player cap in `BuildRules.maxPerPlayer`.
6. A building that trains units is a `UnitTrainer` class (`models/buildings/building_abilities.dart:5`): the silo (6.2.6) is the new one.
7. The app has **three** exhaustive switches over `BuildingType` that the compiler flags (verified; the other uses have a default):
   `ui3d/hud/building_info.dart:18` (the one-line role), `ui3d/hud/foreign_card_3d.dart:161` (the same for a foreign building) and
   `ui3d/render/models.dart:220` (the drawing, one `case` per type), plus an optional manifest entry (K-18, section 16 criterion 5).

**Add a wonder** (the `spaceCentre`): as a building, but the type belongs to `CityBuilding.cityLifeTypes` (`city_building.dart:29`; the build rule
for it is generated from that set, `build_rules.dart:143`, and `Building.create` and `_buildFromJson` return a `CityBuilding`), to `landmarkTypes`
(`building.dart:166`: one per player, `ActionError.alreadyBuilt`, and one of the scarce landmark slots of a city of level 5 or more, 2 in the
capital, `CityArea.landmarkSlotsFor`), to `CityArea.cityOnly`, and it needs a `maxBuildingLevels` row (1). The AI builds landmarks in the fixed
order of `ResearchModule._landmarks` (`research_module.dart:251`): the space centre is appended to it.

| To add | Do | Touch no |
|---|---|---|
| A role | A `CombatRole` value, rows in `CounterTable`, the no-dominator test re-run. | combat code |
| A successor link | `UnitSpec.successor` on the older row, a cost row for both types, the type in `unit_chain_test`. | `UnitUpgradeRules`, the codec, the AI module |
| A stealth medium | A `StealthMedium` value, base ranges in the detection table, a `Technology.detectionBonus` row. The blocker predicate of the path finder reads the medium through `StealthRules`, so no other path-finder change is needed. | `StealthRules`, expulsion, fog |
| A detector | A `detects` entry on a unit, or a row in the building detection table. | `StealthRules` |
| A hack effect | No second effect is planned (6.8, ADR-005). If one ever comes: an enum `HackKind` (default `research`, written by the codec only when not the default), a branch in `CyberRules`, a UI row. | `Hack` and its codec, the executor |
| An incident kind | `IncidentKind` (append), its weight in the diplomacy table, **the case in `flutter_app/lib/ui3d/hud/diplomacy_details.dart:175-186` (an exhaustive switch)**; the concept adds `chemicalAttack` (6.2.8) and `espionage` (6.8 idea 2). | rule code |
| An event kind | `EventKind` (append) and its row in the three tables and its case in the four exhaustive switches of `event_rules.dart`, and the six places of `weather_report.dart` (6.8 idea 7). | rule code |
| An era | One `EraInfo` row, a technologies file appended to `TechTree.standard`, the key technology of the previous era in `keyTechs`. | the neural features (frozen, 11.4) |
| A counter-intelligence rule | A technology with `detectionBonus` or `hackResistance`. | rules |
| A capstone technology (the AGI pair, 6.2.10) | A `Technology` row with `chapterCostShare` above 0 (the cost is derived from the other technologies of its era in `EraRules.costOf`; `baseCost` stays empty), a `requires` that is a literal list of the era (a test compares it with the derived set), `baseTurns` equal to the longest of the era, `tradable: false` if it must not be traded, stolen or found, an exemption in `tech_effects_test` if it has no stat effect, and **no** entry in `ResearchModule.priority`. | `EraRules._scaled` for the other technologies, the deal rules |
| A game option that every scenario shares (the research victory) | A `GameSetup` field with its default, one `SetupOption` value and copy function, one row in `GameOptionsPanel`, `StartOptions` and `SetupOptions` (the one funnel), the field on `GameState` written to JSON only when it differs from the default, and for a scenario both the hidden entry and the copy of the default after `SetupPolicy.enforce`. | the scenario files |

### 6.10 Scenario fit

The user's second scope change (2026-12-20) asked for units that make the planned scenarios plausible, **without** unlocking or locking single units
per scenario: a scenario starts in a time zone, and whatever is added exists in every game; units that do not fit a scenario stay. This section is
the proof that the roster of this concept does that: for every scenario of the user's list it names the units that make it plausible, what was
missing before, what fills the gap, and how far a seeded start is from each unit. All numbers of this section follow from the proposals of 6.3 and
are proposals themselves.

**The rule (D-24, ADR-010, D-28, C-13, R-17, R-18).**

1. **One roster in every game.** Every unit type, technology and building of this concept exists in every game. A scenario chooses its start era
   and its seeded research and nothing else about content (ConceptScenarioEngine D-81, `EraPresets`, `StartProfile`).
2. **No bans, no unlocks.** ConceptScenarioEngine D-03 ("no bans", victory and scoring as in the free game) and its statement that it "does not
   add units, buildings or technologies" (`ConceptScenarioEngine.md:298`) mean that a scenario cannot carry a unit. A gap in a scenario's roster
   is therefore filled in the central game, by this concept, or not at all.
3. **Units that do not fit stay.** A game that starts in 1861 still has a tank in the tree, and the AI of an era II start is handed the units of the
   eras I and II and nothing else (6.5). Plausibility comes from the start era, from the research a player has to do, and from the roster being
   complete; it is never enforced by a switch.
4. **No scenario file changes** in this concept. The scenario session is told the ids of the new units and technologies before the stages that add
   them merge (K-19, Appendix E); `EraPresets` is read, not edited.

**How a scenario meets the roster: the seeded start.** `EraPresets.techsFor(era)` (`scenario/presets/era_presets.dart:11`) returns every technology of the lower eras (the new ones included: `known` is every
technology of the tree with `t.era < era`), the key technology of the start era first, and then the technologies of the start era **in tree order, each with the prerequisites it needs; a technology whose
closure does not fit is skipped and the loop goes on** (`for t in inEra: add(t.id)`), until the room is full. The room is `ceil(0.6 x size) - 1` technologies of the start era, one short of the share that opens the next
era; an era I start knows nothing (`era <= 1` returns an empty set). The 22 technologies of eras I to V are **appended at the end of `TechTree.standard`** (6.9, K-19), so the technologies a start already picks keep their place,
with **one exception that the room creates**: the room of an era V start is 12 (`ceil(0.6 x 21) - 1`), but the old era V holds only 11 technologies, so the twelfth place goes to the first appended technology of era V whose closure fits,
**`anti_tank_weapons`** (stage 1). A start in era V therefore already knows it, and the anti-tank gun and the tank destroyer are trainable at once. For every other start the room is smaller than the old size of the era (room against old size: II 9 of 14, III 7 of 11,
IV 10 of 11), so no new technology of eras II to IV is seeded; the old size decides only when it is below the room (era V: room 12 above the old 11). The room itself uses the new size (`ceil(0.6 x 16) - 1 = 9` for era II). A new unit with a new technology is otherwise one or more research steps away at the seed; a new unit on an existing technology that the seed picks is available at once.
The table was **recomputed by reading, not run**, so it is **to be confirmed**: a script re-implements `techsFor` over the proposed tree of 122 technologies (today's 59 in file order, the 22 new ones in stage order, era VI in stage order); the `scenario_fit_test` of stage 13 (the last stage that adds a technology of eras I to V) and of stage 14 prints the same figures from the real tree, and a difference is fixed in the document before that stage merges. The figures are those of the default numeric order (section 16): in another order the appended technologies stand in another order of `TechTree.standard`, the seeded part of a start changes with it, and the test derives the figures from the real tree and never from this table.

| Start era | Technologies in the era | Known at the start | Seeded part of the start era (room) | New units (of the 51) trainable at once | One research step away | More |
|---|---|---|---|---|---|---|
| I | 14 | 0 | none (an era I start knows nothing) | none | none | `legionary` 2, `galley` 3 |
| II | 16 | 23 | 9 (room 9): `mercenaries`, `siege_engineering`, `watchtowers`, `ironworking` (key), `crop_rotation`, `deep_mining`, `standing_army`, `fortification`, `hydraulics` | 2: `legionary`, `galley` | `warElephant`, `catapult` | `pikeman` 2 |
| III | 12 | 37 | 7 (room 7): `forestry`, `trade`, `supply_lines`, `gunpowder`, `cavalry_tactics`, `artillery`, `engineering` (key) | 5: the two above, `pikeman`, `warElephant`, `catapult` | `partisan` | none |
| IV | 18 | 52 | 10 (room 10): `naval_mines`, `minesweeping`, `naval_supremacy`, `electricity` (key), `modern_logistics`, `combustion`, `rifled_weapons`, `sharpshooters`, `cavalry_doctrine`, `heavy_ordnance` | 7: those five (`legionary`, `galley`, `pikeman`, `warElephant`, `catapult`) and `partisan`, `howitzer` | `machineGunTeam`, `motorizedInfantry`, `armouredCar`, `gasArtillery`, `airship`, `spy` | `submarine` 2 |
| V | 21 | 72 | 12 (room 12): `modern_medicine`, `radar` (key), `air_defence_at_sea`, `flight`, `fighters`, `bombers`, `anti_air`, `air_transport`, `paratroopers`, `maritime_patrol`, `armoured_warfare` and **`anti_tank_weapons`** | 21: those seven (`legionary`, `galley`, `pikeman`, `warElephant`, `catapult`, `partisan`, `howitzer`) and `machineGunTeam`, `mobileFlak`, `submarine`, `spy`, `motorizedInfantry`, `armouredCar`, `gasArtillery`, `airship`, `antiTankGun`, `tankDestroyer`, `mobileRadar`, `lightTank`, `mechanizedInfantry`, `selfPropelledGun` | 13: `attackHelicopter`, `transportHelicopter`, `aswHelicopter` (all `rotorcraft`), `jetFighter`, `jetBomber`, `strikeFighter` (all `jet_engines`), `heavyBomber`, `heavyTank`, `rocketLauncher`, `destroyer`, `carrier`, `marines`, `v2Rocket` | none |
| VI | 41 | 105 | 24 (room 24): `computers`, `networks`, `artificial_intelligence`, `automation`, `precision_agriculture`, `smart_grid`, `smart_logistics`, `additive_manufacturing`, `vertical_farming`, `robotics`, `cryptography`, `cyber_warfare`, `firewalls`, `stealth_technology`, `special_forces`, `nuclear_propulsion`, `aesa_radar`, `sonar_networks`, `counter_intelligence`, `drone_warfare`, `autonomous_vessels`, `drone_swarms`, `laser_defence`, `rocketry` | 45: everything of the 51 except the six at the right | `ballisticMissile` (`hypersonics`), `nuclearWarhead` (`nuclear_weapons`, and the Manhattan Project), `missileSubmarine`, `mainBattleTank`, `samLauncher` | `icbm` 3 |

"Research steps" counts the technologies that are not known and are needed (the unit's technology and its missing prerequisites). The two rows that depend on a file order are era V (its twelfth place is the first appended technology of
that era) and era VI (the order of the era VI technologies in the file, which is the order of the stages that add them, K-19): they may change when that order changes, and the test prints the real figures. A start in the era *below* the
era of a unit's technology also has to open the next era first (`ResearchRules.eraUnlocked`, `research_rules.dart:238`: 60 percent of the era plus its key technology, thresholds 9, 10, 8, 11 and 13 (proposal) to open eras II to VI): the seed
stops one technology short of that share, so the gate costs **one more technology of the start era**, and the step counts of the scenario table below include it. AGI is never seeded (its closure is the whole of era VI, 6.2.10 rule 1).

**The scenarios and their rosters.** The scenario concept's variation matrix lists Europe 2020, medieval Europe, the American Civil War, the
Second World War on a world map, the First World War, Vietnam and Rome (Caesar). Napoleon, the Iraq war of 2003 and the modern world powers are on
the user's list and not (yet) in that matrix. **The start eras below are assumptions of this concept; the scenario session decides** (the matrix
says era I or II for Rome, II for medieval Europe, IV for the Civil War, IV for the First World War, IV or V per power for the Second, V for Vietnam; the First World War row of this concept reaches into era V for its aircraft). Europe 2020 is era I
with no start research in the matrix today; the user's "modern Europe conquest" needs an era VI preset. Units in **bold** are new in this concept; the
others exist today. "Test era" is the era of the row in `scenario_fit_test` (below): the highest era of the technologies the row needs. Step counts are **recomputed by reading, not run**, like the table above.

| Scenario (assumed start era) | Test era | The roster that exists in every game | Roles the row asserts | Steps from the seed |
|---|---|---|---|---|
| Europe 2020 (era I with no start research in the matrix today; the scenario session decides) | II | `soldierTroop`, `archer`, `rider`, `ram`, **`legionary`**, **`galley`**; the later roster by research through the eras | footman, ranged, cavalry, siege, warship | Era I start knows nothing: as the Rome row for era I, `legionary` 2 (`bronze_weapons`, `legions`), `galley` 3 (`tools`, `sawmilling`, `seafaring`), `rider` 1; every other unit is reached by research (the user's "modern Europe" is the era VI row below) |
| Rome and Hannibal (I to II) | II | `soldierTroop` (assault soldier), `archer`, `rider`, `knight` (the noble horseman, standing in for the equites), `ram`, **`legionary`**, **`warElephant`**, **`catapult`** (onager), **`galley`**, **`pikeman`** (the Hellenistic phalanx) | footman, ranged, cavalry, siege, pikeman, warship | Era II start: `legionary`, `galley` at once; `warElephant` 1 (`war_elephants`), `catapult` 1 (`siege_crews`), `pikeman` 2 (`drill`, `pike_formations`). Era I start: `legionary` 2 (`bronze_weapons`, `legions`), `galley` 3 (`tools`, `sawmilling`, `seafaring`), `rider` 1; elephants, catapults and pikemen need era II to be open first |
| Medieval Europe (II) | II | `knight`, `soldierTroop`, `archer`, `mercenary`, `rider`, `ram`, **`pikeman`**, **`catapult`** (trebuchet), **`galley`**, and the building `fortress` (`fortification`, seeded) | cavalry, footman, ranged, pikeman, siege, warship | `galley` at once; `catapult` 1; `pikeman` 2 |
| Napoleon's campaigns (III) | IV | `musketeer`, `dragoon`, `cannon`, `knight`, `rider`, `warship`, `galleon` (displayed "Battleship"), **`partisan`** (guerrilla: Spain 1808, the Tyrol) | ranged, cavalry, siege, warship, infiltrator | `musketeer`, `dragoon`, `cannon` at once; `partisan` 1 (`guerrilla_warfare`); `warship` 2 (`shipbuilding`, `navigation`: a fact of today's seed order, not of this concept) |
| American Civil War (IV) | IV | `musketeer` (with `rifled_weapons`), **`machineGunTeam`** (the Gatling gun), `cannon`, **`howitzer`**, `dragoon`, `cruiser` (the ironclad), `minelayer`, **`airship`** (the observation balloon) | ranged, machineGun, siege, cavalry, warship, bomber | `musketeer`, `cannon`, `howitzer`, `dragoon`, `minelayer` at once; `machineGunTeam` 1 (`machine_guns`), `airship` 1 (`airships`), `cruiser` 1 (`steel_hulls`) |
| First World War (IV to V) | V | `tank` (the first tracked vehicle), **`armouredCar`**, **`motorizedInfantry`**, **`machineGunTeam`**, **`howitzer`**, **`gasArtillery`**, **`airship`** (the Zeppelin), **`submarine`**, `scoutPlane`, `fighter` (displayed "Propeller Fighter"), `bomber` ("Propeller Bomber"; the first aircraft) | armour, footman, machineGun, siege, gas, bomber, submarine, fighter | Era IV start: `tank`, `howitzer` at once; `armouredCar`, `motorizedInfantry` (both `motorisation`), `machineGunTeam`, `gasArtillery`, `airship` 1 each; `submarine` 2 (`steel_hulls`, `submarines`); the aircraft need era V: one more era IV technology to open it, then `flight` (`scoutPlane`) or `flight` and `fighters` or `bombers`. An era V start has all of them at once (and the later war's arsenal with them) |
| Second World War, Axis on the world map (IV or V per power) | V | `tank` (medium), **`lightTank`** (Panzer II, Stuart), **`heavyTank`**, **`armouredCar`** (fast troops), **`motorizedInfantry`** (assault infantry), **`mechanizedInfantry`** (the tank escort), **`antiTankGun`**, **`tankDestroyer`**, **`rocketLauncher`**, **`selfPropelledGun`**, `cannon`, **`howitzer`**, `bomber` ("Propeller Bomber"), **`heavyBomber`**, `fighter` ("Propeller Fighter"), **`strikeFighter`**, **`jetFighter`**, **`jetBomber`**, **`v2Rocket`**, **`submarine`**, **`destroyer`**, **`carrier`**, **`marines`** (the Pacific), `paratrooper` | armour, footman, antiArmour, siege, bomber, fighter, missile, submarine, escort, warship | Era V start: `tank`, `lightTank`, `armouredCar`, `motorizedInfantry`, `mechanizedInfantry`, `antiTankGun`, `tankDestroyer`, `selfPropelledGun`, `howitzer`, `bomber`, `fighter`, `submarine`, `paratrooper` at once (`anti_tank_weapons` is the seeded twelfth technology); `heavyTank` (`heavy_armour`), `rocketLauncher` (`rocket_artillery`), `jetFighter`, `jetBomber` and `strikeFighter` (one step for the three, `jet_engines`), `heavyBomber` (`strategic_bombing`), `destroyer` (`sonar`), `carrier` (`naval_aviation`), `marines` (`amphibious_warfare`), `v2Rocket` (`liquid_rockets`, and a missile silo) 1 each. Era IV start (a weaker power): 1 to 4 steps for each new unit (`armouredCar`, `motorizedInfantry` 1; `lightTank`, `mechanizedInfantry`, `selfPropelledGun`, `rocketLauncher` 2; `submarine` 2; `heavyTank`, `antiTankGun`, `tankDestroyer`, `destroyer`, `carrier`, `marines` 3; the jets, `heavyBomber` and `v2Rocket` 4) |
| Vietnam (V) | V | **`attackHelicopter`**, **`transportHelicopter`** (air cavalry, lands troops anywhere), **`aswHelicopter`**, **`partisan`** (the Viet Cong), `bomber`, **`heavyBomber`** (the B-52 class), **`jetBomber`**, **`jetFighter`**, `paratrooper`, `minelayer`, `tank` | helicopter, escort, infiltrator, bomber, fighter, footman | `partisan`, `bomber`, `paratrooper`, `minelayer` at once; the three helicopters 1 (one technology, `rotorcraft`), `jetFighter` and `jetBomber` 1 (`jet_engines`), `heavyBomber` 1 (`strategic_bombing`) |
| Iraq war of 2003 (VI, early) | VI | **`mainBattleTank`**, `attackHelicopter`, **`combatDrone`**, **`reconDrone`**, **`stealthBomber`**, **`cruiseMissile`**, **`specialForces`**, **`awacs`**, **`samLauncher`**, **`mobileRadar`**, **`tankDestroyer`** | armour, helicopter, drone, bomber, missile, infiltrator, ranged, antiArmour | `attackHelicopter`, `combatDrone`, `reconDrone`, `stealthBomber`, `cruiseMissile` (`rocketry` is the last seeded technology), `specialForces`, `awacs`, `mobileRadar`, `tankDestroyer` at once; `mainBattleTank` 1, `samLauncher` 1 |
| Modern Europe, conquest (VI) | VI | `mainBattleTank`, `attackHelicopter`, `combatDrone`, `stealthFighter`, `specialForces`, `spy`, `awacs`, `cruiseMissile`, `samLauncher`, `mobileRadar`, `tank`, `howitzer`, `rocketLauncher` | armour, helicopter, drone, fighter, infiltrator, missile, siege, ranged | as the Iraq row |
| Modern world powers (VI) | VI | the whole of era VI: **`droneSwarm`**, `combatDrone`, `seaDrone`, `unmannedSubmarine`, `stealthFighter`, `stealthBomber`, `nuclearSubmarine`, **`missileSubmarine`**, `carrier`, `cruiseMissile`, `ballisticMissile`, **`icbm`**, `nuclearWarhead` (with the Manhattan Project), `mainBattleTank`, `samLauncher`, `awacs`, hacking, the space centre and the research victory | drone, submarine, missile, armour, fighter, bomber, warship, ranged | `cruiseMissile` at once; `ballisticMissile` 1 (`hypersonics`), `nuclearWarhead` 1 (`nuclear_weapons`), `missileSubmarine` 1 (`submarine_launched_missiles`), `mainBattleTank` 1, `samLauncher` 1; `icbm` 3 (`hypersonics`, `nuclear_weapons`, `intercontinental_missiles`); the rest at once |

**What was missing, and what fills it.** The gaps found by comparing the scenarios with the 31 unit types of today (6.3 has the numbers):

| Gap in the roster of today | Filled by | Stage |
|---|---|---|
| no heavy infantry, no war elephant in antiquity | `legionary` (role `footman`), `warElephant` (role `cavalry`, decided D-35) | 10 |
| no ranged siege before the cannon | `catapult` (existing `siege_crews` gains the unlock) | 10 |
| no ship before era III (`warship`) | `galley` with the harbour of `seafaring` (`shipbuilding` then requires `seafaring`, 6.3), which also ferries 3 units | 10 |
| no guerrilla fighter | `partisan` (role `infiltrator`, stealth signature 1) | 10 |
| nothing between the soldier and the tank on land | `motorizedInfantry`, `armouredCar`; then the `lightTank` (9 actions) and the `mechanizedInfantry` | 11, 12 |
| no artillery tiers, no moving artillery | `howitzer` (long range), `rocketLauncher` (area fire), `selfPropelledGun` (moves and fires) | 11, 12 |
| no machine gun, no anti-tank weapon, no mobile anti-armour unit, no escort ship, no submarine | `machineGunTeam`, `antiTankGun`, `tankDestroyer`, `destroyer`, `submarine` (earlier stages of this concept) | 1, 2 |
| no poison gas, no airship | `gasArtillery` with the new role `gas` (6.2.8), `airship` | 11 |
| no jet, no heavy or jet bomber, no ground attacker among the jets | `jetFighter`, `jetBomber`, `heavyBomber`, `strikeFighter` (the aircraft ladders, 6.1) | 13 |
| no helicopter transport, no submarine hunter from the air, no carrier, no landing infantry | `transportHelicopter` (D-31), `aswHelicopter`, `carrier` with its hangar (6.2.9, D-30), `marines` (D-33) | 12 and 13 |
| no early rocket | `v2Rocket` (the liquid-rocket technology and the silo line of 6.2.6) | 7 |
| no ground detector of stealth aircraft, no mobile anti-air missile | `mobileRadar`, `samLauncher` | 5, 14 |
| no sea-based second strike, no intercontinental missile | `missileSubmarine`, `icbm` (D-32) | 8 |
| no modern main battle tank | `mainBattleTank` | 14 |
| no capital ship | the existing `galleon` is displayed as "Battleship" (decided by the owner, D-35); a new battleship unit is not built (6.7 row 38) | 0 (a name) |
| no end to a long game by research | AGI I and II and the research victory (6.2.10, D-29) | 15 |

**What this concept does not solve** (known limits, each accepted or handed on):

1. **A seeded start does not reach the new units at once** (K-19). The technologies of eras II to V that the ladder adds are never seeded, except the twelfth place of an era V start (`anti_tank_weapons`, above), so a WW2 start needs one
   research step for most new units of the table (the three jets share one, the three helicopters share one) and a WW1 start needs one to three (the aircraft: one more era IV technology to open era V, then `flight` and `fighters` or `bombers`). That is a plausible "your army is not yet fully equipped" start and the test says it can be
   reached by research alone; it is not a start with the whole historic army in hand. Ways to change it belong to the scenario session and are **not decided here**: a list of extra technologies on `StartProfile` (today `Faction.profile`
   carries the era, the cities and `resourcesPerExtraCity` only), a different order in `EraPresets.techsFor`, or the steps as they are. **No answer is awaited:** the scenario session is told with the K-19 announcement before stage 1 merges, this concept and its test use the steps as they are, and a different preset of the scenario session changes the figures that the test prints, not the design.
2. **A unit of a later technology is available too early.** An era IV start (Civil War) already knows `combustion` and so can train a `tank`;
   D-24 accepts that ("units that do not fit stay").
3. **No jungle, no railways.** `TileType` has four kinds, so the Vietnam jungle is forest (matrix); railways are not built (6.7 row 27).
4. **One tank ladder, no primitive tank.** The `armouredCar` (a5) and the `lightTank` (a9) are the fast raiders, the `tank` is the first tracked vehicle (WW1 and WW2 medium), the `mechanizedInfantry` its escort, the `heavyTank` the slow
   heavy one and the `mainBattleTank` the modern one; the tank destroyer and the self-propelled gun exist (D-33, 6.7 row 35). There is no separate primitive WW1 tank, and no grenadier or hussar for the Napoleonic wars (6.7 row 37).
5. **Napoleon, Iraq and the modern world powers have no scenario file yet**; their start eras are assumptions until the scenario session plans
   them.
6. **The era V and era VI seeds depend on the file order** of the appended era V technologies and of the era VI technologies (the order of the stages), so the figures of those rows may change; the test prints the real ones.
7. **The light tank's 9 actions** cross a small map (about 14 x 8 tiles) in one round, and with `exoskeletons` 18 tiles: in a scenario that starts in era V it is a one-step unit (K-27, 6.6).

**The test (`scenario_fit_test`, section 17).** One table in the test file, a row per scenario of the table above: the name, the test era and the
unit types, and the combat roles the row lists. For each row the test asserts that (1) every unit type exists, (2) the technology that unlocks it
is of the row's era or lower and its closure under `requires` stays within that era, (3) a player who knows `EraPresets.techsFor(era)` plus that
closure can train it (`ResearchRules.canTrain`), and (4) the set of combat roles of the row's units contains the roles the row lists. A failing
row prints the research steps per unit, which is how the figures of this section are regenerated. The test reads `EraPresets` and edits no
scenario (C-13). A row is added by the stage that merges the last unit it needs: stage 10 Rome and Hannibal, medieval Europe and Napoleon; stage 11
the American Civil War and the First World War; stage 13 the Second World War (its land and sea units arrive in stage 12, its aircraft in stage 13) and Vietnam; stage 14 the Iraq war of 2003, modern Europe
and the modern world powers (the missile submarine and the ICBM of the powers row arrive in stage 8). **The test era of a row is the highest era of its technologies (not the earliest)** (the First World War row is era V because the first aircraft
are era V technologies; the Rome row is era II because the war elephant and the catapult are era II technologies). The earlier start eras that
the table names appear only in the steps column, where the era gate adds one research step.

**Scenarios are data.** This concept edits no scenario file, no scenario test and no `EraPresets` code. What the scenario session receives is
the list of new unit and technology ids per stage (K-19) and the figures above; whether to give a scenario extra seeded research, another start
era or none is its decision (ConceptScenarioEngine D-81). **Every scenario plays with the research victory on**: the option is hidden for a scenario and the start takes `true` (6.2.10 rule 9; ConceptScenarioEngine D-03, victory
as in the free game), so a scenario ends by research only if somebody researches the whole of era VI and then both AGI stages; a conquest ending stays the normal end, and AGI ends a scenario only if somebody reaches it.

## 7. Visuals: mockups and screenshots

No screenshots exist (nothing is built). Two text sketches show what the user interface additions would carry; real mockups
are an exit item of stages 1 and 2.

| # | Image | What it shows | Based on |
|---|---|---|---|
| 1 | text sketch below | the unit panel with role, counters and stealth lines | mockup (text) |
| 2 | text sketch below | the covert-move hint | mockup (text) |

The numbers of the sketches are copied from the `submarine` row of 6.3 and the detection table of 6.2.2; the widget test of stage 2 compares the displayed lines with those rows.

```
Unit panel (stage 1, stealth lines stage 2)             Covert move hint (stage 2)
+------------------------------------------------+    +-----------------------------------------------+
| Submarine            [role: Submarine]         |    | Moving into the waters of Aurora (at peace)   |
| Attack 18  Defence 4  Health 90  Range 2       |    | Covert unit: no declaration of war needed.    |
| Stealth: submerged, signature 2                |    | Detected by a destroyer within 4 tiles of the |
| Detected by: destroyer within 4 (6 with sonar) |    | route (Aurora has 1 destroyer there).         |
| Strong against: Warship (x1.6)                 |    | If detected: -8 opinion, you are expelled.    |
| Weak against: Destroyer (x0.7 vs it)           |    |            [ Cancel ]  [ Go covert ]          |
+------------------------------------------------+    +-----------------------------------------------+
```

## 8. Where the content of this document lives

| Looking for | Section |
|---|---|
| Which areas may be edited in parallel to the other session | 3 (Parallel work) |
| What was decided, when and why | 9 |
| What was considered and rejected | 10 |
| Why the software is built this way | 11 (ADRs) |
| Pictures of structure and flow | 12 |
| What is unclear | 15 |
| What reviewers found and what was done | 18 |
| What changed in this document and when | 19 |
| What a mechanic does exactly (the numbered rules) | 6.2 (6.2.9 carriers, transports and landings; 6.2.10 AGI and the research victory; 6.2.11 exoskeletons: land units walk twice as far; 6.2.12 the unit upgrade path) |
| Which scenario gets which units, and which gaps the roster had | 6.10 (Scenario fit) |
| Stages, dependencies and exit criteria | 16 (graph in 12.7) |
| Tests and measurements | 17 |
| Which files change | 21, Appendix A |

## 9. Design decisions

All rows are **Proposed** except those the user stated (**Decided**: D-04, D-13, D-17, D-24, D-29, D-30, D-31, D-34, D-35, D-36, D-37; D-38 to D-41 are the editor's refinements and Proposed: D-38 of D-37, D-39 to D-41 after the review of 2026-12-21; **D-42 to D-51, D-60 and D-70 to D-72 are the rows of the autonomous execution** (section 16, rule 3): D-43 to D-46 are **Decided (autonomous execution, Opus-reviewed)** since the review of stage 3 on 2026-12-21, D-42, D-47 to D-51, D-60 and D-70 to D-72 are Proposed; D-70 comes from the review of stage 4, D-71 and D-72 from the review of stage 1). Nothing here has been confirmed by an implementation yet. The numbers that the owner named in a Decided row (for example the 5 hangar seats of D-30 or the 15/5/90 light tank of D-35) are the owner's: a change goes through a new row that supersedes the old one, as D-38 refines D-37 without touching it.
**Draft-revision rule (a recorded deviation).** `docs/concept/README.md` (Rules) and the template (section 9) say that a decision is never rewritten and that a new row supersedes an old one.
While this concept is a Draft it deviates from that in one way, and the deviation is not yet confirmed by the owner (section 18 lists it as a confirmation for the owner's next look; the pre-approval of section 16 does not wait for it):
a **Proposed** row may be corrected in place when a review round finds it wrong, and each correction is logged in section 19; a **Decided** row is never changed;
a design that replaces an earlier one is still a new row with the old row marked Superseded (D-23 of this document over D-19, D-18 over D-03, D-22 over D-09, D-25 over D-16, D-26 over D-15).
If the owner does not agree, the in-place corrections are turned into superseding rows at that look. **From the acceptance of this concept (status Accepted, 2026-12-21) on, the template rule applies without exception:
a decision is never edited, a new row supersedes it.**

| ID | Date | Decision | Rationale | Status |
|---|---|---|---|---|
| D-01 | 2026-12-20 | Counters are expressed by a **role per unit** and one **table** of attacker role x defender role factors (`CombatRole`, `CounterTable`). | One place to balance, read by combat, preview and AI; a new unit needs one `role` entry; avoids per-unit lists that drift. | Proposed |
| D-02 | 2026-12-20 | The existing domain factors (`strongAgainst`) **stay**; the damage factor is `min(2.5, domainFactor * roleFactor)`. | Stage 0 changes no fight (an empty table); the table adds on top of the domain factor; the cap prevents runaway stacking. | Proposed |
| D-03 | 2026-12-20 | **Concealment is a detection layer independent of fog of war.** It applies with fog on and off; the filter lives in `Perception`, `PerceptionTracker` and `AiView`. | With fog off the AI is documented as omniscient; stealth would be void. | Superseded by D-18 |
| D-04 | 2026-12-20 | **Stealth units (submarines, stealth aircraft, special forces) may enter the territory of a player they are at peace with without causing a war**, because they are not seen. | The user's request (2026-12-20); also the exception ConceptBorder 6.8 reserved. | **Decided** |
| D-05 | 2026-12-20 | Mechanism of D-04: a concealed unit ignores closed land; **detection at the end of the round** by the land owner's side records one incident (`covertIntrusion`, -8) per actor/victim and 3 rounds and expels the intruder; a war is never declared by the rules. `MoveUnit` and ConceptBorder D-23 (the crossing rule) stay as they are. | Reuses `TerritoryExpulsion`; gives the victim a reason to react and the intruder a risk; keeps ConceptBorder D-23 intact. | Superseded by D-19 |
| D-06 | 2026-12-20 | Detection = `detector range + tech bonus - signature` (at least 1 tile; adjacent always), shared by the side. Detectors are units and a building table; bonuses come from technologies. | Two small numbers per unit and one per technology; balanceable; the AI and UI can estimate it. | Proposed |
| D-07 | 2026-12-20 | **Era VI "Digital Age"** is one `EraRules` row plus a new technologies file; its content is fixed by D-25 (one complete tree of 41 technologies, no batches). Each technology is added in the stage that gives it content; all era and technology counts are derived from the tables. | `EraRules` was prepared for it; tests and UI counts are made table-driven in stage 3; the neural features are **frozen** to the legacy meaning (59 technologies, five eras) in stage 0 (11.4). | Proposed |
| D-08 | 2026-12-20 | Hacking is a **command** (`Hack`) that raises a per-mille **drag** on the target's research; the drag decays, is capped at 500, and skips ticks by a stateless integer pattern. Attribution (and an incident) needs the victim's `cryptography`. | Satisfies "always a malus on the enemy's research" without randomness (N-01); no lock-out; has a counter. | Superseded by D-21 |
| D-09 | 2026-12-20 | Missiles are `expendable` units that use the existing `Attack`; interception is a **per-round capacity of a missile defence building**. | No new projectile system; saturation attacks possible; the pattern exists (tower fire). | Superseded by D-22 |
| D-10 | 2026-12-20 | Nuclear weapons are delivered by the **blast** with a unique wonder (once per player) and a world incident. There is **no fallout** (D-26): the blast is instant and the weapon is punished by the incident, the pariah cost and the counters. | Fallout needs per-tile state, a conflict zone (C-08); the weapon is playable and punished without it. | Proposed |
| D-11 | 2026-12-20 | The AI uses a **capability layer** (roles, stealth, detects), one `CounterPicker`, an `AiView` concealment filter and two small modules (`CovertModule`, `CyberModule`) in the existing turn pipeline; difficulty acts through a new `AiProfile.counters` level (`CounterLevel`: off, partial, full). | No new kind of AI; no change to knobs or network (C-04). | Superseded by D-20 |
| D-12 | 2026-12-20 | Development flags are a static `ArsenalFlags` (default off until the stage is released), **not** `GameSetup` fields. A flag is released by flipping its default and deleted one stage later (ADR-007). | `GameSetup` is a conflict zone; a flag is a dev tool, not a player option. | Superseded by D-17 |
| D-13 | 2026-12-20 | Training or adapting the Adaptive AI or the neural network is **out of scope** of this work. Its input features are frozen to today's meaning (stage 0). | User instruction 2026-12-20. | **Decided** |
| D-14 | 2026-12-20 | Every mechanic ships with its **AI minimum** in the same stage; every stage merges on `main` after the stages it depends on and no others (the table of section 16). `ArsenalSkill`, `AiProfile.arsenal` and the `AiLevels` column are part of stage 0 (D-27), so that stages 4, 7 and 8 compile without stage 1. | Lesson of `docs/air-plan.md`; reviewability; a stage that needs another stage's code is not mergeable alone (Opus pass 3, finding 2). | Proposed |
| D-15 | 2026-12-20 | The wild ideas of 6.8 are **catalogued, not committed**; each gets its own Go. | Keeps the plan honest; the user asked for ideas and a plan. | Superseded by D-26 |
| D-16 | 2026-12-20 | Era VI has 24 technologies after stage 9 (15, then 9), a size above the other eras on purpose (it is the last era). Q-06 asks whether to cap it. | The user wants a rich last era. | Superseded by D-25 |
| D-17 | 2026-12-20 | **No feature flags, no on/off switches, no `implemented: false` gating of new content and no compatibility with old saves** (there are none). New units, buildings and technologies are live in the central game when their pull request merges. Stage 0 is a pure refactoring that the determinism check must leave identical; content pull requests change the game on purpose and say so. | User instruction 2026-12-20: every switch only complicates the code, nothing is to be over-engineered. | **Decided** |
| D-18 | 2026-12-20 | **One concealment filter, in the perception**: `Perception.of` and `PerceptionTracker.of` return a state without the units concealed from the viewer, with fog on and off (the same state when nothing is concealed). There is no `AiView` filter. Rules that act on the real state (target choice, tower fire, path finder, movement) call `StealthRules.isConcealed`. The REST `/state` stays the real, omniscient state (Q-19). | The AI's session state already is the perception, so UI and every agent share one choke point and the 66 direct unit reads in the agents need no change. | Proposed |
| D-19 | 2026-12-20 | **Covert crossing is a static capability of the unit type**: for a unit with `spec.stealth != null` closed land is closed only on tiles with a building of the land owner, whatever the detection state; detection decides only the round-end consequences (`covertIntrusion` incident with a per-pair cooldown, expulsion) and a path check for units that pass through. | Keeps hidden information out of path decisions and caches (no leak through a refusal); one more cache dimension (`covert`), as ConceptBorder reserved. | Superseded by D-23 |
| D-20 | 2026-12-20 | The AI uses a **capability layer**, one `CounterPicker` and three small modules (`CovertModule`, `CyberModule`, `StrikeModule`); difficulty acts through **one** new dial `AiProfile.arsenal` (`ArsenalSkill`: none, basic, advanced), a difficulty gradient like `TacticsLevel`, not a feature switch. | No new kind of AI; no change to knobs or network (C-04); one line per level instead of several dials. | Proposed |
| D-21 | 2026-12-20 | The hack is **timed**: `Hack` stores one value, `PlayerResearch.hackedUntil`; while active the research drag is derived (300 per mille times one minus the victim's resistance, so at most 300) and skips ticks by an integer pattern; the cooldown is per **target**. No stacking, no decay, no round-end hook. Attribution (and an incident) needs the victim's `cryptography`. | "Always a malus" without randomness (N-01) and without a `nextTurn` hook (a conflict zone); no lock-out; has counters. | Proposed |
| D-22 | 2026-12-20 | **Missile defence is a stateless damage factor**: each battery covering the target multiplies the damage of a missile of the class it answers (`cruise` x0.65, `ballistic` x0.85, per battery, at most four counted; the `laserDefence` building answers both classes with x0.80 and x0.90, 6.2.6 rule 6) through `StrikeRules.interceptionFactor`. The factor applies to a missile's damage against **units and against buildings** alike (`CombatSystem.attackDamage` and `CombatRules.damageToBuilding`, so the preview and the attack agree). Missile units launch from silos only (a missile submarine strikes with its own attack, D-32); the silo is a `UnitTrainer` class, the silo limit is derived from `state.units` and checked in `rules/build_rules.dart` (`siloPerCity`) and `TrainingRules.trainUnit`; a silo that is captured or destroyed takes the missiles on its tile with it (`StrikeRules.withoutMissilesAt`). The Manhattan Project is **once per player** through `landmarkTypes`. | No building state and no refill hook; nuclear parity for every nation; one-per-world would be a new mechanism (Q-18). A factor only in the unit damage would leave a missile against a tower or a fortress unreduced (Opus pass 3, finding 3). | Proposed |
| D-23 | 2026-12-20 | **Covert use is a flag of the move command** (replaces D-19). The unit type says *whether* a unit can go covert (`spec.stealth != null`); `MoveUnit(playerId, unitId, target, {covert = false})` says *that it does*. Only a covert move of such a unit treats closed land as closed on the tiles with a building of the land owners; every other move, including every existing caller, planning call and travel order, treats closed land as today. **Detection never decides which land is closed; it decides only which units block a path (the path finder's blocker predicate leaves out the units concealed from the mover's side, the target tile answers free and a bump happens on the last free tile) and the round-end consequences** (incident with a per-pair cooldown, expulsion, the check of a passed path). The path finder keys on the effective flag. | A capability that applied to every move would let every AI level and every automatic travel order cross at peace (47 path-finder calls in the rule-based AI, travel orders in the app) and create incidents nobody asked for; with the flag only a caller that asks can. The land that is closed is a function of the owner and the flag, so a refusal tells the mover nothing; the blocker predicate is the one place where hidden units matter, and it must not let the answer "occupied" reveal a unit the mover cannot see (Opus pass 3, finding 1). | Proposed |
| D-24 | 2026-12-20 | **Scenario-neutral content.** Every unit type and technology exists in every game. A scenario only chooses its start era and seeded research (ConceptScenarioEngine D-81, `EraPresets`); no unit or technology is unlocked or locked per scenario, and units that do not fit a scenario simply stay. | User decision of 2026-12-20: scenarios start in a time zone; missing units that make them plausible are added to the central game (6.10, D-28). A per-scenario roster would need a new gate that `TechTree.standard`'s `static const` use cannot carry (A-19, A-24). | **Decided** |
| D-25 | 2026-12-20 | **Era VI is one complete tree of 41 technologies** in all six branches (the 37 of the first design, `submarine_launched_missiles`, `intercontinental_missiles` and the two AGI technologies of D-29), with no batches and no "later" list. Era sizes after everything: I 14, II 16, III 12, IV 18, V 21, VI 41; thresholds that open eras II to VI: 9, 10, 8, 11, 13. Technologies are still merged stage by stage (section 3), but the design and the counts are final. Supersedes the batch wording of D-07 and D-16; resolves Q-06. | User instruction of 2026-12-20: no "batch that comes later", as much as possible now, the topic final at the end. The era sizes are derived from the tables, so the counts follow the content; the owner's later decisions (D-29, D-32) add four technologies to the one tree and none to a second one. | Proposed |
| D-26 | 2026-12-20 | **The wild ideas are decided** (supersedes D-15; resolves Q-04): a committed set of seven (sabotage by `specialForces`, espionage and the spy, drone swarms, the space centre, the rogue-AI event, exoskeletons and, since D-32, the missile submarine) and a final "not built" list with a reason each (6.8). **There is no fallout**: the blast is instant. Missile *units* never move, never board and are never launched from a ship; a submarine strikes with its own attack (D-32). Two earlier "not built" items are reversed by the owner's reference list: submarine-launched missiles for the submarine only (D-32) and the tank destroyer and the self-propelled gun (D-33). | The user wants the topic final; a list that stays open invites the same discussion again. The rejected items each need a mechanism of their own (a trade system, a health model, a new victory condition other than the research victory, a map concept) that belongs in a separate concept. | Proposed |
| D-27 | 2026-12-20 | `ArsenalSkill`, `AiProfile.arsenal` and the `AiLevels` column move into **stage 0**: every level gets its value and nothing reads it yet (a pure refactoring, identical in the determinism check). Amends D-14. | Stages 4, 7 and 8 (hack, strikes) read the dial but did not depend on stage 1, where it was introduced: they would not compile on `main` alone (Opus pass 3, finding 2). | Proposed |
| D-28 | 2026-12-20 | **The historic ladder and the aircraft ladders**: the unit types and the 22 technologies of eras I to V that give every scenario of 6.10 a plausible roster (stages 10 to 13, plus the liquid-rocket line in stage 7): the 18 units of the first ladder (legionary to main battle tank) and, from the owner's later messages, the light tank and the jet bomber, with one fuel ladder for fighters and bombers (propeller, jet, stealth: fighters 8, 12, 14 and bombers 10, 14, 18, proposal; the heavy bomber, fuel 12, stands outside the ladder and outside the upgrade chain). With D-32 and D-33 the roster is **82 unit types** (31 + 51). The only new combat role is `gas`; the war elephant is a `cavalry` unit and the partisan an `infiltrator` stealth unit (D-35). | The eras I to V of the table have gaps for the scenarios the user named (no heavy infantry or elephants in antiquity, no siege before cannons, no motorised land unit before the tank, no gas, airship, jet, helicopter transport, carrier or early rocket; 6.10), and the owner asked for a fast light tank, a propeller aircraft before the jet and bombers that grow from propeller to jet to stealth. Reusing roles keeps the counter table small (19 roles). | Proposed |
| D-29 | 2026-12-20 | **AGI and the research victory.** The end of the research path is two technologies, `agi_1` and `agi_2`, both in era VI (no seventh era, A-31), that together cost three times the whole chapter: one share plus two shares of the cost of the other era VI technologies (D-36). Completing `agi_2` ends the game and the player(s) who completed it win; their allies do not and several finishers of one round all win (D-36). The victory is derived in `GameState.isGameOver` (ADR-011, no stored winner, A-32), the race is public, the library and the university remain the way to stop it, and neither technology can be traded, stolen or found. The research victory is a **game option** (`GameSetup.researchVictory`, default on): switchable only in the free game, always on in every scenario. | User words 2026-12-20: at the very end of the research path, once the last chapter is researched completely, the AGI costs three times the whole chapter, ideally in two stages, and the last stage is the research victory; it is on by default and can be switched off only in the free game. An option like fog of war is not a feature flag (D-17, C-14), and scenarios keep the free game's victory rules (ConceptScenarioEngine D-03). | **Decided** (owner) |
| D-30 | 2026-12-20 | **Carrier hangar.** A carrier supports `hangar` aircraft: **5 by default** (`UnitSpec.hangar`, replacing the earlier bool `carriesAircraft`) plus one seat per two levels of the navy mastery (`MasteryRules.hangarBonus`; the navy line, up to 20 seats at level 30: D-36 answer 3). Seats are derived, not stored: an aircraft with no own land airfield in its fuel range takes a seat at the nearest carrier in range that has one free, in unit-id order (`AirRules.carrierSeats`); an aircraft without a seat counts as out of fuel range, so the existing attrition applies. | User answer to Q-25 (2026-12-20): yes, 5 by default, and it should be possible to keep raising it, for example through the masteries. A seat count derived from positions needs no cargo, no command and no state (A-25). | **Decided** (owner) |
| D-31 | 2026-12-20 | **Transport helicopter versus transport plane.** The `transportHelicopter` carries 2, has fuel 6 and sets troops down anywhere (any free walkable tile within the passenger's `dropRange`). The `transportPlane` keeps capacity 4 and fuel 10 but needs a **runway** (`UnitSpec.runway`): it loads and unloads ordinary troops only on a tile with an own airfield (`ActionError.noRunway`); paratroopers keep jumping within their drop range. | User answer to Q-27 (2026-12-20): the helicopter has the shorter range and carries less but can land and set people down anywhere; the plane needs a runway or the like. Read in the code: today no rule asks for an airfield (`naval_rules.dart:118-175`), so the helicopter is the existing cargo machinery with smaller numbers and the plane gets a one-line restriction. | **Decided** (owner) |
| D-32 | 2026-12-20 | **Strategic missiles and the heavy bomber** (from the owner's reference list): `heavyBomber` (stage 13, technology `strategic_bombing`), `missileSubmarine` and `icbm` (stage 8, technologies `submarine_launched_missiles` and `intercontinental_missiles`). The missile submarine strikes with its **own attack** (`missileClass` cruise, range 12): no cargo, no launch command, no new state (ADR-012, A-33); the ICBM is a missile unit with range 50 from a silo, conventional only (D-36 answer 4). Missile *units* still never move or board. Supersedes A-28 for the submarine's own strike only. | The owner posted the air-support, ship, submarine and missile groups of a game the owner values for balanced units and counters and asked to be inspired where it makes sense. A hidden second strike gives the nuclear branch and the stealth core one more verb, and the exposure for two rounds after a strike, the interception factor and the hunters already describe its counterplay (K-24). | Proposed |
| D-33 | 2026-12-20 | **The units of the second part of the reference list:** `tankDestroyer` (stage 1), `mobileRadar` (5), `marines`, `mechanizedInfantry`, `selfPropelledGun` (12), `aswHelicopter`, `strikeFighter` (13) and `samLauncher` (14), with the one new technology `amphibious_warfare` (12); the others gain an unlock from an existing technology. The earlier "not built" rows for the tank destroyer and the self-propelled gun are superseded. Not taken: amphibious combat vehicle (A-34), helicopter gunship, national guard, corvette, frigate, naval AWACS, naval and stealth variants, theatre-defence unit (section 3). | The list names mobile anti-armour, self-propelled artillery, a mobile radar, a SAM vehicle, a submarine-hunting helicopter, a ground-attack jet and naval infantry; each is a verb the roster lacked (a mobile counter to armour, artillery that moves and fires, a detector of stealth aircraft, a long-range air-defence vehicle). Every unit uses an existing role, so the counter table stays at 19 roles (K-25). | Proposed |
| D-34 | 2026-12-20 | **Exoskeletons: every land unit walks at least twice as far.** With the technology `exoskeletons` (era VI, stage 14) a land unit pays one action per two steps (a **stride** of 2, `Technology.landStride`), so a unit with `a` actions walks `2a` tiles (an odd last step costs a whole action). It holds for every land unit of the owner, the settler and the farmer included, and for no boat, aircraft, missile or drone. The stride is derived from the owner's research and applied at the path-finding choke point (ADR-013); building, harvesting and engineering cost what they cost today (A-35, A-36). | User words 2026-12-20: the exoskeleton should also mean that the land units can all walk at least twice as far as before, from the settler and the farmer up to the soldiers. The owner decided the effect, the mechanism is a proposal: a stride does not double the work pool (`actionsLeft` is one pool for walking and for work) and needs no stored value to undo when the library is lost. | **Decided** (owner) |
| D-35 | 2026-12-20 | **Five answers of the owner.** (1) The `galleon` is displayed as "Battleship" (Q-23); (2) `fighter` and `bomber` are displayed as "Propeller Fighter" and "Propeller Bomber" (Q-31): display names only, the ids and the saves (by enum name) are unchanged, done in stage 0. (3) Every use of gas books -10 opinion with every player not allied with the actor and `protective_equipment` gives the infantry +10 % defence against gas (Q-24, 6.2.8). (4) The war elephant stays a `cavalry` unit: the pikeman (x1.6) and the machine-gun team (x1.4) counter it, there are 19 roles (Q-26). (5) The light tank keeps attack range 2 and gets **9 actions**, three times the driving range of the tank (Q-30): 15/5/90, range 2, vision 3, about tank x0.7 (K-27). | The owner's answers of 2026-12-20 to five of the questions put to the owner. 9 actions is the highest walking range of any land unit (armoured car 5, rider 4, dragoon 3, tank 3); the light tank stays weak when caught and its price rises to pay for the range. | **Decided** (owner) |
| D-36 | 2026-12-20 | **Five answers of the owner on the research victory and the strategic units.** (1) **Only the player who actually completed `agi_2` wins the research victory; an alliance does not share it** (Q-28); this differs from the conquest ending, where the last alliance wins together, and several players that complete `agi_2` in the same round all win. (2) The cost of the AGI is split into one share plus two shares (Q-29). (3) The hangar grows with the **navy line, one seat per two levels**, to 20 seats at level 30 (Q-32). (4) The ICBM is conventional only and the nuclear warhead keeps range 25 (Q-33). (5) The marines keep their actions after landing (Q-34). | The last answers of the owner on 2026-12-20; with D-30, D-31 and D-35 every question of this concept is resolved. Because an ally can win, an alliance no longer protects anyone from an ally's AGI: a human can leave the alliance, stop the ally's research (the library and the university are the kill switch) or race, and the AI (`basic` and `advanced`) ranks every player that runs `agi_2` as the top threat, an ally included, and at `advanced` leaves the alliance with it when the ally's `agi_2` has at most 8 rounds left (proposal, 6.2.10 rule 10). ConceptScenarioEngine D-03 is unaffected. | **Decided** (owner) |
| D-37 | 2026-12-21 | **Unit upgrade path (DECIDED by the owner, 2026-12-21).** Every older unit gets a successor (`UnitSpec.successor`, about 8 chains: legionary, musketeer, motorized infantry, mechanized infantry; catapult, cannon, howitzer, self-propelled gun; galley, warship, galleon; fighter, jet fighter, stealth fighter; bomber, heavy bomber, jet bomber, stealth bomber; tank, heavy tank, main battle tank; rider, dragoon, armoured car). A unit is upgraded in a city with the fitting building (`UpgradeUnit`), **for half of the price difference** between the two types; it keeps its rank and its share of health; the training list hides the replaced types once the successor is available. The types are NOT merged (D-24 stays). New **stage 16**, requirement R-30. (The list of chains is the owner's "about 8", quoted as given; D-38 corrects two links after the unit table and lists the eight chains as built.) | The owner asked whether units should rise with the eras; a path keeps investments and removes dead units without a spec that depends on the owner's research (a merged, evolving unit is A-37), and the owner cut the price to **half** of the difference. **Consequences:** (1) one new field, `UnitSpec.successor`, on 16 rows of the constant table (D-24); (2) one new rules class, `UnitUpgradeRules`, and one new command, `UpgradeUnit` (the third new command after `Hack` and `StealTechnology`), nothing new stored and no random draw (ADR-014); (3) the **price** is half of the difference of the two **list prices** of the trainers' tables (per resource, rounded up, never below 0, no discount), because a unit's per-resource price is not in `UnitSpec`; (4) **where:** at an own building that trains the successor within 2 tiles (the owner's "city" is read this way, because airfields stand outside cities); (5) the unit needs all its actions and uses them up for the round; it keeps its id, its experience and its share of health; (6) the training lists hide a type exactly where its direct successor can be trained and is researched, and `TrainUnit` is unchanged; (7) the AI upgrades at `advanced` only (`UnitUpgradeModule`), the lists of every level drop the hidden types; (8) the two corrections of the list after reading the unit table, and the two numbers of 6.3 they move, are D-38; (9) new ids R-30, A-37, K-28, ADR-014; stage 16 follows 10, 11, 12, 13 and 14; there are 17 stages (0 to 16), 122 technologies and 82 unit types. | **Decided** (owner) |

| D-38 | 2026-12-21 | **The eight chains of D-37 as built, with two corrections of the owner's list (the editor's design, Proposed).** After the unit table was read, the heavy bomber is stronger and dearer than the jet bomber and stands **outside** the bomber chain (its fuel 12 is not on the ladder 10, 14, 18 of D-28), and the armoured car is weaker than the dragoon and leaves the cavalry chain to head a chain of its own to the light tank. The chains are: legionary, musketeer, motorised infantry, mechanised infantry; catapult, cannon, howitzer, self-propelled gun; galley, warship, galleon (shown as "Battleship"); fighter, jet fighter, stealth fighter; bomber, jet bomber, stealth bomber; tank, heavy tank, main battle tank; rider, dragoon; armoured car, light tank: **eight chains, 16 links, 24 types** (6.2.12). Two numbers of 6.3 move so that no link loses strength and none is free: `motorizedInfantry` attack 14 and `mainBattleTank` about heavyTank x1.2. | A successor must not be weaker and must not be free (6.2.12 rule 4, `unit_chain_test`); the owner's list names the heavy bomber and the armoured car in chains where the table does not allow them, and the owner asked for the list to be "about 8" chains. D-37 stays as the owner decided it. | Proposed |
| D-39 | 2026-12-21 | **The AGI leader and the alliance (the editor's design after the review of 2026-12-21; D-36's five answers of the owner are untouched).** The lock of `LeaveAlliance` (the first 15 rounds of an alliance) does not apply while an ally of the leaver runs `agi_2`; from `basic` on the AI neither proposes nor accepts an alliance with a player that holds `agi_1` or runs `agi_2`; at `advanced` the AI leaves the alliance in the round after the ally starts `agi_2` (this replaces the proposal "at most 8 rounds left" in the explanation of D-36), ignores the reputation floor and declares war within a turn; a payment that acts against a leader (the hack, the strikes, sabotage, the units sent at its libraries) is exempt from the AGI reserve (6.2.10 rule 10, 6.5). | A lock of 15 rounds can outlast a race of 2 to 18 rounds and shield the leader, and an AI that waits for 8 rounds left cannot cross the land and take a library in time; a reserve that stops a hack or a missile punishes the AI that tries to stop the race (review of 2026-12-21, findings 7 and 8). | Proposed |
| D-40 | 2026-12-21 | **Infiltrators never capture, and the hack has a price that scales (the editor's design after the review of 2026-12-21).** The `partisan` gets `captures: false` like `specialForces`, so no unit that crosses closed land unseen can take a library on the turn war is declared (6.2.2 rule 13); the price of a hack is 5 % of the scaled cost of `cyber_warfare` per resource (6.2.5 rule 1) and not a flat tank. The owner's decisions on the partisan (D-28, D-35) and on "always a malus" (D-21) are unchanged. | The research wipe of a lost library (6.2.10 rule 6) must not become a one-turn raid by a cheap unit, and a flat price of a tank was about a thousandth of what a hack delays (review of 2026-12-21, findings 6 and 15). | Proposed |
| D-41 | 2026-12-21 | **Plan rules after the review of 2026-12-21 (section 16 and 17 carry them).** The numeric stage order is a default and any order that respects the graph of 12.7 is allowed, with relative count pins; stage 0 is split into the pull requests 0.3a to 0.3e; the tournament gate is a paired one-sided 90 % interval with at most 200 games per pairing and side and one measurement per stage; a content pull request declares per determinism set whether it can reach it, and a set marked `no` stays byte-identical; models are optional and never a gate; every stage has an exit checklist. | The first draft of the plan could not be followed literally by an agent that has nobody to ask (review of 2026-12-21, findings 1 to 5 and 10). | Proposed |
| D-42 | 2026-12-21 | **Stage 1: the readings of the cross-checks and one table value, from the measurement of PR 1.0 to 1.2 (autonomous execution, rule 3; supersedes the wording of "(a)" and "(b)" in 6.3 and of the first box of checklist 1; the first draft of the table entry is not edited, this row supersedes it).** (1) **Check (a)** gates the **hard counters** (factor 1.6 or more) over the **best** unit type of the counter role against each unit type of the target role, at 60 % of the force left on average; the entries of 1.3 to 1.5 and below are listed. (2) **Check (b)** counts the types of the unit's **own domain** it beats by 25 points, gates the **types a stage adds**, and the limit is **three quarters** (not half). (3) The entry **machine gun against pikeman is 1.2**, not 1.3. (4) The exact costs of the five land units of stage 1 are 140 (pikeman), 205 (machine-gun team), 320 (anti-tank gun), 310 (tank destroyer; the class "about tank x0.8" is 288, at which the tank destroyer beats 12 of the 15 land types, above the limit) and 400 (mobile flak). | **Measured** (`counter_matrix`, PR 1.1 and 1.2, engagement and both reach passes): on the 18 types of stage 0 with an empty table check (b) as first written ("half of all other types") already fails for the knight (14 of 17), the tank (13), the mercenary (11) and three more, before any content of this concept, because the roster holds about six types that every decent unit beats (ram, cannon, rider, scouts, ships against land) and because stage 1 changes no existing stat; the pikeman, the machine-gun team and the tank destroyer beat 9, 6 and 9 of the 15 land types at the costs above; with the entries 1.1 to 1.5, check (a) cannot hold for any unit pair whose raw numbers are below the counter's (the machine-gun team has the body of an archer, 13/5/80 range 3 at 205 against 12/4/80 at 140, and keeps 30 % against the mercenary at the factor 1.4; 16 attack instead of 13 gives 43 %), while every hard counter holds (pikeman against cavalry keeps 73 % on average, the tank destroyer 71 % against the tank). Rule 7 (b) of 6.2.1 (matchup of at least 1.3 against more than half of the other armed types) failed by one type for the machine-gun team on the 23 armed types of PR 1.2 (12 of 22: footman 3, ranged 3, cavalry 3, pikeman 1, anti-armour 2); 1.2 against the pikeman gives 11 of 22. | Proposed |
| D-43 | 2026-12-21 | **Stage 1: the own score total of the neural features is frozen with the research inputs (partly: the other score reads stay live).** `features.dart` reads the own `stats.total` twice (`empire[0]` and the own total inside the trend ratio against the best rival); its research part (15 points per technology, 50 per era) is computed with the 59 legacy technologies and `LegacyTechs.eraOf` (`_frozenTotal`), so a state that holds legacy content only gives the vector it gave before the concept. N-05 is corrected in the same pull request (its sentence said that the score changes value, which is true for every other part of it). **Corrected after the review of stage 1 (the freeze is partial):** what is frozen is the own total only. The best rival's score of the trend ratio (`_statsNow`, line 222), the rank by score (`_scoreRank`), the own score trend (line 227) and the rival inputs (`RivalFeatures`: the score, its rank, its trend, lines 321 to 326) read `state.history`, which `StatsService` fills with the live rule, so in games in which players research technologies outside the 59 (the four of stage 1, the later stages') or reach era VI the own total is short by 15 points per technology and 50 for era VI against the rivals, and two equal players read as "behind" in the trend ratio. It is an accepted limitation of the unretrained network (Q-05, K-05, D-13); the golden vectors and the features code are not changed (the saves behind the golden test carry stored history, so the test cannot see it). | PR 1.2 moved the live threshold that opens era V from 7 to 8 (era IV holds 12 technologies), and the golden state exactly at the legacy threshold (`era5_at`) is then in era 4 for `StatsService`, one era point lower: `features_golden_test` failed on `empire[0]` (0.8275 stored, 0.8272 now). The golden vectors are never regenerated (section 16, step 2), so the code of the freeze is what moves. | Decided (autonomous execution, Opus-reviewed) |
| D-44 | 2026-12-21 | **Era VI gives no free mastery level** (the implementation of stage 3, PR 3.2, found the question: 6.2.4 is silent and `MasteryRules.settleGifts` counted `era - giftEra`, so the new row would have given a sixth gift). The gift is for the eras that open levels of the main range (`MasteryRules.giftEras` = 10 levels / 2 = 5, the eras II to V); era VI opens none, the cap stays 10 and the tail (levels 11 to 30) is where a late player goes on. | Keeps the documented rule ("on entering era II, III, IV or V", `docs/military-mastery.md`) as it is and changes no game before era VI; the table-driven code would otherwise have granted a free level that no level of the main range backs. | Decided (autonomous execution, Opus-reviewed) |
| D-45 | 2026-12-21 | **Stage 3: the first number of the era VI criterion is measured wrong and replaced** (autonomous execution, rule 3; the third box of checklist 3 and of the stage file). The box asked that at least 8 of 10 seeded three-player games started with `--start-era 5` reach era VI **within 80 rounds**. Measured (`tool/ai_duel.dart`, seeds 1 to 10, Hard, Medium and Easy, 220 rounds; `analysis/era-six-pace-stage-3.md`): a player of **1 of 10** games stands in era VI by round 80, and the first player of every game opens it between rounds 76 and 110 (20 of 20 games within 120 rounds over two sets of seeds, and the same range with the levels Very hard, Hard and Medium and with the Adaptive AI and two Mediums). The new value is **at least 8 of 10 games within 120 rounds** (the rounds of the late-era set of PR 3.4); the second half of the box, 8 of the 10 basic or advanced players complete 3 era VI technologies within 60 rounds of reaching the era, stays and holds (17 of 20). | The seeded players start with nothing built, so a library and universities come first, and the technologies of era V (about 40 000 wood, 35 000 stone and 30 000 iron each at factor 150), which the AI saves for, set the pace: one more of them opens era VI. Eras I to V are not stage 3's to change ("must not change", section 16). | Decided (autonomous execution, Opus-reviewed) |
| D-46 | 2026-12-21 | **Stage 3: the base costs of the ten technologies of era VI are about a twentieth of the first design and of era V's base costs, so a technology of era VI costs about half of one of era V** (autonomous execution, rule 3; the numbers are in 6.3; the factor 1500 of 6.2.4 rule 1 is untouched). **Text corrected on 2026-12-21 after the independent review of stage 3**: the first text said that the base costs were "about half of era V's" and "about 28 / 24 / 22", which mixed up base and scaled costs and understated the cut. The true figures (`technology.dart`, `techs_digital_age.dart`, `era_rules.dart`): the legacy technologies of era V have base costs of about **280 / 240 / 220** (wood / stone / iron) and, at the factor 150, about 41 000 / 35 000 / 32 000 per technology; the first estimate of 6.2.10 and K-21 (15 M of each resource for the 39 ordinary technologies at the factor 1500, about 385 000 each) assumed base costs of **about 256 to 275** (15 M over 39 technologies at the factor 1500 is 256 per technology and resource; era V's own average is 275), so a technology of era VI would have cost **about ten times** one of era V. PR 3.3 measured against a base of **28 / 24 / 22**, already a tenth of the first design (and as dear after the factor as an era V technology: 42 000 / 36 000 / 33 000): **7 of 20** players of Hard and Medium completed 3 technologies in 60 rounds of reaching era VI; at the base costs chosen, **14 / 12 / 11** for a plain technology (the ten average 14.6 / 12.6 / 11.5), **33 of 40** in two sets of ten seeds (the formal run: 17 of 20), and cheaper again no more (16 of 20 and 31 of 40: the wait for the first technology and the 14 to 18 rounds of each research limit). So the chosen base is **about a twentieth** of the first design, a technology of era VI costs 21 000 / 18 000 / 16 500 (`computers`), **about half** of an era V technology, and the AGI estimate of 6.2.10 falls **about 18-fold** (15 M to about 0.85 M of wood, 0.75 M of stone, 0.7 M of iron per resource for the 39 ordinary technologies, AGI I the same, AGI II twice that), not by half. A plain technology costs 1.8 to 4.6 rounds of the income of iron for Hard and Medium at round 220. Stage 15 recomputes the estimate from the table and runs the balance run (K-21, checklist 15, which now also holds a floor and a ceiling for the round of the first research victory). **The owner may revisit the cost level before stage 15**; a change is a new row. | **Why the first design went:** it was unreachable for any economy of the game. The iron income of Hard and Medium at round 220 is 3 600 to 9 300 per round (against 12 000 to 42 000 of wood), so the 15 M of iron of AGI I alone needed 1 600 to 4 200 rounds of all of it and the whole path (about 60 M) thousands. The research victory must stay a **late goal, but a reachable one**; the exit criterion "the AIs can afford it" decides, not a first guess, and iron and stone are what the AIs lack. Review finding: the worth of a technology in a trade still read the factor 1500 and made the technologies of era VI worth eight times their research, fixed in D-47. | Decided (autonomous execution, Opus-reviewed) |
| D-47 | 2026-12-21 | **Stage 3 fix: the technology trade of era VI has its own trade factor, 75.** `EraInfo` gets `tradeFactor` (default: the cost factor, so eras I to V are unchanged to the byte); `EraRules.valueOf` is the research time times the trade factor times 20 (`valuePerRoundAndFactor`); the row of era VI says `tradeFactor: 75`, that is 1500 / 20, undoing the cut of D-46 for the trade. `era_rules_test` ("what a technology is worth in a trade") holds the worth of every technology of every era to 0.3 to 1.0 of the summed price of its research, the average of era VI between the lowest and the highest average of eras I to V and near era V's, and the offer of a computer player (`DealWeights.techBuyPrice`, 1.6 times the worth) to at most twice that price. The two AGI technologies of stage 15 are not tradable (`tradable` false) and skip the band. | The independent review of stage 3 found that `valueOf` still read the factor 1500 after D-46 had cut the base costs of era VI to a twentieth: a technology was worth **7.9 to 8.5 times** the price of its research (`computers`: 450 000 against 55 500; in eras I to V the worth is 0.35 to 0.93 of the price, 0.39 to 0.81 on average per era), and a computer player offered 1.6 times that (720 000): a person could have sold every era VI technology to every computer player for a fortune and the computer players would have drained each other. 75 gives 0.39 to 0.43 (22 500 for `computers`), between the averages of era IV (0.44) and era V (0.39); the offer of a computer player for `computers` is 36 000. No other place derives a price or a score from the cost factor: `EraRules.scaledAmount` is the cost of the research itself, `ResearchModule` ranks what is not on its list by the real summed cost (`t.cost`, not the factor) and the app only prints `valueOf`. `determinism_base_vs_head.sh` is identical on all four sets (19 games; the late set reaches era VI and does not trade an era VI technology within its 120 rounds). | Proposed |
| D-48 | 2026-12-21 | **Stage 4: what the hack slows, the data centre and the three technologies as built** (autonomous execution, rule 3; choices that 6.2.5 and 6.3 left open, nothing the owner decided changes). (1) The drag skips the ticks of the **technologies** that a university researches (`ResearchRules.advance`, the unit of the exit criterion of checklist 4); a **level of military mastery** that a university works on ticks as before (drill, not research of a technology). (2) The **data centre** is a `CityBuilding` (no behaviour of its own, like the lighthouse; the rules read that one stands) on a tile of an own city, no landmark, no limit of number ("one is enough" stays advice), level cap 1, costing 300 wood, 250 stone and 150 iron. (3) The base costs of the three technologies are 14 / 12 / 11 (`cryptography`, `firewalls`) and 15 / 13 / 12 (`cyber_warfare`) with base times 12, 12 and 13, inside the range 11 to 14 of the era, so no time of era VI moves; one hack therefore costs **1 125 wood, 975 stone and 900 iron** (5 % of `cyber_warfare` at the factor 1500), which replaces the figure "about 20 000 of each resource" of 6.2.5 rule 1 (a twentieth of a technology of the first design, about 400 000 per resource, which D-46 cut to about a twentieth). (4) `DiplomacyRules.recordCyberAttack` is the public helper that `CyberRules.hack` calls for the incident. | The criterion counts the `turnsLeft` ticks of `ActiveResearch`; the mastery levels are a second kind of work of the same buildings that the concept does not name; a building without behaviour is a `CityBuilding` (6.9); a price in the thousands of a technology of D-46's scale. | Proposed |
| D-49 | 2026-12-21 | **Stage 4: the AI minimum of the hack as built** (autonomous execution, rule 3; the numbers are proposals of 6.5). (1) `ArsenalSkill` gets two getters, `hacks` (`advanced` only: the module that hacks, the data centre, `cyber_warfare` early) and `guardsResearch` (from `basic`: `cryptography` and `firewalls` first once a rival can hack); the concept named `hacks` and left the defence open. (2) The research choice reads `CyberModule.researchBonus`: `cryptography` +200 and `firewalls` +100 on the score of `ResearchModule._pick` (so they come first) while a rival that the AI sees has `cyber_warfare`, `cyber_warfare` +3 at `advanced` (just before `robotics`, after the economy of the era); the static order of `priority` is `cryptography`, `cyber_warfare`, `firewalls` after `robotics`. (3) The target of a hack is the enemy with the most technologies that can be hacked and has research running; "hostile" is war, or a hack that was seen (`AiMemory.hackedBy`, 30 rounds). No hack at a player at peace that did nothing. (4) `tool/cyber_window.dart` measures the window over 50 seeded games (`analysis/cyber-window-stage-4.md`). | The concept says which verbs the AI has (6.5) and leaves the details to the module; the defence needs a level too (a Medium player that is hacked and never researches the counter would be weaker than the old game), and a hack needs a target whose research is running to be worth its price. | Proposed |
| D-50 | 2026-12-21 | **Stage 2: the submarine costs about a cruiser, 420 (food 160, wood 100, iron 160), not about a cruiser x1.3; and check (b) does not count the types of a role that a unit is a hard counter of** (autonomous execution, rule 3; supersedes the cost class of the `submarine` row of 6.3 and adds a reading to D-42 (2); the stats 18/4/90, range 2, 4 actions are unchanged). (1) The submarine costs 420, as a cruiser; the destroyer stays at about a warship x1.3: 400 (food 130, wood 150, iron 120). (2) **Check (b)** (D-42 (2)) leaves out of the count of the types that a unit beats those of a role that the unit is a **hard counter** of (a factor of 1.6 or more in the table): check (a) gates that relation, and the report lists them as "not counted". | **Measured** (`counter_matrix` with the stealth strike, PR 2.1, `--pass all --new submarine,destroyer`, engagement and both reach passes): the submarine is a hard counter of the whole `warship` role (x1.6), and that role holds the galleon, 22/9/170 at 500, which beats every other water type already without the submarine. At 540 (about a cruiser x1.3) check (a) fails: the best counter keeps **40 %** of its force on average over the four types of the role (warship 26 %, cruiser 61 %, galleon **0 %**, flak cruiser 75 %), below the 60 % of D-42. At 420 it keeps **69 %** (66, 78, 46 and 85 %) and the destroyer beats a cost-equal stack of submarines with 80 % of its force left (88 % at 540), but check (b) as written then fails by one type: the submarine beats the warship, the cruiser, the galleon and the flak cruiser by 25 points or more, 4 of the 5 other water types, above three quarters (3.75). **No price and no stat inside the proposal's range gets both checks through as they were written** (a scan of attack 14 to 20, defence 3 to 6, health 70 to 100 and prices 380 to 540 in steps of 10 finds none: the galleon is the hinge, the submarine either loses to it by much or beats it by 25 points), because (b) counts the very targets that make the submarine a counter. Those four types are the role it is made to counter, so (b) now counts only the types outside it (none: the submarine beats 0 of 5; the destroyer, a hard counter of the submarine role, 0 of 5), and (a) gates the counter relation. At 380 the average of (a) would be 78 % and the destroyer's margin 74 %, which is what the price cannot go below without the destroyer's counter turning thin. The destroyer (400) costs less than the submarine (420), which check (c) needs (a detector that finds the unit from 2 tiles at a price no higher than its own: the destroyer from 4 tiles, the attack helicopter from 2 at 380, the patrol bomber from 4 at 430, which is dearer and not counted; the harbour and the lighthouse stand anyway). | Proposed |
| D-51 | 2026-12-21 | **Stage 2: one scan of a state serves every viewer, and the perception gate counts the unit lists** (autonomous execution, rule 3; supersedes the "one slot per side" of 11.4 (2) and the wording "`perceptionScans / commands` at most 1" of N-02 (3) and N-02b). (1) `StealthRules` works out, in **one scan** of a state, which players found each stealth unit (every detector credits its owner, the units next to a stealth unit credit theirs), and the concealed set of any side is derived from that scan and kept per side; the scan is kept for the last four states (the real state and the ones the agents see are asked in turns). A state is scanned at most once for all its viewers. (2) The bound of the fixed calls is `perceptionScans / (commands + 1)` at most 1 on a save with stealth units (one scan for each distinct unit list: the save and one for each command) and exactly 0 on every other, and `concealTiles / perceptionScans` at most `S x (2r^2 + 2r + 1)` as before; the second case of N-02b (two viewers on one state) asserts one scan for both on the first pass and none on the second, with the same list identities. | **Measured** (`calls-stealth`, the round-125 save with eight submarines and four destroyers of two players, `bench.dart run --suite full`): with one scan **for each side** that asks, the program of N-02 (2) (100 moves of units of different owners, each followed by `Perception.of` of its owner) made **159 scans for 100 commands, 1.59 per command**, above the bound of 1, because the owner of the next unit asks for the same new list; the bound as written cannot hold for that program under a scan per side, and the program is not a computer player's turn (which asks for one side). With one scan per state the program makes **101 scans for 100 commands** (the save's own list is the one more) and **680 tiles per scan**, which is exactly the bound `S x (2r^2 + 2r + 1)` for S = 8 and r = 6 (a base range of 6, the bonus of 2 of `sonar`, less the signature 2). | Proposed |
| D-60 | 2026-12-21 | **Stage 12: the area attack is built in stage 12, the heavy tank is 34/13/220 and the mechanised infantry costs about a tank x0.75** (autonomous execution, rule 3; supersedes the stats of the `heavyTank` row and the cost class of the `mechanizedInfantry` row of 6.3; nothing the owner decided changes). (1) `UnitSpec.splash` and the area attack of 6.2.1 rule 10 (`CombatSystem.splashTargets` and `splashHits`, `splashShare` 0.5, the preview line "Also hits N units", a stealth unit that survives it is exposed) arrive with the rocket launcher in PR 12.1: stage 12 depends only on stages 0 and 1, and the rocket launcher is the first splash unit to merge; the gas artillery (stage 11), the drone swarm (stage 6) and the nuclear warhead (stage 8, its own blast) reuse `UnitSpec.splash` and `CombatSystem.splashHits`. The AI's kill estimate (`tactics.dart`) reads the aimed target only: the area is a bonus it does not count. (2) The heavy tank is **34/13/220** (health 220, defence 13), not 34/18/260; it still costs two tanks (food 400, iron 320). (3) The mechanised infantry costs 270 (food 150, iron 120), about a tank x0.75, not x0.7. | **Measured** (`tool/counter_matrix.dart --pass all --new heavyTank,rocketLauncher,lightTank,mechanizedInfantry,selfPropelledGun,marines,carrier`, engagement and both reach passes): as drafted check (b) fails for the heavy tank, which beats **21 of 21** land types by 25 points or more in a cost-equal engagement. At a defence of 16 and more the 80 % cap on the defence reduction makes a unit immune to the attack values of its age (a tank's 24 deals a fifth of itself), and a price does not cure it: at three tanks the heavy tank still beats 20 of 21, at four 13, at six 8 (a price scan with the stats unchanged). The price class "about 2 tanks" is the one the upgrade link of 6.2.12 prices (100 food and 80 iron) and the main battle tank of stage 14 is priced on (about heavyTank x1.2), so the stats move instead: **34/13/220 beats 13 of 21 land types (62 %)**, which leaves room for the weaker land units that stages 10 and 11 add (the limit is three quarters). The mechanised infantry as drafted (about 250) beats 16 of 21 (76 %, one over three quarters), at 270 it beats 13. The strength along the chain of 6.2.12 (attack x 1.5 + defence + health / 10) is tank 64, heavy tank **86** (95 as drafted), main battle tank 98, so it still rises at every link; stage 14 remeasures the drafted main battle tank in D-95. | Proposed |
| D-70 | 2026-12-21 | **Stage 4 review: cryptography names the culprit in every game, and the running hack is the hacker's to see (amends D-21 and 6.2.5 rule 3; autonomous execution, rule 3; nothing the owner decided changes).** (1) `Hack` stores its author next to `hackedUntil`: `PlayerResearch.hackedBy`, a string, empty by default, in `props`, `copyWith`, `isEmpty` and `fromJson`, written to the JSON **only when not empty** (a state without a hack, and a save of a hack without an author, are byte-identical to today) and carried through the rebuild of `ResearchRules.advance` for a player without a library; a later hack that refreshes the running one replaces it; the drag and the length of a hack never read it. (2) The victim is told the author by `CyberRules.culpritSeenBy`: only a victim with `cryptography`, only while the hack runs, **with or without deep diplomacy**. The incident `IncidentKind.cyberAttack` stays as built (a victim with `cryptography` and deep diplomacy only; `DiplomacyRules.recordCyberAttack` unchanged): it carries the diplomatic cost, the name no longer depends on it. (3) The Cyber panel shows the running hack on a target and the research of that target **only to the player that made that hack** (`hackedBy`), no longer to every player with a data centre and `cyber_warfare`. (4) With fog of war the panel and the computer player list and hack only the rivals the viewer knows (`CyberRules.knownRivals`: `EraRules.visibleRivals`, the set that already tells which research of the others a player may know, plus the author that `cryptography` named while the hack runs); without fog every rival, as before. A player never met is not listed and whether it has `networks` is not told. (5) `CyberModule` (D-49 (3), as amended) reads the stored author for `AiMemory.hackedBy` (the incident is no longer its source), looks at the research of the players it knows only, and does **not** pay for a hack while `plan.posture` is `defensive` (the price of 1 125 wood, 975 stone and 900 iron is what the defence and the training that follow in the turn need); `ArsenalSkill.none` and the levels below `advanced` are unchanged. | 6.2.5 rule 3, the text of `cryptography` ("you see who did it") and the round report promised the name to every victim with `cryptography`, but the code took it from the incident, which exists only with deep diplomacy, and deep diplomacy is off by default: in a default game `cryptography` only halved the drag, the victim never saw the culprit, `AiMemory.hackedBy` stayed empty, and a human could hack an AI at peace every 8 rounds with no consequence (the AI never answered). Option (b), changing the texts to "with deep diplomacy", was **not** chosen: the name is the point of the technology (its text and the concept say so), the stored value is one string written only when set, and the incident path of deep games stays as it was. The panel showed the research of any hacked target and the running hack to every player with a data centre, listed players never met under fog with their `networks`, and the AI looked at the running research of every player and paid for a hack under threat. | Proposed |
| D-71 | 2026-12-21 | **Stage 1 fix: the strength comparisons of the counter AI read the matchup of the table, not the zero of the picker's score (autonomous execution, rule 3; review of stage 1, finding 1).** `CounterPicker.matchupPowerOf` (read through `AiView.matchupPower` and `matchupPowerOf` by `ThreatModel.assess`, weight 1.0 at `advanced`, and `MilitaryModule._allocate`, weight 0.5 at `basic`) multiplies a unit by the mean of `CounterTable.matchup(its spec, the spec of each enemy type)`: a unit without a row against aircraft counts its plain strength against them (x1.0, as at `none`), the unit that counters aircraft keeps its factor (the mobile flak x2.5, x1.75 at weight 0.5). The zero ("a unit that cannot shoot at aircraft does nothing to them") stays in `CounterPicker.score`, where it ranks the mobile flak first against a bomber. `MilitaryModule.defendersAgainst` is the loop of `_allocate` moved unchanged into a public static, so that a test can count the defenders. At `ArsenalSkill.none` nothing changes (weight 0 is the plain sum; the golden rows pass unchanged). `ai_matchup_air_test` pins it (one enemy bomber or fighter near the city, 16 soldiers on campaign: Hard and Very hard read the same ratio, level, posture and army target as at `none`, Medium pins the same defenders; the counter factor of ground against ground is unchanged). | Verified in the code and by the test on the unfixed code (7 of its 13 cases fail there): `matchupPowerOf` used the picker's `_hit`, so a land unit counted 0 (weight 1.0) or half (0.5) of its strength against every aircraft of the enemy mix, and `threatsNear` and the fighters of `ThreatModel` include enemy aircraft. With 16 soldiers and one enemy bomber six tiles from the city: the ratio of `ThreatModel` 1.00 instead of 0.07, the posture of `AiPlan` defensive instead of calm and its army target 75 instead of 25 (Hard and Very hard), Medium pinned 4 defenders instead of 2. It changes games at `basic` and above whenever an enemy aircraft is in sight (the determinism sets and the 100-game same-level run barely meet one: `determinism_base_vs_head.sh` identical on all four sets, `golden.json` 2 of 32 games, 2 of 100 games of the same-level run). Not changed: the zero in the score, the cost divisor of the score (D-72), `matchupPower` at weight 0. | Proposed |
| D-72 | 2026-12-21 | **Stage 1: the counter AI at `advanced` is weaker than the same level at `none`, and the adjacent pairings of the gate could not see it (a negative measurement; autonomous execution, rule 3; review of stage 1, note 4).** `tool/tournament.dart --levels hardRules,hardRules^none` (the new suffix `^none`, `^basic` or `^advanced` of `tool/player_spec.dart`) plays Hard against Hard, one seat with `ArsenalSkill.none`: 100 games, seeds 1 to 100, `--swap`, 400 turns, two players, fog, deep diplomacy, the realistic world. The counter AI's share is **0.425** (90 % interval 0.382 to 0.468, all of it below one half), 3 won, 14 lost, 83 open; it is behind at the end in **85 of 100** games and in both seats, with a mean end standing of **-0.168** (se 0.041; 0 is an even share of cities and army). **The fix of D-71 does not move it** (the same numbers; 98 of 100 games identical). Scratch variants of the fixed head, not committed code: the strength comparisons at the weight of `none` 0.410 / -0.169 (not the cause); the land picker without the cost divisor 0.470 / -0.062; **the picker ordering nothing** (the candidate lists as at `advanced`) 0.475 / -0.034 (parity). Medium (`basic` against `none`): 0.455 (0.429 to 0.481), 0 won, 3 lost, 97 open, behind in 82 of 100 games, mean end standing -0.082 (se 0.020); the code before the fix was not played for Medium. **Decision:** the measurement stands and is not hidden: stage 1 stays complete (its gate is the adjacent pairings of section 17, and they passed, again on the fixed head: L = -2.7, -1.4, -2.2, -3.6), but its counter AI is **not shown to be an improvement** at Hard, it is a measured loss, and the loss comes from the **ordering of `CounterPicker.rank`** (the cost divisor of the land list accounts for about two thirds of it). Nothing of the picker is changed in this pull request. **For the next pull request that touches the picker** (a proposal): the same-level pairing is its acceptance test (the lower bound of the 90 % interval of the counter AI's share at least 0.45 as a first guess), the score of 6.5 is revised (candidates: no cost divisor in the land list, the strength to a power, or a blend toward the order by strength), and a stage whose AI behaviour sits behind `ArsenalSkill` runs the same-level pairing next to the adjacent ones. | `analysis/stage-01-exit.md` has the table and the reading, `analysis/tournament/` the games (`1-fix-same-h`, `1-pre-same-h`, `1-fix-same-m` and the three scratch variants `1-abl-*`). An adjacent pairing compares two levels that both use the counter AI (or both do not), so a flaw they share moves the higher level less than 100 games can show; and the base side of the gate is the record of stage 0 while the head holds stage 3's era VI, so that measurement is confounded (the same-level run has the same code on both sides). The first reading of the review, that the aircraft zero made the AI defensive, is true (D-71) and rare; what costs strength in these games is not it. | Proposed |
| D-82 | 2026-12-21 | The owner deferred pure AI optimisation and D-72 parity until player mechanics are complete. Each stage retains basic AI support. Use focused tests and CI without repeated simulation campaigns. | The isolated branch `arsenal-stage-1-ranking` retains 29 completed games, 2 wins, 4 losses, 23 open and 0 agent errors. No parity claim. The stage 1 status row was moved out of the plan into the status table. | Decided |
| D-83 | 2026-12-21 | Stage 2 follow-up. Advanced may request one submarine even at the surface fleet target. The normal research, training, food, upkeep and tower checks still apply. The destroyer request retains priority after a sighting. Both new ships reuse the cruiser mesh as draft models. | A fleet can reach its target before submarine research. Reusing the mesh keeps the visual work independent of the optional model track. | Proposed |
| D-84 | 2026-12-21 | Stage 5 uses the section 6.3 detector bases 5 and 8 before signature and research modifiers. The six technologies use 13 base turns and 15 wood, 13 stone, 12 iron like cyber warfare. AWACS has seven actions like the patrol bomber, mobile radar costs 80 food, 40 wood and 40 iron. Armed units use the listed cost multiples. | The worked flak example requires subtracting signature. Mobile radar uses the noncombat unit path, so the unit defence getter falls back to the spec (previously zero for every unarmed type). Nuclear propulsion opens alongside computers with all earlier research, as its listed prerequisites are submarines and electricity. | Proposed |
| D-85 | 2026-12-21 | Keep the five stage 10 units exclusive to their listed trainers. Leave fortress training unchanged. | Section 6.3 specifies barracks and harbour. Adding a discounted second trainer would change early availability and costs. | Proposed |
| D-86 | 2026-12-21 | Price the partisan at 80 food and 24 iron, keeping signature and combat stats. Use test eras II for Europe 2020 and IV for Napoleon. | At 78 resources the partisan beat 19/20 peers, at 104 it beats 11/20 under equal budgets. The ram requires siege_engineering (II) and the galleon naval_supremacy (IV) in technology.dart. Section 6.10 tests the latest required era without changing starts. | Proposed |
| D-90 | 2026-12-21 | The V2 rocket costs three tanks, the cruise missile two and the ballistic missile four. A missile defence battery costs the same as a fortress. The four strongest defending batteries apply first. The strike table uses damage to the city's one-health floor and reports the time to reach it. | The city rules hold a city centre at one health after non-capturing attacks. A 2,160-resource volley with four batteries takes two rounds for cruise missiles and one round each for cannons, V2 rockets and ballistic missiles. The proposed two-round difference does not hold for this fixture. Preserve the designed combat values pending a balance decision. | Proposed |
| D-92 | 2026-12-21 | Bundle outstanding local slices in stage PRs and merge after targeted checks without waiting for hosted CI. Keep published PRs and per-slice commits. | The owner requested accelerated integration and removed CI waiting as a merge gate. Do not disable tests or workflows. | Owner |
| D-93 | 2026-12-21 | Strike fighter land factor 1.2. | Keep the bomber role below the counter threshold against ordinary land targets and preserve the no-dominator check. | Stage 13 |
| D-94 | 2026-12-21 | Stage 8 permits a player to aim a warhead at any in-range map tile. Advanced AI may retaliate against a current enemy that hit it with a recorded nuclear strike. Losing alone does not permit a first launch. A launch costs 30 worldwide opinion once, plus 40 direct opinion for each affected rival. Both fade over 300 rounds. | This implements the no-first-strike requirement of section 6.5 and uses the existing diplomacy incidents for worldwide and direct effects. The Manhattan Project costs 1,500 wood, 1,500 stone and 500 iron. The regional warhead costs 20 tanks' resources and the conventional ICBM costs eight. | Stage 8 |
| D-87 | 2026-12-21 | Airships also unlock airfield construction, retaining flight as sufficient. Use the machine_guns price and turns for the four era IV technologies. Land protective equipment with its bonus in 11.1. | The airfield otherwise requires era V flight, stranding the era IV airship. The price follows a technology in the same era and no technology may ship without an effect (D-17). | Proposed |
| D-88 | 2026-12-21 | For techGet the thief proposes and the target gives. Theft also checks prerequisites. The spy is the sole unarmed infiltrator, costs 60 food, has 50 health and moves three tiles. | TechTradeRules.transferOf reverses the arguments for techGet. The trade validator does not test prerequisites. Section 6.8 requires both the correct transfer direction and prerequisites. The base price matches the miner and the stride matches special land scouts. | Proposed |
| D-89 | 2026-12-21 | Stage 6 uses 13 base turns and 15 wood, 13 stone and 12 iron for each technology. Recon drones use eight actions. Training prices are 90 for recon drones, 105 for combat drones, 360 for sea drones, 420 for unmanned submarines and 160 for swarms. Unmanned submarines clear hostile sea mines on their route. Laser defence is a level-one city building with the fortress build price. A single x0.70 modifier applies to each drone damage calculation if any laser owned by the target's owner covers its tile, including splash. | Section 6.3 gives relative prices and the unmanned submarine's mine-hunting role. Section 6.2.6 sets the radius and factors. Separate coverage for each splash target keeps the preview aligned with combat. Fighters meet the cost-equal counter criterion for both armed drone aircraft. See the [exit record](analysis/stage-06-exit.md). | Proposed |
| D-95 | 2026-12-21 | Stage 14 sets the main battle tank to 36/13/240, with three actions and range two. Its price is 480 food and 384 iron. The SAM launcher costs 210 food, 180 wood and 210 iron. Each new technology has 14 base turns and costs 16 wood, 14 stone and 13 iron before era scaling. The space centre uses the standard landmark price. | At defence 20 the tank beats 32 of 32 peer types at equal cost. Defence 14 beats 25 of 32 and still exceeds the 75% cap. Defence 13 beats 19 of 32 and passes the engagement and both reach gates, while the modern tank still improves the heavy tank's attack, health, movement, range and strength. The prices retain the 1.2 and 1.5 multiples of the heavy tank and mobile flak. | Proposed |
| D-96 | 2026-12-21 | Keep scenario definitions unchanged. Hide research victory on the scenario setup screen and enforce true in SetupOptions when ScenarioState is present. | The site-start pipeline attaches ScenarioState before applying options. This also overrides a remembered free-game false without modifying the parallel scenario work. | Stage 15 |
| D-97 | 2026-12-21 | Keep the stage 10 Legionary price of 75 food and 95 iron. Use the actual trainer prices for all 16 links, recorded in analysis/upgrade-prices.csv. | The worked 72/96 example was a proposal. Changing the trained unit to match that example would disturb the balanced roster. The Musketeer upgrade costs 28 food. The small positive Howitzer food share of 5% follows the same rule. | Stage 16 |
| D-98 | 2026-12-21 | Keep an active find site walkable during a flood. Preserve the six original airfield trainer positions and use existing scout and transport aircraft aliases for the helicopters. | The merged suite found a submerged ruin on seed 1 and two aliases pointing at a nonexistent asset. No start draw, map definition or scenario data changes. | Integration |
| D-99 | 2026-12-21 | Full-tree sandbox games omit only the victory technology. Retain the LegacyTechs freeze on research inputs and compare army strength against a control with the actual modern combat bonuses. | Granting AGI II ended test games before their subjects could act. Modern weapons change measured combat power even though the neural research inputs stay fixed. | Integration |
| D-100 | 2026-12-21 | Keep the D-72 ranking candidate isolated and archive its 29 games. Retain the open measurement boxes listed in [FINAL.md](FINAL.md). | The partial pairing cannot demonstrate parity. The owner prioritised gameplay and targeted checks and requested fewer long simulations. | Validation |
| D-101 | 2026-12-22 | Apply the scenario victory override after setup policy enforcement. Guard nearest-neighbour alliances against research leaders too. Keep Blender models on the beta backlog. | A remembered opt-out could survive on the setup screen. The second offer path bypassed the leader check. The owner deferred beta assets. Automated widget interactions are recorded separately from manual play. | Acceptance |
| D-102 | 2026-12-22 | Raise galley wood from 90 to 100 and derive the upgrade wood price as 25. Preserve attack, defence, capacity, food and iron. | Equal-budget engagement and both reach passes measured 9/11 wins above the margin before and 8/11 after, clearing the 75% ceiling. | Balance |
| D-103 | 2026-12-22 | Keep chapter costs unchanged. Report the seed-1 reference miss separately from the fixed-income projection and the funded AI test. | A fresh start with the chapter granted lacks a late economy. Three eligible saved economies project payment within 141 rounds. Neither observation establishes the free-game timing floor. | K-21 |
| D-104 | 2026-12-22 | Keep the strength order for land recruits until an enemy army is visible. Retain the original matchup and price calculation in contact. | The land price divisor was changing production without a target. Removing it entirely or using its square root suppressed the advanced partisan response. Both alternatives failed the existing regression. Parity still needs a paired sample. | D-72 |
| D-105 | 2026-12-22 | Score neutral land gained by linked fortifications and reconsider blocked AI and automatic construction orders. Keep explicit player sites under player control. | Passage does not grant building rights. A border change can strand a worker or trigger unnecessary training. | Territory |
| D-106 | 2026-12-22 | Search from the worker in steps of 12, 24, 40 and 64 for both construction and harvest. Allow building underfoot. Apply the actual building zone rules without an extra city distance limit. | The two independent 14-tile cutoffs rejected a legal four-turn trip. Staged expansion bounds work on empty maps and keeps nearby jobs cheap. | Worker autopilot |
| D-107 | 2026-12-22 | Keep interception at one and two sites unchanged. For city centres only, the third and fourth dedicated missile batteries each multiply remaining damage by 0.45. Reduce missile submarine health from 180 to 135. | The D-90 volley and both K-24 budgets missed their proposed margins. 135 was the highest passing health in five-point steps. No change to warhead blast rules or ship range. | [Measurements](analysis/integration-checks.md) |
| D-108 | 2026-12-22 | At none restrict land recruitment to the original roster, respecting replacements. At basic and advanced restore strength order once the preferred specialist role covers its visible threats. | Easy lost 12.743 points of infantry share to new training options. The previous price score could fill successive slots with the same cheap role. | D-72 remains a measurement target |
| D-109 | 2026-12-22 | Favour neutral territory for towers when calm with no known front. Otherwise keep local defence within the original four-tile search. | A wary architect left its city to expand the border, changing the Hard seed 3 game into a stalemate. | D-105 |
| D-110 | 2026-12-22 | Protect each positive debit on a chapter resource. Allow payments entirely in other resources and direct market surplus towards the next AGI deficit. Prefer known research buildings of an enemy running the final chapter. | The reserve blocked training in 101 of the first 150 rounds of the technology-granted start, including orders costing only food. The public race discloses no building positions. Keep the chapter prices and victory floor proposal unchanged. | K-21 |
| D-111 | 2026-12-22 | Use bounded seeded games with full AI turns for conditional combat and training rules. Keep explicit free-play, tournament and stall requirements separate. | Reuse the same opportunities to test safety and positive controls without requiring hundreds of rare late-game encounters in new free games. | [Scope](analysis/integration-checks.md) |
| D-112 | 2026-12-22 | Give both seats the same unit type in diagnostic openings to observe rare actions without repeatedly simulating the technology tree. Record the opening separately from normal recruitment. Keep ordinary game setup unchanged. |
| D-113 | 2026-12-22 | Retain the coverage ranking pending further evidence. It scored 0.495 in 100 same-level games, below the D-72 target of 0.500. Keep the samples separate by build and limit further simulations as requested. The older free-game batch stopped after five completed results in 40 minutes because the AI spending and targeting code had changed. |
| D-114 | 2026-12-22 | The owner accepts 49.5 points out of 100 for D-72. Retire the repeat target and preserve the measured result. This comparison used Hard in both seats and does not rank Hard against Easy. |
| D-115 | 2026-12-22 | Measure chapter funding in the existing late_r300 reference economy with actual Hard research orders and report the fresh-start test separately. The fixed economy isolates prices. Starting units with technology alone still lack production. Preserve the failed deadline and the prices because reducing costs to suit settlers would also affect normal late games. |
| D-116 | 2026-12-22 | Owner request: AGI I grants live global sight, including concealed units, independently of fog and victory. Use normal sight sharing to keep units and detection consistent. Derive the effect from current knowledge. With victory off, skip only AGI II in AI research and apply ordinary spending constraints to AGI I. Both chapters remain selectable for humans. |
| D-117 | 2026-12-22 | Retain chapter costs and the existing food-only and defence exceptions. At 136a4257, 14 of 20 free games ended by research in rounds 411–547, with training requests refused in 302 of 7,543 rounds. This is a count of affected rounds, not proof that all training stopped. Preserve the fresh-start shortfall separately. The owner added global AGI I sight during this run. Avoid a repeat solely for that change. |
| D-118 | 2026-12-22 | Owner correction. There will be no era VI cold start. Retire that proposed gate and preserve its failed diagnostic. AGI is deliberately expensive and slow. Keep both prices unchanged, without grants or a shorter research time. Use D-115 for isolated affordability and D-117 for ordinary gameplay. |
| D-119 | 2026-12-22 | Preserve matched historical seeds and alternate seats for stages 12, 14 and 16. Limit this follow-up to two seeds per pairing under the owner's simulation budget. Report the observations without lowering the section 17 gate or claiming a timeout. |
| D-120 | 2027-01-02 | **Every early unit gets a successor (DECIDED by the owner).** 18 links join the 16 of D-38, without a new unit: soldier troop, archer, mercenary and pikeman become musketeers, the machine-gun team motorised infantry, knight and war elephant tanks, the dragoon the armoured car (raised to 12/6/90 for it), the ram a cannon, and the specialists their later kind. Several types may share a successor. No upgrade is free (at least a tenth of the list price). A city hires the newest infantry with the technology of the mercenary. Missions that count types lock the upgrade. Today's rules: `docs/unit-upgrades.md`. |
| D-121 | 2027-01-02 | **The musketeer shoots 3 tiles (DECIDED by the owner)**, as far as the archer it follows (2 before). (Its next step was the motorised infantry then, see D-123.) In the mission of Toulon the fort holds five musketeers instead of six. In Prague (frederick_06) the Austrian wing has seven cannons instead of three, so that marching at the nearest enemy earns no star for few losses. The other missions stay as they are. |
| D-122 | 2027-01-02 | **Melee infantry is strong against shooters (DECIDED by the owner).** An archer is lost against somebody with a sword: the footman role deals x1.6 and the pikeman x2.0 against the ranged role (none before). The pikeman needs more because it has 6 attack. There is no counter-attack, so only a strike of the infantry counts: the bonus of the shooters (x1.3 against the pikeman, x1.2 against the footman) and their worth at a distance stay. The machine-gun team does not change. Measured with equal cost, stacks next to each other, force left infantry : shooters: pikeman against archer 0 : 61 before, 42 : 0 now; against musketeer 0 : 62 before, 39 : 0 now; soldier troop 49 : 0 and 34 : 0. At stride 1, soldier troops that walk up under fire still do not clearly win, and musketeers still beat the same number of pikemen. At equal cost archers are no longer a counter of pikemen that reach them. Mobile flak and the SAM launcher are ranged too and take the same factors; motorised infantry, paratroopers and marines still do not beat archers or musketeers at equal cost. Because x1.6 and more counts as a hard counter (D-42, D-50), check (b) no longer counts the shooters for the infantry. | Measured (`counter_matrix`) | **Decided** |
| D-123 | 2027-01-02 | **The musketeer becomes a machine-gun team, and that one is stronger (DECIDED by the owner)**: ranged stays ranged. The line is musketeer, machine-gun team, mechanised infantry; the motorised infantry is the fast close fighter beside it and becomes mechanised infantry as before (this replaces the two links of D-120 and D-38). The machine-gun team has attack 18, defence 7, health 90 and range 4 (13 / 5 / 80 / 3 before) for 160 food and 60 iron (150 / 55): at least as good as the musketeer in every value, and still weak against armour. With the old price it beat 25 of 32 land types, one over the limit of check (b); with the new one the checks hold. |

## 10. Alternatives considered

| ID | Alternative | Why it was considered | Why it was not chosen |
|---|---|---|---|
| A-01 | Extend `strongAgainst` from domain to a map per **unit type** | Smallest change to the existing data | A map per unit (82 types) has to be edited for every new unit and cannot be checked for symmetry; the role table has 19 rows once. |
| A-02 | Only three classes (rock-paper-scissors) | Easy to explain | Too coarse for naval, air and armour; no room for specialist counters (anti-tank, escort). |
| A-03 | Stealth only when fog of war is on | Fog already filters units; stealth would be a free by-product | Without fog every unit is visible, so stealth would never apply in games played without fog, and the AI, whose `PerceptionTracker.of` returns the real state without fog (`fog_of_war.dart:349`), would look straight through it. Rejected for D-03 and D-18. |
| A-04 | Covert crossing allowed, but **any detection is a casus belli / automatic war** | Simple, scary | The user wants no war from a stealth crossing; automatic war would also make AI exploits (provoking) possible. |
| A-05 | A **permanent** research malus while an enemy data centre stands (for example -10 percent) | Matches the wish "always a malus" literally | Unbreakable snowball for the leader, no counterplay but destroying a building; the timed hack with a per-target cooldown gives the same pressure for a price, and a counter. Kept as option in Q-03. |
| A-06 | Hacking with a random success chance | Natural feeling | Violates determinism (C-03/N-01); the derived drag gives an average effect without a draw. |
| A-07 | Missiles as **objects in flight** over several rounds | Allows interception by fighters, closer to reality | New per-round movement of projectiles, new AI logic to intercept; too large; the damage-factor model approximates it, and missiles never move or fly (D-26; A-28). |
| A-08 | **Oil** as a fifth resource | Era IV and V logic (tanks, aircraft need fuel) | A cross-cutting change (income, upkeep, market, trade, UI, AI, scenario start); not free. Not planned. |
| A-09 | Fallout as a new `TileType` | Natural place | `TileType` is a conflict zone and the new map session's domain. Moot since D-26: there is no fallout. |
| A-10 | Fallout through `events.effects` | No `GameState` change | Moot since D-26: there is no fallout, so no store for tile effects is needed (Q-04 is resolved). |
| A-11 | A new `StrategyKnobs` field `counterAwareness` | Fits the existing knob idea | The knobs are set by the neural network: a new one changes its output size (C-04, C-05). Replaced by the per-level dial `AiProfile.arsenal` (D-20); `AiHandicap` holds start advantages only. |
| A-12 | Retrain the network for the new content | Best play of the Adaptive AI | Out of scope by instruction (D-13). |
| A-13 | AI-only perception of stealth (cheating) | Simple | Violates C-02. |
| A-14 | Submarines with a **dive/surface toggle** (stateful, a new command) | More tactical depth | A new command and a new AI problem; as a property (`stealth`) the unit works everywhere with no new command. Not built. |
| A-15 | A `Detector` class hierarchy (sonar, radar, ...) | Object-oriented | Detection is data (a range per medium); a class per detector adds code, not capability. |
| A-16 | One large pull request or branch | Fewer merges | Not reviewable, not revertible; against D-14. |
| A-17 | Stealth units as invisible **to everyone** until they attack | Even simpler | No detection game, no counters (principle 3). |
| A-18 | Era VI **before** the counter system | Era content first | The counter system and stealth change the table everything else uses; doing them first avoids re-balancing. |
| A-19 | Runtime flags (`ArsenalFlags`), `implemented: false` gating of the new content, and compatibility with old saves | Safe staging; unfinished content stays hidden; old games keep loading | Rejected by the user (D-17): every switch adds branches and tests; there are no saves to protect; and `TechTree.standard` is a `static const` used as a default parameter in about forty places, so a per-game technology gate would not even reach the code that needs it. |
| A-20 | Missile defence as a stateful **capacity** (interceptions per battery per round, refilled at round end) | Saturation attacks feel natural | State on a building, a refill hook in the round end and ordering questions with the tower fire; the damage factor gives the same pressure as a pure function (D-22). |
| A-21 | **Live detection decides closed land** (a covert unit finds land closed or open depending on who currently sees it) | The most direct reading of "they cannot see me" | A refusal would tell the mover that a detector it cannot see is near, and every cache of closed land would depend on detection. Closed land is a function of the owner and the covert flag only (D-23 of this document); detection decides which units block a path (A-26) and the round-end consequences. |
| A-22 | A hack drag that **accumulates** per hack and decays each round | Rising pressure for repeated hacks | Needs a per-round decay step (a hook in `nextTurn`, a conflict zone) and two stored numbers; the timed hack stores one (D-21). |
| A-23 | Covert crossing as a **static capability of every move** of a stealth unit (D-19) | No new command field; the simplest reading of "stealth units may enter" | Every planning call and travel order would cross too, so a Medium AI fleet would create incidents by itself (47 path-finder calls in the rule-based AI, travel orders in the app), and the cache dimension would be fixed by the unit type. The flag puts the decision at the caller that wants it (D-23 of this document). An optional `asCovert` on the planning calls only was considered: the executed move would carry no flag, so the rule could not tell a covert move from an ordinary one. |
| A-24 | **Units and technologies per scenario**: each scenario unlocks or locks its own roster | A scenario of 1914 would not offer a stealth bomber; a small roster is easy to balance | Rejected by the user (D-24): every unit and technology exists in every game, a scenario only chooses its start era and seeded research, and a unit that does not fit simply stays. A per-game gate would also not reach `TechTree.standard`, a `static const` used as a default parameter in about forty places (A-19). Units that make the scenarios plausible are added to the central game instead (D-28, 6.10). |
| A-25 | **Carriers as transports with aircraft as cargo** (the `capacity` and drop machinery of the boats) | The mechanism for passengers exists, and a cargo list would give the hangar cap of D-30 for free | Aircraft would become passengers: stored cargo on a unit, load and unload commands, a new AI problem and state in the save. The hangar (6.2.9, D-30) is derived from positions: `UnitSpec.hangar` plus `AirRules.carrierSeats` and `AirRules.fuelSlack`; the cap is a seat count, not a cargo list; no state, no command, no AI change except the fuel check. |
| A-26 | **A concealed unit simply blocks** (the path finder's blocker predicate keeps reading the real state) | Smallest change; a refusal "occupied" is the honest answer of the rules | The refusal and the path would reveal a unit the mover cannot see, a leak that concealment exists to prevent (6.2.2). The predicate leaves out the units concealed from the mover's side, the target tile answers free and the bump happens on the last free tile (D-23 of this document, 6.2.2 rule 10). |
| A-27 | **The concealed set updated incrementally from `ListChanges`** | The tracker already follows sight incrementally | `ListChanges.between` returns null when the two lists differ in length, which is every round with a unit that appears or dies; the concealed set also changes at round change and when `Vision.sideOf` changes; with fog off there is no incremental path (`fog_of_war.dart:349`). An outward scan from each stealth unit (O(S x r^2)) with a last-value cache needs no diff (11.4 (2)). |
| A-28 | **Missiles that move, or sea-launched missile units** (submarines and carriers launch missile units) | Closer to history; gives the nuclear submarine a strike role | **Superseded in part by D-32:** the missile submarine strikes with its own attack, not with a missile unit (ADR-012). For the rest it stands: missile units never move or board (6.2.6); a launch from a ship needs flight or a second launch site rule, and a missile that moves needs the interception and counters of A-07. Surface ships and carriers have no missile strike, the nuclear submarine stays a stealth hunter and a carrier carries aircraft (D-26, D-30). |
| A-29 | **A new combat role per historic unit** (legionary, elephant, partisan, airship) | Exact counters per unit | The table grows with the square of the roles (19 x 19). Only `gas` is new, because an area weapon that is strong against every infantry role and weak against armour has no existing row; the elephant is `cavalry` (pikemen and archers counter it), the legionary a `footman`, the partisan an `infiltrator`, the airship a `bomber` (D-28, D-35). |
| A-30 | **Era VI in batches** (a first set now, nine technologies in a later stage) | Smaller first merges; the earlier design of D-07 and D-16 | Rejected by the user: no "batch that comes later" (D-25). Stages still order the merge (section 3), but the tree, the counts and the exit criteria are final. |
| A-31 | **A seventh era for the AGI** | A new chapter after the last one is how the code adds an end of the tree, and "AGI" sounds like an era | A seventh era drags in a threshold of its own, `EraRules.eraOf`, `EraPresets`, the key-technology table and the frozen neural features, for two technologies. The chapter is era VI and the AGI is its capstone: two technologies whose cost is derived from the chapter (D-29, ADR-011). |
| A-32 | **A stored research winner, or an AGI centre building** | A stored `researchWinner` is explicit; a building is something to defend or to destroy, like the Manhattan Project | A stored winner is one more stored value that can disagree with the research sets (a lost library erases the technology); a victory building duplicates the library rule (the library already is the thing to destroy) and adds a `BuildingType`, a conflict-zone case and a model. The derived check in `isGameOver` has neither (ADR-011). |
| A-33 | **Missile units as cargo of a submarine** (the missile submarine carries cruise missiles that it launches) | Closest to the real boat; the missiles could be bought and replaced separately | An air-domain passenger on a water unit, stored cargo, a launch command and an AI problem (what to load, when to fire); the missile units would also have to move or board, against D-26. The sub-launched strike is the submarine's own ranged attack with a `missileClass` (ADR-012, D-32). |
| A-34 | **An amphibious land vehicle that crosses water** (the amphibious combat vehicle of the reference list) | Landings without a boat | A land unit that moves on water changes `PathFinder`, `MovementRules`, the stealth and detection rules and the AI's idea of where a land unit may go. A landing is already possible from a boat (`NavalRules.disembark`) and the marines make it strong (D-33). |
| A-35 | **Doubling the action pool of land units** (`maxActions` x 2 with the technology) | The simplest reading of "walk twice as far" | `actionsLeft` is one pool for walking and for work: building (`spec.actionCost`), harvesting and engineering also spend it, so a doubled pool would double the work per round, a free economic boost the owner did not ask for. The stride changes only the price of a step (D-34, ADR-013). |
| A-36 | **Raising the stored `maxActions` of every land unit when the technology is learned** | `Unit.resetActions` already refills the pool every round, so no rule would change | A state change across all units, and a per-unit undo when the library is lost and with it the technology (knowledge is forgotten at round end); it would double the work pool as well (A-35). The stride is derived from the research and needs no state (ADR-013). |
| A-37 | **Merging the types of a chain into one unit that evolves** (a single "rifleman" whose numbers depend on the owner's era or research, in place of legionary, musketeer and motorised infantry) | No upgrade command, no dead units and no list to hide: the unit just gets better as its owner advances | `UnitSpecs` is a constant table read per type: `unit.spec` is a getter of the type alone (`unit.dart:65`; about 78 reads of `.spec` and 22 of `UnitSpecs.of` in the code), so a spec that depends on the owner would need the state at every read, and a library lost would change the numbers of every unit at once. The counter table (`matchup(attackerSpec, defenderSpec)`), the AI's per-type fact cache (`training_module.dart:199`) and its strength measures, the neural unit counts, the recorder checksum (type name and numbers) and the scenario roster (D-24: every type exists in every game) all assume that a spec is a constant of its type; two players' units of one type would also differ. The upgrade path keeps the types and moves a unit between them (D-37, ADR-014). |

## 11. Software architecture

### 11.1 Components and responsibilities

The repository is layered in spirit, not strictly: `models/` (data, immutable, tables), `rules/` (pure static functions on `GameState`, one
`*Rules` class per topic with a private constructor), `commands/` (the single entry point), `agents/` (AI, reads the world through
`AiView`/`AgentSession`), `flutter_app/` (UI, never decides rules). Some imports go upward today (`combat_system.dart` in `models/`
imports `rules/`, `technology.dart` imports `era_rules.dart`, `stats_service.dart` imports `ai_view.dart`) and 20 files use
`package:game_core/src/...` imports; C-01 itself (no `package:game_core/game_core.dart` inside `lib/src`) holds in all files. New code
follows the intended direction: new rule files import `models/` and other rules, never `agents/`; "relative imports only" is a new
rule for new files (11.6).

| Component | Layer | New / changed | Owns / does | Data it owns |
|---|---|---|---|---|
| `CombatRole` (`models/combat/combat_role.dart`) | models | new (stage 0) | the 19 roles (`gas` is the 19th; a role that no unit has yet is an enum value and a table row) | constant |
| `CounterTable` (`models/combat/counter_table.dart`) | models | new (stage 0, filled in stage 1, row `gas` in stage 11) | `matchup(attackerSpec, defenderSpec)`, `factor`, `strongAgainstOf(role)`, `counteredBy(role)` | a flat list by `attacker.index * roles + defender.index`, built once |
| `Stealth`, `StealthMedium` (`models/units/stealth.dart`) | models | new | value objects | constants |
| `Detectors` (`models/units/detectors.dart`) | models | new | base detection ranges of buildings | `const` table |
| `UnitSpec` (`unit_spec.dart`) | models | changed | new fields `role`, `stealth`, `detects`, `expendable`, `splash`, `missileClass`, `hangar`, `runway`, `amphibious`, `successor` with defaults; each in the stage that first uses it (`splash` with the rocket launcher in stage 12, the first splash unit to merge, D-60; the drone swarm of stage 6 and the gas artillery of stage 11 reuse it, `missileClass` with the missiles in stage 7, `hangar` with the carrier and `amphibious` with the marines in stage 12, `runway` with the plane rule in stage 13, `successor` with the upgrade path in stage 16: 16 rows); 51 new rows appended (the `transportHelicopter` has capacity 2 and fuel 6, the `carrier` hangar 5, the `transportPlane` gets `runway: true`) | table rows (82 after stage 14) |
| `UnitFactory`, `UnitTrainer` classes (`Barracks`, `Harbour`, `Airfield`, `Fortress`, `CityCenter`) | models | changed (small) | each new type: one case in the exhaustive `UnitFactory.createUnit` (armed types: `throw StateError('built from the unit table')`; the unarmed `awacs`, `reconDrone`, `spy`, `mobileRadar` and `transportHelicopter` join the unarmed case that builds a `CivilianBoat`, which already serves `scoutPlane` and `transportPlane`), one cost row in the trainer that builds it; stage 16 gives `Barracks` (its `_unitTypeCosts` becomes a `static const` map), `Harbour` and `Airfield` a static `listCost(type)` that `getTrainingCost` calls | `const` cost tables |
| New `BuildingType`s: `dataCentre` (stage 4), `laserDefence` (stage 6), `missileSilo`, `missileDefence` (stage 7), `manhattanProject` (stage 8), `spaceCentre` (stage 14) | models | new (coordination) | the recipe of 6.9 and Appendix A: `Building.create`, `BuildingSpecs`, `TerritorySource.claimFor`, `GameState.createBuilding` and `_buildFromJson` (two exhaustive switches without a default; Q-17), `BuildRules`, `Architect`, three app switches; `MissileSilo` is a `UnitTrainer` class (it trains the missiles); the two wonders are landmarks (`landmarkTypes`, `CityBuilding.cityLifeTypes`) | `const` tables |
| `CombatCapability` | models | changed | `exposedRound` (like `guardRound`); a unit without a capability (the unarmed `reconDrone` and `spy`) cannot be exposed (11.2) | per armed unit |
| `PlayerResearch` | models | changed | `hackedUntil`, written to JSON only when above 0; `hackedBy` (D-70), written only when not empty | per player |
| `Technology`, `TechTree` | models | changed | `detectionBonus`, `hackResistance`, `enablesHack`, `chapterCostShare` (int, default 0), `tradable` (bool, default true) and `landStride` (int, default 1; `exoskeletons` 2); the era VI file (41 technologies, the last two `agi_1` and `agi_2`); the 22 new technologies of eras I to V are appended at the **end** of `TechTree.standard` (`EraPresets.techsFor` picks in tree order) | constant |
| `StealthRules` (`rules/stealth_rules.dart`) | rules | new | `concealedFrom(state, side)`, `isConcealed`, `bonusOf(state, player, medium)`, `seenOnPath` (rules, real state), `detectionRisk` (an estimate on a perception, for the UI and the AI: the number of detectors that the perceived state shows and whose range covers a tile of the path, an `int`, 0 when none is seen; the hint names the range of the nearest one as X), `expose` | last-value cache (derived) |
| `CovertRules` (`rules/covert_rules.dart`) | rules | new | round-end settle of intruders: decides who is detected, calls `TerritoryExpulsion.expel` for them and returns the `Incident`s plus the expelled unit ids (no class of its own for them); `checkPath` for units that pass through | none |
| `CyberRules` (`rules/cyber_rules.dart`) | rules | new | `hack`, `priceOf` (5 % of the scaled cost of `cyber_warfare` per resource, 6.2.5 rule 1), `dragOf(state, player)`, `skipsTick(round, drag)` (`ResearchRules` calls `skipsTick`) | none |
| `StrikeRules` (`rules/strike_rules.dart`) | rules | new | expendable consumption, `interceptionFactor` (class `cruise` or `ballistic`, for a unit target and for a building target), `withoutMissilesAt(state, position)` (the missiles on a silo's tile leave with it), the blast | none |
| `UnitUpgradeRules` (`rules/unit_upgrade_rules.dart`) | rules | new (stage 16) | `baseReach` (2), `listCost(type)` and `price(from, to)` (pure functions of two types), `check(state, playerId, unitId)` (the first refusal, null when allowed) and `canUpgrade`, `upgrade(state, playerId, unitId)` (the unit replaced in place: same id and list place, the successor's `maxActions`, 0 actions, max health as a new unit without the arena bonus, current health by share, `CombatCapability.copyWith` keeps `xp`), `replacedIn(state, playerId, trainer, type)` (the hidden training entries) and `upgradeable(state, playerId)` (for the army overview) | none (derived) |
| `AirRules` (`rules/air_rules.dart`) | rules | changed (stage 12) | `fuelSlack` and `inFuelRange` also take the owner's carriers as an anchor, but only within their seats: `AirRules.carrierSeats(state, ownerId)` allocates the aircraft that have no own land airfield in range in two passes (those with a single carrier in range first, then the others, each in unit-id order) at the nearest carrier in range that has one free (`UnitSpec.hangar` plus `MasteryRules.hangarBonus`; a last-value record keyed by the identities of the unit and building lists and the owner's navy level, computed only when the owner has a carrier); the slack at a carrier is the fuel minus the Manhattan distance (no `fuelBonus`); a small helper `AirRules.nearestBase(state, unit)` for the UI (6.2.9 rule 6); no healing and no training on a carrier; `TerritoryExpulsion` reads `fuelSlack`, so it needs no change | none |
| `NavalRules` (`rules/naval_rules.dart`) | rules | changed (stages 12 and 13) | `embark` and `disembark` answer `ActionError.noRunway` when the transport has `UnitSpec.runway` and no own airfield stands on its tile (a paratrooper, whose `dropRange` is above 1, is exempt on unloading; the AI loads paratroopers at an airfield today); `disembark` leaves an `amphibious` unit one action fewer instead of none; no new command | none |
| `MovementRules`, `PathFinder`, `BorderCrossing` (stride) | rules | changed (stage 14) | `MovementRules.strideOf(state, unit)` (the owner's `ResearchRules.landStride` for a land unit that walks, 1 for everything else) and `reachBudget(state, unit)` (`actionsLeft x stride`) and `walkCost(state, unit, steps)` (`ceil(steps / stride)`); `PathFinder.reachable` and `path` take the budget in steps and return the cost as `ceil(steps / stride)` actions, so every caller that passes `actionsLeft` and compares the cost with it needs no change; `moveUnit` charges the converted cost; the stride is a field of the path finder's reach key `_ReachKey` (a context survives a change of research, so a reach computed at stride 1 must not be returned at stride 2; the route memo holds no budget and needs none); the direct comparisons that bypass the path finder call `reachBudget` (Appendix A) | none (derived) |
| `GameState` (end of the game) | models | changed (stage 15, coordination) | `researchVictory` (bool, default true); `_gameOver` gets one more test after the conquest tests, `researchVictory && ResearchRules.victors(this).isNotEmpty`; `winnerIds` returns the victors only for a research ending (the conquest branch keeps its alliance rule); the derived getter `victoryKind` (`conquest`, `research`, null while the game goes on); the cache key of `isGameOver` gains the option and the identity of the `research` map (11.4) | `researchVictory`, written to JSON only when false |
| `GameSetup`, `SetupOption`, `SetupOptions`, `StartOptions`, `Scenario.hiddenOptions`, `GameStateNotifier` | models, scenario, services | changed (stage 15, coordination, K-22) | `GameSetup.researchVictory` (default true; in `props`, `copyWith` and JSON like `fogOfWar`); the enum value `SetupOption.researchVictory` with its copy function; `SetupOptions.researchVictory(state, on)` and its line in `apply`; `StartOptions.researchVictory`; `GameStateNotifier.setResearchVictory` mirrors `setFogOfWar`; every scenario hides the option and starts with it on | the one value above |
| `TechTradeRules` (`rules/tech_trade_rules.dart`), `EventRules.pickFind` (`rules/event_rules.dart:1165`) | rules | changed (stage 15) | one more `TechTradeRule` value, `notTradable`, in `problem`: a technology with `tradable == false` (`agi_1`, `agi_2`) cannot be given, sold or stolen (the theft of stage 9 asks `problem`, 6.8 idea 2); `pickFind` skips such a technology, because a find site hands out a random technology of the player's era without looking at `requires` and would otherwise end the game on the spot | none |
| `TerritoryRules`, `PathFinder`, `MovementRules`, `BorderCrossing`, `TerritoryExpulsion` | rules | changed (small) | `closedLand(state, player, {bool covert = false})` (a covert query closes only the tiles with a building of the land owners); the `covert` flag through the path finder and its three cache keys (D-23 of this document); the blocker predicate leaves out the units concealed from the mover's side (the target tile answers free, the bump happens on the last free tile); `expel` helper; (`NavalRules` and the terrain events are unchanged by the border concept; stage 14 adds the stride, below) | none |
| `CombatSystem`, `AttackBreakdown`, `CombatRules` | models, rules | changed | matchup in the damage and in the preview; the stealth strike (a flat x1.25 of an un-exposed stealth unit); targets from the attacker's side; splash; `damageToBuilding` takes the interception factor; `_ramBuilding`, `_attackDefensive` and `captureBuilding` call `StrikeRules.withoutMissilesAt` | none |
| `Perception`, `PerceptionTracker` (`fog_of_war.dart`) | rules | changed | the concealment filter (with fog on or off); the fast path | none |
| `DefensiveTower`, `FlakTower` (`models/buildings/`) | models | changed (small) | `performAutoAttack`, `stackAt`, `targetTile` skip the units concealed from the owner's side (an optional set parameter); `TurnService` is untouched | none |
| `EraRules`, `ResearchRules`, `MasteryRules`, `VeteranRules`, `TrainingRules`, `BuildRules` | rules | changed (small) | the era VI row, `visibleRivals` (skips concealed units) and `costOf` (a technology with `chapterCostShare` above 0 costs that share of the per-resource sum of the era's other technologies, 6.2.10); drag skip and carrying `hackedUntil`, `victoryTech`, `victors(state)` and `raceOf(state)` and `landStride(research)` in `ResearchRules`; `MasteryRules.hangarBonus(research)` and the sentence of the navy line in `effectText`; `lineOf` and `groupOf` rows for the new types; the wonder requirement and the silo limit (`TrainingRules`), `siloPerCity` and the landmark rules (`BuildRules`) | none |
| `DiplomacyRules`, `IncidentKind` | rules/models | changed | the call of `CovertRules.settle`; `covertIntrusion`, `cyberAttack`, `nuclearStrike`, `chemicalAttack` (the gas incident, 6.2.8) | enum values |
| `GameCommand`, `CommandCodec`, `executeCommand` | commands | changed | `Hack`; `StealTechnology(playerId, spyId, techId)` (stage 9: one codec case, one executor arm, one event-log case; the spy is an actor of the embarked guard and of `FogRules._actorPosition`); the optional field `covert` of `MoveUnit`; `UpgradeUnit(playerId, unitId)` (stage 16: one codec case, one executor arm and its place among the actors of the embarked guard, one event-log case, one arm of `FogRules._actorPosition`) | none |
| `CounterPicker`, `CovertModule`, `CyberModule`, `StrikeModule`, `UnitUpgradeModule` (stage 16, `agents/rule_based/unit_upgrade_module.dart`) | agents | new | see 6.5 | `AiMemory` (small) |
| `AiView`, `TrainingModule`, `FleetModule`, `AirModule`, `ResearchModule`, `tactics.dart`, `rule_based_agent.dart` | agents | changed (small) | `matchupPower`; counter picker calls; the stealth-strike bit in the damage cache key (missiles bypass it); `AirModule` reads the carrier anchor through `AirRules`; `ResearchModule` ranks the new technologies (K-20); `tactics.reachOf`, its copies and every route cut at `actionsLeft` read `MovementRules.strideOf`, `reachBudget` or `legEnd` (stage 14, Appendix A; a rival's land units are assumed at stride 2 in era VI); `AiView.researchRace` and, for `basic` and `advanced`, a derived spending reserve once only the AGI is left (`AiPlan.agiReserve`, read through `AiPlan.canSpend` by every module that pays, 6.5) and a top-threat rank for the leader of the race, an ally included, in `DiplomacyModule` (at `advanced` it leaves the alliance with that player in the round after its `agi_2` starts, and neither proposes nor accepts an alliance with a leader, 6.2.10 rule 10, D-39) with its libraries and universities first among the targets of `HuntModule` and `SiegeModule` (6.5); module pipeline entries; in stage 16 the candidate lists of `TrainingModule`, `FleetModule` and `AirModule` drop the hidden types, and `UnitUpgradeModule` runs after the building upgrades (`AgentSession.upgradeUnit`) | none |
| `AiProfile`, `AiLevels`, `ArsenalSkill` (`agents/rule_based/ai_profile.dart`) | agents | changed (small, **stage 0**, D-27) | the enum `ArsenalSkill` and the field `AiProfile.arsenal` (with `copyWith` and `sameDials` lines); every level gets its value in stage 0 and nothing reads it before stage 1; the getter `upgradesUnits` (`advanced` only) arrives with the module that reads it, in stage 16 | per difficulty level |
| UI: unit info, attack preview, tech tree, covert hint, cyber panel, notifications, `game_screen._known`, `stats_3d._standing` | flutter_app | new widgets, small changes | display of derived values; one line in `game_screen._known` and the standing panel read the filtered state; the three app switches of the building recipe; 51 unit models and icons (K-18), the AGI cards of the research view, the research-race badge and banner, the game-over title, the hangar and runway lines of the unit card, the walking distance of the unit card ("Walks 6"), the options-panel row, and in stage 16 the upgrade tile of the unit card, the filtered training lists and the army-overview need | none |

**Derived, not stored:** the concealed set, detection ranges, risk, matchups, counter lists, the hack drag, the interception factor, the carrier seats and the fuel anchor, the AGI cost, the research victors, the race, the victory itself, the land stride, the upgrade price, the hidden training entries and the list of upgradeable units. **Stored:** `exposedRound`
and `hackedUntil` (both written only when above 0), `hackedBy` (the author of the hack, D-70, written only when not empty) and `GameState.researchVictory` (written only when false). There is no `fallout` (D-26).

### 11.2 Data model and persistence

- **`UnitType`** values are appended at the end of the enum and the rows at the end of `UnitSpecs._byIndex`, in the same order
  (C-06). Each stage appends its own types when it merges (51 new types, 31 + 51 = 82 at the end), so the enum order is the merge
  order of the stages; the table of 6.3 lists the types by number. A test pins `UnitSpecs` length to `UnitType.values.length` and each
  entry's name to its type (exists or is added in stage 0). A second stage-0 test checks that every `UnitType` has an unlocking
  technology, because `canTrain` is true when no unlocker exists (`research_rules.dart:229`). The only per-type list of the agents
  is sized from `UnitType.values.length` (`training_module.dart:199`), so more types cost nothing there.
- **`BuildingType`**: six values are appended: `dataCentre` (stage 4), `laserDefence` (stage 6), `missileSilo` and `missileDefence` (stage 7),
  `manhattanProject` (stage 8) and `spaceCentre` (stage 14). Each is unlocked through the existing map `buildingRequiresTech` in
  `models/buildings/building.dart` (as `airfield` by `flight`); the Manhattan Project and the space centre are wonders through
  `landmarkTypes` (and `CityBuilding.cityLifeTypes`, whose constructor asserts membership). Buildings are saved by **name** with `id` and
  `level` only (`GameState._buildFromJson` looks the name up in an exhaustive `switch (buildingType)` without a default branch), so each new
  `BuildingType` needs one appended `case` there and one in each of `GameState.createBuilding`, `Building.create`,
  `TerritorySource.claimFor` and the map `BuildingSpecs` (read with `!`): one-line changes in conflict zones (coordination, or the
  table-driven refactor of Q-17). The whole recipe is Appendix A and 6.9. Units are saved by name too (`Unit.toJson` writes `type.name`).
- **`CombatCapability.exposedRound`** (an `int`, default 0) has **five touch points**, all next to `guardRound`: the field and `copyWith` of `CombatCapability`; `Unit.props` (which lists `combatCapability?.guardRound ?? 0`); `Unit.toJson` (`unit.dart:204-221`), written only when above 0 like `guardRound`; `UnitFactory.fromJson` (`unit_factory.dart:181`, read with `?? 0`); and the checksum of `GameRecorder` (`_unitKeys` at `game_recorder.dart:292` and the hand-written hash order at `:340-344`: the key `,"exposedRound":` is hashed after `guardRound`, only when above 0, in the order `toJson` writes it). A test asserts `GameRecorder.checksum(state) == GameRecorder.checksumOfText(state)` for a state with an exposed unit (the pattern of `test/recording_test.dart:120`). Because the value is written and hashed only when above 0, a game without exposed units serialises and hashes as today. The field lives on `CombatCapability`, which only armed units have (`Unit.isCombatUnit` is `combatCapability != null`): the unarmed stealth units `reconDrone` and `spy`, built as `CivilianBoat`, **can never be exposed**; they cannot attack, which is the main trigger, and an area hit only damages them (6.2.2 rule 6 states this).
- **`PlayerResearch.hackedUntil`** (an `int`, default 0) belongs in `props`, `copyWith`, `toJson` and `isEmpty` (N-03). `toJson` writes it **only when above 0**, exactly as it writes `giftEra` (only above 1) and `giftsPending` (only above 0) at `player_research.dart:90-99`, and `isEmpty` counts it. The recorder's checksum **does** hash research: `GameRecorder.checksum` hashes `state.toJson(withMap: false, withView: false, withUnits: false, withBuildings: false)` (`game_recorder.dart:96-101`) and `GameState.toJson` writes `'research'` (`game_state.dart:1335`). So a state without a hack serialises and hashes as today, and the determinism check stays identical; a state with a hack hashes differently on purpose. A test asserts `checksum(state) == checksumOfText(state)` for a state with `hackedUntil > 0`. **`PlayerResearch.hackedBy`** (D-70, a `String`, default empty) is stored next to it in the same four places and written **only when not empty**, so a state without a hack, and a save of a hack that stored no author, serialise exactly as before; `ResearchRules.advance` carries it through the rebuild for a player without a library like `hackedUntil`. **There is no migration and no compatibility code**: no saves of an older version exist (D-17).
- **Technologies** are code, not saved; `PlayerResearch.completed` holds ids as before.
- **`Technology.chapterCostShare` and `Technology.tradable`** are two plain `const` fields with defaults (0 and true; the class is not `Equatable`). `agi_1` has share 1 and `agi_2` share 2, both with an empty `baseCost` and `tradable: false`. `EraRules` scales only the technologies of `TechTree.standard` (the table `_scaled`); era VI is appended to `TechTree.standard` (one line, 6.2.4 rule 2), so its 39 ordinary technologies take that path with the cost factor 1500 of `EraInfo`, and the two AGI technologies take the share rule there, after the ordinary ones are scaled: the cost of a technology with a share is the share times the per-resource sum of the scaled costs of the other technologies of the era that have no share, and a technology of another tree costs what it says. **`UnitSpec.hangar`** (int, default 0; the carrier 5), **`runway`** (bool, default false; the transport plane true) and **`amphibious`** (bool, default false; the marines true) are constants of the table; `ActionError.noRunway` is a new value in `action_result.dart`. **The stride is not stored:** `Technology.landStride` (int, default 1; `exoskeletons` 2) is data, `ResearchRules.landStride(research)` takes the greatest value of the completed technologies (cached per set of completed technologies like `ResearchRules._bonusesOf` (`research_rules.dart:56`)), so a player that loses the library is at stride 1 again at once, and `Unit.maxActions` and `actionsLeft` keep their meaning of one pool for walking and work (ADR-013, A-36).
- **`GameState.researchVictory`** (a `bool`, default true) is stored: in `props`, `copyWith`, `toJson` (written **only when false**, the mirror of `fogOfWar`, which is written only when true, `game_state.dart:1347`) and `_buildFromJson` (read as `json['researchVictory'] != false`). `GameRecorder.checksum` hashes `state.toJson(...)` (11.2, `hackedUntil`), so a game with the default option serialises and hashes as today and a game with the option off hashes differently on purpose; a test asserts `checksum(state) == checksumOfText(state)` for it. `GameSetup.researchVictory` follows the pattern of `GameSetup.fogOfWar` (`game_setup.dart:92`, `:166`, `:179`) with the opposite default. **Nothing else of the research victory is stored**: who the victors are, the race, the winners and the AGI cost are derived from `PlayerResearch.completed` and the tree.
- **The unit upgrade stores nothing** (6.2.12 rule 10). `UnitSpec.successor` is a table value. The rank is derived from `CombatCapability.xp`, which the upgrade copies (`copyWith`); the health is the pair `currentHealth` and `maxHealth` of the same capability; the type, the actions and the numbers of the new
  unit are those of the successor's spec, so `Unit.toJson` (type name, health, `xp`) and `UnitFactory.fromJson` (`unit_factory.dart:168-180`, which rebuilds a unit from its type and puts health and `xp` back) need no change, and `GameRecorder.checksum` hashes the new unit like any other. The unit keeps its id, so
  `GameState.cargo`, the selection and the app's orders by id stay valid. **Not stored and not needed:** the chain, the price, the hidden entries. `ActionError` gets three new values (`noUpgradeBase`, `actionsSpent`, `cargoAboard`; 11.3) and the eight refusals of the upgrade are these three plus the reused `unitNotFound`, `notOwner`, `wrongUnitType`, `embarked`, `notResearched` and `notEnoughResources` (the list of 6.2.12 rule 2).
- **Not stored:** concealment, detectors, matchups, the AI's counter scores, the hack drag, the interception factor, the carrier seats and the fuel anchor, the AGI cost, the victors and the race, the upgrade price and the hidden training entries (derived each time). The concealed set is kept in a **last-value cache with one slot per side**, each slot valid for one identity of `state.units`, `state.buildings`, the research maps and the diplomacy and one `state.turn`, the same idea as `Territory.of`. It is correct because the state lists are never mutated, only replaced (`models/list_changes.dart`). How the set is computed is 11.4 (2).
- **No fallout** (D-26): the blast is instant, so the blast adds no field. `GameState` gets exactly one new field, `researchVictory` (above); the conflict zone of `game_state.dart` is otherwise only touched by the building recipe.
- **Replays and logs:** the three new commands (`Hack`, `StealTechnology` in stage 9 and `UpgradeUnit` in stage 16) are serialised by `CommandCodec`; the recorder works through the codec (no case per command), `GameEventLog` has a `default:` branch and gets one explicit case per command so the log names the hack, the theft and the upgrade.

### 11.3 Interfaces and commands

| Entry point | Change | Notes |
|---|---|---|
| `GameCommand` (sealed) | the three new commands `Hack(playerId, target)` (stage 4), `StealTechnology(playerId, spyId, techId)` (stage 9) and `UpgradeUnit` (stage 16, below); `MoveUnit` gets `covert` (default false) and is not a new command; `LeaveAlliance` exists today (`game_command.dart:222`) and is only used by a new caller (6.2.10 rule 10) | the sealed class makes the compiler list every `switch` that must handle a new command |
| `CommandCodec` | `type` string `hack`; to/from JSON; `MoveUnit.covert` written only when true, read with `?? false` | a second hack effect adds an optional field in the same way |
| `executeCommand` (`command_executor.dart`) | one switch arm `Hack c => CyberRules.hack(...)` | no end-of-round hook is needed for the hack |
| `GameEventLog` | one explicit case (it has a `default:` at `game_event_log.dart:67`) | the recorder needs nothing: it records through the codec |
| Round end: `TurnService.finishRound` -> `GameState.nextTurn` -> `withDiplomacyAged` -> `DiplomacyRules.endOfRound` (`turn_service.dart:81-96`, `game_state.dart:505` and `:1073`, `diplomacy_rules.dart:344`) | `CovertRules.settle` runs between `DealRules.settle` (line 347) and `TerritoryExpulsion.settle` (line 348): it decides which intruders are detected, moves them out through `TerritoryExpulsion.expel` (the one owner of the movement) and returns the state, the `Incident`s and the ids of the units it expelled; `endOfRound` hands the incidents to `_incidents` with the `overstays` and adds the ids to the set of units that were just moved out (they do not count for the border tension) | `nextTurn` is never edited; no generic `EndOfRound` is introduced; nothing decays or refills at round end. Covert **incidents are recorded only with deep diplomacy on** (`state.diplomacyDeep`, check at `diplomacy_rules.dart:349`, after the expulsion); with it off a detected intruder is only expelled. The existing `recent(kind, a, b, rounds)` helper in `_incidents` (`diplomacy_rules.dart:408`) is symmetric, so the directed per-pair window (the one key of 6.2.3 rule 3) is a predicate of its own |
| Tower, fortress and flak fire (`DefensiveTower.performAutoAttack`, `FlakTower.performAutoAttack`; called from `TurnService._processTowerAttacks`) | skip concealed targets inside the tower classes | `turn_service.dart` stays as it is; a unit hit by an area effect is exposed instead (6.2.2 rule 8) |
| `MoveUnit` | new optional field `covert` (D-23 of this document); only a covert move of a unit with `stealth` asks `TerritoryRules.closedLand(state, unit.ownerID, covert: true)`; the path finder's blockers leave out the units concealed from the mover's side (the target tile answers free), the movement rule checks the tiles of the route for a concealed enemy unit and stops the mover on the last free tile (the bump), and it calls `CovertRules.checkPath` after a covert move across closed land; every existing caller is unchanged | the backend decodes the field through the codec like any other; a bump is a successful move that ends early, so no refusal reveals a unit |
| `Attack` | unchanged command; target selection from the attacker's side (`ActionError.nothingToAttack` when it sees none); expendable consumption; splash (the units of the players the attacker is at war with; the nuclear blast hits all); the stealth strike; a missile's damage against a building takes the interception factor in `CombatRules.damageToBuilding`; an attack with a `gas` unit and the nuclear blast book an incident through a `DiplomacyRules` helper next to `recordCityTaken` (`diplomacy_rules.dart:148`), deep diplomacy only | |
| `TrainUnit` | unchanged; `TrainingRules.trainUnit` (`building is! UnitTrainer` gives `cannotTrain`, so the missile silo is a `UnitTrainer` class) gains the wonder requirement of nuclear warheads (`ActionError.wonderMissing`) and the silo limit of missiles (`ActionError.siloLimit`); `ResearchRules.canTrain` stays the technology predicate | |
| `StealTechnology` (stage 9) | new sealed `GameCommand` `StealTechnology(playerId, spyId, techId)`; `CommandCodec` type `stealTechnology` with `spyId` and `techId`; `executeCommand` arm that checks the preconditions of 6.8 idea 2 and applies `TechTradeRules.apply`, with `c.spyId` among the actors of the embarked guard (`command_executor.dart:13`); `GameEventLog` case "stealTechnology"; `FogRules._actorPosition` arm for `spyId`; the AI sends it with `s.issue` | a refusal reuses the existing `ActionError` values (`techTradeInvalid` for the answer of `TechTradeRules.problem`, the unit errors for the spy); no new value |
| `UpgradeUnit` (stage 16) | new sealed `GameCommand` `UpgradeUnit(playerId, unitId)`; `CommandCodec` type `upgradeUnit` with `unitId`; `executeCommand` arm `UpgradeUnit c => UnitUpgradeRules.upgrade(state, c.playerId, c.unitId)` and `c.unitId` among the actors of the embarked guard (`command_executor.dart:13`); `GameEventLog` case "upgradeUnit rider -> dragoon"; `FogRules._actorPosition` arm (`fog_of_war.dart:811`); `AgentSession.upgradeUnit` | the UI uses the existing `GameController.dispatch` (`game_controller.dart:127`), so `GameStateNotifier` (a conflict zone) gets no method; `TrainUnit` is untouched: the lists hide replaced types, the rule does not refuse them |
| REST / backend | `backend_service` decodes commands with `CommandCodec.fromJson` (verified), so `Hack`, `StealTechnology` and `UpgradeUnit` need no change there; `getState` returns `currentGameState.toJson()`, the real state | a trusted, omniscient interface like the recorder; Q-19 asks whether a per-player state is wanted |
| `ActionError` | new values `hackUnavailable` (the actor has no data centre or lacks `cyber_warfare`), `hackCooldown`, `notOnline` and `hackTargetInvalid` (the existing `notEnoughResources` is reused for the cost); `siloLimit` and `wonderMissing` (training); `noUpgradeBase`, `actionsSpent` and `cargoAboard` (the unit upgrade, stage 16); the existing `nothingToAttack`, `occupied`, `cityLimit` (at most `siloPerCity` silos in a city area, checked next to the university limit in `BuildRules.zoneError`) and `alreadyBuilt` (a wonder) are reused | one place for messages (`action_result.dart`); `noRunway` (text "Needs an airfield") joins them in stage 13 and `boatFull`, `notAdjacent` and `borderClosed` are reused by the helicopter and the plane |
| Game end: `GameState.isGameOver`, `winnerIds`, `victoryKind` | one more derived branch (11.4); the game-over dialog (`flutter_app/lib/ui3d/hud/game_over_3d.dart`) names the reason from `victoryKind` | no command and no event: the end is derived from the state that the commands produce; recorder and replay need nothing |
| Set-up option | `GameSetup.researchVictory`, `SetupOption.researchVictory`, `SetupOptions.researchVictory`; `GameStateNotifier.setResearchVictory(bool)` mirrors `setFogOfWar` (`game_state_notifier.dart:121`) | a set-up choice made before the game, not a game command; the options panel shows the row in the free game only (C-14) |
| `StartResearch` | unchanged; `agi_1` and `agi_2` are two ordinary researches whose cost is `EraRules.costOf` (the whole payment at the start of each stage, the existing rule of `ResearchRules.startResearch`) | a payment is at most `Resource.maxAmount` = 999 999 999; `agi_cost_test` pins it (6.2.10 rule 2) |
| `Embark`, `Disembark` | unchanged commands; `NavalRules` answers `ActionError.noRunway` for a transport with a runway away from an airfield and leaves an amphibious unit one action fewer | the unit panel (`flutter_app/lib/widgets/unified_action_panel.dart`) already shows the `ActionError` text |
| `MoveUnit` and every command that spends actions | unchanged; `MovementRules.moveUnit` charges `ceil(steps / stride)` actions for a path and compares `actionsLeft x stride` with the Manhattan distance; building, harvesting and engineering spend actions as before | the codec and the executor need nothing; the reach of a unit is a function of its owner's research (D-34) |
| `Propose`, `Respond` (deals) and the theft of stage 9 | a technology that is not `tradable` is refused by `TechTradeRules.problem` | `TechTradeRule.notTradable` |

### 11.4 Determinism, performance and platform constraints

- **Determinism.** Detection, the drag skip, interception, splash, the blast, the carrier seats, the stride, the AGI cost, the research victory, the unit upgrade (which draws no id either) and the counter table use no `GameRng` draw. The drag skip is
  an integer function of the round and the drag. Iteration order over units follows list order. A new `UnitType`'s id counter
  behaviour is that of every unit (`GameRng.idCalls` unchanged for rules that train). **Stage-0 pull requests are pure refactorings
  and pass `tool/determinism_base_vs_head.sh` with identical output; content pull requests change the game on purpose and say so
  in their description** (C-03, D-17).
- **Performance.** (1) `Perception.of` and `PerceptionTracker.of` have a **fast path**: when no unit in `state.units` has
  `spec.stealth` (one O(units) scan cached as the last value) they return what they return today (**the same state object** with fog off, the same fog state with fog on). (2) With stealth
  units the work must stay bounded, because the tracker is asked after every command and the AI asks many times a turn. The
  concealed set is computed **outward from the stealth units**, not incrementally from `ListChanges`: for each stealth unit (S is
  small) look at the tiles within the largest detection range for its medium (r; at most 12 with the proposed numbers of 6.3: the `awacs` base 8 with `radar` +1 and `aesa_radar` +3, 11 against a target of signature 1)
  through the existing tile indexes, that is `CombatRules.unitPlacesAt` (`combat_rules.dart:85`) for detector units and the building
  tile index (`CombatRules.buildingAt` reads it) for detector buildings, and test the detectors found there. The cost is O(S x r^2),
  independent of the number of detectors, and needs no incremental state. **As built (PR 2.2):** one scan of a state works out **which players** found each stealth unit (every detector credits its owner), and the concealed set of any side is derived from it and kept per side, so a state is scanned **once for all its viewers** (the gate `perceptionScans / commands` at most 1 then holds for a fixed program that alternates owners, which a scan per side did not: 1.59 measured) and the last four states are kept (the real state and the ones the agents see are asked in turns); a viewer that asks again gets the same set, so the identity-keyed caches downstream keep hitting. The text that follows is the first design, a cache with one slot per side. The result is a **last-value cache with one slot per side** (review of 2026-12-21, finding 11): a small map keyed by the side (`Vision.sideOf`) whose entries are valid for one identity of
  `state.units`, `state.buildings`, the research maps and the diplomacy and one `state.turn`, and which is cleared when any of them changes. One slot is not enough, because within one command the set is asked for several sides: the acting AI's perception, the human's side (`game_screen._known`, while the app draws),
  the mover's side (the blocker set of the path finder) and, at the round end, every tower owner and every land owner in `CovertRules.settle`; with a single slot each change of side would compute the set again and return a **new** filtered list, so the identity-keyed caches downstream would miss. When nothing changed the
  **previous filtered list of that side is returned** (same identity), so the caches downstream that are keyed by identity (`CombatRules._unitsByTile`
  has four slots, `combat_rules.dart:155`; the path-finder contexts; `AiView`'s incremental visible-enemy lists) keep hitting. A
  filtered list is a different list per viewer; it is noted with `ListChanges.replaced` only where that note's same-length rule holds (a
  lost note only costs one full comparison). `ListChanges.between` is **not** the basis, because it returns null when the lengths differ
  (a unit appeared or died, A-27), the set also changes at the round change (`state.turn` passes an `exposedRound`) and when
  `Vision.sideOf` changes (an alliance or a sight-sharing deal), and with fog off `PerceptionTracker.of` has no incremental path at all
  (`fog_of_war.dart:349` returns the real state). With fog on the tracker keeps its incremental sight follow and applies the filter as the
  final step. (3) `Perception.of` computes the same set from scratch; the tracker's `check` mode asserts that both agree (C-11; Appendix C).
  N-02b gives the budget for a game with stealth units on both sides (counters), and stage 2 measures it with the bench scenario `save-stealth`.
  (4) `CounterPicker` is O(candidates x roles) per training decision (at most 82 x 19), negligible next to the existing pathfinding.
  (5) The path finder gains one cache dimension, the effective covert flag (eight context slots per owner, one bit in the route and
  in the reach key), and only a covert move uses the second half. Its blocker predicate (`_Context`, `path_finder.dart:996-999`)
  leaves out the units concealed from the mover's side: `StealthRules.concealedFrom(state, Vision.sideOf(state, unit.ownerID))` is read once
  per context and only when a stealth unit of a player at war with the mover stands on the map (the fast path of (1)), so a game
  without stealth units builds the contexts it builds today. Because the concealed set also depends on the research maps and on
  `state.turn` (an era gift can complete a detection technology in mid-turn), `_Context._sameWorld` (`path_finder.dart:907`), which
  compares units, buildings, diplomacy and map, compares those two as well, and a context whose concealed set is not empty does not take over the previous blocker set through `_sameBlockers` (`:1079`; 6.2.2 rule 10). `PathFinder.blocked` (the target-tile check of
  `MovementRules.moveUnit`) reads the same set, so it answers free for a concealed unit; the fourth cache, `_failedTargets`
  (`path_finder.dart:206`, keyed by target and kind of unit, no owner), only chooses how large an enclosure is looked at, never an answer
  (the enclosures live in the context, which is per covert flag), so it needs no covert bit. (6) The performance gate of N-02 (work
  counters decide, wall-clock advises) runs a fixed set of calls on a stealth-free save and, in the stages with stealth units, on a save with stealth units on both sides, and gates per-call ratios, not the totals of games that differ. (7) **The research victory** adds one branch to `GameState._gameOver`, which `isGameOver` asks before every command. Its last-value cache (`_lastGameOver`, `game_state.dart:984`) keys on the round, the roster, the homeless counts, the diplomacy, the buildings and the owners if they were asked; it gains the value of `researchVictory` and the **identity of the `research` map**. A state's research map is replaced when a research starts or ends, a mastery is bought, a hack lands or the round ends, and not by a move, a hit or a harvest, so the cache keeps hitting between those events; `research_victory_test` of stage 15 counts the runs of `ResearchRules.victors` over a sequence of moves, hits and harvests (none) and over a research start (one), and the performance gate of stage 15 (N-09) measures it through `gameOverRuns` and `victorsRuns`; Appendix C keeps the reading of the code. `ResearchRules.victors` is O(players) and runs only when the key changed; with the option off the branch is skipped. A game with nobody at `agi_2` pays one more identity comparison per command (N-09). (8) **The carrier seats** (`AirRules.carrierSeats`) are computed only for an owner that has a carrier (one check of a list cached per units list), walk the aircraft that are not within range of an own airfield in id order against the carriers in range (O(aircraft x carriers), both small) and are cached as a last-value record keyed by the identities of `state.units` and `state.buildings` and the owner's navy level (6.2.9 rule 4); a game without a carrier gives the old `AirRules` results (a stage 12 test). (9) **The stride** is read where `PathFinder.reachable` and `path` are asked, which is the hot path of the AI. `ResearchRules.landStride` is cached per set of completed technologies (an `Expando`, the pattern of `ResearchRules._bonusesOf`; one lookup per query), the conversion is integer arithmetic (`(steps + stride - 1) ~/ stride`), the effective stride (1 or 2) is one more small integer in the reach key (`_ReachKey`; the route memo needs none), and a player without `exoskeletons` builds the keys it builds today; stage 14 is held to the stride bounds of its exit criteria (K-26): `reachNodes` of the same fixed reach queries on a state in which the owner **has** `exoskeletons` at most 4.5 times the same state without the technology (`calls-stride` against `calls-stride-off`), and a guard on the 256-tile search window.
- **Unit upgrade (stage 16).** `UnitUpgradeRules.check` is O(own buildings) per unit and `replacedIn` O(1) per type; the unit card asks it for the selected unit only, the army overview once per state for the idle units, and the AI for its idle units at `advanced` (at most 4 upgrades a round),
  so nothing needs a cache. The performance gate of N-02 holds in stage 16 (no counter above its bound).
- **Platform.** No `dart:io`, no new package, integers and doubles only (web arithmetic: the drag skip uses integers; the
  matchup uses doubles in a multiplication as the existing damage does).
- **Neural network.** The features divide by constants (`era / 5` at `features.dart:182` and the rival era over 4 at `:316`, the share of completed
  technologies of the player's era from `TechTree.standard` (`features.dart:178-183`), the technology-difference counts
  (`features.dart:393-410`) and `completed.length / 59` in `observation.dart:55`). With era VI and 122 technologies these would
  leave `[0, 1]` or change meaning. Stage 0 **freezes** them. The era inputs read the **live** `EraRules.eraOf` (`features.dart:159` for the own era,
  `:305` and `:316` for each rival), which follows `ResearchRules.eraUnlocked`, so its answer moves when a technology is added to an
  era (the 22 new technologies of eras I to V move the thresholds, K-19) or when era VI exists; a clamp alone would not hold it. Stage 0
  therefore adds `_legacyEra(completed)`: the rule of today (a constant list of the 59 legacy technology ids, the legacy key technologies
  and `ceil(0.6 x legacy size of the previous era)`, that is **8, 9, 7 and 7 to open eras II to V**) applied to the completed set restricted
  to those ids. Its result is **at most 5** (the legacy `maxEra`), so a player that has all it takes to open era VI still reads as era 5, and
  it is used for the own and for every rival's era; the technology shares and difference counts run over the same 59 ids and
  `observation.dart` divides by 59. So the network sees exactly what it saw before at every later stage; **no input size changes** (C-04).
  A golden-vector test (existing states give today's vectors) stays valid in every stage; it holds one state exactly at a threshold, one
  with 7 of the 11 legacy era IV technologies and the key technology (whose live era would change when `machine_guns` joins era IV), and one
  at the V -> VI boundary of the legacy rule (7 of the 11 legacy era V technologies, `radar` among them), which must give era 5. The features
  read the agent's perception state, so concealed units are as invisible to the network as to the rule-based AI; the network's own inputs are
  frozen (N-05; the score inputs only for the own total, D-43) and nothing else changes.

### 11.5 Architecture decision records (ADR)

#### ADR-001: A role per unit and one counter table

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** Combat knows only domain factors, and four places read them (`CombatSystem.attackDamage`, the preview in `AttackBreakdown`, `tactics.dart` and `air_module.dart`). Counters must be balanceable in one place.
- **Decision:** `CombatRole` enum on `UnitSpec`; `CounterTable.matchup(attackerSpec, defenderSpec)` multiplies the domain factor
  and the role factor and caps at 2.5. All four readers call only `matchup`. Stage 0 moves them to `matchup` with an empty table
  (identical behaviour); stage 1 fills the table.
- **Consequences:** + one balance surface, a test of the table's shape, the AI reuses it, preview and damage cannot drift (a new
  test). - one more field per unit; a 19 x 19 role table to keep sane (tool `counter_matrix`).
- **Alternatives:** A-01, A-02.

#### ADR-002: Capabilities on `UnitSpec`, rules never switch on `UnitType`

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** The class comment promises "one `UnitType`, one `UnitSpecs` entry". More abilities would otherwise mean `switch`
  statements in rules, AI and UI.
- **Decision:** `role`, `stealth`, `detects`, `expendable`, `splash`, `missileClass`, `hangar`, `runway` and `amphibious` are fields with defaults; code that needs a
  property reads the field. A field arrives with its first reader (`hangar` is read by `AirRules` in stage 12, `amphibious` by `NavalRules` in stage 12 and `runway` in stage 13); there is no `autonomous` field, because the drones are ordinary units (6.2.7).
- **Consequences:** + a unit is data; + the AI is generic. - `UnitSpec` grows (it is a constant table, cheap).
- **Alternatives:** A-15 (class hierarchy), per-type switches.

#### ADR-003: One concealment predicate, applied at one choke point, the perception

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** The UI, every agent, the border code, tower fire and combat all need "is this unit seen by player P?". Today fog of war is the only filter and it is bypassed with fog off (`Perception.of`, `PerceptionTracker.of` and `game_screen._known` return the real state).
- **Decision:** `StealthRules.concealedFrom(state, side)` returns the ids of the units concealed from a side. The **side is passed in**
  (callers use `Vision.sideOf`), so the function stays pure over its arguments and is testable without fog or a perception.
  `Perception.of` and `PerceptionTracker.of` return a copy of the state without those units, with fog on or off, and the same state when
  none is concealed (D-18). Rules that act on the real state (target choice, tower fire, the path finder's blockers, `EraRules.visibleRivals`) call `StealthRules.isConcealed`
  or `concealedFrom`. The set is computed outward from the stealth units (11.4 (2)) and cached as the last value, keyed by the identity of
  units, buildings, research and diplomacy, the turn and the side.
- **Consequences:** + one source of truth and one choke point; + a pure function is easy to test and to use in the UI risk hint;
  + the AI needs no filter of its own. - the cache is correct only because state lists are replaced, never mutated (verified in
  `models/list_changes.dart`); the fast path and a test over seeded games guard it. - the REST `/state` stays omniscient (Q-19).
- **Alternatives:** computing in each consumer (drift, C-11 risk); storing a `concealed` flag per unit (stale after movement); a
  filter in `AiView` (A-13 in spirit, and the 66 direct reads would bypass it).

#### ADR-004: The AI picks units with `CounterPicker` and reads the perception as it is

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** 30 files of the AI read the world through `AiView` (2332 lines) and 66 places read `state.units` directly; changing each is not viable.
- **Decision:** (1) No AI-specific concealment code: the session state already is the perception (ADR-003). (2) The three modules
  that choose a unit type call `CounterPicker.rank(view, profile, candidates)`. (3) Strength comparisons for war decisions use
  `AiView.matchupPower` (new), while `strengthOf`/`powerOf` stay unchanged for the network. (4) New behaviours are new modules; new
  logic does not grow `AiView` (new code goes into new files and extensions).
- **Consequences:** + small, testable changes; + the network is unaffected. - the AI forgets a concealed unit the moment it
  disappears from the perception (Q-12 is answered: forget, recommendation adopted for stage 5).
- **Alternatives:** A-13 (cheating), a rewrite of `AiView`, a filter inside `AiView`.

#### ADR-005: The hack is timed, and its drag is derived

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** A research malus must be reproducible and cheap, with no random draw and no round-end hook (`nextTurn` is in a conflict zone).
- **Decision:** One stored value, `PlayerResearch.hackedUntil` (and, since D-70, the author `PlayerResearch.hackedBy` next to it; neither is read by the drag). The drag is derived while `state.turn < hackedUntil`
  (300 per mille times one minus the victim's resistance). A research tick is skipped when `(round * drag) ~/ 1000 > ((round - 1) *
  drag) ~/ 1000`. A new hack refreshes `hackedUntil`; the cooldown is per target (D-21). There is one hack kind and `Hack` carries no kind (further kinds are not built, D-26).
  `hackedUntil` is written to JSON only when above 0, like `giftEra` and `giftsPending` (`player_research.dart:90-99`); `hackedBy` only when not empty.
- **Consequences:** + deterministic, replayable, no accumulator state, no decay step; + a game without a hack serialises and hashes as today (the recorder hashes research through `state.toJson`, 11.2); - hacks do not stack (intended, A-22).
- **Alternatives:** A-05, A-06, A-22.

#### ADR-006: Missile defence is a stateless damage factor

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** A defence that "uses up" interceptions needs state on a building and a refill step in the round end; the tower fire does not offer a hook that avoids a `GameState` change (to be checked in stage 7 and, if one exists, noted in Appendix C). A missile also attacks buildings (a tower, a fortress, a silo), and those attacks do not go through `CombatSystem.attackDamage`: `CombatRules.damageToBuilding` computes them, for the attack and for the preview.
- **Decision:** `StrikeRules.interceptionFactor(state, target, missile)` multiplies a missile's damage by 0.65 (class `cruise`) or 0.85 (class `ballistic`) for each battery covering the target, at most four; a flak tower counts as a weaker battery against cruise missiles and the `laserDefence` building is a battery of its own class: it answers both classes with x0.80 (cruise) and x0.90 (ballistic) within radius 3 (D-22; the numbers are in 6.2.6 rule 6). The factor is applied in **both** damage functions, `CombatSystem.attackDamage` (a unit target) and `CombatRules.damageToBuilding` (a building target; it gets the target building as an optional parameter), so the preview and the attack agree. The silo is a `UnitTrainer` class; `StrikeRules.withoutMissilesAt(state, position)` removes the missiles standing on a tile and is called by `_ramBuilding`, `_attackDefensive`, `captureBuilding` and the blast, so a captured or destroyed silo takes its missiles with it. Nothing is stored. The strike of the missile submarine (D-32, ADR-012) is the attack of a ship with a `missileClass`: it takes the factor through the same two functions (a unit target and a building target) and has no silo, no tile to lose and no `withoutMissilesAt` call; the `icbm` is trained at the same silo and is a missile unit like the others.
- **Consequences:** + a pure function, trivial to test, no building state, nothing to refill; - no hard saturation: a volley is reduced in proportion, and the counter is numbers and destroying the battery first; - four call sites of `withoutMissilesAt` (a test per site).
- **Alternatives:** A-07, A-20, A-28 (superseded in part by D-32).

#### ADR-007: No switches: content goes live when it is merged

- **Status:** Accepted (owner decision D-17)
- **Date:** 2026-12-20
- **Context:** The user asked to avoid every on/off switch and any compatibility layer (there are no saves) and to build new units and research straight into the central game. `TechTree.standard` is a `static const` used as a default parameter in about forty places, so a per-game technology gate would not even reach the code that needs it.
- **Decision:** No feature flags, no `implemented: false` gating, and no `GameSetup` option for unfinished content (the one option of this concept, the research victory of ADR-011, is a game rule). A stage is a series of pull requests; **stage 0 is pure refactoring** (identical in the determinism check), and each later pull request adds content that is complete in itself: every unit comes with its unlocking technology (a test), every technology with its effect or unit. Content pull requests change the game on purpose and say so in their description. A rollback is a revert of the pull requests of a stage.
- **Consequences:** + no switch code and no branches to delete later; + one code path to test. - a balance mistake is live at once: the exit criteria (the balance tools of 16 and 17) run before the merge.
- **Note (added with D-29):** the one `GameSetup` option of this concept, the research victory (C-14, ADR-011), is a game rule that the owner asked for, like fog of war, and not a switch for unfinished content; ADR-007 is about the latter.
- **Alternatives:** A-19 (flags, gating and old-save compatibility), A-16.

#### ADR-008: No new `StrategyKnobs`, no new features for the network; one skill dial for the rules AI

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** The fourteen knobs (`StrategyKnobs.count`) are what the network sets; the features are what it sees; both are sized and stored.
- **Decision:** The one new difficulty parameter is `AiProfile.arsenal` (`ArsenalSkill`: none, basic, advanced); it is a difficulty gradient like `TacticsLevel`, not a switch (D-20). Everything else is a constant of the new modules (never `AiHandicap`, which holds start advantages). The enum and the dial are created in stage 0 with a value for every level and no reader (D-27), so later stages compile alone. Features are only frozen (stage 0).
- **Consequences:** + saved weights stay valid (C-05); + one line per level. - the network cannot learn the new content (documented, Q-05).
- **Alternatives:** A-11, A-12.

#### ADR-009: Covert use is a flag of the move command

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** ConceptBorder reserved "a crossing capability on `UnitSpec` and one more cache dimension". The path finder is called 47 times by the rule-based AI and caches contexts per owner and layer (`path_finder.dart:919-933`); the app sends travel orders through `MoveUnit` as well. A capability that applied to every move of a stealth unit (D-19) would let all of them cross at peace. Separately, the path finder's blockers are the units of players at war (`path_finder.dart:996-999`): a concealed unit that blocked would make a refusal reveal it, and one that was routed around would show where it is not.
- **Decision:** `MoveUnit` gets `covert` (default false, written by the codec only when true). The flag takes effect only for a unit with `spec.stealth != null`; then `TerritoryRules.closedLand(state, player, {bool covert = false})` closes only the tiles that hold a building of the land owners. `PathFinder.path` and `reachable` get an optional `covert` (default false). The path finder keys its contexts (8 slots per owner), routes (`kind + 8`) and reach searches (one bit) on the effective flag. **Detection never decides which land is closed; it decides only which units block** (the blocker predicate leaves out the units concealed from the mover's side, the target tile answers free, and the movement rule stops the mover on the last free tile with both units exposed) **and the round-end consequences** (incident, expulsion, the check of a passed path).
- **Consequences:** + no incident by accident, only a caller that asks can cross; + the cache key is exactly what the query used; + the replay carries the decision in the command; + no refusal and no route reveals a concealed unit. - one more field on a command that many callers build (the default keeps them unchanged); - the UI has to offer the choice (6.4); - the path finder's signature grows by an optional parameter, and its context must also notice a change of the research maps and the turn (11.4 (5)).
- **Alternatives:** A-21, A-23, A-26.

#### ADR-010: Scenario-neutral roster: content goes into the central game, scenarios stay data

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** The scenario engine (ConceptScenarioEngine) lets a scenario choose a start era and a seeded research set (D-81, `EraPresets`) and bans no unit, technology or building (`ConceptScenarioEngine.md:133`). The user asked that no unit is unlocked or locked per scenario and that the units that make the scenarios from Rome to the present plausible are added to every game (D-24, 6.10). `TechTree.standard` is a `static const` default parameter in about forty places, so a per-scenario roster would not reach the code that needs it (ADR-007).
- **Decision:** The central game gets the units and technologies the scenarios need: the historic ladder with its aircraft ladders and the units of D-32 and D-33 (82 unit types in all) and 22 technologies of eras I to V (D-28), merged in stages 1, 2, 7 and 9 to 13. A scenario file stays data; this concept changes no scenario file and only tells the scenario session the new unit and technology ids. The only new combat role is `gas`; every other new unit takes an existing role (A-29).
- **Consequences:** + one roster to balance and one code path; + a scenario needs no code. - the thresholds to open eras II to VI move (to 9, 10, 8, 11 and 13) and so do the seeded research sets of the presets (K-19: the scenario session is told before stages 1, 2, 7, 9, 10, 11, 12 and 13 merge); - a unit that does not fit a scenario stays in it, by design; - the network's era inputs are frozen to the legacy rule (11.4).
- **Alternatives:** A-24, A-19.

#### ADR-011: AGI as two era VI technologies with a derived victory

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** The owner wants the research path to end in a victory: the AGI, after the last chapter is researched completely, costs three times the chapter, ideally in two stages, and the last stage is the research victory; on by default, switchable only in the free game (D-29). The code decides the end of a game from the state alone (`GameState._gameOver`, no stored winner) and caches the answer as a last value because `isGameOver` is asked before every command; `EraRules` has one row per era with a threshold, `eraOf`, `EraPresets` and the key-technology table; a technology costs its base cost times the factor of its era; and the library and university rules already erase knowledge or a running research when those buildings are lost (`ResearchRules.advance`, `research_rules.dart:493-505`). ADR-007 forbids switches for unfinished content; this option is a rule the owner asked for, like fog of war (C-14).
- **Decision:** (1) **Two technologies of era VI**, `agi_1` and `agi_2`, branch science, `agi_1.requires` all 39 other technologies of the era and `agi_2.requires` `agi_1`; there is no seventh era (A-31). (2) **The cost is derived** by `EraRules.costOf` from `Technology.chapterCostShare` (1 and 2): the share times the per-resource sum of the era's technologies that have no share, so the two together are exactly three times the chapter and a balance change in era VI moves them with it; `baseCost` stays empty; a pin test shows the sum and that each payment is at most `Resource.maxAmount`. Both sit at the top of era VI's time band (no new time rule). (3) **The victory is derived** in `GameState._gameOver`: after the conquest tests, `researchVictory && ResearchRules.victors(this).isNotEmpty`, where the victors are the players still in the game with `ResearchRules.victoryTech` (`'agi_2'`) completed; `winnerIds` returns the victors only for a research ending, so an ally of the victor does not win (D-36; the conquest branch keeps its alliance rule); `victoryKind` is a derived getter; several victors of one round all win. There is no stored winner (A-32), no victory building and no command. (4) **The option** `GameState.researchVictory` (default true, written to JSON only when false) is set through `GameSetup`, `SetupOption` and `SetupOptions` exactly like fog of war; every scenario hides it and starts with it on. (5) `Technology.tradable` (false for both) is read by `TechTradeRules.problem` and by `EventRules.pickFind`, so a deal, a theft and a find site refuse them. (6) The cache key of `isGameOver` gains the option and the identity of the `research` map (11.4).
- **Consequences:** + one stored bool, no new command, no new `BuildingType`; + the cost follows the balance of era VI by itself; + the library and the university are the natural counterplay (a lost library erases `agi_1`, a lost university the running stage; `advance` checks the library first, so a library lost in the round `agi_2` would finish means no completion); + a default save and checksum are unchanged; the neural self-play code reads `isGameOver` and `winnerIds` generically (`agents/neural/game_env.dart:100`, `episode.dart:140`) and needs no change. - a payment of about 0.85 M and about 1.7 M of wood per resource (an estimate, D-46) must be in store at once (K-21); - `isGameOver` is a hot path whose key changes, and four files of the scenario session change by one line (K-22, N-09); - an AI that never hoards cannot win, so stage 15 gives it a spending reserve (6.5); - an ally can win away the game, so an alliance no longer protects anyone from an ally's AGI (the AI ranks every player that runs `agi_2` as the top threat, an ally included, 6.5).
- **Alternatives:** A-31 (a seventh era), A-32 (a stored winner, an AGI building) and the victory as a scenario objective (rejected: ConceptScenarioEngine D-03, and "orbital strike and space victory" in 6.8).

#### ADR-012: The sub-launched strike is the submarine's own attack

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** The owner's reference list has a ballistic missile submarine (D-32). Missile units never move or board (6.2.6, D-26); a launch command, stored cargo or an air-domain passenger on a water unit would each be a new mechanism with state and an AI problem (A-33). The stealth core already knows that a submarine is concealed until it attacks and is exposed for two rounds after it (`exposedRound`), and the strike rules already know a `missileClass` and the interception factor (ADR-006).
- **Decision:** `missileSubmarine` is an ordinary armed stealth ship (attack 26, range 12, `missileClass` cruise; proposal). Its strike is its ordinary `Attack`; `StrikeRules.interceptionFactor` reads the class from the attacker's spec, so batteries reduce it against a unit and against a building alike; there is no silo, no cargo, no launch command and no new state beyond `exposedRound`. It never fires a nuclear warhead (the warhead stays at the silo with the Manhattan Project). The ICBM stays a missile unit at a silo (range 50, ballistic class, conventional only; D-36 answer 4).
- **Consequences:** + no new command, state or AI module: `CounterPicker` and `StrikeModule` treat it as a ship with a long range; + counters exist (destroyers and sonar, the nuclear submarine, missile defence, the two rounds of exposure). - a reusable, stealthy range-12 strike is strong (K-24: the attack of 26 is the first number to cut); - `CombatSystem.attackDamage` must read `missileClass` for an attacker that is not expendable (test `missile_submarine_test`).
- **Alternatives:** A-33 (missile units as cargo), a launcher flag in the silo logic, A-28 (superseded in part by D-32).

#### ADR-013: The stride is derived from the owner's research and applied where paths are found

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** The owner wants every land unit, the settler and the farmer included, to walk at least twice as far with the exoskeleton (D-34). `actionsLeft` is one pool for walking and for work (`movement_rules.dart:83`, `build_rules.dart:430`, `harvest_rules.dart:40`, `engineering_rules.dart:42`), the stored `maxActions` is refilled every round (`unit.dart:157`, `game_state.dart:1141`), and the reach is read as a budget in about 25 places.
- **Decision:** A technology field `Technology.landStride` (int, default 1; `exoskeletons` 2); `ResearchRules.landStride(research)` is the greatest value among the completed technologies (derived, cached per set of completed technologies). `MovementRules.strideOf(state, unit)` is that value for a land unit that walks (not embarked, not the virtual tower) and 1 for everything else. `PathFinder.reachable`, `PathFinder.path` and `MovementRules.moveUnit` apply it: the budget is `actionsLeft x stride` steps and the cost charged is `ceil(steps / stride)` actions, so a caller that passes `actionsLeft` and compares a cost with it gets the doubled reach unchanged; the direct comparisons that bypass the path finder (`manhattanDistance(...) > actionsLeft`) call `MovementRules.reachBudget(state, unit)`. The stride is a field of the path finder's reach key (`_ReachKey`), because a context survives a change of research (`_sameWorld` does not compare it); the route memo holds no budget and needs none. The cost of a walk of `steps` steps is `MovementRules.walkCost(state, unit, steps)`. Work costs are untouched. The AI reads `strideOf` for its own units and assumes stride 2 for the land units of a rival in era VI (the era is read through `EraRules.visibleRivals`; the rival's research is hidden).
- **Consequences:** + nothing is stored and nothing is undone when the library is lost (the stride is 1 again at once); + building, harvesting and engineering stay as they are; + most callers change nothing. - a finite list of direct comparisons must be changed (Appendix A); - the reach key grows by one field; - the doubling holds per move command (two commands of one tile cost two actions: nothing is stored to carry a half step), which is how the player's click and the AI's and the autopilots' moves already work; - the AI's guess for a rival can be wrong; - the tempo of the late game changes (K-26).
- **Alternatives:** A-35 (a doubled pool), A-36 (a raised stored `maxActions`).

#### ADR-014: The unit upgrade path is one field and one command, not an evolving unit

- **Status:** Proposed
- **Date:** 2026-12-21
- **Context:** The owner wants older units to stay worth having (D-37): a unit is upgraded to its successor for half of the price difference, keeps its rank and its share of health, and the lists hide what the successor replaces. The code today: `UnitSpecs` is a constant table read by type (`unit_spec.dart:95`)
  and nothing converts a unit; the per-resource price of a unit is a row of its trainer's table, not of the spec (`barracks.dart:11`, `harbour.dart:51`, `airfield.dart:51`), with level and technology discounts on top (`research_rules.dart:60`); a unit made by `UnitFactory.createUnit` draws an id (`SpecUnit.create`); the rank is derived
  from `CombatCapability.xp` and `copyWith` keeps it; upkeep, the veteran bonuses and the mastery bonuses are derived from the type; the airfield stands outside cities (`city_area.dart:84`).
- **Decision:** (1) `UnitSpec.successor` (`UnitType?`, default null) on 16 rows of eight chains, pinned by `unit_chain_test` (no cycle, one predecessor, same domain and trainer kind, `builtFromSpec`, a cost row, strength does not fall, a non-empty price). (2) `UnitUpgradeRules` (pure static functions): `listCost` (a static accessor
  that `Barracks`, `Harbour` and `Airfield` get; their `getTrainingCost` calls it), `price(from, to)` = per resource half of the difference of the list prices, rounded up, never below 0, no discount; `check`, `canUpgrade` and `upgrade`; `replacedIn`; `upgradeable`. (3) One command, `UpgradeUnit(playerId, unitId)`, through the codec and `executeCommand`.
  The unit is **replaced in place**: the same id and list place, a `SpecUnit` built from the successor's spec (no id is drawn), `CombatCapability.copyWith` for the numbers, maximum health as for a new unit without the arena bonus, current health by share, `maxActions` of the successor and **0 actions** for the round. It needs the successor's
  technology, an own building that trains the successor within 2 tiles, all actions left, no passengers beyond the successor's capacity and the price. (4) The lists hide a type in a trainer when its **direct** successor can be trained there and is researched; `TrainingRules.trainUnit` is not changed. (5) `UnitUpgradeModule` at `advanced` only
  (`ArsenalSkill.upgradesUnits`); the candidate lists of every level drop the hidden types. (6) Nothing is stored.
- **Consequences:** + two units of one type never differ by owner, so the counter table, the AI caches, the recorder checksum and the scenario roster are untouched (A-37); + rank and health share are kept by data (`xp` is copied) and no id is drawn, so replays and `GameState.cargo` need nothing; + the price is shown on the card before any base
  is chosen; + `GameStateNotifier` is not touched (the UI uses `GameController.dispatch`). - the price needs a new accessor on three trainers (and the barracks table becomes static); - a hidden type can still be trained by command, not from a list; - an upgrade costs the unit its round; - hiding removes the cheaper fallback type of a player that can train
  the successor (K-28); - one more command for the UI, the recorder and the AI to know.
- **Alternatives:** A-37 (merge the types); reading the price from the base building (rejected: the card could not show it, and a high-level barracks would make the same upgrade cheaper than a low-level one for no reason); refusing a replaced type in `TrainingRules.trainUnit` (rejected: it breaks the replay of older recordings and REST clients, and the owner asked only for the list).

### 11.6 Layering, import rules and coding guidelines

The same rules as the repository's other concepts, restated for this work and checkable in review:

1. **Imports.** Inside `packages/game_core/lib/src` never `package:game_core/game_core.dart` (C-01); **new files use relative
   imports only** (20 existing files use `package:game_core/src/...`; they are not touched for that). New rule files import
   `models/` and other rules, never `agents/`; `agents/` import `rules/` and `models/`, never `flutter_app`.
2. **Style of rules.** A `final class XRules` (or `class` with a private constructor, as the existing ones), static pure functions, no
   instance state, no `late` fields, no I/O. The input is a `GameState`, the output a `GameState` or an `ActionResult`.
3. **Immutability.** Value objects are `const` and immutable; where the repository uses `Equatable` (`CombatCapability`,
   `PlayerResearch`) new fields go into `props`; `UnitSpec` and `Technology` are plain `const` classes and stay so; updates through
   `copyWith`; never mutate a list taken from a state.
4. **Exhaustiveness.** `switch` on enums and sealed classes without a `default` branch, so a new value is a compile error where it
   is not handled: `GameCommand`, `IncidentKind`, `CombatRole` in the AI, `UnitType` in `UnitFactory.createUnit`, and for `BuildingType`
   `Building.create` (`building.dart:444`), `GameState.createBuilding` (`game_state.dart:1146`) and `_buildFromJson` (`:1452`) and
   `TerritorySource.claimFor` (`territory_source.dart:76`). The app has four more, so a pull request that adds such a value carries the app's case
   in the same pull request (CI runs `flutter test`, which compiles the app): `BuildingType` in `flutter_app/lib/ui3d/hud/building_info.dart:18` (`role`),
   `ui3d/hud/foreign_card_3d.dart:161` (`buildingRole`) and `ui3d/render/models.dart:220-445`, and `IncidentKind` in
   `ui3d/hud/diplomacy_details.dart:175-186`. `GameEventLog` has a `default:` today; each new command (`Hack`, `StealTechnology`, `UpgradeUnit`) still gets its explicit case.
   **Not exhaustive, so a test must catch a missing row:** the map `BuildingSpecs` (`building_spec.dart:19`, read with `!`: a missing entry is a runtime
   error), the per-trainer tables (`Barracks._unitTypeCosts` at `barracks.dart:11` with its silent fallback at `:133`, `Barracks.trainableUnits`,
   `Harbour._costs` at `harbour.dart:51`, `Airfield._costs` at `airfield.dart:51`, the list of `fortress.dart:54`, the city centre's `trainableUnits`),
   and `groupOf` (`veteran_rules.dart:223-231`) and `lineOf` (`mastery_rules.dart:202-212`), whose `_ => null` hides a unit without a row
   (the pinned test of 6.3 and the stage-0 test "every unit has a trainer and an unlocking technology").
5. **Tables over code.** Numbers in `const` tables with the unit of measure in the doc comment; no magic numbers in rules (a
   named `static const`), each marked as tunable.
6. **Records and names.** Records for composite keys where a map is used (the counter table is an index list), named parameters for more than two arguments,
   no abbreviations except the repository's own (`bd` is spelled `buildingDamage` in code).
7. **Size (new for this work).** New files below 400 lines, functions below 50; new AI behaviour goes into a new module file, never into `AiView`
   (2332 lines) or `military_module.dart` (1290 lines).
8. **Docs and comments.** Every public member has a `///` comment that says what and why in English; no comment narrates a diff.
9. **Lints.** The repository's `analysis_options.yaml` includes `package:flutter_lints/flutter.yaml`, but neither `pubspec.yaml` lists
   `flutter_lints` (they list `lints`) and CI runs no analyzer (C-12). The rule for this work: **no new finding against the
   `dart analyze` baseline that stage 0 records**; no `// ignore` without a reason on the same line.
10. **Tests.** One test file per new rule file (`test/<name>_test.dart`), arrange-act-assert, no sleeps, no real time, seeded
    `GameRng`; property tests where the table has a shape (no dominator); golden numbers only for the determinism check.
11. **Flutter layer.** Widgets read derived data through small pure view-model helpers placed in `game_core` (for example
    `UnitCounterInfo.of(spec)`), contain no rules, use `const` constructors, and are covered by widget tests that do not need a
    GPU (the 3D scene is not under test). New strings go through the existing text approach (checked in stage 1).
12. **Commits and PRs.** One concern per PR, a description that lists the files and the exit criteria of the stage, labels as the
    repository uses them (the speed-up guard is label-gated).

## 12. UML and other diagrams

All diagrams are Mermaid (rendered by GitHub). They show the **proposed** design; class names that do not exist yet are new.

### 12.1 Overview (block diagram)

Data tables on the left are read by the pure rules in the middle; commands are the only way to change a game; the AI and the UI
read derived values only.

```mermaid
flowchart LR
    subgraph Data["models: constant data"]
        SPEC["UnitSpecs: role, stealth, detects, expendable, splash, hangar, runway, amphibious, successor"]
        CTAB["CounterTable"]
        TECH["TechTree incl. Era VI (41 technologies, AGI)"]
        DET["Detectors: building ranges"]
    end
    subgraph Rules["rules: pure functions on GameState"]
        COMB["CombatSystem and CombatRules"]
        STEALTH["StealthRules"]
        COVERT["CovertRules"]
        CYBER["CyberRules"]
        STRIKE["StrikeRules: interception, withoutMissilesAt"]
        AIR["AirRules: fuel anchor of airfields, carrierSeats"]
        NAVAL["NavalRules: runway, landing"]
        MAST["MasteryRules: hangarBonus"]
        RES["ResearchRules and EraRules: cost share, victors, raceOf"]
        TERR["TerritoryRules, PathFinder, MovementRules"]
        FOG["Perception and PerceptionTracker"]
        UPG["UnitUpgradeRules: price, check, upgrade, replacedIn"]
    end
    CMD["executeCommand and GameCommand"]
    ROUND["Round end: DiplomacyRules.endOfRound, ResearchRules, tower fire"]
    STATE[("GameState")]
    OVER["isGameOver: conquest or research victory"]
    OPT["GameSetup: researchVictory option"]
    subgraph Agents["agents: rule-based AI"]
        PROFILE["AiProfile.arsenal (ArsenalSkill)"]
        VIEW["AiView on the perception"]
        PICK["CounterPicker"]
        MOD["CovertModule, CyberModule, StrikeModule, UnitUpgradeModule"]
    end
    UI["Flutter UI: unit panel, preview, tech tree"]

    SPEC --> COMB
    CTAB --> COMB
    SPEC --> STEALTH
    SPEC --> TERR
    SPEC --> AIR
    DET --> STEALTH
    TECH --> STEALTH
    STEALTH --> FOG
    STEALTH --> COMB
    STEALTH --> TERR
    STEALTH --> COVERT
    STEALTH --> ROUND
    ROUND --> COVERT
    ROUND --> CYBER
    ROUND --> AIR
    AIR --> STATE
    TERR --> CMD
    COMB --> CMD
    CYBER --> CMD
    STRIKE --> CMD
    COVERT --> STATE
    CMD --> STATE
    STATE --> FOG
    FOG --> VIEW
    CTAB --> PICK
    SPEC --> PICK
    PROFILE --> PICK
    PROFILE --> MOD
    VIEW --> PICK
    VIEW --> MOD
    PICK --> CMD
    MOD --> CMD
    FOG --> UI
    CTAB --> UI
    UI --> CMD
    SPEC --> NAVAL
    NAVAL --> CMD
    MAST --> AIR
    TECH --> RES
    ROUND --> RES
    RES --> STATE
    OPT --> STATE
    STATE --> OVER
    RES --> OVER
    OVER --> UI
    RES --> VIEW
    RES --> TERR
    SPEC --> UPG
    RES --> UPG
    UPG --> CMD
    UPG --> UI
    UPG --> MOD
```

### 12.2 Structure (class diagram)

Only the new types and the existing types they attach to. `UnitSpec` stays a constant table; rules are static.

```mermaid
classDiagram
    direction LR

    class CombatRole {
                <<enumeration>>
        footman
        pikeman
        ranged
        machineGun
        antiArmour
        cavalry
        siege
        gas
        armour
        helicopter
        fighter
        bomber
        drone
        warship
        escort
        submarine
        infiltrator
        missile
        none
    }
    class StealthMedium {
        <<enumeration>>
        submerged
        lowObservable
        infiltrator
    }
    class Stealth {
        +StealthMedium medium
        +int signature
    }
    class UnitSpec {
        +String name
        +UnitDomain domain
        +int attack
        +int defense
        +int health
        +int range
        +CombatRole role
        +Stealth? stealth
        +Map~StealthMedium, int~ detects
        +bool expendable
        +int splash
        +MissileClass? missileClass
        +int hangar
        +bool runway
        +bool amphibious
        +UnitType? successor
        +Map~UnitDomain, double~ strongAgainst
    }
    class CounterTable {
        <<static>>
        +double factor(CombatRole attacker, CombatRole defender)
        +double matchup(UnitSpec attacker, UnitSpec defender)
        +List~CombatRole~ strongAgainstOf(CombatRole role)
        +List~CombatRole~ counteredBy(CombatRole role)
    }
    class Detectors {
        <<static>>
        +int buildingRange(BuildingType type, StealthMedium medium)
    }
    class StealthRules {
        <<static>>
        +Set~String~ concealedFrom(GameState state, Set~String~ side)
        +bool isConcealed(GameState state, Unit unit, Set~String~ side)
        +int bonusOf(GameState state, String player, StealthMedium medium)
        +bool seenOnPath(GameState state, Unit unit, List~Position~ path)
        +int detectionRisk(GameState perceived, Unit unit, List~Position~ path)
        +GameState expose(GameState state, Unit unit)
    }
    class Perception {
        <<static>>
        +GameState of(GameState state, String player)
    }
    class PerceptionTracker {
        +GameState of(GameState real)
    }
    class CovertRules {
        <<static>>
        +SettledIntruders settle(GameState state, Set~String~ passageEnded)
        +List~Incident~ checkPath(GameState state, Unit unit, List~Position~ path)
    }
    class SettledIntruders {
        <<record>>
        +GameState state
        +List~Incident~ incidents
        +Set~String~ unitIds
    }
    class Incident {
        +IncidentKind kind
        +String actor
        +String victim
        +int turn
    }
    class ClosedLand {
        +Set~String~ owners
        +bool closedAt(int x, int y)
    }
    class TerritoryRules {
        <<static>>
        +ClosedLand closedLand(GameState state, String player, bool covert = false)
    }
    class PathFinder {
        <<static>>
        +bool blocked(GameState state, Unit unit, Position target)
        +Map~Position, int~ reachable(GameState state, Unit unit, int budget, bool covert = false)
        +List~Position~ path(GameState state, Unit unit, Position target, bool covert = false)
    }
    class AirRules {
        <<static>>
        +int fuelSlack(GameState state, Unit unit, Position at)
        +bool inFuelRange(GameState state, Unit unit)
        +Map~String, String~ carrierSeats(GameState state, String ownerId)
    }
    class CombatRules {
        <<static>>
        +int damageToBuilding(GameState state, Unit unit, Building? target)
        +GameState captureBuilding(GameState state, Building building, String newOwner)
    }
    class TerritoryExpulsion {
        <<static>>
        +GameState expel(GameState state, Set~String~ unitIds)
    }
    class DiplomacyRules {
        <<static>>
        +GameState endOfRound(GameState state)
    }
    class ResearchRules {
        <<static>>
        +String victoryTech
        +List~String~ victors(GameState state)
        +Map~String, RaceEntry~ raceOf(GameState state)
        +int landStride(PlayerResearch research)
    }
    class CombatCapability {
        +int xp
        +int guardRound
        +int exposedRound
    }
    class Technology {
        +String id
        +int era
        +TechBranch branch
        +Map~StealthMedium, int~ detectionBonus
        +int hackResistance
        +bool enablesHack
        +int chapterCostShare
        +bool tradable
        +int landStride
    }
    class PlayerResearch {
        +Set~String~ completed
        +int hackedUntil
        +String hackedBy
    }
    class CyberRules {
        <<static>>
        +ActionResult hack(GameState state, String playerId, String target)
        +int dragOf(GameState state, String player)
        +bool skipsTick(int round, int drag)
    }
    class StrikeRules {
        <<static>>
        +GameState consumeIfExpendable(GameState state, Unit attacker)
        +double interceptionFactor(GameState state, Position target, Unit missile)
        +GameState withoutMissilesAt(GameState state, Position position)
        +GameState blast(GameState state, Position center, int radius)
    }
    class IncidentKind {
        <<enumeration>>
        borderViolation
        covertIntrusion
        cyberAttack
        nuclearStrike
        chemicalAttack
        espionage
    }
    class Hack {
        <<command>>
        +String playerId
        +String target
    }
    class StealTechnology {
        <<command>>
        +String playerId
        +String spyId
        +String techId
    }
    class MoveUnit {
        <<command>>
        +String playerId
        +String unitId
        +Position target
        +bool covert
    }
    class GameCommand {
        <<sealed>>
    }

    class MissileClass {
        <<enumeration>>
        cruise
        ballistic
    }
    class MasteryRules {
        <<static>>
        +int hangarBonus(PlayerResearch research)
    }
    class NavalRules {
        <<static>>
        +ActionResult embark(GameState state, String playerId, String unitId, String boatId)
        +ActionResult disembark(GameState state, String playerId, String unitId, Position target)
    }
    class TechTradeRules {
        <<static>>
        +TechTradeProblem? problem(GameState state, String from, String to, DealTerms terms)
    }
    class EraRules {
        <<static>>
        +Map~ResourceType, int~ costOf(Technology tech)
    }
    class RaceEntry {
        <<record>>
        +int stage
        +int roundsLeft
    }
    class VictoryKind {
        <<enumeration>>
        conquest
        research
    }
    class GameState {
        +bool researchVictory
        +bool isGameOver
                +List~String~ winnerIds
        +VictoryKind? victoryKind

    }
    class GameSetup {
        +bool fogOfWar
        +bool researchVictory
    }
    class SetupOption {
        <<enumeration>>
        fogOfWar
        researchVictory
    }
    class SetupOptions {
        <<static>>
        +GameState researchVictory(GameState state, bool on)
    }

    class UnitUpgradeRules {
                <<static>>
        +int baseReach

        +Map~ResourceType, int~ listCost(UnitType type)
        +Map~ResourceType, int~ price(UnitType from, UnitType to)
        +ActionError? check(GameState state, String playerId, String unitId)
        +bool canUpgrade(GameState state, String playerId, String unitId)
        +ActionResult upgrade(GameState state, String playerId, String unitId)
        +bool replacedIn(GameState state, String playerId, UnitTrainer trainer, UnitType type)
        +List~Unit~ upgradeable(GameState state, String playerId)
    }
    class UpgradeUnit {
        <<command>>
        +String playerId
        +String unitId
    }
    class UnitUpgradeModule {
        +void run()
    }
    class MovementRules {
        <<static>>
        +int strideOf(GameState state, Unit unit)
        +int reachBudget(GameState state, Unit unit)
    }
    class AiView {
        +List~Unit~ enemyUnits
        +List~Unit~ visibleEnemyUnits
        +double matchupPower(List~Unit~ mine, List~Unit~ theirs)
    }
    class CounterPicker {
        +List~UnitType~ rank(AiView view, AiProfile profile, List~UnitType~ candidates)
    }
    class ArsenalSkill {
        <<enumeration>>
        none
        basic
        advanced
    }
    class AiProfile {
        +ArsenalSkill arsenal
    }
    class CovertModule {
        +void run()
    }
    class CyberModule {
        +void run()
    }
    class StrikeModule {
        +void run()
    }

    UnitSpec --> CombatRole : role
    UnitSpec --> Stealth : stealth
    Stealth --> StealthMedium : medium
    CounterTable ..> UnitSpec : reads
    CounterTable ..> CombatRole : indexed by
    StealthRules ..> UnitSpec : reads
    StealthRules ..> Detectors : reads
    StealthRules ..> Technology : detectionBonus
    StealthRules ..> CombatCapability : exposedRound
        Perception ..> StealthRules : filters concealed (the side is Vision.sideOf of the player)

    PerceptionTracker ..> StealthRules : filters concealed
    TerritoryRules ..> ClosedLand : returns
    TerritoryRules ..> UnitSpec : stealth makes a unit covert-capable
    PathFinder ..> TerritoryRules : closedLand with the covert flag
    PathFinder ..> StealthRules : blockers leave out concealed units
    DiplomacyRules ..> CovertRules : endOfRound calls settle
    DiplomacyRules ..> TerritoryExpulsion : settle moves the other units
    CovertRules ..> TerritoryExpulsion : expel (the one owner of the move)
    CovertRules ..> SettledIntruders : returns
    SettledIntruders ..> Incident : incidents
    AirRules ..> UnitSpec : hangar anchors fuel
    TerritoryExpulsion ..> AirRules : fuelSlack
    CombatRules ..> StrikeRules : interception and withoutMissilesAt
    ResearchRules ..> CyberRules : skipsTick
    CovertRules ..> StealthRules : detects
    DiplomacyRules ..> IncidentKind : records
    CyberRules ..> PlayerResearch : hackedUntil
    CyberRules ..> IncidentKind : records
    CyberRules ..> Technology : hackResistance
    StrikeRules ..> IncidentKind : records
    Hack --|> GameCommand
    StealTechnology --|> GameCommand
    MoveUnit --|> GameCommand
    MoveUnit ..> PathFinder : covert selects the closed land
    Hack ..> CyberRules : executed by
    AiView ..> Perception : reads state of
    CounterPicker ..> CounterTable : reads
    CounterPicker ..> AiView : reads
    AiProfile --> ArsenalSkill : arsenal
    CounterPicker ..> AiProfile : counter weight
    CovertModule ..> StealthRules : risk
    CyberModule ..> Hack : issues
    StrikeModule ..> StrikeRules : estimates
    AirRules ..> MasteryRules : hangarBonus adds seats
    NavalRules ..> UnitSpec : runway and amphibious
    TechTradeRules ..> Technology : tradable
    EraRules ..> Technology : chapterCostShare
    ResearchRules ..> Technology : victoryTech agi_2
    ResearchRules ..> RaceEntry : raceOf
    GameState ..> ResearchRules : victors
    GameState --> VictoryKind : victoryKind
    SetupOption ..> GameSetup : copy
    SetupOptions ..> GameState : researchVictory
    UnitSpec --> MissileClass : missileClass
    MovementRules ..> ResearchRules : landStride
    PathFinder ..> MovementRules : stride of the budget and the cost
    ResearchRules ..> Technology : landStride of the completed
    UnitUpgradeRules ..> UnitSpec : successor and the 16 links
    UnitUpgradeRules ..> ResearchRules : canTrain and healthBonus
    UnitUpgradeRules ..> NavalRules : capacity of the successor
    UnitUpgradeRules ..> CombatCapability : copyWith keeps xp
    UpgradeUnit --|> GameCommand
    UpgradeUnit ..> UnitUpgradeRules : executed by
    UnitUpgradeModule ..> UpgradeUnit : issues
    UnitUpgradeModule ..> ArsenalSkill : upgradesUnits at advanced
```

### 12.3 Behaviour (sequence diagrams)

#### 12.3.1 A submarine crosses a closed border and is detected

The submarine of player A moves through the waters of player B (at peace with A) with a covert move. Nothing declares war. **Detection never decides which land is closed**: the closed
land comes from the flag of the command and the unit type, the path finder's blockers leave out the units concealed from the mover, and detection decides only the consequences.
The round-end check is part of the existing chain `TurnService.finishRound` -> `GameState.nextTurn` -> `withDiplomacyAged` -> `DiplomacyRules.endOfRound`;
`CovertRules.settle` is the one owner of the expulsion of detected intruders.

```mermaid
sequenceDiagram
    autonumber
    actor A as Player A
    participant EX as executeCommand
    participant MV as MovementRules
    participant PF as PathFinder
    participant TR as TerritoryRules
    participant CV as CovertRules
    participant SR as StealthRules
    participant ST as GameState
    participant DR as DiplomacyRules
    participant TE as TerritoryExpulsion
    actor B as Player B

    A->>EX: MoveUnit(submarine, target in B's waters, covert true)
    EX->>MV: moveUnit(covert true)
    MV->>PF: blocked(state, unit, target)
    PF-->>MV: free (a concealed unit on the target tile does not block, 6.2.2 rule 10)
    MV->>PF: reachable(state, unit, budget, covert true)
    PF->>TR: closedLand(state, player A, covert true)
    TR-->>PF: closed only where B has buildings (a covert move of a stealth unit)
    PF-->>MV: cost of the target tile
    MV->>PF: path(state, unit, target, covert true)
    PF-->>MV: route through B's waters
    MV->>ST: unit moved (no DeclareWar, ends on the last free tile if a concealed enemy unit is on the route, 6.2.2 rule 10)
    alt the move crossed B's land and ends outside it (the round end cannot see it)
        MV->>CV: checkPath(state, unit, path)
        CV->>SR: seenOnPath(state, unit, path)
        alt a detector of B's side saw the unit on closed land
            SR-->>CV: detected
            CV-->>MV: incident (actor A, victim B)
            MV->>DR: record covertIntrusion (deep diplomacy only, one key the directed pair, one window 3 rounds)
        else nobody saw it
            SR-->>CV: not detected
        end
    else the unit ends on closed land: nothing is recorded now, the round end decides once
        MV-->>EX: moved
    end
    EX-->>A: ok

    Note over ST,TE: end of round, DiplomacyRules.endOfRound
    ST->>DR: withDiplomacyAged, endOfRound
    DR->>CV: settle(state, passageEnded)
    CV->>SR: concealedFrom(state, side of B)
    alt B's side detects the submarine standing on closed land
        SR-->>CV: detected
        CV->>TE: expel(state, detected unit ids)
        TE->>ST: submarine moved to open water
        CV-->>DR: state, incident (actor A, victim B), expelled unit ids
        DR->>DR: record covertIntrusion (deep diplomacy only, the same key and window, once per intrusion)
    else nobody detects it
        SR-->>CV: still concealed
        CV-->>DR: state unchanged, no incident, no unit ids
    end
    DR->>TE: settle(state, passageEnded) moves every other stranded unit
    Note over A,B: the UI derives both notifications from the state difference
```

#### 12.3.2 The AI turn: counter-aware training and covert use

How the capability layer enters the existing pipeline of `RuleBasedAgent._playTurn`. The new parts are `CounterPicker`, `CovertModule`,
`CyberModule` and `StrikeModule`; there is **no concealment code in the AI**: the session state already is the perception (D-18), so
`AiView` is built on a state without the concealed units. The other modules run as they do today.

```mermaid
sequenceDiagram
    autonumber
    participant AG as RuleBasedAgent
    participant SE as AgentSession
    participant VW as AiView
    participant SR as StealthRules
    participant RM as ResearchModule
    participant TM as TrainingModule
    participant CP as CounterPicker
    participant CT as CounterTable
    participant CM as CovertModule
    participant CY as CyberModule
    participant SM as StrikeModule
    participant EX as executeCommand

    AG->>SE: state (the perception: concealed units already left out)
    AG->>VW: AiView(state, player)
    AG->>RM: run (detection techs weighted if stealth seen)
    AG->>CY: run (data centre, hack at skill advanced)
    CY->>EX: Hack(target)
    AG->>TM: run
    TM->>CP: rank(view, profile, trainable types)
    CP->>VW: visible enemy role mix
    CP->>CT: matchup(candidate, role) and matchup(role, candidate)
    CT-->>CP: factors
    CP-->>TM: ranked unit types (the blend of 6.5: offence' and exposure' by the skill weight w)
    TM->>EX: TrainUnit(best counter)
    AG->>CM: run (patrol, pre-position, retreat when exposed)
    CM->>SR: detectionRisk(perceived state, unit, path) from what the AI knows
    SR-->>CM: risk
    CM->>EX: MoveUnit(covert unit, covert true) if risk low or attack phase
    AG->>SM: run (missiles at war from skill basic, nuclear only at advanced)
    SM->>EX: Attack(missile, target)
```

#### 12.3.3 A hack slows an enemy's research

```mermaid
sequenceDiagram
    autonumber
    actor A as Player A
    participant EX as executeCommand
    participant CY as CyberRules
    participant PR as PlayerResearch of B
    participant RR as ResearchRules
    participant DR as DiplomacyRules

    A->>EX: Hack(target B)
    EX->>CY: hack(state, playerId A, target B)
    CY->>CY: check data centre, cyber_warfare, B has networks, B's cooldown, cost
    CY->>PR: hackedUntil = state.turn + 10, hackedBy = A (a hack that is active only refreshes them)
    alt B has cryptography and deep diplomacy is on
        CY->>DR: record cyberAttack(actor A, victim B), deep diplomacy only
    end
    EX-->>A: ok
    Note over RR,PR: nothing is stored besides hackedUntil and its author hackedBy; the UI derives the notice for B, and B sees A's name only with cryptography (deep diplomacy or not)
    loop every research tick of B
        RR->>CY: dragOf(state, B)
        CY->>PR: read hackedUntil and the resistance of B
        CY-->>RR: drag (0 when no hack is active)
        RR->>CY: skipsTick(round, drag)
        CY-->>RR: skip or run
    end
```

#### 12.3.4 The research race ends the game

Player A researches `agi_2`; the end is not a command and not an event but a derived answer of `GameState.isGameOver` (ADR-011, 6.2.10). The cache key of `isGameOver` changes
only when the research map is replaced, so the check runs when a research starts or ends and not on every move.

```mermaid
sequenceDiagram
    autonumber
    actor A as Player A
    participant EX as executeCommand
    participant RR as ResearchRules
    participant ST as GameState
    participant GO as isGameOver
    participant UI as Game-over dialog

    A->>EX: StartResearch(agi_2)
    EX->>RR: startResearch(state, A, agi_2)
    RR->>ST: pay the whole share, the stage runs (at most 18 rounds, 6.2.10 rule 3)
    Note over RR,ST: every round end calls ResearchRules.advance, the library is checked first
    RR->>ST: agi_2 completed for A (a library lost in this round means no completion)
    UI->>GO: isGameOver (asked before the next command)
    GO->>GO: the research map changed, the conquest tests say no
    GO->>RR: victors(state)
    RR-->>GO: players still in the game that have agi_2
    alt researchVictory is on and there are victors
        GO-->>ST: over, winnerIds are the victors only, victoryKind research
        ST-->>UI: game over with the title Research victory and the names of the winners
    else the option is off or nobody has agi_2
        GO-->>ST: the game goes on
    end
```

#### 12.3.5 A rider is upgraded to a dragoon

Player A upgrades a rider at an own barracks (6.2.12). The upgrade is a command like any other: the rule checks, then replaces the unit in place; it draws no id and no random number and stores nothing but the unit itself.

```mermaid
sequenceDiagram
    autonumber
    actor A as Player A
    participant EX as executeCommand
    participant UU as UnitUpgradeRules
    participant RR as ResearchRules
    participant ST as GameState

    A->>EX: UpgradeUnit(rider r1)
    EX->>UU: upgrade(state, A, r1)
    UU->>UU: the unit is A's, has a successor and is not on board
    UU->>RR: canTrain(state, A, dragoon)
    RR-->>UU: yes, cavalry_tactics is completed
    UU->>ST: an own barracks within 2 tiles, no cargo, actionsLeft equals maxActions
    UU->>UU: price(rider, dragoon) is 25 food and 18 iron, A can pay
    alt a check fails
        UU-->>EX: the first refusal, for example noUpgradeBase
        EX-->>A: not ok, the state is unchanged
    else all checks pass
        UU->>RR: healthBonus(state, A, dragoon)
        UU->>ST: replace r1 in place by a dragoon (same id and list place, xp copied, health share kept, no actions left)
        UU->>ST: subtract the price from A
        UU-->>EX: ok
        EX-->>A: ok, no id drawn and no random number
    end
    Note over A,ST: the rank is derived from xp, so it is unchanged
```

### 12.4 Life cycle (state diagram)

States of a stealth unit as seen by an opponent's side.

```mermaid
stateDiagram-v2
    [*] --> Concealed: trained or moved out of detection
    Concealed --> Detected: a detector of the side is within range minus signature
    Concealed --> Exposed: an armed unit attacks, bumps, or is hit by a mine or an area effect (an unarmed stealth unit is only damaged)
    Detected --> Concealed: moves out of detection range
    Exposed --> Concealed: exposeRounds have passed and no detector sees it
    Detected --> Expelled: unit is on closed land at round end
    Exposed --> Expelled: unit is on closed land at round end
    Expelled --> Concealed: moved to open land or water
    Detected --> [*]: killed (at war)
    Exposed --> [*]: killed (at war)
    Concealed --> [*]: owner eliminated
```

### 12.5 Logic (flowchart)

The single predicate every consumer uses: is unit `U` concealed from the side `S`? The perception, the target choice, the tower fire, the path finder's blockers (11.4 (5)) and `EraRules.visibleRivals` call it, the last three on the real state (`concealedFrom` answers it for a whole side at once).

```mermaid
flowchart TD
    START(["isConcealed(state, U, S)"]) --> HASST{"U has stealth?"}
    HASST -->|no| NOTC["not concealed"]
    HASST -->|yes| OWN{"U's owner is on side S?"}
    OWN -->|yes| NOTC
    OWN -->|no| EXP{"state.turn < U.exposedRound?<br/>(an unarmed unit has none)"}
    EXP -->|yes| NOTC
    EXP -->|no| ADJ{"any unit of S adjacent to U?"}
    ADJ -->|yes| NOTC
    ADJ -->|no| DET{"detector of S within<br/>base range plus bonus minus signature?"}
    DET -->|yes| NOTC
    DET -->|no| CONC["concealed"]
```

### 12.6 The counter picker (flowchart)

```mermaid
flowchart TD
    A["candidates: trainable now (tech, building, resources; a gas unit only at skill advanced, 6.5)"] --> B["enemy role mix from visible units and garrisons"]
    B --> C["for each candidate c: offence = sum over roles of share x matchup(c, role), exposure = sum over roles of share x matchup(role, c)"]
    C --> D["blend both with 1.0 by the weight w of AiProfile.arsenal (none 0, basic 0.5, advanced 1.0): offence' = (1 - w) + w x offence, exposure' = max(0.1, (1 - w) + w x exposure)"]
    D --> E["score = strength x offence' / exposure' / cost x diversity, diversity = 1 over 1 + 0.5 x own share of role"]
    E --> F{"arsenal is none?"}
    F -->|yes| G["keep today's wishlist order"]
    F -->|no| H["reorder inside the class mix the network's knobs set, best score first"]
    G --> Z["TrainUnit commands"]
    H --> Z
```

### 12.7 Stage dependencies (flowchart)

```mermaid
flowchart LR
    S0["0 Guardrails, ArsenalSkill"] --> S1["1 Counter system, land counters"]
    S0 --> S2["2 Stealth core, submarines"]
    S1 --> S2
    S0 --> S3["3 Era VI base, economy, science"]
    S3 --> S4["4 Cyber warfare"]
    S2 --> S5["5 Stealth air, special forces, detectors"]
    S3 --> S5
    S3 --> S6["6 Drones, swarms, laser"]
    S5 --> S6
    S3 --> S7["7 Rockets, missile defence"]
    S5 --> S7
    S7 --> S8["8 Nuclear and strategic missiles"]
    S5 --> S8
    S2 --> S9["9 Espionage"]
    S5 --> S9
    S0 --> S10["10 Ladder I: ancient to early modern"]
    S1 --> S10
    S2 --> S10
    S0 --> S11["11 Ladder II: industrial wars"]
    S1 --> S11
    S2 --> S11
    S0 --> S12["12 Ladder IIIa: land and sea of the world wars"]
    S1 --> S12
    S2 --> S13["13 Ladder IIIb: aircraft of the world wars"]
    S12 --> S13
    S3 --> S14["14 Modernisation, tank, space"]
    S4 --> S14
    S7 --> S14
    S12 --> S14
    S4 --> S15["15 AGI and the research victory"]
    S6 --> S15
    S8 --> S15
    S14 --> S15
    S10 --> S16["16 Unit upgrade path"]
    S11 --> S16
    S12 --> S16
    S13 --> S16
    S14 --> S16
```

Every arrow is an entry of the column "Depends on" in section 16 (direct dependencies, so an edge such as S0 to S2 stays where the table
lists it). Stage 0 holds `ArsenalSkill`, `AiProfile.arsenal` and the `AiLevels` column (D-27): the stages that read the dial (4, 7 and
8) no longer wait for stage 1, and stage 4 needs neither stage 1 nor stage 2. S10 and S11 follow S2 because the partisan is a stealth
unit and the gas incident uses the incident mechanism of stage 2; S12 needs only S0 and S1 (the carrier extends `AirRules`, the marines `NavalRules`, the
tank destroyer is stage 1); S13 needs S12 (the jets and the helicopters base on the carriers of stage 12 through the hangar seats) and S2 (the anti-submarine
helicopter detects `submerged`); S8 needs S7 (the silo and the missile classes) and S5 (`nuclear_propulsion` for the missile submarine); S14 needs the era VI base (S3), the data centre of S4 (the rogue-AI event hits only a player with a data centre), the missiles for
`space_programme` (`rocketry`, S7) and `heavy_armour` (S12). S15 needs S14 and the three stages that add era VI technologies which S14 does not pull in (S6 and S8; S4 stays a direct edge although S14 needs it too), because `agi_1` requires every other
technology of era VI; the tests of S15 do not need S9 (the theft of S9 asks the same `TechTradeRules.problem` that S15 changes, 6.8 idea 2). S16 needs the stages that add the units of its chains: S10 (legionary, catapult, galley), S11 (motorised infantry, armoured car, howitzer), S12 (heavy tank, light tank, mechanised infantry, self-propelled gun), S13 (jet fighter, jet bomber) and S14 (main battle tank); the stealth fighter and bomber of S5 come in
through S14, which needs S7, which needs S5, so there is no direct edge S5 to S16. S16 adds no unit type and no technology, needs neither S15 nor S9 and changes no count. The numeric order is the default merge order and satisfies every arrow; any other order that respects
the arrows is allowed (section 16, "Order of the stages").

## 13. Impact analysis

| Area | Impact | Action needed |
|---|---|---|
| Game rules (`packages/game_core`) | Combat damage factor changes (stage 1, intended); a stealth layer in perception, movement and territory; a new era; **82 unit types** (31 + 51), **122 technologies** (59 + 63: 22 in the eras I to V and 41 in era VI, two of them the AGI), **19 combat roles**, **6 new building types** (data centre, laser defence, missile silo, missile defence, Manhattan Project, space centre), three new commands (`Hack`, `StealTechnology` and `UpgradeUnit`; `MoveUnit` gains the field `covert`), five new incident kinds (`covertIntrusion`, `cyberAttack`, `nuclearStrike`, `chemicalAttack`, `espionage`), one new event kind (the rogue-AI event), one round-end call (`CovertRules.settle`), and the research victory (a derived branch of `GameState._gameOver` and one stored bool, `GameState.researchVictory`; the fields `Technology.chapterCostShare` and `tradable`, `UnitSpec.hangar`, `runway`, `amphibious` and `missileClass`, `ActionError.noRunway`; `UnitSpec.successor`, `UnitUpgradeRules` and `ActionError.noUpgradeBase`, `actionsSpent` and `cargoAboard` (stage 16); `ResearchRules.victors` and `raceOf`, `AirRules.carrierSeats`, `MasteryRules.hangarBonus` and the runway rule of `NavalRules`), and the stride (`Technology.landStride`, `ResearchRules.landStride`, `MovementRules.strideOf` and `reachBudget`, the budget and the cache keys of `PathFinder`). | Stages 0 to 16; every stage with tests and the determinism check; existing tests pinned to 59 technologies and 12/14/11/11/11 change in every stage that adds technologies (`era_rules_test.dart`, others to be found by `grep`, Appendix C). |
| Computer players / AI | `CounterPicker`, `matchupPower`, three new modules (and the `UnitUpgradeModule` of stage 16), research priorities for 63 new technologies (K-20), gas, spies, the missile submarine, carriers and partisans at `advanced`, the research race (a spending reserve, a threat rank and targets: stage 15), the stride in the reach estimates (stage 14), unit upgrades at `advanced` and candidate lists without the replaced types (stage 16, `UnitUpgradeModule`), one profile field (`arsenal`, added in stage 0). No change to the network, the knobs or saved parameters, and no AI-side concealment filter. | Per stage minimum (D-14); tournament checks (17); documentation in `docs/ai/`. |
| Saves and migration | None. There are no saves to keep compatible and the code carries no compatibility layer (D-17); new fields have defaults and take part in `props`, `copyWith` and `toJson`. A new `BuildingType` needs one `case` in `GameState._buildFromJson`; a new `UnitType` is appended and saved by name. `GameState.researchVictory` is the one new stored value of the game state and is written only when false, so a default save is byte-identical. The unit upgrade (stage 16) adds no stored value: an upgraded unit is saved as a unit of its new type. | A save/load round-trip test per new field. |
| Replays, commands, determinism | Three new commands (`Hack` in stage 4, `StealTechnology` in stage 9, `UpgradeUnit` in stage 16; `MoveUnit` gains the optional field `covert`; `LeaveAlliance` exists today, `game_command.dart:222`); no new random draw (the upgrade draws no id either); one new event kind (stage 14) that changes the weighted event draw of games with events on after its first round (Appendix C); `rulesVersion` stays 3 and the committed replay fixture (PR 1.6) is re-recorded by a pull request that must break it; stage 0 is identical in the determinism script, content stages change games on purpose. | Codec, event log; determinism script per PR and the two-run check of section 16. |
| Backend / multiplayer | `Hack`, `StealTechnology` and `UpgradeUnit` are decoded by `CommandCodec.fromJson`; `getState` stays the real state (trusted), now with the concealed units in it (Q-19). | The handler needs no change (Q-10, answered); a per-player state is a separate decision. |
| UI and rendering | Unit panel lines, preview line, covert hint, cyber panel, notifications derived from the state difference, a sixth tech-tree era with 41 technologies (the two AGI cards as its capstone), the research-race badge and banner, the game-over title for the research victory, the hangar and runway lines of the unit card, the research-victory row of the options panel, the walking distance of the unit card ("Walks 6"), the upgrade tile of the unit card, the training lists without replaced types and the army-overview need (stage 16); the app switches over `BuildingType` (`ui3d/render/models.dart:220-445`, `ui3d/hud/building_info.dart:18`, `ui3d/hud/foreign_card_3d.dart:161`), `IncidentKind` (`diplomacy_details.dart:175-186`) and `EventKind` (`ui3d/hud/weather_report.dart:10-28`); `game_screen._known` uses the filtered perception (one line). | Widgets in new files; the switches are changed in the pull requests named in section 16 ("Enum values and the app"). |
| Art: 3D models and icons | **51 new unit models and 6 new building models** (57 manifest entries on top of the 60 of today, K-18; none is required, the capsule is the fallback); every unit type needs an icon (`ModelIcon.unit` is built over `UnitType.values` in `flutter_app/test/ui3d/model_icon_test.dart`). Land units without an own case in `_landUnit` (`ui3d/render/models.dart:807`) fall back to a generic figure. | Models are optional and never a gate (section 16 exit criterion 5): the capsule and the generic figure are the fallback (Q-08); an entry may reuse an existing `.glb`; the scripts in `tools/models/` run only in the optional task after stage 16 and only with Blender; production of final art is a separate track; `dart run tool/model_report.dart` prints the kinds without a model as information. |
| Balance | The largest risk: counters, 82 unit types and 19 roles, stealth detection, hack strength, era VI cost, missiles, the missile submarine, the carrier hangar, gas, the AGI payments (K-21), the late-game tempo with the exoskeleton stride (K-26), the price of the upgrades and how the AI uses them (K-28). | `tool/counter_matrix.dart`, tournaments, per-stage exit criteria (section 16, criterion 6); all numbers are proposals. |
| Performance | Fast path when no stealth unit exists; detection O(S x D) otherwise; AI counter scoring is cheap; the stride is one more integer in the keys of the path finder, `PathFinder.reachable` being its hot path (K-26). | The performance gate of N-02 (work counters decide, wall-clock advises); the speed-up guard is not applied to content pull requests (K-08). |
| Documentation and tests | `docs/ai/`, `docs/era-research.md`, `docs/military-mastery.md`, `docs/veterans.md` (one sentence: an upgrade keeps the experience), this concept, test files per rule, `unit_roster_test`, `scenario_fit_test`, the replay fixture; README table of concepts. | Per stage. |
| Scenarios (content) | Every scenario of 6.10 gets a plausible roster from the central game; **no scenario file changes** and nothing is unlocked or locked per scenario (D-24, C-13). The assumed start eras of 6.10 are the scenario session's decision. | The scenario session is given the ids of the new units and technologies of each stage (K-19); `scenario_fit_test` reads `EraPresets` and the roster and edits no scenario. |
| New code per zone | **Free area** (stage): `models/units/unit_spec.dart` (`hangar`, `runway`, `amphibious`, `missileClass`; 12, 13, 7), `models/research/technology.dart` and `techs_digital_age.dart` (`chapterCostShare`, `tradable`, the 41 technologies; 3 to 8, 14, 15), `rules/era_rules.dart` (`costOf` with a share; 15), `rules/research_rules.dart` (`victoryTech`, `victors`, `raceOf`; 15), `rules/air_rules.dart` (`carrierSeats`; 12), `rules/mastery_rules.dart` (`hangarBonus` and the sentence of the navy line in `effectText`; 12; the mastery files are free), `rules/naval_rules.dart` (`amphibious` 12, the runway rule 13), `rules/tech_trade_rules.dart` (`TechTradeRule.notTradable` in `problem`; 15: `diplomacy_deals.dart`, the AI's `diplomacy_module.dart` and the theft of stage 9 all ask this one function, so the deal and spy rules need no change), `rules/event_rules.dart` (`pickFind` skips both technologies; 15), `rules/action_result.dart` (`noRunway`; 13), the AI files (`ai_view.dart` `researchRace`, `research_module.dart` reserve, `diplomacy_module.dart`, `hunt_module.dart`, `siege_module.dart`; 15), the app (research view cards, HUD badge and banner, `ui3d/hud/game_over_3d.dart`, `unified_action_panel.dart`; 12, 13, 15), and for the stride (stage 14) `models/research/technology.dart`, `rules/research_rules.dart`, `rules/movement_rules.dart`, `rules/path_finder.dart`, `rules/border_crossing.dart`, the reach budgets of the AI modules and of the app's autopilots and unit card (Appendix A; `models/units/unit.dart` is read, not changed), and for the unit upgrade path (stage 16, Appendix A): `models/units/unit_spec.dart` (`successor`), `models/buildings/barracks.dart`, `harbour.dart` and `airfield.dart` (`listCost`), `rules/unit_upgrade_rules.dart` (new), `rules/action_result.dart` (three values), `commands/game_command.dart`, `command_codec.dart`, `command_executor.dart`, `game_event_log.dart`, `rules/fog_of_war.dart` (one arm), `agents/agent_session.dart`, `agents/rule_based/unit_upgrade_module.dart` (new), `ai_profile.dart` (the getter), `rule_based_agent.dart` (one line), `training_module.dart`, `fleet_module.dart` and `air_module.dart` (the filter) and, in the app, `ui3d/hud/action_panel_3d.dart`, `widgets/unified_action_panel.dart`, `services/autopilot/training_runner.dart`, `ui3d/widgets/game_3d_screen.dart` (one callback) and `ui3d/army/army_overview.dart`: all free areas; **stage 16 touches neither `game_state_notifier.dart` nor `game_screen.dart`** (the command goes through `GameController.dispatch`; the one line of `game_screen.dart` is stage 2, the one line of `game_state_notifier.dart` is stage 15, below). **Coordination (scenario session), stage 15 only, one line each:** `models/game/game_setup.dart`, `scenario/setup_option.dart`, `scenario/start/setup_options.dart`, `scenario/start/start_options.dart`, `scenario/scenario.dart`, `flutter_app/lib/screens/start/game_options_panel.dart`, `models/game/game_state.dart` (the field, the branch of `_gameOver`, `winnerIds`, `victoryKind`, the cache key) and `services/game/game_state_notifier.dart` (`setResearchVictory`). | Announce the coordination files in the description of the stage-15 pull request and follow the coordination rule of section 16 (K-22); the free files need no coordination. |
| **Parallel work (scenario engine session)** | Textual conflicts possible in `models.dart` exports, `era_rules_test.dart`, `unit_spec.dart` appends (51 types, then the 16 `successor` values of stage 16), `technology.dart` appends (63 technologies), `fog_of_war.dart`, `game_screen.dart` (one line) and `game_state.dart` (`_buildFromJson` cases for 6 building types, and in stage 15 the research-victory field and branch with the one-line changes of `game_setup.dart`, `setup_option.dart`, `game_options_panel.dart`, `scenario.dart` and `game_state_notifier.dart`, K-22). The 22 technologies added to eras I to V move the thresholds that `scenario/presets/era_presets.dart` derives start sets from (K-19). | Announce each stage; merge export lines first; agree the `game_state.dart` lines (Q-17); manifest entries are appended; **tell the scenario session before stages 1, 2, 7, 9, 10, 11, 12 and 13 merge** (the stages that add a technology of eras I to V, Appendix E), and before PR 1.2. |

## 14. Risks and mitigations

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| K-01 | **Perception inconsistency**: `PerceptionTracker` and `Perception.of` diverge for concealed units, so the AI or UI sees different worlds. | Medium | High | One predicate; the tracker's `check` mode runs in stealth tests and in the stage's tournament; fast path with a test that proves no change without stealth units. |
| K-02 | **Counter table imbalance**: one role dominates, the AI builds a monoculture; with 82 unit types and 19 roles the table and the roster are large. | High | Medium | `counter_matrix` tool over all 82 types (with its reach pass, 6.3), no-dominator test, diversity term in `CounterPicker`, per-stage tournaments, all numbers proposals. |
| K-03 | **Stealth exploits** by the human: parking submarines next to a neighbour's cities, then declaring war. | Medium | Medium | By design a *good* tactic; counters exist before the declaration (destroyers, sonar, radar-type detectors) and, once at war, mines, the bump and tower fire; detection risk grows with the neighbour's tech; incidents are recorded when detected; Q-02. |
| K-04 | **AI exploits or is exploited**: the AI at Medium causing incidents by itself, or never answering stealth. | Medium | Medium | `ArsenalSkill` (6.5): no covert crossing at peace below `advanced`; detectors are wished from `basic` when stealth is seen; tests in stages 2 and 5. |
| K-05 | **Neural-network drift**: the Adaptive AI plays era VI blindly and looks worse than the rules AI. | High | Medium | Documented limitation (Q-05); the network keeps working because its features are frozen (stage 0; its score inputs only in part, the own total, D-43); baseline tools can measure it; retraining is a separate project. |
| K-06 | **Saved AI parameters or features break** because a size is derived from tables. | Medium | High | Stage 0 freezes the features to the 59 legacy technologies, the legacy thresholds and five eras; golden-vector tests pin length and values at every stage (up to 122 technologies and six eras); no table-derived size is introduced. |
| K-07 | **Merge conflicts with the parallel session** in shared tables and tests. | Medium | Low | New files first; append-only edits; the coordination rule of section 16 (minimal additive edits, rebase before the merge, no waiting); small PRs. |
| K-08 | **Performance regression** in `Perception`, the tracker or the AI, above all with many stealth units (a full concealed set on every command would be too slow). | Medium | High | Fast path; an incremental concealed set (11.4); the N-02b budget measured in stage 2; the performance gate of N-02 (per-call work ratios on a fixed input decide) in every pull request; no speed-up guard on content pull requests. |
| K-09 | **Scope explosion**: 22 backlog items, 17 stages, 82 unit types and 122 technologies. | High | High | Stages that each merge on their own after the stages they depend on (the graph of 12.7); one approval gate for the whole concept; every idea decided (D-26) so that no item grows during the work; stages of size L and XL are cut into small pull requests (section 16); the ladder stages 10 to 12 depend only on stages 0, 1 and 2 and merge in any order after them (stage 13 follows stage 12). |
| K-10 | **Nuclear weapons and tone**: the topic is heavy. | Medium | Medium | A separate stage (8) inside the one approval; no fallout (D-26), so no change of the game state; the pariah cost; a naming review (Q-11). |
| K-11 | **Hack feels unfair** (a victim cannot see who or why) or too weak. | Medium | Medium | A drag of at most 300 per mille for 10 rounds (assert 300, the formula's maximum), a cooldown of 8 rounds per target, a price of 5 % of one era VI technology (derived, 6.2.5 rule 1), cryptography halves the drag and names the culprit; numbers are proposals; the stage 4 balance report prints the state "hacked all the time"; checked in tournaments. |
| K-12 | **Missile defence balance**: a stateless factor (ADR-006) gives no hard saturation, so missiles are too strong against few batteries or too weak against many. | Medium | Medium | Two tunable numbers (0.65 for cruise and 0.85 for ballistic missiles per battery, at most four counted), the same factor in the attack and in the preview (the stage 7 exit criterion), a `counter_matrix` engagement with missiles, a tournament; a stateful capacity is not built (A-20); a `counter_matrix` result in which two batteries stop a strike at no cost would reopen the question, and the stage 7 tournament is where that is checked. |
| K-13 | **Art pipeline**: 51 unit models, 6 building models and their manifest entries (K-18 has the balance side). | High | Low | Models are optional and block no stage (criterion 5): the coloured capsule is the fallback of Q-08; several units are variants of an existing model (`lightTank`, `jetBomber`, `heavyBomber`) and an entry may reuse an existing `.glb`; draft models from `tools/models/` (status `draft`, which the repository already accepts) are made only by the optional task after stage 16 and only when Blender is available. |
| K-14 | **Mastery, veteran groups and tests**: new armed units without a line or a group break the existing tests. | High | Low | The test is extended deliberately (expendables exempt, the exemption list written in the test, 6.3); each stage adds its `MasteryRules.lineOf` and `VeteranRules.groupOf` rows. |
| K-15 | **Documentation drift** between this concept and the code. | Medium | Low | Review log and history; each stage updates the concept's section 16 status. |
| K-16 | **Technologies in eras I to V move the era thresholds and the scenario presets** (the number that opens the next era is derived from the technology count, 6.2.4 rule 6; `era_presets.dart` derives start sets from it). K-19 carries the full list. | High | Medium | The thresholds are table-driven and re-pinned in the pull request that adds a technology (the first is stage 1.2); the change is announced to the scenario session before it merges (Q-20). |
| K-17 | **No switch means a regression is live at once** (D-17): a balance mistake in a content pull request reaches every game on merge. | Medium | Medium | Small pull requests; the balance tools and a tournament run before the merge (exit criteria); the rollback is a revert of the stage's pull requests (section 16). |
| K-18 | **82 unit types**: 3D models and icons are wanted for 51 new units (none is required: the capsule is the fallback, Q-08), and the balance of 51 new units and 19 roles (the biggest content step of this concept). | High | Medium | The capsule fallback (Q-08; models are optional, criterion 5) and the optional model task after stage 16; the no-dominator test and `counter_matrix` run over all 82 types; stats follow the scale of the existing `UnitSpecs` table; one balance run per stage (section 16, criterion 6); several units are variants of an existing model (`lightTank` a smaller tank, `jetBomber` and `heavyBomber` variants of the bomber). |
| K-19 | **The 22 technologies of eras I to V move the era thresholds** (from 8, 9, 7, 7 and 7 to 9, 10, 8, 11 and 13 to open eras II to VI) **and the seeded research of scenarios** (extends K-16): `EraPresets.techsFor` takes a part of the start era in tree order, so a scenario that starts in an era with a new technology gets a different start set; era V grows from 11 to 21 technologies, so the number that opens era VI becomes 13. A scenario that starts in era VI exists only after stage 3, and its set grows as the era VI technologies merge (stages 3 to 8, 14 and 15). | High | Medium | The new technologies are appended at the end of `TechTree.standard`, so the technologies a start already picks keep their place; a test derives the thresholds from the table (R-19); the scenario session's own test that `EraRules.eraOf` of a preset is its era stays green; the scenario session is told **before stages 1, 2, 7, 9, 10, 11, 12 and 13 merge** (Appendix E: the stages that add a technology of eras I to V); no scenario file is edited (C-13); `scenario_fit_test` per stage. |
| K-20 | **More technologies than the AI's research choice was tuned for**: `ResearchModule.priority` ranks a fixed list and every technology that is not on it scores `1000 + cost` (the cheapest first), so 63 new technologies would be researched in the order of their price; the two AGI technologies are last by design (6.5). | Medium | Medium | Each stage adds its technologies to `ResearchModule.priority` (or records a documented default in its pull request, 6.5); `research_priority_test` (stage 3) pins the order of the technologies that matter most (defence, detectors, economy); the tournament of the stage shows no computer player that never researches a counter (N-08). |
| K-21 | **AGI payment balance**: the two payments are about 0.85 M and about 1.7 M of wood per resource (0.75 M and 1.5 M of stone, 0.7 M and 1.35 M of iron; an estimate after D-46: the base costs of the ten technologies of era VI are about a twentieth of era V's 280 / 240 / 220, so a technology costs about half of one of era V, and the 39 ordinary technologies at factor 1500 come to about 0.85 M wood; the first estimate, 15 M and 30 M, assumed base costs of era V's size and was unreachable, the iron income of Hard and Medium at round 220 being 3 600 to 9 300 per round; the stage 15 balance run recomputes it from `TechTree.standard`); an economy may never reach them, or reach them too early; a research victory may end a game a player wants to continue; the AI may never hoard enough. | Medium | High | `agi_cost_test` pins 3 x the chapter and that each payment is at most `Resource.maxAmount` (999 999 999); the balance tool prints "rounds from era VI complete to agi_2 paid" for each eligible late_r300 economy (D-118, at most 150 rounds in isolation) and the round of the first research victory in 20 seeded free games, which must lie **between round 300 and round 600** for a strong player (proposal, checklist 15: reachable in a long game, not early; the owner may revisit the cost level); the AI reserve (6.5); the option can be switched off in the free game (D-29). |
| K-22 | **Coordination with the scenario session**: `game_setup.dart`, `setup_option.dart`, `game_options_panel.dart` and `scenario.dart` (and `setup_options.dart`, `start_options.dart`, `game_state.dart`, `game_state_notifier.dart`) are its files; `isGameOver` is a hot path (asked before every command) whose cache key changes; a hidden option keeps the value of the set-up (`SetupPolicy`), so a stale `false` could leak into a scenario unless its start forces the option on. | Medium | Medium | One line each under the coordination rule of section 16 (minimal edit, rebased right before the merge, nobody waits); every scenario hides the option and starts with it on (C-14); `setup_option_test` includes the stale-false case; the performance gate (N-09); `TechTradeRules.problem` and `EventRules.pickFind` get one check each. |
| K-23 | **Navy mastery text change**: the hangar bonus adds the sentence "+1 hangar seat per carrier" to the navy line's `MasteryRules.effectText` on every even level and to the mastery panel. | Low | Low | The mastery files are in the free area; `mastery_test.dart` pins the texts of the infantry, fortification, siege and air lines but not the navy line, and the pull request extends the pinned texts; the navy line and the rate are decided (D-36). |
| K-24 | **Missile submarine balance**: a reusable, stealthy range-12 strike is strong (ADR-012). | Medium | Medium | Priced at about 4 cruisers; exposed for two rounds after each strike; the interception factor applies; destroyers, sonar, the nuclear submarine and missile defence hunt it; `tool/counter_matrix.dart` includes it (stage 8); the attack of 26 is the first number to cut. |
| K-25 | **51 new unit types** multiply the model, icon and balance work (K-18, K-02). | High | Medium | The stage split (the world-war ladder is stages 12 and 13), the capsule fallback, variants of existing models and a balance run per stage. |
| K-26 | **The exoskeleton stride changes the tempo of the late game and touches a hot path**: land movement doubles from era VI on (a settler can found far from the capital, a raid crosses a border in one round, the threat ranges of the AI grow); `PathFinder.reachable` is the hot path of the AI and its caches take the stride as a key; about 25 places read the action budget directly. | Medium | Medium | Only from era VI and only once `exoskeletons` is researched; one constant (`Technology.landStride`, read by `ResearchRules.landStride`); the AI assumes stride 2 for the land units of a rival in era VI (its research is hidden); the balance tool runs a late-era game with and without it; `exoskeleton_stride_test`, `reach_budget_audit_test`, the alternating-query test of the path finder and the stride bounds of stage 14 (counters on a state whose owner has `exoskeletons`, N-02); a player without the technology plays exactly as before (golden path costs). |
| K-27 | **Light tank tempo**: 9 actions are the highest walking range of any land unit (armoured car 5, rider 4, dragoon 3, tank 3); on a small map the light tank crosses most of it in one round, and with the exoskeleton stride it walks 18 tiles; an early rush on undefended cities is the risk. | Medium | Medium | The price rises to about tank x0.7; defence 5 and health 90, so the armour counters of the counter table hit it hard when it is caught; a city falls only to a unit that may capture (checked in stage 12, Appendix C); `tool/counter_matrix.dart` (its reach pass at stride 1 and 2, 6.3), `light_tank_raid_test` and a raid scenario in the balance run; the 9 is the first number to cut. The cheap infiltrators are held back the other way: no infiltrator captures (`partisan_capture_test`, 6.2.2 rule 13), so a unit that crosses closed land unseen cannot take a library on the turn war is declared; every stage that adds reach or stealth asks what one cheap unit can do to a library in one turn. |
| K-28 | **Unit upgrade path (D-37): UI clutter, price balance, AI churn.** (a) Every unit card with a successor gets a tile, the army overview a need and the training lists change. (b) Half of the difference of the list prices makes an upgrade cost about 8 to 40 % of the successor's list price per resource (proposal values, 6.2.12), so an old army is renewed far cheaper than rebuilt, and it keeps its rank; a link whose successor is cheaper in one resource costs nothing in it; the chain numbers are proposals. (c) An AI that upgrades every idle unit each round could drain its stores and change the army mix of Hard and Very hard. (d) Hiding takes the cheaper older type away from a player or an AI that can train the successor. | Medium | Medium | (a) The tile appears only when the unit's successor is researched; the army-overview need is off by default; one tile and two text lines, no new screen. (b) `unit_chain_test` pins that strength never falls along a link and that no price is empty; `counter_matrix --prices` prints the price share of every link; the owner's half is fixed, the first numbers to tune are the successors' stats and cost classes and the reach of 2 tiles, never the formula. (c) `advanced` only, at most 4 a round, after training, with a reserve, never in the defend phase, never a ferry; the tournament gate of section 17 must pass. (d) Hiding is per trainer and by the direct successor only; the cheap line soldiers (archer, soldier troop) stay as the fallback; `TrainUnit` still accepts a hidden type. |
| K-29 | **Three risks to watch during the implementation** (review of 2026-12-21): (1) an unintended change of the legacy game hidden inside an intended one, because from stage 1 on the base-against-head check is red on purpose; (2) the cost and the noise of the tournament measurements, which decide most stage exits; (3) the research wipe of a lost library meeting covert pre-positioning, the stride, the light tank and missiles. | High | Medium | (1) The set table of the determinism procedure keeps every set that the content cannot reach byte-identical. (2) The tournament gate of section 17 is paired, bounded (200 games per pairing and side, 10 hours per stage), resumable and decided once; a table is never tuned to a move inside the noise. (3) No infiltrator captures (`partisan_capture_test`), `light_tank_raid_test` (K-27), and every stage that adds reach or stealth asks what one cheap unit can do to a library in one turn. |

## 15. Open questions

**No question is open.** Every question that was put to the owner is answered: Q-25 (the carrier cap, D-30), Q-27 (helicopter and plane, D-31), Q-23, Q-24, Q-26, Q-30 and Q-31 (D-35) and Q-28, Q-29, Q-32, Q-33 and Q-34 (D-36). The upgrade path (D-37, 2026-12-21) was decided by the owner and raised no question; its small numbers (a reach of 2 tiles, four AI upgrades a round, the AI's reserve) are proposals with a test each, not questions. The older rows Q-01 to Q-22 are implementation details of one stage each: their recommendation is adopted and is carried out in the pull request of the stage named; the status column says "Recommendation adopted", "Resolved by ..." (a decision of this concept closed it) or "Answered by ..." (a document or the code answered it). A row is added here only if a review finds a real gap, and a new row is marked as new. Two confirmations that the owner may give at the next look (the draft-revision rule of section 9 and the three things that are not switches) are in section 18 with their default; they are not questions, because no stage waits for an answer.

| ID | Question | Options | Recommendation | Needed by | Status |
|---|---|---|---|---|---|
| Q-01 | Should concealment work with fog of war **off**? | (a) always, (b) only with fog | (a): D-03, D-18 | Stage 2 start | Resolved by D-18 |
| Q-02 | Does a detected covert intrusion into a **pact or alliance** partner weigh more than at peace? | same -8; -15 in a pact; allies exempt | Same -8; the value is a proposal that the stage 2 tournament checks | Stage 2 | Recommendation adopted |
| Q-03 | Hack malus: the timed drag (D-21) or the permanent variant (A-05)? Or both? | drag only; permanent; both | Timed drag only (D-21): one hack kind is enough, and further hack kinds and a permanent malus are "not built" (D-26, ADR-005); the cyber-espionage view is a line of the Cyber panel (6.8 idea 20) | Stage 4 | Resolved by D-26 |
| Q-04 | Where can fallout live without `GameState`? | `GameState.fallout`; `events.effects` if it holds tile effects; derived from the blast list; no fallout | **No fallout**: the blast is instant (D-10, D-26); nothing needs a place to live | Stage 8 | Resolved by D-26 |
| Q-05 | What does the Adaptive AI do with era VI content it cannot represent? | accept the blind spot; mask era VI for the network; retrain later | Accept and document; retraining is a separate project (D-13); the score inputs are frozen for the own total only (D-43, N-05) | Stage 3 | Recommendation adopted |
| Q-06 | Is the size of era VI too large (37 technologies in the first design)? | cap lower; one complete tree; spread over two eras (VI and VII) | One complete tree in all six branches (D-25: 37 technologies, 41 with the missile technologies and the two AGI technologies): the user asked for the topic to be final, no seventh era is planned (A-31), and a bigger last era is intended; the thresholds and sizes are derived from the table (R-19) | Stage 3 | Resolved by D-25 |
| Q-07 | May scenarios exclude era VI technologies and the new units? | no bans; scenario-defined tech set | Answered by the scenario concept: it bans no technology, unit or building permanently (`ConceptScenarioEngine.md:133`), so era VI exists in every scenario | Stage 3 | Answered by documentation |
| Q-08 | How are units without a 3D model shown, and who owns `manifest.json` edits? | placeholder capsule; model per stage | The coloured capsule that `docs/realistic-map/MODELS.md` describes, append-only manifest edits; a model is never required (section 16 criterion 5) | Stage 1 | Recommendation adopted |
| Q-09 | How are `UnitType` and `BuildingType` serialised (name or index)? | by name; by index | By name (verified 2026-12-20, `unit_factory.dart:105-120`, `game_state.dart:1453-1465`); pin with a test in stage 0 | Stage 0 | Answered by code reading |
| Q-10 | Does the backend protocol list commands explicitly? | add `Hack` to a list; none | No list: the handler decodes through `CommandCodec` (`command_handlers.dart:29`); a codec case is enough | Stage 4 | Answered by code reading |
| Q-11 | Naming and presentation of nuclear weapons, and the confirmation text | neutral wording; a confirmation step | Neutral wording and a confirmation, decide with the user | Stage 8 | Recommendation adopted |
| Q-12 | Should the AI **remember** the last position of a lost stealth unit? | forget; remember 3 rounds | Forget | Stage 5 | Recommendation adopted |
| Q-13 | Counter table values: use the proposal or start from a simulation optimum? | proposal; tool-generated | Start from the proposal and tune with the tool (PR 1.1) | Stage 1 | Recommendation adopted |
| Q-14 | Should stealth units be able to be **transported** (special forces by submarine)? | no; yes | No (6.6: stealth units are not carried; the nuclear submarine does not carry special forces) | Stage 5 | Recommendation adopted |
| Q-15 | What happens when a covert unit moves onto a tile that holds a covert unit of another player (stacking rule)? | the move succeeds, ends early on the last free tile and exposes both (6.2.2 rule 10); the move is refused with an error | Succeed and expose both: a refusal would reveal the unit | Stage 2 start | Recommendation adopted |
| Q-16 | Do the counter entries between two roles that exist today (the dagger entries of 6.3, for example cavalry against siege, armour against ranged) change fights in games that are being played now, and is that wanted? | keep them (the table is the design); keep only new-role entries until a tournament shows the effect; no daggers | Keep and measure in PR 1.1: the exit criterion is the tournament gate of section 17 (no pairing whose win-rate move is clearly worse than 10 points) | Stage 1 | Recommendation adopted |
| Q-17 | How do the six new `BuildingType` values (data centre, laser defence, missile silo, missile defence, Manhattan Project, space centre) get into `GameState._buildFromJson` (an exhaustive `switch` without default, `game_state.dart:1452-1537`)? | one `case` per building, announced; a small refactoring into a registry first | One `case` per building, announced like any other `game_state.dart` line; a registry refactoring is the game-state session's call | Stage 4 | Recommendation adopted |
| Q-18 | Is the Manhattan Project one per player or one per world, and may a nuclear warhead be intercepted later? | once per player (6.2.6); once per world (needs a new mechanism); interceptable by `laserDefence` | Once per player and not interceptable (a warhead that always lands is the point of the nuclear branch, 6.2.6) | Stage 8 | Recommendation adopted |
| Q-19 | Should the backend serve a per-player state for REST `getState`, now that the real state contains concealed units? | real state (trusted clients); filtered state per player | Real state first: today's fog of war is not hidden by the backend either | Stage 2 | Recommendation adopted |
| Q-20 | Is it acceptable that the 22 technologies added to eras I to V move the era thresholds and the scenario presets (K-16, K-19), or should the new content wait for era VI? | accept and re-pin; keep eras I to V at 59 technologies and give the counters and the ladder to era VI only | Accept (D-28, ADR-010): the units belong to the eras their role names (legionaries in I, pikemen in II, gas in IV), and a scenario of that era needs them; re-pin in the pull request that adds the technology and tell the scenario session before stages 1, 2, 7, 9, 10, 11, 12 and 13 | Stage 1.2 | Recommendation adopted |
| Q-21 | How does a content pull request pass the `determinism` CI job, which exits 1 on any difference between base and head (`.github/workflows/tests.yml:87-100`)? | leave it red and merge with the difference report attached; a label that skips the job; the script takes an "intended" flag with a report | **Decided in section 16:** a content pull request regenerates the stored baselines (`golden.json`, the replay fixture, the pins) in the same pull request with a table of why each changes; the live `determinism` job stays red by design **in the sets that the content can reach and in no other** (the set table, each set marked `reachable by this PR: yes` or `no`; a `no` set stays byte-identical), and the agent merges when it is the only red check and the description carries the difference report, the head-twice output (red means "differs from the base on purpose", not "not deterministic"), the table and the intended-change sentence; no label and no workflow change (workflows are a conflict zone) | Stage 1 start | Resolved by section 16 |
| Q-22 | What happens to missiles when their silo is destroyed? | lost with the silo; they stay but cannot fire; they stay and can be fired from another silo | Lost with the silo: destroying the silo before the launch is the counter (principle 3, 6.2.6 rule 1) | Stage 7 | Recommendation adopted |
| Q-23 | Should the display name of `galleon` become "Battleship" (and `warship` and `cruiser` get matching names)? | keep the names; rename `galleon` only; rename all three | **Yes, `galleon` only** (the owner's answer, D-35): it is displayed as "Battleship", the capital ship of the roster (6.10); data only, ids and saves (by enum name) unchanged, done in stage 0; a new battleship unit is "not built" (6.8) | Stage 0 | Resolved by the owner 2026-12-20 (D-35) |
| Q-24 | How big is the gas incident, and is `protective_equipment` (+10 % defence for the infantry line) strong enough as the counter of 6.2.8? | -10 as proposed; smaller; larger; +10 % or more | **As proposed** (the owner's answer, D-35): every use of gas books -10 opinion with every player not allied with the actor, and `protective_equipment` gives the infantry +10 % defence against gas; the stage 11 tournament still checks the balance of both numbers | Stage 11 | Resolved by the owner 2026-12-20 (D-35) |
| Q-25 | Does a carrier need a cap on the aircraft it supports? | no cap (parity with airfields); a cap per carrier | **Yes: 5 by default, growing with the navy mastery** (the owner's answer, D-30): a seat count derived from positions (6.2.9) | Stage 12 | Resolved by D-30 |
| Q-26 | Should the war elephant get its own combat role? | no, role `cavalry`; its own role | **No** (the owner's answer, D-35; D-28, A-29): the war elephant stays `cavalry`, so the pikeman (x1.6) and the machine-gun team (x1.4) counter it through the existing rows (6.3); there are 19 roles | Stage 10 | Resolved by the owner 2026-12-20 (D-35) |
| Q-27 | How does the `transportHelicopter` differ from the transport plane, and does it need a loading rule of its own? | data only; own rules | **The helicopter has the shorter range (fuel 6) and carries less (2) but lands anywhere; the plane needs a runway** (the owner's answer, D-31): the helicopter needs no rule, the plane one line (`UnitSpec.runway`) | Stage 13 | Resolved by D-31 |
| Q-28 | Does the victor's alliance win with the victor, or only the victor? | the victor and their alliance at that moment; the victor alone | **Only the victor** (the owner's answer, D-36): an alliance does not share the research victory, unlike the conquest ending; several players that complete `agi_2` in the same round all win | Stage 15 | Resolved by the owner 2026-12-20 (D-36) |
| Q-29 | How is the cost of three times the chapter split between `agi_1` and `agi_2`? | 1 x + 2 x; 1.5 x + 1.5 x | **1 x + 2 x** (the owner's answer, D-36): a cheaper entry and a long second stage; one constant per technology (`chapterCostShare`) | Stage 15 | Resolved by the owner 2026-12-20 (D-36) |
| Q-30 | What does "a lot of reach" mean for the light tank? | movement and attack range; movement only | **Attack range 2 and 9 actions** (the owner's answer, D-35: three times the driving range of the normal tank, which has 3): the light tank is 15/5/90, range 2, 9 actions, vision 3, about tank x0.7; the tempo risk is K-27 | Stage 12 | Resolved by the owner 2026-12-20 (D-35) |
| Q-31 | Are `fighter` and `bomber` shown as "Propeller Fighter" and "Propeller Bomber" (display names only, ids unchanged)? | yes; keep the names | **Yes** (the owner's answer, D-35): so that the three generations read in the unit lists; data only, ids and saves unchanged, done in stage 0 | Stage 0 | Resolved by the owner 2026-12-20 (D-35) |
| Q-32 | Which mastery line and which rate raise the hangar of a carrier? | the navy line, one seat per two levels; the air line; a technology | **The navy line, one seat per two levels** (the owner's answer, D-36): 5 seats, 10 at level 10 and 20 at level 30 (the tail levels continue the rate) | Stage 12 | Resolved by the owner 2026-12-20 (D-36) |
| Q-33 | May the ICBM carry the nuclear warhead (a global nuclear strike)? | no, the warhead keeps range 25 (regional); yes | **No** (the owner's answer, D-36): the ICBM is conventional only and the warhead stays regional (6.2.6) | Stage 8 | Resolved by the owner 2026-12-20 (D-36) |
| Q-34 | Do marines keep their actions after landing, or may they attack from the boat? | keep the actions (one action for the step ashore); attack from the boat | **Keep the actions** (the owner's answer, D-36): `NavalRules.disembark` leaves one fewer action, no attack rule changes | Stage 12 | Resolved by the owner 2026-12-20 (D-36) |

## 16. Implementation plan

Seventeen stages (0 to 16). The authorisation at the end of this section is **one pre-approval for the whole concept**, carried out
autonomously by the implementing agent under the rules below: the stages merge one by one, each with its AI minimum
(D-14), and each stage's content is live as soon as its pull requests merge (D-17, ADR-007). There is no flag to flip, no release step,
no stage that can be left out, no further wave of technologies or units, and no stage that needs a separate approval. Dependencies are
explicit (the table and 12.7): they say what a stage reads and which stages a revert must take out first, and the code of a stage
compiles with only its dependencies merged.

**Order of the stages (decided; the one statement of it, review of 2026-12-21, finding 1).** The numeric order of the table is a **default, not a
rule**: a stage may merge as soon as every stage of its column "Depends on" has merged, in any order that respects the dependency graph of 12.7.
The agent takes the lowest-numbered stage whose dependencies are merged and whose conflict-zone files are free. If a file that stage needs has an open
pull request of the scenario session, it takes the next stage that qualifies; if none qualifies it does **not** wait: it proceeds with the minimal-edit
rule of the coordination rule below on the current `origin/main`, rebased right before the merge. Stages 0, 1 and 15 and K-22 follow this and add nothing to it.
**Count pins are relative.** Every total and threshold that a stage row or the running totals name ("pins 63 technologies and 37 unit types", an era size,
"all 82 types", "thresholds 9, 10, 8") is the figure of the numeric order. A pull request pins what its **base holds after the rebase plus its own
additions** (the columns "New unit types" and "New technologies" of 6.3 and Appendix E), derives every threshold from the tables and names the pinned
numbers in its title (Working in parallel, 4). An exit criterion names no stage outside the dependencies of its own stage. The **last** of the 17 stages
to merge (the status line at the end of this section says which one it is) also asserts the final figures literally, in `era_rules_test` and
`unit_specs_table_test`: 122 technologies, 82 unit types, 19 roles and the thresholds 9, 10, 8, 11 and 13. `ArsenalSkill`, `AiProfile.arsenal` and the `AiLevels`
column are part of stage 0 (D-27): the stages 4, 7 and 8 read the dial and it no longer arrives in a stage they do not depend on. Sizes are relative effort (proposal): S up to 2 working days,
M 3 to 5, L 6 to 10, XL more; the size of a stage is the sum of its items in 6.7. No calendar is promised. Stage 0 **starts at once** (the
pre-approval is given); its edits of `unit_spec.dart` and `era_rules_test.dart` follow the coordination rule below, which waits for
nobody (K-07).

**Stage 0 is pure refactoring and leaves every game result and every save unchanged (the three display renames of D-35 change display text only); every later stage adds content on purpose** and says so in its pull
requests (11.4). The content is scenario-neutral (D-24, ADR-010): no stage unlocks or locks anything for one scenario, and the scenario
session is told which ids arrive and which thresholds move before each stage that adds a technology of eras I to V merges (1, 2, 7, 9,
10, 11, 12 and 13; K-19), by a note in the pull request description (the coordination rule below).

**The standard exit criteria** hold for every stage and every pull request; the rows of the table add their own to these six, and the **exit
checklist of the stage** (below the table) lists them as boxes. "Measured" means a command whose output is attached to the pull request.

1. **Tests.** `dart test` in `packages/game_core` and `flutter test` in `flutter_app` are green. **Test time is advisory** (N-07): `dart test -x slow` is run three times
   on the base and three times on the head of the pull request, and a head median more than 10 % above the base median is a warning in the description and never
   blocks alone (a wall-clock difference of that size is inside the noise of a shared machine). **CI time is a hard rule** (review of 2026-12-21, finding 12): on the last green run
   on `main` and on the pull request's own run, the duration of the jobs `game-core` and `flutter-app` is at most **half of the `timeout-minutes` of the job**
   (45 minutes each today, so at most 22 minutes; PR 0.3a records both durations). A pull request whose own run is above that cuts the cost of its tests (fewer turns or seeds in
   a test case) or raises `timeout-minutes` of that job in the same pull request (a workflow file is free to edit, as PR 3.4 does for the `determinism` job), so that the duration is
   again at most half of it. A criterion written "in N seeded games" is a **tool run**: the command and its output are attached to the pull request, and it is not a `dart test`
   case unless the whole case takes under 5 seconds. A test case that takes longer carries `@Tags(['slow'])` (the tag is declared in
   `packages/game_core/dart_test.yaml`, PR 0.3a; no such file exists today) and still runs in CI, where it counts toward the half.
2. **Analyzer.** `dart analyze` of `game_core` and `flutter_app` shows no more findings than the baseline recorded in PR 0.3a
   (Appendix C).
3. **Determinism.** `dart run tool/determinism_check.dart` prints identical result lines on two runs of the head with the same options: the
   script `packages/game_core/tool/determinism_head_twice.sh` (PR 0.3a, a pure tool, for the sets of
   `determinism_base_vs_head.sh`: `default`, `classic` and `options`; PR 3.4 adds the fourth, late-era set `late` to both scripts) prints `RESULT PASS`; the replay tests pass
   (`recording_test`, `replay_fixture_test`, PR 1.6). A stage 0 pull request additionally passes `determinism_base_vs_head.sh` itself
   (base equals head). A content pull request changes games on purpose, so that script is red for it **only in the sets marked `reachable by this PR: yes`**; every set marked
   `no` stays byte-identical, and the procedure of "The determinism job and content pull requests" below says what the pull request attaches and when it merges (Q-21).
4. **Performance.** The performance gate of N-02, on a fixed input: every counter of the fixed-call scenarios `calls-mid` and `calls-late`
   (and of the stealth and stride scenarios of the stages that add them) is equal to the base for a pull request that adds no rule or AI
   behaviour, and for any other the per-call ratios are within their bounds (tiles per search at most `1.05 x` the base `+ 1`, the other
   bounds in N-02); the totals of the game scenarios `save-mid` and `save-late` are equal to the base for the first kind and advisory for
   the second; plus the bounds of the stage row (N-02b for the stages with stealth units, the stride bounds of stage 14); wall-clock time
   is advisory and never blocks alone. **Before the fixed-call scenarios exist** (PR 0.3c not merged yet) a stage 0 pull request is held to the three existing
   counters of the game scenarios `save-mid` and `save-late` (`pathCalls`, `reachCalls`, `idCalls`), equal to the base.
   A pull request of this concept is never held to a speed-up; the label-gated `speedup-guard` workflow stays for optimisation pull
   requests only.
5. **Models are optional and never a gate** (decided, review of 2026-12-21, finding 5). No stage and no pull request needs a model: a unit or a building without a manifest entry is drawn as the
   coloured capsule or the generic figure (Q-08, 6.4), which satisfies every exit criterion. `dart run tool/model_report.dart` (in `flutter_app`) prints MISSING for such a kind
   and exits 0: its output is information, never a check, and no test fails for a missing entry. A manifest entry may reuse an existing `.glb` with its own `id` and `scale` at any time (the light tank
   on the tank body, the jet bomber on the bomber, 6.4). New `.glb` files come only from the optional task after stage 16 ("Optional task: models" below), which needs Blender and blocks nothing.
6. **Balance.** A stage that adds or changes fights runs `tool/counter_matrix.dart` (the engagement pass and the reach pass, 6.3) and, from
   stage 1, **one tournament measurement per stage** under the **tournament gate** of section 17, on the head of the stage's last content slice (K-17); the report goes to
   `docs/concept/arsenal/analysis/`.

**The determinism job and content pull requests (decided, Q-21; sets by review of 2026-12-21, finding 4).** The `determinism` job of `.github/workflows/tests.yml` runs
`packages/game_core/tool/determinism_base_vs_head.sh`, which plays the fixed AI games of the sets `default`, `classic` and `options` (PR 3.4 adds `late`) on the base (`origin/<base branch>`) and on the
head **live** and exits 1 on any difference. It reads no stored baseline file, so a regenerated file cannot turn it green, and a content
pull request turns it red in every set that its content can reach, **and in no other**. The procedure of the agent, without a human:

1. **Which kind of pull request is it?** A *content* pull request changes a rule, a table value, an AI decision or content a game can
   reach (a unit, a technology, a building, an event, an option). A pull request that only adds UI, models, tools, tests or documents
   changes no game: it keeps the job green, and a red job on it is a defect that blocks the merge until the cause is found.
2. **Regenerate what the repository stores, in the same pull request.** The files that pin game results are the behaviour lock
   `packages/game_core/tool/bench/baseline/golden.json` (`dart run tool/bench/bench.dart golden --suite full --update`; the file says it
   is changed only when the game is meant to play differently), the replay fixture of PR 1.6 under `packages/game_core/test/fixtures/`
   (re-recorded with `tool/record_fixture.dart` when `replay_fixture_test` no longer replays `exact`: what turns it red is a change of a rule, a number or a table, or of the world generator where the game is played (terrain, forests, resources: the start line holds the map as its seed and rebuilds it), **by any session**, and the pull request that causes it re-records it; a change of what a computer player decides never does, because `GameRecorder.replay` re-applies the recorded commands and id counters and asks no agent), the count pins of
   `era_rules_test` and the other pins, and the balance reports under `docs/concept/arsenal/analysis/`. The frozen neural golden
   vectors and the golden choices of `ai_counter_picker_test` (stage 0, with fixed states that hold none of the four legacy technologies that gain an unlock later, 6.5; the one exception, the hidden types of PR 16.3, is named there) are **never** regenerated: a failing one means a frozen rule moved, and the pull request is wrong. The unit mix of Very easy and Easy is not on this list: it is a band measured by a tool run (6.5), compared with the stage 0 file and not with the previous stage. The description
   carries a table **"baseline file | why it changes | which change of this pull request causes it"**, one row per regenerated file;
   afterwards `bench.dart golden --suite full --check` prints no difference and the replay and pin tests are green.
3. **The job itself, set by set.** The description of a content pull request carries the **set table**: one row per determinism set (`default`, `classic`, `options`, and `late` from PR 3.4), each
   with **`reachable by this PR: yes` or `no`** and the reason, that is, which unit, technology, era or rule of this pull request can occur in a game of that set. The agent decides it
   mechanically: `determinism_check.dart` prints, per game, one extra line `eras players N seed S: <the highest era any player reached>` (PR 0.3a; it is not a result line, `determinism_base_vs_head.sh`
   compares only lines that start with `players`, so no comparison sees it) and the agent reads the highest value of each set from `out/base.<set>.txt` and `out/head.<set>.txt` (the larger of the two counts, because a change of the thresholds can move the head's eras). A set is marked `yes` only when the change is **not tied to an era** (a table
   value, a rule or an AI decision that applies in every game) or when the lowest era of its content (the era of the unlocking technology of a unit, the era of a technology, the era whose size a new
   technology changes, because that moves the threshold that opens the next one) is **at most** the highest era the set printed; otherwise it is marked `no`. **A set marked `no` must stay byte-identical**
   (its `diff.<set>.txt` is empty); a difference there is a change of the legacy game that nobody intended and **blocks the merge** until its cause is removed. Only a set marked `yes` may differ, and each of its
   differences needs its **row in the baseline table** of step 2; a content pull request whose sets are all marked `no` and identical keeps the job green and merges like any other. Stage 1 (the counter table, the technologies of eras II to V) and stage 10 (the ladder of eras I to III) usually mark every set `yes`; stages 3, 4, 6, 8, 14 and 15
   (content of era VI) usually mark every set that never reaches era VI `no`. The agent merges a content pull request when **the only red check is `determinism`**, every differing set is marked `yes` and the description carries
   (a) the difference report of the script (`diff.<set>.txt`: the games that differ; the job log prints the first 12 lines of each file, `determinism_base_vs_head.sh:44-46`, and PR 0.3a adds an `actions/upload-artifact` step with `if: always()` for `out/diff.*.txt` to the `determinism` job, a workflow edit that changes no game, so the whole files are attached to the run; the agent attaches the excerpt or the files), (b) `determinism_head_twice.sh` printing `RESULT
   PASS` (the head is deterministic, so red means "differs from the base on purpose"), (c) the table of step 2, and for a baseline that
   cannot be regenerated inside the pull request (it lives outside the repository or on `main`) the sentence that names it and says
   why, (d) the sentence "intended change: <the item of this section>" for the change that moves the games, and (e) the set table; and the differing
   lines are result lines (`players N seed S: ...`), not a missing output or an exception. A red check with **any other cause** (a
   failed test job or web build, a crash or an empty output of the script, a difference the table cannot explain, a red job on a
   pull request that changes no game) **blocks the merge**. A job that hits its `timeout-minutes` prints no `players` lines: the cause is removed in the same pull request, by cutting the turns of the late set or by raising the timeout, never by merging with it.

**Autonomous execution (decided).** (1) The implementing agent merges its own pull requests when `tests / game-core`, `tests /
game-world`, `tests / game-scenarios`, `tests / flutter-app`, `tests / backend-service` and the web build (`Deploy to GitHub Pages /
build`, run on pull requests) are green, the standard exit criteria hold with their output attached, and the determinism rule above
is met. The iOS and Android build steps (`release-ios.yml`, `release-android.yml`) are ignored whether they failed or are still
running: they take long and block nothing. **A check whose `paths` filter does not match the changed files is not expected** (review of 2026-12-21, finding 13): the agent reads the
expected checks from `gh pr checks` two minutes after the push and from the two filters. `tests.yml` runs all its jobs for `packages/**`, `flutter_app/**`, `backend_service/**` and
`.github/workflows/**`; the web build runs only for `flutter_app/**`, `packages/game_core/**`, `packages/game_world/**`, `packages/game_scenarios/**` and its own workflow file. So a pull request that
changes only `backend_service/**` or only `tests.yml` shows the test checks and no web build, and a pull request that changes only files under `docs/` starts none of these checks and merges without them.
(2) The stages go in the default numeric order, or in any other order that respects the dependencies ("Order of the stages" above); a pull request of a stage is opened only when the
stages it depends on are merged. (3) A gate that fails is fixed in the code; a tournament gate is decided once by the rule of section 17 and is never played again to get a better draw. A numeric **proposal** that a measurement shows to be
wrong (a balance threshold, a bound) is replaced by a new Proposed decision row (D-42 onward) that names the number, the measurement
and the new value, and the work goes on; a number or rule the owner decided is never changed, and no exit criterion is dropped.
(4) The acceptance of this concept (status Accepted, 2026-12-21) ended the Draft status of section 9: a decision is never edited, and a finding
that contradicts the text is a new row that supersedes the old one. (5) For a complex pull request (size L or XL, a hot path, a
rule of 6.2) the agent may ask one independent review at its end and apply it; cheaper reviews may be asked as often as wanted.
(6) After each merged stage the agent edits the status line at the end of this section. (7) **The stage file** (review of 2026-12-21, finding 10): before the first pull request of a stage the agent copies the exit checklist of that stage
(below the table) into `docs/concept/arsenal/stages/stage-NN.md` and adds one box for every named test of the stage and for every row of Appendix A and Appendix C whose column "Stage" names it, each with its source line in
this document. It ticks the boxes in the pull requests; a stage is complete only when every box is ticked or the unticked one is covered by a Proposed decision row (rule 3). The file quotes the concept and decides nothing; a pull request that changes only that file is a
docs-only pull request and merges without checks.

**Coordination with the parallel scenario session (decided; nobody waits).** The scenario session (`ConceptScenarioEngine.md`) owns
the conflict-zone files of section 3. (1) Before a stage the agent reads the field "Implementation" of that concept (its status
header) and lists the open pull requests of the other session (`gh pr list --state open`, and `gh pr diff <n> --name-only` for the
files). (2) A conflict-zone file may be edited when the change is **minimal and additive** (one line, one appended `case`, one new
field with a default) and the branch is rebased onto the newest `origin/main` immediately before the merge. (3) **One rule for every stage**
(review of 2026-12-21, finding 1): if a file that a slice needs has an open pull request of the other session, the agent first finishes the other slices **of the same stage**, then takes the next stage
that the order rule allows (the dependencies are merged and its files are free); if nothing else is available, or the file is still held by then, the slice ships
with the **smallest additive edit** (one line, one appended `case`, one new field with a default), rebased onto the newest `origin/main` immediately before the merge, and a textual conflict with the other
pull request is resolved by taking `origin/main` and adding the one line again. The agent **never waits** for a pull request of another session, for any stage (stage 15 included), and no stage is dropped or reordered against its dependencies.
(4) "Announce" means a section "For the scenario session" in the pull request description (the new ids, the moved thresholds): the agent never waits for
an answer. Stages 0, 1 and 15 and K-22 cite this rule and add nothing to it.

| Stage | Scope | Exit criteria (besides the standard ones) | Must not change | Depends on (size) |
|---|---|---|---|---|
| 0. Guardrails | `CombatRole` and `UnitSpec.role` for the 31 existing units (6.3); `CounterTable` with no entries and `matchup`; the four readers of `strongAgainst` call `matchup`; **`ArsenalSkill`, `AiProfile.arsenal` and the `AiLevels` column** (D-27: every level gets its value, nothing reads it); tests for the unit unlockers (`canTrain` is true without an unlocker), for the unit roster (`unit_roster_test`, R-24) and for preview equals damage; **freeze of the neural features** (a constant list of the 59 legacy technology ids and a frozen `_legacyEra` in `features.dart` and `observation.dart`); `tool/counter_matrix.dart` skeleton; the three display renames of D-35 (`UnitSpec.name` of `galleon`, `fighter` and `bomber`: "Battleship", "Propeller Fighter", "Propeller Bomber"; ids and saves unchanged); `--start-era N` and `--tech ids` for `tool/tournament.dart`, `tool/ai_duel.dart` and `tool/determinism_check.dart`; a recorded baseline tournament and a `dart analyze` baseline; Q-09 pinned in a test; the derived doctrine threshold `EraRules.skyAndSeaTechs`; the sibling script `determinism_head_twice.sh` and `dart_test.yaml` (the tag `slow`) of PR 0.3a, the work counters of PR 0.3b, the fixed-call bench scenarios of PR 0.3c (N-02), the golden choices of `ai_counter_picker_test` and the base record of the unit-mix tool run of PR 0.3d (6.5) and the late-era tools of PR 0.3e; its edits of conflict-zone files (`unit_spec.dart`, `era_rules_test.dart`) follow the coordination rule of section 16 | **Checklist 0** (below the table): the stage changes no game. `determinism_base_vs_head.sh` is identical on all sets, the 31 matchups equal `strongAgainst`, the neural features are frozen, and the tools (head-twice script, work counters, fixed calls, `--start-era`, golden choices, unit-mix record) exist and are tested. | Any game result; `StrategyKnobs`; network sizes | none (M) |
| 1. Counter system and land counters | Table values (6.3); `pikeman`, `machineGunTeam`, `antiTankGun`, `tankDestroyer`, `mobileFlak`, `attackHelicopter` and the technologies `pike_formations`, `machine_guns`, `anti_tank_weapons`, `rotorcraft` (`anti_air` unlocks `mobileFlak`; `anti_tank_weapons` unlocks the anti-tank gun and the tank destroyer); barracks cost rows; mastery rows; `CounterPicker` and `AiView.matchupPower` (they read the stage 0 dial); UI role and counter lines, preview line; models of the six units; the committed replay fixture (PR 1.6) | **Checklist 1**: `counter_matrix` accepted (no dominator, reach pass), the golden choices unchanged and the unit mix of Very easy and Easy within its band, the tournament gate passes, the replay fixture is committed; 63 technologies and 37 unit types (relative pins). | Neural sizes; knobs; saved AI parameters; the start code | 0 (XL: four M items) |
| 2. Stealth core and submarines | `Stealth`, `StealthRules`, the perception filter (`Perception`, `PerceptionTracker`, `game_screen._known`), tower fire skipping concealed units, the bump, the stealth strike, mines; `submarine`, `destroyer`, `sonar` and `submarines`; covert crossing (the `covert` flag of `MoveUnit` through codec and executor, the covert variant of `TerritoryRules.closedLand`, the covert bits of the path finder caches, `MovementRules`, `BorderCrossing`), `CovertRules.settle`, `IncidentKind.covertIntrusion`; `CovertModule` with its one distinct verb, covert moves at `advanced` (fleet wishes stay in `FleetModule`); UI hint and notifications; models | **Checklist 2**: the fast path returns the same objects without stealth units, `playersIn` with fog off, the bump cases, the tracker oracle, covert crossing, the performance gate with `save-stealth` and the two-viewer case, and the AI and tournament checks of the stage. | The crossing rule of ConceptBorder D-23 for every move without the flag; `TerritoryExpulsion` for ordinary units; neural | 0, 1 (XL) |
| 3. Era VI base, economy and science | The sixth `EraRules` row (`EraInfo(6, 'VI', 'Digital Age', costFactor: 1500, minTurns: 14, maxTurns: 18)`); table-driven era and technology counts in rules, tests and UI; `techs_digital_age.dart` with its ten technologies (`computers`, `networks`, `artificial_intelligence`, `automation`, `precision_agriculture`, `smart_grid`, `smart_logistics`, `additive_manufacturing`, `vertical_farming`, `robotics`), each with an effect (6.3); the era VI research weights and their `ResearchModule.priority` entries with `research_priority_test` (K-20, N-08); UI sixth era; `era_presets.dart` announced; the late-era determinism set (PR 3.4) | **Checklist 3**: era VI exists with its ten technologies, counts and thresholds derived from the tables, 8 of 10 seeded games reach era VI and the AIs can afford it, the golden vectors are unchanged, every technology has an effect. | The content and costs of eras I to V; the network sizes and the frozen features | 0 (L) |
| 4. Cyber warfare | `PlayerResearch.hackedUntil` (written only when above 0); the tick skip in `ResearchRules`; `CyberRules`; `Hack` through codec, executor and event log; `dataCentre` with its `_buildFromJson` case and app switches; `cryptography`, `cyber_warfare`, `firewalls` (`hackResistance`); the `cyberAttack` incident; `CyberModule` (at `advanced`); the Cyber panel, which also shows the research progress of a hacked target (6.8 item 20); model of the data centre | **Checklist 4**: the hack is measured in research ticks (70 % of the unhacked sum, 85 % with `cryptography`), its price is 5 % of `cyber_warfare`, plus the unit tests of the drag, the carry-through and the replay. | The research speed of a player that is not hacked (a test); the network | 3 (L) |
| 5. Stealth air, special forces, nuclear submarine, detectors | `stealthFighter`, `stealthBomber`, `specialForces` (`buildingDamage` 3: sabotage is an ordinary attack on a building, at war only), `nuclearSubmarine`, `awacs`, `mobileRadar` (a land detector unlocked by the existing `radar`); `stealth_technology`, `special_forces`, `nuclear_propulsion`, `aesa_radar`, `sonar_networks`, `counter_intelligence`; `radar` gets `detectionBonus[lowObservable]`; airborne and infiltrator detection (flak tower, airfield, city centre, awacs); `CovertModule` extension (air recon, pre-positioning, first strike); research and wishes for detectors; models | **Checklist 5**: detection by medium (mobile radar 5, AWACS 8, flak and radar), fuel 14 and 18, sabotage at war only, first strikes of covert units at `advanced`, no incident by the lower levels, N-02b on the stealth-air scenarios. | The crossing rule; stage 2 behaviour (its tests stay green unchanged) | 2, 3 (XL) |
| 6. Drones, autonomous vessels, swarms, laser | `reconDrone`, `combatDrone`, `seaDrone`, `unmannedSubmarine`, `droneSwarm`; `drone_warfare`, `autonomous_vessels`, `drone_swarms`, `laser_defence`; the `laserDefence` building (its `_buildFromJson` case and app switches); the low food upkeep of autonomous units; counters by role; AI wishes; models | **Checklist 6**: the drone rows pass the cross-checks, the swarm splash, the laser defence numbers, the AI answers drones within 10 rounds, the upkeep of autonomous units. | Upkeep of existing units; stage 5 behaviour | 3, 5 (L) |
| 7. Rockets and missile defence | `expendable` rules and `splash`; `v2Rocket`, `cruiseMissile`, `ballisticMissile`; `liquid_rockets` (era V, unlocks the silo and the V2), `rocketry`, `missile_defence`, `hypersonics`; `missileSilo` and `missileDefence` with their `_buildFromJson` cases and app switches; `StrikeRules` (`interceptionFactor` also in `CombatRules.damageToBuilding`, `withoutMissilesAt`, the silo limit in `rules/build_rules.dart`); the silo as a `UnitTrainer` class; `StrikeModule` (conventional); UI range ring and warning; models | **Checklist 7**: a cruise missile does 0.42 of its damage against two batteries (preview and attack), a ballistic one 0.72, the silo hooks and limits, replay and AI checks, the building-strike table. | `Attack` for ordinary units; games without missiles | 3, 5 (L, risk Medium) |
| 8. Nuclear and strategic missiles | `manhattanProject` (a landmark, once per player), `nuclearWarhead`, the blast, `nuclearStrike` incident, the confirmation dialog, AI rules (`StrikeModule`, `mayLaunchNuclear`); `nuclear_weapons`; **`icbm`** (trained at the silo; `intercontinental_missiles`) and **`missileSubmarine`** (harbour; `submarine_launched_missiles`; `missileClass` cruise; D-32, ADR-012); no fallout (D-26) | **Checklist 8**: the opinion effects, the warhead and project rules, the blast and `blast_rounding_test`, `missile_submarine_test`, `icbm_test`, the ICBM ring as an outline, and the AI limits (`advanced`, at war only). | Anything else in `GameState` | 5, 7 (L) |
| 9. Espionage | `espionage` (era IV) and `spy` (a stealth infiltrator); the theft of 6.8 item 2; detection by city centres and `counter_intelligence`; the espionage incident (deep diplomacy only); AI minimum; models | **Checklist 9**: the spy steals exactly one technology, the espionage incident, `counter_intelligence`, the AI at `advanced` only. | Research of a player without a spy; `tech_trade_rules.dart` | 2, 5 (M) |
| 10. Ladder I: ancient to early modern | `legionary`, `warElephant`, `catapult`, `galley`, `partisan`; `legions`, `seafaring`, `war_elephants`, `guerrilla_warfare`; counter rows of the five units (roles `footman`, `cavalry`, `siege`, `warship` and `infiltrator`; the existing `siege_crews` gains the catapult unlock), barracks and harbour cost rows, mastery rows, `UnitFactory` cases; the `partisan` as a stealth unit that never captures (`captures` false, 6.2.2 rule 13); the `scenario_fit_test` rows of Europe 2020, Rome, medieval Europe and Napoleon; models; the scenario session is told (K-19) | **Checklist 10**: no dominator with the five units, the scenario rows of Rome, medieval Europe and Napoleon, the partisan detection and `partisan_capture_test`; 100 technologies and 62 unit types (relative pins). | Counter rows between existing roles; the crossing rule for units without `stealth` | 0, 1, 2 (L) |
| 11. Ladder II: the industrial wars | `motorizedInfantry`, `armouredCar`, `howitzer`, `gasArtillery`, `airship`; `motorisation`, `chemical_weapons`, `protective_equipment`, `airships`; the role `gas` and its row (6.2.8); the gas incident through the incident mechanism of stage 2; the `scenario_fit_test` rows of the American Civil War and the First World War; models | **Checklist 11**: 19 roles, the `gas` row, gas hurts only players at war, the opinion rule, `protective_equipment`, the AI limits; 104 technologies and 67 unit types (relative pins). | The counter rows of existing roles (only the `gas` row is added); the incident mechanism | 0, 1, 2 (L) |
| 12. Ladder III a: land and sea of the world wars | `heavyTank`, `rocketLauncher`, `lightTank`, `mechanizedInfantry`, `selfPropelledGun`, `marines`, `carrier`; `heavy_armour`, `rocket_artillery`, `naval_aviation`, `amphibious_warfare`; the existing `armoured_warfare` gains the unlocks of `lightTank`, `mechanizedInfantry` and `selfPropelledGun`; `UnitSpec.hangar` (carrier 5), `MasteryRules.hangarBonus` with the sentence of the navy line, and `AirRules.carrierSeats` with the carriers as an anchor of `AirRules.fuelSlack` and `inFuelRange` (6.2.9, D-30); `UnitSpec.amphibious` and the `NavalRules.disembark` change for the marines (D-33, D-36 answer 5); the "Hangar" and "Airbase" lines of the unit card; models | **Checklist 12**: `carrier_hangar_test` (seats, mastery, the airfield-upgrade and replay cases), marines, the light tank, the rocket launcher, the cross-checks, the navy sentence; 108 technologies and 74 unit types (relative pins). | `AirRules` for games without a carrier; `TerritoryExpulsion`; the mastery effect of the other lines | 0, 1 (XL) |
| 13. Ladder III b: aircraft of the world wars | `jetFighter`, `jetBomber`, `heavyBomber`, `strikeFighter`, `aswHelicopter`, `transportHelicopter`; `jet_engines` (unlocks `jetFighter`, `jetBomber` and `strikeFighter`), `strategic_bombing` (unlocks `heavyBomber`); `rotorcraft` (stage 1) gains the unlocks of `aswHelicopter` and `transportHelicopter`; `UnitSpec.runway` (the transport plane), the check in `NavalRules.embark` and `disembark` and `ActionError.noRunway` (D-31); the fuel ladder (fighter 8, jet fighter 12; bomber 10, jet bomber 14; the strike fighter 11, the heavy bomber 12 and the airship 14 stand outside the chains); the `scenario_fit_test` rows of the Second World War and Vietnam; models | **Checklist 13**: `transport_runway_test`, the heavy and jet bombers, the strike fighter, the ASW helicopter, the fuel ladder, seats on carriers, the AI air roles; 110 technologies and 80 unit types (relative pins). | Stage 12 behaviour (its tests stay green); the paratrooper airlift of the AI | 2, 12 (L) |
| 14. Modernisation, main battle tank, space programme | `exoskeletons`, `hardened_structures`, `integrated_air_defence`, `composite_hulls`, `naval_guidance`, `reactive_armour`, `smart_munitions`, `combined_arms`, `main_battle_tank`, `space_programme`; `mainBattleTank`; `samLauncher` (unlocked by `integrated_air_defence`, one of the ten, which also has `towerRange` +1); the exoskeleton stride (`exoskeletons` gets `Technology.landStride` 2, `ResearchRules.landStride`, `MovementRules.strideOf` and `reachBudget`, the stride in `PathFinder.reachable` and `path`, `MovementRules.moveUnit` and `BorderCrossing`, and in every route cut, reach budget and enemy-reach formula of the AI and the app listed in Appendix A: D-34, ADR-013, with the guard `reach_budget_audit_test`); the wonder `spaceCentre` (landmark slot, once per player; it reveals the map when `state.turn % 20 == 0`, to its owner only); the rogue-AI event (Appendix C names its table); the `scenario_fit_test` rows of Iraq 2003, modern Europe and the modern world powers; models | **Checklist 14**: the counts before the AGI, the stride (`exoskeleton_stride_test`, `reach_budget_audit_test`, the stride bounds), the raid tests, the SAM launcher, the space centre and the rogue-AI event. | Everything of stages 0 to 13 (additions only); games with events off; the network sizes; the movement of a player without `exoskeletons` | 3, 4, 7, 12 (XL) |
| 15. AGI and the research victory | `Technology.chapterCostShare` and `tradable`; the share rule of `EraRules.costOf`; `agi_1` and `agi_2` in `techs_digital_age.dart` (they close the science branch; `agi_1` requires the 39 other technologies of era VI); `ResearchRules.victoryTech`, `victors` and `raceOf`; `GameState.researchVictory` (written only when false), the `_gameOver` branch, `winnerIds`, `victoryKind` and the wider cache key of `isGameOver`; `TechTradeRules.problem` with `notTradable` and `EventRules.pickFind` skipping both technologies; the tools that grant the whole tree (`--alltech` of `tool/tournament.dart`, the `alltech` argument of `tool/ai_sim.dart` and `tool/fort_sim.dart`) skip `victoryTech`; `GameSetup.researchVictory`, `SetupOption.researchVictory`, the lines of `SetupOptions` and `StartOptions`, `GameStateNotifier.setResearchVictory`, the options-panel row and the hiding of the option for every scenario (the coordination rule of section 16, K-22); the research cards, the HUD badge and banner and the game-over title; the AI reserve (`AiPlan.agiReserve` through `AiPlan.canSpend`, called by every spending module, `ai_agi_reserve_test`) and race awareness (`AiView.researchRace`, `ResearchModule`, `DiplomacyModule`, `HuntModule`, `SiegeModule`; 6.5); `research_priority_test` entries | **Checklist 15**: the AGI cost and victory tests, `tradable`, the option, the pace report, the alliance rules (lock exception, no alliance with a leader, leaving at the start, war within a turn) and the reserve with its exempt payments. | A game without the option on `main` (a default save and its checksum); the neural features (the 59 legacy technologies); the scenario files | 4, 6, 8, 14 (L, risk Medium) |
| 16. Unit upgrade path (D-37, R-30) | `UnitSpec.successor` on 16 rows of eight chains (6.2.12; two numbers of 6.3 change: `motorizedInfantry` attack 14 and `mainBattleTank` about heavyTank x1.2); a static `listCost` on `Barracks` (its table becomes `static const`), `Harbour` and `Airfield`; `UnitUpgradeRules` (`price`, `check`, `canUpgrade`, `upgrade`, `replacedIn`, `upgradeable`); `ActionError.noUpgradeBase`, `actionsSpent` and `cargoAboard`; the command `UpgradeUnit` (codec, executor arm, event log, `FogRules._actorPosition`, `AgentSession.upgradeUnit`); the training lists hide replaced types (3D panel, classic panel, autopilot, AI candidate lists); the "Upgrade" tile of the unit card, the successor lines of the unit info and the army-overview need; `ArsenalSkill.upgradesUnits` and `UnitUpgradeModule` at `advanced`; a sentence in `docs/veterans.md` | **Checklist 16**: `unit_chain_test`, `unit_upgrade_test`, the hidden lists, the codec and replay, `ai_unit_upgrade_test`, the widget tests, the price share and the tournament gate; the counts stay 122 and 82. | `TrainingRules.trainUnit` and every price and stat except the two numbers named; `GameState` and `GameStateNotifier` (no field, no method); the network and the knobs; the unit types and technologies (122 and 82 stay) | 10, 11, 12, 13, 14 (M) |

Running technology totals after each stage (the figures of the default numeric order; in another order the totals in between differ and a pull request pins its base plus its own additions,
"Count pins are relative" above; the final 122 does not change): **59, 63 (stage 1), 65 (2), 75 (3), 78 (4), 84 (5), 88 (6), 92 (7), 95 (8), 96 (9), 100 (10), 104 (11), 108 (12), 110 (13),
120 (14), 122 (15), 122 (16)**; unit types 31, 37, 39, 39, 39, 45, 50, 53, 56, 57, 62, 67, 74, 80, 82, 82 and 82 (stage 16 adds none); the thresholds that open eras II to VI end at 9, 10, 8,
11 and 13. The detail, with the era sizes per stage, is in Appendix E.

**Exit checklists (decided; review of 2026-12-21, finding 10).** The cell "Exit criteria" of the table above is a short summary; **the criteria are the boxes below**, one box for each criterion, each with the test or the tool command that measures it, so that no criterion is lost inside a long table cell after a context summary.
The six standard criteria hold in every pull request of every stage besides these boxes. A stage is complete only when every box of its checklist is ticked in its pull requests (autonomous execution, rule 7: the agent copies the list into `docs/concept/arsenal/stages/stage-NN.md` before the first pull request of the stage). A box that starts with a pull
request name (`[0.3a]`) is ticked by that pull request. The boxes with counts, thresholds and "all" are relative pins ("Count pins are relative"). The boxes quote the exit cells of the table as they stood before this split, word for word, except where the review of 2026-12-21 changed one (the box then names its rule).

**Checklist 0: Guardrails**

- [ ] **[every PR]** `determinism_base_vs_head.sh` PASS on all sets (identical)
- [ ] **[0.1]** a test proves `matchup == strongAgainst[domain] ?? 1.0` for every pair of the 31 existing unit types
- [ ] **[0.1]** preview equals damage
- [ ] **[0.2]** feature vectors for existing states equal the golden vectors, including a state exactly at an era threshold and one at the V to VI boundary (7 of the 11 era V ids plus `radar` gives era 5, N-05)
- [ ] **[0.1]** `UnitSpecs` length equals the enum length (pinned)
- [ ] **[0.5]** `unit_names_test` (every display name is unique and every `UnitType` id and save name is unchanged, D-35)
- [ ] **[0.3d]** `ai_counter_picker_test` passes on this head with expected values written from the unchanged modules (the only frozen record of Very easy and Easy), and `tool/ai_units.dart --mix --compare` against the base record stored by this stage prints no difference (the same code and the same seeds give the same mix; the band of 10 points applies from stage 1 on)
- [ ] **[0.4]** `ai_levels_test` pins the `ArsenalSkill` of every level, and a grep in the pull request shows `.arsenal` only in `ai_profile.dart` and `ai_levels.dart`
- [ ] **[0.3e]** `--start-era 4` on the three tools starts every player with `EraPresets.techsFor(4)` and research goes on (test; the library rule is handled, Appendix C)
- [ ] **[0.6]** `EraRules.skyAndSeaTechs` is 40 and derived (eras I to III plus 3; `era_rules_test`)
- [ ] **[0.3a]** `determinism_head_twice.sh` prints PASS on the head (the sets of `determinism_base_vs_head.sh`, each run twice)
- [ ] **[0.3a]** `docs/concept/arsenal/analysis/baseline-<date>.md` holds `dart --version` and `flutter --version`, the `dart analyze` counts of `game_core` and `flutter_app`, the CI durations of `game-core` and `flutter-app` (against half of their `timeout-minutes`) and the branch protection of `main` (required checks and reviews; a required `determinism` check or an unsatisfiable required review is written on the status line and stops the content pull requests, 0.3a)
- [ ] **[0.3a]** `packages/game_core/dart_test.yaml` declares the tag `slow`; `determinism_check.dart` prints the `eras` line per game; the `determinism` job uploads `out/diff.*.txt` with `if: always()`
- [ ] **[0.3b]** the bench scenarios print the new work counters (N-02) and `bench.dart compare` prints the ratios of N-02 (3); the three existing counters equal the base
- [ ] **[0.3c]** the hand-count test of the fixed-call program passes (one reach query of budget 3 gives `reachCalls` 1 and `reachNodes` 25) and `calls-mid` and `calls-late` have their base record in `baseline-<date>.md`
- [ ] **[0.3e]** the Q-09 save-by-name test passes and the stage 0 record of the tournament gate (section 17) is stored under `docs/concept/arsenal/analysis/tournament/`

**Checklist 1: Counter system and land counters**

- [ ] `counter_matrix_test` passes (PR 1.0) and the `counter_matrix` report is accepted: the cross-checks (a) to (d) of 6.3 hold, the reach pass included (no dominator; the counter side wins a cost-equal engagement with at least 60 % of its force left, proposal)
- [ ] `ai_counter_picker_test`: `ArsenalSkill.none` returns the input order unchanged and `AirModule` and the land list choose what they choose today at `none` (golden choices)
- [ ] the golden rows of `ai_counter_picker_test` stay as PR 0.3d recorded them, and the unit-mix tool run for Very easy and Easy is attached with every legacy role within 10 points of the stage 0 record (6.5, proposal)
- [ ] `ai_air_roles_test` (`AirModule` counts and wishes by role: two aircraft of the role fighter are two fighters whatever their type)
- [ ] the tournament gate of section 17 passes (one measurement on the head of PR 1.4, the last content slice; proposal, Q-16)
- [ ] `tool/ai_units.dart` shows pikemen trained against cavalry-heavy opponents
- [ ] `era_rules_test` pins 63 technologies and derives the thresholds from the tables instead of typing them; 37 unit types are pinned
- [ ] `mastery_test` and `unit_roster_test` cover the six new units
- [ ] `tank_destroyer_test` (24/8/150, range 2, 4 actions: it beats a cost-equal tank engagement and loses to infantry by the counter table)
- [ ] the stage 1 replay fixture is committed and replays exactly (`ReplayResult.exact`: 0 mismatches, 0 rejected)

**Checklist 2: Stealth core and submarines**

- [ ] With no stealth unit on the map `Perception.of(s, p)` and `PerceptionTracker.of(s)` return the same object as they return without the concealment layer (the real state with fog off, the same fog state with fog on) and `perceptionScans` shows no scan beyond the O(units) check (unit test)
- [ ] with fog off and a concealed unit the filtered state carries `playersIn` (a rival whose only unit is a concealed submarine and who has no base is not eliminated on the perception: `stealth_rules_test`)
- [ ] and the committed stage 1 command log replays exactly, or is re-recorded in the pull request with the reason (step 2 of the determinism procedure: new era IV and V technologies, tower fire and the bump can move it; `replay_fixture_test`; `rulesVersion` is not raised, `exposedRound` is hashed only when above 0)
- [ ] the tracker `check` oracle is green over seeded games with submarines
- [ ] the `stealth_attack_test` cases of 6.2.2 pass (a move onto or through a tile with a concealed enemy at war succeeds, ends early and exposes both; `validMoves` offers that tile) and the scenarios of 6.2.3
- [ ] alternating covert and ordinary path queries equal the unmemoized answers
- [ ] a Medium AI with a submarine next to a neutral neighbour issues no move that ends or passes on closed land (0 in 20 seeded games, proposal)
- [ ] `counter_matrix` runs the stealth strike and check (c) for the submarine (PR 2.0, `counter_matrix_test`)
- [ ] tournaments with submarines: no stall (`tool/stall_probe.dart`), the AI builds destroyers against submarines, and Very easy and Easy train no ship or aircraft of a new type and keep every legacy role within 10 points of the stage 0 record (the unit-mix tool run and the fleet list of 6.5: today's list first, cut to the legacy types at `none`; the golden rows of `ai_counter_picker_test` unchanged)
- [ ] performance: the gate of N-02 on the fixed-call scenarios `calls-mid` and `calls-late` (stealth-free saves) and N-02b on `save-stealth` and `calls-stealth` (made by `ai_duel.dart --start-era 4 --tech submarines --save-at`, submarines on both sides)
- [ ] Q-02, Q-15 and Q-19 decided
- [ ] N-02b, the second case: alternating two viewers on one state gives one scan for each on the first pass, no scan on the second and identical list identities on the second pass (the one-slot-per-side cache of 11.4 (2))

**Checklist 3: Era VI base, economy and science**

- [ ] Written relative to what is merged: `EraRules.eras.length` is 6 and no literal count of eras or technologies remains outside the frozen neural features (a grep in the pull request)
- [ ] `era_rules_test` and `era_catchup_test` derive every count and every threshold from `TechTree.standard` and `EraRules.eras` (`ceil(0.6 x n)` plus the key technology), so they pass whichever of the stages 1 and 2 are merged
- [ ] at least 8 of 10 seeded three-player AI games started with `--start-era 5` reach era VI within 80 rounds and finish without exception (proposal), and in those games at least 8 of the 10 `basic` or `advanced` players complete 3 era VI technologies within 60 rounds of reaching era VI (proposal: era VI's cost factor is 1500, ten times era V's 150, and era IV's 200 is above era V's, so affordability is not a given; `tool/ai_duel.dart` prints the cost of each era VI technology in rounds of the player's income, a line added in PR 3.3)
- [ ] `EraPresets.techsFor(6)` is closed under `requires` and `EraRules.eraOf` of a player with the whole tree is 6
- [ ] the golden vectors of stage 0 are unchanged with the ten new technologies present
- [ ] every technology has an effect or an unlock (`tech_effects_test`)
- [ ] `docs/era-research.md` updated

**Checklist 4: Cyber warfare**

- [ ] **One measured criterion, in research ticks** (review pass 4, finding 4): over the 10-round hack window the sum of the research ticks applied to the victim's universities (the `turnsLeft` decrements of `ResearchRules.advance`, per university) is **70 % of the unhacked sum, within one tick per university** (drag 300 per mille, deterministic by `skipsTick`), and **85 % within one tick with `cryptography`** (drag 150); the test plays the window twice from one saved state with the computer players off (only the commands of the test), so the two runs cannot diverge. **The number of completed technologies is reported, not gated:** an era VI technology takes 14 to 18 rounds, so a victim completes 0 to 3 in the window, the counts are small integers that depend on the phase of each running research, and the standard error of a 25 to 35 % band would be 10 to 15 points
- [ ] `tool/cyber_window.dart` prints both figures over 50 seeded games
- [ ] The unit tests that carry it: `CyberRules.priceOf` equals 5 % of `EraRules.costOf` of `cyber_warfare` per resource and `Hack` charges exactly it (`notEnoughResources` below it)
- [ ] `skipsTick` skips 30 +-1 of 100 rounds at drag 300
- [ ] a drag never exceeds 300 per mille (assert 300, the formula's maximum at resistance 0; the 500 is only the `hackResistance` of `cryptography`)
- [ ] `cryptography` halves the drag
- [ ] `hackedUntil` survives `ResearchRules.advance` for a player without a library
- [ ] a recorded replay with hacks reproduces its checksum
- [ ] a state without a hack serialises and hashes as today

**Checklist 5: Stealth air, special forces, nuclear submarine, detectors**

- [ ] The detection scenarios of 6.3 per medium pass (base ranges of 5 for mobile radar and 8 for AWACS before signature and bonuses, as in 6.3 (D-84)), the fuel of the stealth fighter is 14 and of the stealth bomber 18 (the top of the aircraft ladder: test), including a flak tower against a stealth fighter without radar, with `radar` and with `aesa_radar`
- [ ] a sabotage test (a `specialForces` attack on an enemy building at war works, at peace it is refused)
- [ ] in 10 seeded games at `advanced` the tournament log shows at least one first strike of a covert unit (proposal)
- [ ] Very easy, Easy and Medium create no incident by themselves (0 in 20 seeded games each)
- [ ] N-02b on the new bench scenarios `save-stealth-air` and `calls-stealth-air` (stealth aircraft on both sides, made by `ai_duel.dart --start-era 5 --tech stealth_technology --save-at`)
- [ ] the fast-path test of stage 2 still passes

**Checklist 6: Drones, autonomous vessels, swarms, laser**

- [x] The cross-checks (a) to (c) of 6.3 hold with the drone rows (a drone loses a cost-equal engagement against flak or fighters with at most 40 % of its force left, proposal)
- [x] a `droneSwarm` attack hits the units within its splash (test)
- [ ] the laser defence rule of 6.2.6 rule 6 (x0.80, x0.90, radius 3, x0.70 against drone attacks) as a test
- [ ] the AI trains flak or fighters within 10 rounds of seeing enemy drones in at least 8 of 10 seeded games (proposal)
- [x] the food upkeep of an autonomous unit is below that of its crewed twin (a test)

**Checklist 7: Rockets and missile defence**

- [ ] **A cruise missile against a tower with two batteries in range does 0.42 of its damage, in the preview and in the attack** (0.65 per battery, 6.2.6; the same test against a unit and a building)
- [ ] a ballistic missile or V2 does 0.72 of its damage against two batteries (0.85 per battery, proposal)
- [ ] a captured, rammed or destroyed silo removes the missiles standing on its tile (one test per path: ram, attack on a defensive building, capture, blast)
- [ ] `siloPerCity` and `missilesPerSilo` are enforced
- [ ] a move command for a missile is refused and the missile is consumed by its attack
- [ ] replay with launches reproduces its checksum
- [ ] the AI builds batteries when it sees missiles and uses missiles only at war, from `basic` (tournament log)
- [ ] `counter_matrix` prints the building-strike table (PR 7.0), and with four batteries a cost-equal missile volley razes a city centre at least 2 rounds later than a ground siege does (proposal, 6.3 check (d))

**Checklist 8: Nuclear and strategic missiles**

- [ ] With deep diplomacy every AI's opinion of the actor falls by the amounts of 6.2.6 rule 4 (test)
- [ ] a warhead cannot be trained without the project (`wonderMissing`) and the project exists once per player
- [ ] the blast changes units and buildings only (the keys of the state are the same as before: test) and **`blast_rounding_test`** (a unit at 9 health dies, one at 10 keeps 1, a missile dies, a building at 3 health keeps 1)
- [ ] in 100 seeded games the AI never launches a warhead in peace or as a first strike (log count 0) and only at `advanced`; no crash
- [ ] the confirmation dialog has a widget test
- [ ] **`missile_submarine_test`**: a range-12 strike on a city and on a ship, the interception factor applies (two batteries leave 0.42 of a cruise strike), the unit is exposed for two rounds after the strike and a destroyer in detection range hits back, it cannot fire a warhead and the only state it writes is `exposedRound`
- [ ] **`icbm_test`**: a tile 49 away is hit and one 51 away is out of range (range 50, a large map), has the ballistic class, needs a silo and is consumed by its strike
- [ ] `tool/counter_matrix.dart` includes the missile submarine with the reach pass (K-24: the destroyer and the nuclear submarine that hunt it win a cost-equal engagement with at least 60 % of their force left, proposal), and the building-strike table of 6.3 (d) is extended by the ICBM volley (a silo and a city centre, 0 to 4 batteries)
- [ ] the AI uses the missile submarine only at `advanced` and only at war
- [ ] the ICBM range ring is drawn as an outline only: a widget test asserts its node count for range 50 (PR 8.4, 6.4)

**Checklist 9: Espionage**

- [ ] A spy within 3 tiles of a target city centre that is given `StealTechnology` (6.8 item 2) steals **exactly one** technology the target has and the thief lacks (test)
- [ ] a caught spy books the `espionage` incident (weight -6) and is expelled
- [ ] `counter_intelligence` raises the detection range by 2 (test)
- [ ] no theft when the target has nothing the thief lacks
- [ ] the stolen technology counts toward the era thresholds like any other
- [ ] the AI uses spies only at `advanced` (6.5)

**Checklist 10: Ladder I: ancient to early modern**

- [ ] `counter_matrix` cross-checks hold with the five new units (no dominator)
- [ ] the `scenario_fit_test` rows of Rome (with Hannibal), medieval Europe and Napoleon pass
- [ ] the partisan detection scenario (found by a city centre within 3, by any unit adjacent, by a `counter_intelligence` holder from 5, 6.2.2) passes and a partisan crosses covertly only with the flag
- [ ] **`partisan_capture_test`** (6.2.2 rule 13: a partisan beside an undefended library of a player it is at war with cannot take it, a `rider` can; a partisan 4 tiles from each rival library at peace, war declared, takes none in that turn; every land spec with a `stealth` field has `captures` false)
- [ ] `era_rules_test` pins 100 technologies and 62 unit types and derives thresholds 9, 10, 8 for eras II to IV
- [ ] if the replay fixture breaks, it is re-recorded in this pull request and the reason is stated

**Checklist 11: Ladder II: the industrial wars**

- [ ] `combat_role_test` asserts 19 roles
- [ ] the `gas` row is pinned (footman x1.5, ranged x1.4, pikeman x1.4, cavalry x1.3, machineGun x1.4, armour x0.3, proposal) and the no-dominator test holds with it
- [ ] a gas attack hurts only the units of players at war with the attacker within the splash (an own unit and a unit at peace in the blast stay unharmed: test)
- [ ] with deep diplomacy every player not allied with the actor loses 10 opinion points (test), without it nothing is booked
- [ ] `protective_equipment` gives +10 % defence to the infantry line (test)
- [ ] the AI uses gas only at `advanced` and only at war (0 gas attacks by Very easy, Easy and Medium or against a player at peace in 100 seeded games)
- [ ] `era_rules_test` pins 104 technologies and 67 unit types and threshold 11 for era V

**Checklist 12: Ladder III a: land and sea of the world wars**

- [ ] **`carrier_hangar_test`**: 5 seats by default, the sixth aircraft in range of one carrier is out of fuel range, two carriers share the load (an aircraft with a single carrier in range is seated first, then by id), a move that unseats another aircraft is named by the preview, an aircraft within range of an airfield takes no seat, navy mastery level 2 gives 6 seats and level 10 gives 10, a sunk carrier frees nothing (its aircraft are out of range), a game without a carrier computes nothing (a guard test)
- [ ] **the same unit list with an upgraded airfield gives a new allocation, and a replay in which `carrierSeats` is called (as the unit card does) before an `UpgradeBuilding` of an airfield has the same checksums as a replay that never calls it**
- [ ] an aircraft on a seat is not out of fuel and outside the seats the existing attrition applies
- [ ] a carrier gives no healing and no training
- [ ] `TerritoryExpulsion` needs no change (its test passes unchanged)
- [ ] **`marines_landing_test`**: a marine attacks a unit on the round it lands, a soldier cannot, a marine with 0 actions left stays at 0
- [ ] `light_tank_test` (15/5/90, range 2, **9 actions**, vision 3: three times the driving range of the tank; it captures like the other combat units; D-35, K-27; the 18 tiles with the stride are tested in stage 14)
- [ ] `rocketLauncher` splash test
- [ ] the cross-checks (a) to (d) of 6.3 hold with the new rows (the reach pass gates the self-propelled gun, the rocket launcher and the light tank at stride 1 and 2)
- [ ] `mastery_test` pins the sentence of the navy line (K-23)
- [ ] `era_rules_test` pins 108 technologies and 74 unit types and threshold 12 for era VI
- [ ] states without a carrier give the same `AirRules` results as before (test)

**Checklist 13: Ladder III b: aircraft of the world wars**

- [ ] **`transport_runway_test`**: a plane refuses to unload an ordinary soldier away from an airfield and accepts it on one, a paratrooper jumps from anywhere, a plane refuses to load away from an airfield, a helicopter loads and unloads anywhere (also over a field next to a city of its owner), carries 2 and refuses a third, a closed border still blocks the unloading (`borderClosed`)
- [ ] **`heavy_bomber_test`**: fuel 12, building damage 8, the fighter factor beats it
- [ ] one table test pins the fuel ladder (every aircraft of 6.3)
- [ ] `jet_bomber_test`, `strike_fighter_test`
- [ ] `asw_helicopter_test` (it detects `submerged` within 4, a destroyer within 6)
- [ ] the new aircraft take seats on the carriers of stage 12 (`carrier_hangar_test` passes unchanged)
- [ ] `ai_air_roles_test` (6.5): an AI with 4 jet fighters and no propeller fighter wishes for a bomber and not for another fighter while its wanted air force is reached, and a bomber ratio counts a jet bomber as a bomber
- [ ] `era_rules_test` pins 110 technologies and 80 unit types and threshold 13 for era VI

**Checklist 14: Modernisation, main battle tank, space programme**

See [stage 14 evidence](stages/stage-14.md) for the checks completed locally.

- [ ] The counts by test before the AGI: era VI has 39 technologies in the six branches (41 with `agi_1` and `agi_2`, which arrive in stage 15), 120 technologies and 82 unit types, era sizes 14, 16, 12, 18, 21 and 39, thresholds 9, 10, 8, 11 and 13 (derived from the tables)
- [ ] the no-dominator test over 82 types and 19 roles
- [ ] every technology has an effect or an unlock (`tech_effects_test`, whose one exemption `ResearchRules.victoryTech` arrives with stage 15) and every `requires` id exists without a cycle
- [ ] `unit_roster_test` clean for all 82 units
- [ ] `scenario_fit_test` passes all rows
- [ ] **`exoskeleton_stride_test`** (a soldier with 2 actions reaches 4 tiles and pays 2 actions; a settler, a farmer and an architect too; 3 steps cost 2 actions; a boat and an aircraft are unchanged; building and harvesting cost the same; after the library is lost the stride is 1 again; the AI's `reachOf` for an own unit and for a rival in era VI; the `PathFinder` caches return no stale reach after the research changes; one case for each route-cut site of Appendix A with a stride-2 unit and its stride-1 twin, which equals today's leg byte for byte; one turn of the rule-based agent in which a settler and a soldier of 3 actions walk 6 tiles; a `BorderCrossing` reach query with the stride; the golden path costs of an existing save are unchanged for a player without the technology)
- [ ] **`reach_budget_audit_test`** (both files: no source line outside the allow-list cuts a route or a budget at a raw `actionsLeft` or `maxActions`)
- [ ] **the stride bounds (N-02, review pass 4, finding 2, and pass 5, finding 3)** on a state in which the owner **has** `exoskeletons`: `reachNodes` of the reach queries of every land unit is at most 4.5 times the same state without the technology and equals `2r(r + 1) + 1` on an open field (`r` = budget x stride; `reachNodes` counts the start tile)
- [ ] the fixed-call scenario `calls-stride` (its save is made by `ai_duel.dart --start-era 6 --tech exoskeletons --save-at`) has `reachNodes / reachCalls` at most 4.5 times that of its twin `calls-stride-off`, which is **the same save file loaded with the scenario option `stripTech: exoskeletons`** (a field of the scenario spec, empty by default and part of the spec hash only when set; it removes the technology from every research record before the first call or round, so both scenarios start from one state)
- [ ] the counters of `calls-mid` and `calls-late` **equal** the base (a player without the technology plays exactly as before)
- [ ] `max(maxActions) x 6 x 2 <= PathFinder.maxReachSteps`, and the AI turn time of the game scenario `save-stride` (the same save) is at most 25 % above its twin `save-stride-off` (`stripTech` again; advisory, median of five)
- [ ] **`light_tank_raid_test`** (a light tank of a player with `exoskeletons`, 16 tiles from an undefended library, captures it in one round, and does not when a unit or tower covers the approach; K-27), and its partisan twin: whichever of stages 10 and 14 merges second adds one case to `partisan_capture_test`, a partisan of a player with `exoskeletons` (stride 2) next to an undefended library still cannot take it
- [ ] `stealth_attack_test` gets its stride case
- [ ] `sam_launcher_test` (r6, hits air, strong against air x2.5; a stealth aircraft is hit only when the detection rules reveal it; the cross-checks (a) to (d) hold with it)
- [ ] the space centre test with fog on (reveals on rounds 20, 40 and so on, to the owner only; the reveal is perception-only, so `EraRules.visibleRivals`, `catchUpOf` and the owner's research times are the same in a reveal round as in any other: a test)
- [ ] the rogue-AI event fires only for a player with `artificial_intelligence` and a data centre (no other player in 200 seeded draws), removes the output of one data centre for exactly 3 rounds, and the event schedule of games with events on is identical to stage 13 before the event's first round
- [ ] the overlay of a stride-2 land unit (up to 685 tiles for the light tank) adds no node per tile: a widget test asserts its node count (PR 14.6, 6.2.11 rule 6)

**Checklist 15: AGI and the research victory**

- [ ] **`agi_cost_test`** (`agi_1` plus `agi_2` is 3 x the sum of the 39 ordinary technologies of era VI per resource, each payment at most `Resource.maxAmount` = 999 999 999)
- [ ] **`research_victory_test`** (game over and the winners with the option on and off, an ally of the victor does not win, two victors in one round both win, a library lost in the completion round, an eliminated victor does not win, the cache is refreshed when only the research changes, built directly (a state whose research map gains `agi_2` by `copyWith` in the same turn: `isGameOver` flips), and `victors` runs 0 times over 100 moves, hits and harvests)
- [ ] **`tradable` tests** (a deal, a direct call of `TechTradeRules.problem` and a find site refuse both technologies; the theft of stage 9 asks the same function and has its test there)
- [ ] **`setup_option_test`** (the option is hidden and true in every scenario, a stale `false` of the free game is overridden, the free game offers the row)
- [ ] a free-game save without the key is byte-identical (the checksums are unchanged; `checksum == checksumOfText` for a state with the option off)
- [x] the balance tool reports the elapsed time until AGI II payment for each eligible late_r300 economy, at most 150 rounds in the isolated funding test (D-118)
- [ ] **the research victory is reachable in a long game by a strong player, and not early** (K-21; added after the review of stage 3, D-46; the owner may revisit the cost level of era VI before this stage, and the agent changes no owner number but the proposals of this box): in the 20 seeded free games of 600 turns from era I (`tool/agi_pace.dart`, the same games as the box below) **no research victory falls before round 300 (proposal, gating)** and the games in which a strong player (Hard, `advanced`) wins by research do so **before round 600** (the share is reported, as in the box below); a game that ends earlier than round 300 is a finding: the base costs of the technologies of era VI or the AI reserve are raised by a new decision row until none does, and the estimate of 6.2.10 is recomputed; a run in which none of the 20 games ends by research is a finding of the other kind and is written on the status line for the owner (the first design of 6.2.10 was unreachable for any economy of the game, D-46)
- [ ] the trade value of the technologies of era VI stays within the band of `era_rules_test` ("what a technology is worth in a trade", D-47): every technology that can be traded is worth 0.3 to 1.0 of the summed price of its research, so a technology that a later stage adds with a base cost outside the band moves the test and not the table; `agi_1` and `agi_2` (`tradable` false) are the only ones that skip it
- [x] the Hard research module starts both chapters in order on each of those same budgets, AGI I by round 60 and AGI II by round 150 after ordinary era VI completion (D-118)
- [ ] **the alliance rules of 6.2.10 rule 10** (`alliance_agi_test`: `DiplomacyRules.leaveAlliance` is refused with `allianceLocked` in the first 15 rounds of an alliance and **accepted at once when an ally runs `agi_2`** or holds `agi_1` and starts `agi_2`, for a human and for an AI; from `basic` on the AI neither proposes nor accepts an alliance with a player that holds `agi_1` or runs `agi_2`; an `advanced` AI that has an ally running `agi_2` ranks it as its top threat, does not hack it while allied, leaves the alliance in the round after the start although its reputation is below the floor of `_betrayIfWinning` (a seeded test with a low reputation; the command is the existing `LeaveAlliance`) and **declares war on the former ally within one turn**)
- [ ] **`ai_agi_reserve_test`** also holds the case "a rival runs `agi_2`: the AI pays a hack and a missile below the reserve" (6.5)
- [ ] `tool/agi_pace.dart` also prints the round of the first research victory in 20 seeded free games of 600 turns from era I (PR 15.4; the share of games that end by research is reported and not gated, only the floor of the box above gates: if fewer than 5 of the 20 end by research, the status line at the end of this section says so in plain words for the owner, and the agent changes no owner number)
- [ ] the performance gate of N-02 holds (N-09)

**Checklist 16: Unit upgrade path (D-37, R-30)**

- [ ] **`unit_chain_test`**: the 16 links are exactly those of 6.2.12; no cycle; one predecessor per type; same domain and trainer kind; every type `builtFromSpec` with a cost row (`listCost` not empty); strength (`1.5 x attack + defence + (health / 10)`, the health term a decimal that is not rounded, so the expected value of `legionary` is 15 + 8 + 10 = 33.0) does not fall along a link; `price` is not empty; every successor of a link is one of the 82 types and exists by stage 16, and the hiding of a type follows `canTrain` of its direct successor and nothing else; `listCost` of each trainer equals the cost rows of the table and `getTrainingCost` of a level 1 barracks equals it (the table became `static const`)
- [ ] **`unit_upgrade_test`**: `price` is half the difference rounded up per resource and never below 0 (the worked examples: rider to dragoon 25 food and 18 iron, warship to galleon 40, 35 and 20; a resource in which the successor is cheaper costs 0)
- [ ] the unit keeps its id, list place, `xp` and rank (a veteran stays a veteran), a unit at 25 of 50 becomes 45 of 90 and a unit at 1 point keeps at least 1, the share is the same for every link
- [ ] it has the successor's `maxActions`, attack, defence and range and **0 actions**
- [ ] the owner pays exactly the price and `GameRng.idCalls` is unchanged
- [ ] refused with the named `ActionError` without ownership, without a successor, on board, without the technology (also after the library is lost), without an own building that trains the successor within 2 tiles (an aircraft away from its airfield, a boat away from its harbour), with more passengers than the successor holds (the galley), without all its actions and without the resources
- [ ] the fortress is a base for the musketeer
- [ ] **hidden lists**: the barracks hides the musketeer once `motorisation` is done and the fortress still lists it, a hidden type is still accepted by `TrainUnit`, and a player with `stealth_technology` and without `jet_engines` hides nothing
- [ ] `CommandCodec` round-trips the command and a recorded game with an `UpgradeUnit` replays to its checksums (a state with an upgraded unit: `checksum == checksumOfText`)
- [ ] **`ai_unit_upgrade_test`**: Medium never issues `UpgradeUnit`, Hard upgrades an idle unit at a base once the successor is researched (rank first, at most 4 a round, the reserve kept), never in the defend phase, never a galley, two runs are identical
- [ ] widget tests: the tile shows the successor, the price and each reason, the three lists omit replaced types, the army-overview need appears only when its reminder setting (`ArmyReminders`, off by default) is on
- [ ] the tooltip names the change of the walking range (rider to dragoon: walks 4 -> 3)
- [ ] `era_rules_test` and the unit counts are unchanged (122 technologies, 82 unit types)
- [ ] `counter_matrix --prices` prints the price share of every link (about 8 to 40 % per resource, proposal) and the tournament gate of section 17 passes
- [ ] the performance gate of N-02 holds


**Authorisation and status.** There is **one** pre-approval for the whole concept: the owner approved its implementation for
autonomous execution on 2026-12-20/21, all seventeen stages (0 to 16). No stage needs a separate approval, none is left out, no step
waits for the owner, the stages merge in the default numeric order of the table or in any other order that respects the column "Depends on" ("Order of the stages"), and every
decision the stages need is already taken in section 9 (section 15 has no open question). Record: `Approved for autonomous
implementation, 2026-12-20/21`. **Status of the stages** (the agent edits this line in the pull request that merges a stage, naming the stages merged so far, so that the stage that merges last is known): stages 0
through 16 have merged gameplay. Stage 16 pins the final totals. See stage checklists for outstanding measurements.

| Stage | Pull requests (merged into `main`) | Merged | Checklist |
|---|---|---|---|
| 0. Guardrails | [319](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/319) the stage file; [320](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/320) 0.3a SDK and tool bootstrap; [321](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/321) 0.1 `CombatRole`, `CounterTable`, the four readers; [322](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/322) 0.2 the neural freeze; [323](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/323) 0.3b the work counters; [324](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/324) 0.3d the golden choices and the unit mix; [325](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/325) 0.3c the fixed calls; [326](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/326) 0.4 `ArsenalSkill`; [327](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/327) 0.5 the display renames; [329](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/329) 0.6 the derived doctrine threshold; [330](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/330) 0.3e the late-era tools; the pull request that holds this table: the stage 0 record of the tournament gate, the exit measurements and the ticked stage file | 2026-12-21 | all boxes ticked in `docs/concept/arsenal/stages/stage-00.md` |
| 1. Counter system and land counters | [334](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/334) the stage file; [336](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/336) 1.0 the engagement and reach passes of `counter_matrix`; [338](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/338) 1.1 the table values; [341](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/341) 1.2 the five land units, three technologies, D-42 and D-43; [343](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/343) 1.3 the attack helicopter and `rotorcraft`; [345](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/345) 1.4 `CounterPicker`, `matchupPower`, `roleCount` and the module calls; [354](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/354) 1.5 the unit panel lines and the preview line; [355](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/355) 1.6 the replay fixture; [357](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/357) the closing record: the tournament record, the accepted `counter_matrix` report, the exit record and the documents; [371](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/371) the fix after the independent review: the strength comparisons and aircraft (D-71), the counter AI against itself, a negative result (D-72), the documents of the neural freeze and the replay fixture | 2026-12-21 | `stages/stage-01.md` (every box ticked); the measurements in `analysis/stage-01-exit.md`, `analysis/counter-matrix-stage-1.md` and `analysis/tournament/1-head-*.jsonl`, land ordering D-104, D-113 score 0.495 (accepted D-114) |
| 2. Stealth core, submarines | [358](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/358) the stage file; [359](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/359) 2.0 `counter_matrix` with the stealth strike and check (c); [364](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/364) 2.1 `Stealth`, `Detectors`, the submarine and the destroyer, `sonar`, `StealthRules` (D-50); [369](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/369) 2.2 the concealment layer of the perception, the bump, the stealth strike, tower fire and mines (D-51); [375](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/375) 2.3 the covert crossing, `CovertRules`, the incident `covertIntrusion`; [376](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/376) 2.4 `CovertModule`, the destroyer wish, the research wishes; [377](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/377) 2.5 the stealth lines, "Go covert", the stealth news; [378](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/378) the closing record, [380](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/380) concealment and first scout | 2026-12-21 | `stages/stage-02.md` (the translucent draw and models of 2.5 added, 10 seeded island responses passed, seed 100001 active through round 300 (D-112)); the measurements in `analysis/stage-02-exit.md` and `analysis/counter-matrix-stage-2.md`, [integration checks](analysis/integration-checks.md) |
| 3. Era VI base, economy and science | [335](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/335) the stage file; [337](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/337) 3.1 the sixth `EraRules` row and the table-driven counts; [342](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/342) 3.2 the ten technologies, the research weights, `era_six_test`, `tech_effects_test`, `research_priority_test`; [346](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/346) 3.3 the pace of era VI, the research view tests, `neural_new_techs_test`, the documents, D-45 and D-46; [348](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/348) 3.4 the late-era determinism set; [350](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/350) the closing record; [352](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/352) the review fixes in code (the trade value of era VI, D-47; the era help; the scratch tools); [353](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/353) the review fixes in the documents (D-46, 6.2.10, 6.3, K-21, checklist 15) | 2026-12-21 | `stages/stage-03.md` (every box ticked; the first number of the pace box replaced by D-45); the measurements in `analysis/stage-03-exit.md` and `analysis/era-six-pace-stage-3.md` |
| 4. Cyber warfare | [351](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/351) the stage file; [356](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/356) 4.1 `PlayerResearch.hackedUntil`, `CyberRules.dragOf` and `skipsTick`, the tick skip and the carry-through, `cyber_rules_test`; [360](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/360) 4.2 `Hack`, the data centre, `cryptography`, `cyber_warfare`, `firewalls`, the `cyberAttack` incident, `hack_command_test`, D-48; [361](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/361) 4.3 `CyberModule`, the research weights, `tool/cyber_window.dart` and its measurement, `ai_cyber_module_test`, D-49; [362](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/362) 4.4 the Cyber panel with the research of a hacked target, the notices, the data centre's model entry; [365](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/365) the closing record; [366](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/366) the three named cases of `cyber_rules_test` and no direct `TileMap` call in a test | 2026-12-21 | `stages/stage-04.md` (every box ticked); the measurements in `analysis/stage-04-exit.md` and `analysis/cyber-window-stage-4.md` |
| 5. Stealth air and detectors | #381 checklist, #382 units and technology, #386 detection boundaries, #388 computer players, #389 HUD and models | 2026-12-21 | [Stage 5](stages/stage-05.md), gameplay complete, zero intrusions in 60 games, 15 first strikes in eight of ten seeded openings (D-112), [integration checks](analysis/integration-checks.md) |
| 6. Drones, autonomous vessels, swarms, laser | Stage 6 #395 | 2026-12-21 | [Stage 6](stages/stage-06.md), reviewed, missile integration in #396, 10/10 first-turn island responses (D-111), [integration checks](analysis/integration-checks.md) |
| 7. Rockets and missile defence | #396 and #397 | 2026-12-21 | [Stage 7](stages/stage-07.md), focused tests green, volley target passed under D-107, acceptance evidence D-101, [integration checks](analysis/integration-checks.md) |
| 8. Nuclear and strategic missiles | #401 Strategic weapons and launch confirmation | 2026-12-21 | [Stage 8](stages/stage-08.md), fixed gameplay and widget checks, seeded attacks and both hunter budgets passed (D-107, D-111), [integration checks](analysis/integration-checks.md) |
| 9. Espionage | #398, command through UI | 2026-12-21 | [Stage 9](stages/stage-09.md), reviewed, no findings |
| 10. Ancient to early modern | #384 checklist, #387 units, research, partisan rules and presentation | 2026-12-21 | [Stage 10](stages/stage-10.md), reviewed, [matrix and counters](analysis/acceptance.md) |
| 11. Industrial wars | Stage 11 #393 and historical fit | 2026-12-21 | [Stage 11](stages/stage-11.md), reviewed, acceptance evidence D-101, [integration checks](analysis/integration-checks.md) |
| 12. World wars | #373 roster and area attacks, #374 carrier hangars, #392 landings and fleet | 2026-12-21 | [Stage 12](stages/stage-12.md), reviewed, exit report recorded, [ladder passed](analysis/tournament/arsenal-sample.md) on all four pairs, acceptance evidence D-101, [matrix and counters](analysis/acceptance.md), [integration checks](analysis/integration-checks.md) |
| 13. Aircraft | #399 and #400 Six aircraft, jets, strategic bombing and runway rules | 2026-12-21 | [Stage 13](stages/stage-13.md), reviewed, duplicate factory case removed, acceptance evidence D-101 |
| 14. Modernisation and space programme | #402 | 2026-12-21 | [Stage 14](stages/stage-14.md), reviewed, stride overlay, core and worker march tests passed, 36 golden games compared twice, [route audit](analysis/stage-14-exit.md) complete, [ladder passed](analysis/tournament/arsenal-sample.md) on all four pairs, acceptance evidence D-101, [integration checks](analysis/integration-checks.md) |
| 15. Research victory | #403 and #404 Two AGI stages, public race, setup and diplomacy | 2026-12-21 | [Stage 15](stages/stage-15.md), reviewed, victory-off research and defence tested (D-116), session guard tested (D-112), fixed budgets paid in 137–141 rounds (D-115), 14/20 free research wins in rounds 411–547 before global sight (D-117), complete under D-118, cold start retired by owner, acceptance evidence D-101, [matrix and counters](analysis/acceptance.md), [integration checks](analysis/integration-checks.md) |
| 16. Unit upgrades | #405 All 16 links, command, UI and AI | 2026-12-21 | [Stage 16](stages/stage-16.md), reviewed, no findings, prices recorded, [ladder passed](analysis/tournament/arsenal-sample.md) on all four pairs, acceptance evidence D-101, [matrix and counters](analysis/acceptance.md), [integration checks](analysis/integration-checks.md) |

**Slicing into pull requests.** Each slice is small and complete in itself: a unit always comes with its unlocking technology, its
trainer and cost rows, its mastery row and its `UnitFactory` case, and a technology always with an effect or a unit
(D-17, R-24); the word "models" in a stage row or in a slice means the optional entry of criterion 5 and is never an exit criterion. Stage 0 slices are identical in the determinism check; a content slice changes the game and follows the determinism
procedure above.

**Enum values and the app.** CI runs `flutter test`, so a value added to `IncidentKind` (`diplomacy_details.dart:175-186`),
`BuildingType` (`ui3d/render/models.dart:220-445`, plus `ui3d/hud/building_info.dart:18` and `ui3d/hud/foreign_card_3d.dart:161`) or
`EventKind` (`ui3d/hud/weather_report.dart:10-28`) comes with its case in the app in the same pull request: PR 2.3 (`covertIntrusion`),
4.2 (`dataCentre`, `cyberAttack`), 6.2 (`laserDefence`), 7.2 (`missileSilo`, `missileDefence`), 8.2 (`manhattanProject`,
`nuclearStrike`), 9.2 (the espionage incident), 11.2 (the gas incident; its name is the one of 6.2.8), 14.2 (`spaceCentre`), 14.3
(the rogue-AI event kind) and 15.4 (`VictoryKind`, the title of `ui3d/hud/game_over_3d.dart`). Each carries its app lines (files in a free area).

*Stage 0*

**Order, inputs and outputs of the stage 0 pull requests (decided; review of 2026-12-21, finding 2).** The first draft of PR 0.3 held about fifteen deliverables and the tools arrived after the pull requests that needed them. It is split into five small pull requests, **0.3a to 0.3e**,
and the tool pull requests come first, so that every other pull request can meet the standard exit criteria. **0.1 and 0.2 depend on nothing but the SDK and tool bootstrap 0.3a.** A mention of "PR 0.3" elsewhere in this document means the slice that this table names
for that item. Stage 0 changes no game, so the records of 0.3d and 0.3e are the stage 0 records wherever in the stage they are made. The default order is 0.3a, 0.1, 0.2, 0.3b, 0.3c, 0.3d, 0.3e, 0.4, 0.5, 0.6; any order that respects the column "Inputs" is allowed.

| PR | Inputs (merged first) | Outputs | Held to |
|---|---|---|---|
| **0.3a** SDK and tool bootstrap | none | `baseline-<date>.md` (the toolchain versions, the `dart analyze` counts, the CI durations, the branch protection), `dart_test.yaml` (tag `slow`), `determinism_head_twice.sh`, the artifact step of the `determinism` job, the `eras` line of `determinism_check.dart` | criterion 1 and `determinism_base_vs_head.sh` PASS only: it creates the tools that criteria 2 to 4 need |
| **0.1** `CombatRole`, `CounterTable` | 0.3a | `CombatRole`, `UnitSpec.role`, `matchup`, the four readers, six tests | criteria 1, 2 and 3; criterion 4 in its early form (the three existing counters) |
| **0.2** neural freeze | 0.3a | the 59 ids, `_legacyEra`, the clamps, `features_golden_test` | the same |
| **0.3b** counters in the bench | 0.3a | `pathNodes`, `reachNodes`, `gameOverRuns` behind their flags, the ratio printing of `compare` | criteria 1, 2, 3; the three existing counters equal |
| **0.3c** fixed calls | 0.3b | `Kind.calls`, `fixed_calls.dart`, `calls-mid`, `calls-late`, their base record, the hand-count test | the same, and the new scenarios printed (the base has no program for them) |
| **0.3d** golden choices, unit mix | 0.3a | `ai_counter_picker_test` (golden rows only), `tool/ai_units.dart --mix` and `--compare`, `ai-unit-mix-base.json` | criteria 1 to 4 (4 in full once 0.3c has merged) |
| **0.3e** late-era tools, balance base | 0.3a | `--start-era` and `--tech` on three tools, the `counter_matrix` skeleton, the Q-09 test, the stage 0 record of the tournament gate (section 17) | criteria 1 to 4 |
| **0.4**, **0.5**, **0.6** | 0.3a | `ArsenalSkill` and the `AiLevels` column; the three display renames; `EraRules.skyAndSeaTechs` | criteria 1 to 4 |

- **0.3a** SDK and tool bootstrap (review pass 5, finding 7; review of 2026-12-21, findings 2, 12 and 14). **Toolchain:** the container of the agent can have no Dart or Flutter SDK (`which dart flutter` finds nothing there). The agent installs the SDKs of the `stable` channel, as CI does (`tests.yml:75`; the archives are on `storage.googleapis.com`) and records `dart --version` and `flutter --version` in `docs/concept/arsenal/analysis/baseline-<date>.md`. Every file that a pull request generates locally (`golden.json`, the replay fixture, the unit-mix base record, the counter baselines) is made with that version, and the table of step 2 names it per file; when the CI channel moves and a stored file differs on an unchanged base, the pull request that regenerates it for that reason alone says "SDK old to new" in its row. No Python and no Blender package are installed here: models are optional (criterion 5). **Baselines and repository facts**, recorded in the same file: (1) the `dart analyze` counts of `game_core` and `flutter_app` (Appendix C); (2) the duration of the jobs `game-core` and `flutter-app` on the last green run of `main` (`gh run list --workflow tests.yml --branch main --status success --limit 1`, then `gh run view <id> --json jobs`) against the half of their `timeout-minutes` (criterion 1); (3) the branch protection of `main` (`gh api repos/{owner}/{repo}/branches/main/protection`; "none" or "not readable" when the call answers 404 or 403): the required checks and the required reviews. If `determinism` is a **required** check, or an approving review is required that the agent cannot give, `gh pr merge` refuses every content pull request and the procedure of this section can never complete: the agent then merges the pull requests that keep every check green (all of stage 0), stops at the first content pull request, writes the fact on the status line and does not change repository settings. **Tools:** (a) the sibling script `tool/determinism_head_twice.sh` (the three sets of `determinism_base_vs_head.sh`, each run twice on the head and compared; a pure tool, so stages 1 and 2 have it; PR 3.4 adds the fourth set to both scripts); (b) an `actions/upload-artifact` step with `if: always()` for `out/diff.*.txt` in the `determinism` job (step 3 of the procedure); (c) `packages/game_core/dart_test.yaml` that declares the tag `slow` (none exists today); (d) one extra line per game in the output of `tool/determinism_check.dart`, `eras players N seed S: <highest era any player reached>`, which no comparison reads (step 3 of the procedure).
- **0.1** `CombatRole`, `UnitSpec.role` for the 31 existing types, an empty `CounterTable` with `matchup`, the four readers
  (`combat_system.dart`, `attack_breakdown.dart`, `agents/rule_based/tactics.dart`, `air_module.dart`) call it. Tests:
  `combat_role_test`, `counter_table_test` (equals the legacy factor), `unit_specs_table_test` (length and names), `unit_roster_test`
  (R-24, with its exemption list written in the test), the unlocker test (`canTrain` without an unlocker) and
  `preview_equals_damage_test`. Files: 2 new, 6 edited.
- **0.2** Freeze the neural features in `features.dart` and `observation.dart`: a constant list of the 59 legacy technology ids and a
  frozen `_legacyEra(completed)` with the legacy thresholds (8, 9, 7 and 7 to open eras II to V, the key technologies as today; the
  result is at most 5) that replaces the live `EraRules.eraOf` for the own era (`features.dart:159`) and for every rival era (`:305` and
  `:316`); the era-dependent inputs (`era / 5` at `features.dart:182`, `research.completed.length / 59` at `observation.dart:55`), **the era share of completed technologies `done / ofEra.length` over `TechTree.standard` (`features.dart:178-183`: it counts over the 59 legacy ids, because the 22 new technologies of eras I to V would change its denominator)** and the
  technology-difference counts are clamped to the legacy range. A golden-vector test stays valid in every later stage, with a state
  exactly at an era threshold and one at the V to VI boundary (7 of the 11 era V ids plus `radar` gives era 5, never 6). No input size
  changes.
- **0.3b** The work counters of the performance gate (N-02 (1)): `PathFinder.pathNodes` and `reachNodes` (in `rules/path_finder.dart`, beside `pathCalls` and `reachCalls`) and `GameState.gameOverRuns` (behind a new `GameState.measure`; `game_state.dart` is a conflict-zone file: one static and one increment, the coordination rule of this section), all counted only while their measure flag is on, printed by the bench harness; and the extension of `compare` in `tool/bench/report.dart` that prints the ratios of N-02 (3). The three existing counters of the game scenarios equal the base.
- **0.3c** The fixed-call scenarios `calls-mid` and `calls-late` (`Kind.calls` in `tool/bench/scenarios.dart`, `tool/bench/fixed_calls.dart`, N-02 (2); run with `bench.dart run --suite full`); a test runs the program on an open 20 x 20 field with one unit and checks the printed counters against hand counts (one reach query of budget 3 gives `reachCalls` 1 and `reachNodes` 25); the base values of both scenarios are recorded in `baseline-<date>.md`.
- **0.3d** The two records of Very easy and Easy on this head (6.5): `test/ai_counter_picker_test.dart` with the golden choices only (PR 1.4 adds the picker cases to the same file and never edits these rows) and the `--mix` and `--compare` modes of `tool/ai_units.dart` with the stored output `docs/concept/arsenal/analysis/ai-unit-mix-base.json`, the base of the band (it is not replaced; a band that a stage must leave is widened by a Proposed decision row).
- **0.3e** Late-era tools and the balance base: `tool/counter_matrix.dart` (a skeleton: its arguments, the unit list with costs from `UnitSpecs` and the output format; the passes are built by PRs 1.0, 2.0 and 7.0); a test that pins the save-by-name behaviour of `UnitType` and `BuildingType` (Q-09); `--start-era N` and `--tech ids` (the ids and their `requires` closure) for `tool/tournament.dart`, `tool/ai_duel.dart` and `tool/determinism_check.dart`; and the **stage 0 record of the tournament gate** (section 17: the "after" of stage 0, which is the "before" of stage 1, played with the tool of this pull request and stored under `docs/concept/arsenal/analysis/tournament/`). **Why `--start-era` although `tournament.dart` has
  `--alltech`:** `--alltech` hands every AI that has a library the whole tree at once, so there is no research left to slow, no ladder
  of eras and no era VI start; `--start-era N` seeds what `EraPresets.techsFor(N)` gives a scenario (every technology of the lower eras
  and a part of era N, in tree order) and lets research go on. `ResearchRules.advance` forgets the research of a player without a
  library, so the tools seed again in every round for a player that owns one, as `--alltech` does (Appendix C).
- **0.4** `ArsenalSkill` (none, basic, advanced), `AiProfile.arsenal` (`copyWith`, `sameDials`) and one column in `AiLevels._row`: Very
  easy and Easy `none`, Medium `basic`, Hard and Very hard `advanced`; the Adaptive AI and the development profile `hardNext` copy Hard's row (6.5). Test
  `ai_levels_test`; nothing reads the value yet (D-27).
- **0.5** The three display renames of D-35 (`UnitSpec.name` only: the ids, the saves and the determinism check are unchanged), `unit_names_test`, and the update of every test and label that shows one of the three names (Appendix C).
- **0.6** The derived doctrine threshold: `EraRules.skyAndSeaTechs` becomes the number of technologies of eras I to III in `TechTree.standard` plus 3 (value 40 today; `doctrine.dart:75` reads it unchanged), with `era_rules_test` pinning 40 and the derivation (6.2.4 rule 6).

*Stage 1*

- **1.0** The balance tool, first (review pass 5, #11 of pass 4: the checks of 6.3 are gated in stages 1, 2, 7, 8, 12 and 14, so a stage builds the tool before it needs it): `tool/counter_matrix.dart` (the skeleton of PR 0.3e) gets the **engagement pass** (stacks of equal cost, alternating first strikes, both starting orders averaged; checks (a) and (b) of 6.3), the **reach pass** (6.3: two cost-equal stacks at the distance `max(reachOf(A), reachOf(B)) + 1`, `reachOf` at stride 1 and at stride 2, the force left and the number of unanswered strikes; check (d)) and the report format, over the 31 types that exist. Exit criterion: `test/counter_matrix_test.dart` passes with three hand-computed cases (two cost-equal stacks of one role at the empty table end with equal force; a stack whose range exceeds the other's `reachOf` strikes first and takes no damage; the start distance of the stride-2 run is the one the formula gives), and the factor table that the tool reads equals `strongAgainst[domain] ?? 1.0` for every one of the 31 x 31 pairs, and with that table the engagement matrix is printed. The stealth strike and the building-strike table are built by 2.0 and 7.0.
- **1.1** Table values from 6.3 with the shape tests (no dominator, cap, symmetry); `counter_matrix` run on the table (PR 1.0); the balance report in
  `docs/concept/arsenal/analysis/`. This pull request changes fights between existing roles (the dagger entries, Q-16).
- **1.2** The technologies of eras II to V with the five land units (the tank destroyer comes with `anti_tank_weapons`), their barracks cost rows, `anti_air` unlocking `mobileFlak`, the
  mastery rows, the `UnitFactory` case lines, appended at the **end** of `TechTree.standard` (`EraPresets.techsFor` picks in tree
  order); the `era_rules_test` pins change here (K-16, K-19; announced in the pull request description under the coordination rule of section 16, which waits for nobody).
- **1.3** `attackHelicopter` with `rotorcraft`, the airfield list and the air module wish.
- **1.4** `CounterPicker`, `AiView.matchupPower`, `AiView.roleCount`, the calls in `TrainingModule`, `FleetModule` and `AirModule` (the air options by role and the air list built as in 6.5: today's options first, cut to the legacy types at `none`); tests
  `ai_counter_picker_test` (the picker cases are added to the file of PR 0.3d: `none` returns the input order; the golden rows stay as recorded) and `ai_air_roles_test`; the unit-mix tool run (6.5) is attached to the pull request.
- **1.5** UI: role and counter lines, preview line, and (optional, criterion 5) manifest entries for the six units that reuse an existing `.glb`; the capsule is the fallback (Q-08).
- **1.6** The replay fixture: a seeded three-player AI game of 60 rounds recorded with `GameRecorder` on the head of stage 1 and
  committed under `packages/game_core/test/fixtures/` with `replay_fixture_test` and the tool `tool/record_fixture.dart` that records it again (the command of the determinism procedure in this section) (replays it, expects `ReplayResult.exact` and the
  recorded final checksum). It replays only while `rulesVersion` (`commands/game_recorder.dart:18`) is unchanged, so no stage of this
  concept raises it; a pull request that must break the fixture re-records it and says why. **What breaks it** (review of stage 1, finding 3): a change of a rule, a number or a table, and a change of the world generator that alters the terrain, forests or resources where the 60 rounds are played (checked: the forest-cluster chance of `TileMap` turns it red, 20 mismatches or rejected commands; the sea level of `WorldGen` alone does not, the game is played near the start); a change of what a computer player decides **does not**, because `GameRecorder.replay` re-applies the recorded commands and id counters and asks no agent (the AI change of D-71 left it green). The AI is pinned by `determinism_base_vs_head.sh`, `bench.dart golden` and the golden choices, not by the fixture. A world-generator change of another session turns the fixture red on `main`; the pull request that makes that change records it again.
  **As built (PR 1.6):** `test/fixtures/stage1_replay.jsonl` (seed 3, three players at Medium, Hard rules and Very hard, 60 rounds, recorded with `dart run tool/record_fixture.dart` in `packages/game_core`) holds the lines of `GameRecorder.toText()` and one more at
  the end that the recorder does not know and a replay skips, `{"e":"final","t":61,"h":<checksum of the state after the last round>}` (the round checksums are taken before `finishRound`, so the last one is not the final state's: the final line is). `replay_fixture_test` (under 5 s)
  checks the shape (the rules version at hand, 60 rounds, the id seed), replays it (`r.exact`, 60 of 60 rounds checked, 0 rejected) and compares the final checksum; `record_fixture.dart --check` does the same from the command line and the tool never writes a file that its own check rejects.

*Stage 2*

- **2.0** `counter_matrix` learns the **stealth strike** and check (c) of 6.3: a stealth stack that starts un-exposed deals x1.25 with its first strike only and is exposed afterwards, a concealed stack is struck only by a hunter that detects it, and the report prints the detector of every stealth unit. Exit criterion: `counter_matrix_test` gets two hand-computed cases (the x1.25 applies to the first strike of the stack and not to the second; a concealed stack out of every hunter's detection range takes no damage) and the report of the stage lists check (c) for `submarine`.
- **2.1** `Stealth`, `StealthMedium`, `Detectors`, the `UnitSpec` fields, `CombatCapability.exposedRound` in its five places (11.2, with
  the checksum test), `StealthRules`, `submarine`, `destroyer`, `submarines`, `sonar`, and the `detects` entry of the stage 1 `attackHelicopter` (submerged 4, the detection table of 6.3). Units and technologies are complete (trainable,
  with models).
- **2.2** Perception: `Perception._of`, `PerceptionTracker`, `game_screen._known` (with fog off the filtered state keeps `playersIn`, 6.2.2 rule 7), the counters `perceptionScans` and `concealTiles` (N-02b); targets in `CombatRules.attack`, tower fire at round
  end, the bump, the stealth strike, mines. Tests including the tracker oracle and the `stealth_attack_test` cases.
- **2.3** Covert crossing: `MoveUnit.covert` (codec, executor, `MovementRules`), the covert variant of `TerritoryRules.closedLand`, the
  path finder's covert cache bits and the defaulted `covert` parameter of `path` and `reachable`, `BorderCrossing`, `CovertRules.settle`
  and its one call in `DiplomacyRules.endOfRound`, `IncidentKind.covertIntrusion`, `TerritoryExpulsion.expel`. The border owner is told in the pull request description (the coordination rule of section 16).
- **2.4** AI: `CovertModule` with covert moves at `advanced` (its only distinct verb), the `FleetModule` list from the harbour (6.5: `galleon`, `warship` first, cut to the legacy types at `none`), research weights, `AiMemory.stealthSeen`.
- **2.5** UI: unit panel stealth lines, the "Go covert" choice of the border prompt (sends `MoveUnit(covert: true)`; hint from
  `StealthRules.detectionRisk` on the player's perception), notifications from `RoundReport.between`, models.

*Stage 3*

- **3.1** The era row and the table-driven counts in rules, tests and UI (remove the literals 5 and 59 there; **not** in the frozen
  neural features); thresholds derived (6.2.4 rule 6); **grep `plannedCostFactorVI` in `packages/game_core`, `flutter_app`, `backend_service` and `docs`** (today `era_rules.dart:59`, `era_rules_test.dart:123` and `docs/era-research.md:23`) and remove every use: the sixth row replaces the constant.
- **3.2** `techs_digital_age.dart` with the ten technologies, appended to `TechTree.standard`; the era VI research weights and the
  `ResearchModule.priority` entries in `ResearchModule`; `research_priority_test` (K-20, N-08).
- **3.3** UI sixth era; the golden-vector test with the new technologies present (still today's vectors); the seeded `--start-era 5`
  games; documents.
- **3.4** The late-era determinism set: a fourth set in `determinism_base_vs_head.sh` (`--start-era 5`, two seeds, three players, 120
  turns, levels hard and medium; the base has the option since PR 0.3e, so the script does not fail on it) and the fourth set in `determinism_head_twice.sh` too (the script exists since PR 0.3a, criterion 3). The pull request times the new set locally (base and head, every set twice as the job does) and raises `timeout-minutes` of the `determinism` job in `.github/workflows/tests.yml` (60 today) so that the measured time is at most half of it; a workflow file is free to edit (review pass 5, finding 6).

*Stage 4*

- **4.1** `PlayerResearch.hackedUntil` (+ JSON, `props`, `copyWith`, written only when above 0), the carry-through in
  `ResearchRules.advance`, the tick skip, `CyberRules.dragOf` and `skipsTick`, tests.
- **4.2** `Hack` (codec, executor, event log), `dataCentre` (with its `_buildFromJson` case, Q-17), `cryptography`, `cyber_warfare`,
  `firewalls`, the `cyberAttack` incident.
- **4.3** `CyberModule`, research weights, and the measurement of the exit criterion (`tool/cyber_window.dart`, proposal: it plays the
  window twice from one saved state with and without the hack, asserts the tick sums of the exit criterion and prints the completed technologies of both runs as a report, and the "hacked all the time" state and the price share of 6.2.5 rule 4).
- **4.4** UI panel with the target's research progress.

*Stage 5*

- **5.1** `stealthFighter`, `stealthBomber`, `specialForces`, `nuclearSubmarine`, `awacs`, `mobileRadar`, the six technologies, the `radar` detection
  bonus, the detection tables for air and infiltrators.
- **5.2** Rules: airborne and infiltrator detection by flak tower, airfield, city centre and awacs; sabotage by `buildingDamage`.
- **5.3** AI: `CovertModule` extension, wishes for detectors, research weights.
- **5.4** UI and models.

*Stage 6*

- **6.1** The five units, the four technologies, upkeep and counter rows. **6.2** `laserDefence` (building, case, app lines) and the
  swarm splash. **6.3** AI wishes against drones, research weights. **6.4** UI and models.

*Stage 7*

- **7.0** `counter_matrix` learns the **building-strike table** (6.3): the expected rounds to raze a city centre and a silo per cost of missiles, with 0 to 4 missile-defence batteries, against the same cost of ground siege units; the damage and the interception factor are read from the rule code of 6.2.6, not copied. Exit criterion: `counter_matrix_test` gets a hand-computed case (with 0 batteries the rounds are `ceil(building health / volley damage)`, and two batteries leave 0.42 of a cruise-missile volley) and the report prints the table for a city centre and a silo. Stage 8 extends it by the ICBM volley.
- **7.1** `expendable` and `splash` rules, `v2Rocket`, `cruiseMissile`, `ballisticMissile`, the four technologies (`liquid_rockets` is
  an era V technology). **7.2** `missileSilo`, `missileDefence`, cases and app lines, the `UnitTrainer` class and the silo limit.
  **7.3** `StrikeRules` and the interception factor in the shared damage functions (unit and building), `withoutMissilesAt` at its call
  sites. **7.4** `StrikeModule` (conventional), UI range ring and warning, models.

*Stage 8*

- **8.1** `nuclear_weapons`, `nuclearWarhead`, the blast. **8.2** `manhattanProject` (landmark), `nuclearStrike`, the incident and the
  dialog. **8.3** AI rules (`mayLaunchNuclear`), UI, models. **8.4** `icbm` and `missileSubmarine` with `intercontinental_missiles` and `submarine_launched_missiles` (the silo and `missileClass` of stage 7 exist; harbour cost row; `missile_submarine_test`, `icbm_test`; the AI at `advanced`; the ICBM range ring as an outline only, with a widget test of its node count for range 50 (6.4); models).

*Stage 9*

- **9.1** `espionage`, `spy`, the theft rule and its tests. **9.2** The espionage incident, detection, expulsion, app lines.
  **9.3** AI minimum, UI, models.

*Stages 10 to 13*

- **10.1** The five units and four technologies, appended at the end of the tree, cost, mastery and factory rows. **10.2** Counter
  rows and the partisan's stealth data and `captures` false (`partisan_capture_test`); `scenario_fit_test` rows. **10.3** AI picks (`CounterPicker`), partisans at `advanced`.
  **10.4** UI and models.
- **11.1** The five units and four technologies. **11.2** The `gas` role, its row, the splash rule for the players at war and the gas
  incident. **11.3** AI (gas at `advanced`), `protective_equipment` effect. **11.4** UI and models.
- **12.1** The seven units and four technologies (`heavyTank`, `rocketLauncher`, `lightTank`, `mechanizedInfantry`, `selfPropelledGun`, `marines`, `carrier`; `heavy_armour`, `rocket_artillery`, `naval_aviation`, `amphibious_warfare`). **12.2** `UnitSpec.hangar`, `MasteryRules.hangarBonus`,
  `AirRules.carrierSeats` with `fuelSlack` and `inFuelRange`, the "Hangar" and "Airbase" lines. **12.3** `UnitSpec.amphibious` and the landing of the marines. **12.4** AI
  (the picker for the new land units; the AI never plans with the seats), UI and models.
- **13.1** The six units and two technologies (`jet_engines` unlocks the jets and the strike fighter, `strategic_bombing` the heavy bomber); the fuel ladder. **13.2** `UnitSpec.runway`, the check
  in `NavalRules.embark` and `disembark`, `ActionError.noRunway` and the unit-panel text. **13.3** The two helicopters (`transportHelicopter` capacity 2, fuel 6; `aswHelicopter` detects `submerged`). **13.4** AI, UI and models.

*Stage 14*

- **14.1** The ten technologies and `mainBattleTank`, appended to the era VI file; `samLauncher` with the new unlock of `integrated_air_defence`; the counts before the AGI. **14.2** `spaceCentre` (landmark,
  once per player, case and app lines) and its reveal rule. **14.3** The rogue-AI event (the event kind, its rows, the app case).
  **14.4** AI (the research priorities for the full era VI, K-20; the main battle tank in the picker; the space centre among the
  landmarks in `ResearchModule._landmarks`), UI and models. **14.5** The stride: `Technology.landStride`, `ResearchRules.landStride`, `MovementRules.strideOf`, `reachBudget`, `legEnd` and `walkCost`, `PathFinder` and `MovementRules.moveUnit` with the stride in the caches (and `PathFinder.maxReachSteps`, the public name of `_half`), `BorderCrossing`. **14.6** Every route cut, direct comparison and enemy-reach formula of Appendix A (`reachBudget`, `legEnd`, `walkCost`; the AI's `reachOf` and its copies, the app's autopilots and cards), `exoskeleton_stride_test`, `reach_budget_audit_test` with its allow-list, the stride bounds and the bench scenarios `save-stride`, `save-stride-off`, `calls-stride` and `calls-stride-off` (with the `stripTech` option), `light_tank_raid_test`.

*Stage 15*

- **15.1** `Technology.chapterCostShare` and `tradable`, the share rule of `EraRules.costOf`, `agi_1` and `agi_2`, `agi_cost_test`, the `notTradable` check in `TechTradeRules.problem` and in `EventRules.pickFind` with their tests.
  **15.2** `GameState.researchVictory`, the `_gameOver` branch, `winnerIds`, `victoryKind`, the cache key, `ResearchRules.victors` and `raceOf`, `research_victory_test`; the lock exception of `DiplomacyRules.leaveAlliance` (one condition that reads `raceOf`) with `alliance_agi_test`.
  **15.3** The option: `GameSetup`, `SetupOption`, `SetupOptions`, `StartOptions`, `GameStateNotifier.setResearchVictory`, the options-panel row and the hiding for every scenario, `setup_option_test`; under the coordination rule of section 16 (K-22).
  **15.4** AI (the derived spending reserve in `AiPlan.canSpend` with its `against` argument and the calls of every spending module, the exemption of payments against a leader, `ai_agi_reserve_test`; the race awareness; no alliance with a leader and leaving at the start of `agi_2`, then the declaration of war, in `alliance_agi_test`), UI (the research cards, the badge, the banner, the game-over title) and the balance tool of K-21, `tool/agi_pace.dart` (new, built first in this pull request; section 17), with the measurement, including the report of the first research victory in 20 seeded free games of 600 turns from era I (its floor, round 300, gates; the checklist of stage 15) and the share of rounds in which the reserve stops an AI's training (a freeze that a Proposed decision row answers with a floor, 6.5).

*Stage 16*

- **16.1** `UnitSpec.successor` and its 16 rows; the two numbers of 6.3 (`motorizedInfantry` attack 14, `mainBattleTank` about heavyTank x1.2); the static `listCost` of `Barracks` (the table becomes `static const`), `Harbour` and `Airfield`, which `getTrainingCost` calls; `UnitUpgradeRules.listCost`, `price` and `replacedIn`; `unit_chain_test`.
- **16.2** `UnitUpgradeRules.check`, `canUpgrade` and `upgrade`; `ActionError.noUpgradeBase`, `actionsSpent` and `cargoAboard`; `UpgradeUnit` in `game_command.dart`, `command_codec.dart` and `command_executor.dart`, the event-log case, the `FogRules._actorPosition` arm and `AgentSession.upgradeUnit`; `unit_upgrade_test`, the codec round trip and the replay.
- **16.3** The hidden training entries in the 3D panel, the classic panel, the autopilot and the candidate lists of `TrainingModule`, `FleetModule` and `AirModule`; tests. The golden rows of `ai_counter_picker_test` whose candidate list held a type that its successor now hides (for example `warship` once `naval_supremacy` is known) are re-recorded here, one row of the step-2 table each, and the only difference is that type replaced by its successor; the unit-mix tool run (6.5) is attached.
- **16.4** UI: the "Upgrade" tile with its reasons (`_why`), `onUpgradeUnit` in `game_3d_screen.dart`, the successor lines of the unit info, the army-overview need and its switch; widget tests.
- **16.5** AI: `ArsenalSkill.upgradesUnits`, `UnitUpgradeModule` and its pipeline line in `rule_based_agent.dart`; `ai_unit_upgrade_test` and the `ai_levels_test` pin.
- **16.6** Balance: the price share of every link (a `--prices` mode added to `tool/counter_matrix.dart` in this pull request, which prints it per resource), the tournament of section 17, `docs/veterans.md`; K-28 is closed or its numbers are tuned here.

**Working in parallel during the implementation.** (1) A stage starts after the agent has read the coordination rule above and run its status check (a read, never a wait); (2) the first pull request of a stage carries only the shared-table appends (`UnitType`, `UnitSpecs`,
`models.dart` exports and, when a model is made, `manifest.json`) so conflicts are resolved once; (3) rebase on `origin/main` before each pull request and again
immediately before the merge; (4) tests that pin counts (`era_rules_test`) are changed in the pull request that changes the count,
with the number in its title; (5) every new `BuildingType` case in `_buildFromJson` is announced in the pull request description (Q-17);
(6) nothing here touches the start code, `TileMap`, `TileType` or `europe_*`, and the one `GameSetup` option of stage 15 follows the
coordination rule (K-22); (7) the scenario session is told the new ids and the moved thresholds in the description of each stage that
adds a technology of eras I to V (1, 2, 7, 9, 10, 11, 12 and 13; K-19), and nothing here changes a scenario file (D-24).

**Optional task after stage 16: models (decided; not a stage, no gate; review of 2026-12-21, finding 5).** Models are never required (criterion 5). When Blender is available in the
agent's environment (`python3 -c "import bpy"` works; the scripts in `tools/models/` need `bpy`, `numpy` and `pillow`, and `docs/realistic-map/MODELS.md` says the pipeline was never run end to end without Blender), the agent may, after the last stage has merged, run those
scripts for the units and buildings that `dart run tool/model_report.dart` lists as MISSING and append their manifest entries (status `draft`; a variant reuses the `.glb` of its base with its own `id` and `scale`). When Blender is not available the agent skips the task and writes "no Blender" on the status
line. The task changes no rule, no test and no count; every kind without a model stays drawn as the capsule or the generic figure.

**Rollback.** A rollback is a revert of the pull requests of a stage: a stage is reverted before every stage it depends on, following the
dependencies of 12.7 (stage 5 uses the `StealthRules` of stage 2, stage 8 the silo of stage 7, stage 13 the carrier seats of stage 12, stage 14 the data centre of stage 4, the missiles of stage 7 and the heavy tank of stage 12, stage 15 the whole of era VI, stage 16 the units of the chains of stages 10 to 14, and
so on). There is no switch and no compatibility layer (D-17).

## 17. Test and validation plan

- **Unit tests** (one file per new rule file, in `packages/game_core/test/`): `combat_role_test` (19 roles; every role other than
  `none` has a counter and counters another role), `counter_table_test` (legacy equality in stage 0, cap 2.5, the no-dominator rule over
  the unit types, symmetry of the derived `counteredBy`), `unit_specs_table_test` (length and names in the order of the enum; the count rises with each stage that adds
  units and is 82 at the end), `unit_unlocker_test` (every unit type has an unlocking technology or is listed as free), **`unit_roster_test`** (R-24: every
  unit type has a role, a trainer and an unlocker; every armed, not expendable, not exempt type has a role other than `none`, a mastery
  line and a veteran group; the exemption list is written in the test, 6.3), `preview_equals_damage_test` (every pair of unit types, with
  the stealth strike, splash and the interception factor), `stealth_rules_test` (range minus signature, minimum 1, adjacency, side
  sharing, technology bonus, exposure window, the fast path returns the object it returned before the layer (6.2.2 rule 7), fog off keeps `playersIn`; the partisan, spy and special-forces rows of 6.2.2),
  `perception_stealth_test` (the tracker oracle over seeded random walks with stealth units), `stealth_attack_test` (the eight cases of
  6.2.2 rule 10: a move onto a tile with a concealed enemy at war ends on the last free tile and exposes both (an unarmed spy is not exposed, the mover sees it), a move through it ends before
  it, `validMoves` offers the tile, at peace it is passed like a visible one, the perception state sees an ordinary move, a cached context is
  not reused after `exposedRound`, a first-tile bump leaves the mover in place; plus no target, mines and the **stealth strike**: x1.25 only
  for an un-exposed unit, at most every second round), `tower_fire_stealth_test` (a tower skips a concealed unit and fires when a detector
  of the owner's side sees it), `partisan_capture_test` (6.2.2 rule 13, stage 10: no infiltrator captures a building), `covert_crossing_test` (a covert move through closed land, no `DeclareWar`; the same move without the flag
  stays refused with `borderClosed`; the flag is ignored for a unit without stealth; alternating covert and ordinary path queries with
  `memoize` on and off; undetected stays quiet, detected gives one incident and an expulsion, one incident per directed pair of players per 3 rounds for a squadron (6.2.3 rule 3), a pass-through recorded at move time and never twice for one intrusion,
  tiles with a building of the land owner stay closed, war and peace transitions), `cyber_rules_test` (the derived drag, `skipsTick`
  pattern, cooldown, no stacking, carried through the research-record rebuild, the price as 5 % of the scaled cost of `cyber_warfare` per resource), `hack_command_test` (codec round trip, preconditions,
  errors, attribution only with cryptography), `strike_rules_test` (the damage factor per battery against a unit **and against a
  building**, equal in the preview and the attack; the silo limit; blast; expendable; a captured, rammed or destroyed silo removes the
  missiles on its tile; the V2 class), `gas_rules_test` (6.2.8: splash only on players at war, the incident with deep diplomacy and none
  without, `protective_equipment`, the role row), `carrier_air_test` (6.2.9: the carrier as a fuel anchor, no healing and no training, a sunk
  carrier leaves attrition, states without a carrier give the old results; the seats of D-30 are in `carrier_hangar_test` below), `espionage_test` (6.8 idea 2: one technology, the incident,
  detection by city centres and `counter_intelligence`), `space_centre_test` (reveals on rounds 20, 40, to the owner only, changes nothing
  else) and `rogue_ai_event_test` (only a player with `artificial_intelligence` and a data centre, exactly 3 rounds, and the event schedule is
  identical to the stage before the event's first round), `era_six_test` (41 technologies in six branches, 39 without the AGI before stage 15), `era_rules_test` and
  `era_catchup_test` (every count and threshold **derived** from `TechTree.standard`, never typed), `tech_effects_test` (every technology
  has an effect or an unlock with the one exemption `ResearchRules.victoryTech`, every `requires` id exists, no cycle, `agi_1.requires` is exactly the 39 other technologies of era VI), `research_priority_test` (K-20, N-08), `ai_levels_test` (the
  `ArsenalSkill` column, stage 0), `mastery_lines_test` (extended: expendables exempt), `ai_counter_picker_test` (`ArsenalSkill.none` equals
  today's order and the golden choices of fleet, air and land, the only frozen record of Very easy and Easy, 6.5), `ai_air_roles_test` (role counts and wishes of `AirModule`), `counter_matrix_test` (hand-computed cases of the balance tool, PRs 1.0, 2.0 and 7.0), `ai_agi_reserve_test` (6.5, stage 15; includes the exempt payments against a leader), `alliance_agi_test` (6.2.10 rule 10, stage 15: the lock exception, no alliance with a leader, leaving at the start, war within one turn), `blast_rounding_test` (6.2.6 rule 3), `features_golden_test` (the frozen neural vectors, with a state exactly at a legacy threshold and one at the V to VI
  boundary), `ai_covert_module_test`, `ai_cyber_module_test`, `ai_strike_module_test`. A test pins the save-by-name behaviour of
  `UnitType` and `BuildingType` (Q-09, PR 0.3e). Save and load round trips cover the new fields (`exposedRound`, `hackedUntil`, `researchVictory`) and each
  new building type; there is no old-save test (D-17). In `flutter_app/test/` the existing `models_test` draws every unit type except the virtual tower and `model_icon_test` covers every type; no test fails
  for a unit type without a model entry (models are optional, section 16 criterion 5).
- **Bonus-map test** (6.3 rule 3, stage 1 and every stage that adds an armed unit): `bonus_maps_test` compares each `attackBonus`, `defenceBonus` and `healthBonus` map with the table of 6.3, so a new type that extends an existing unit joins the maps of that unit in the pull request that adds it.
- **Tests of the owner's additions** (D-29 to D-36; D-37 has its paragraph below; each in the stage that adds the feature, section 16): `carrier_hangar_test` (6.2.9: 5 seats by default, the sixth aircraft in range of one carrier is out of fuel
  range, two carriers share the load (single-carrier aircraft first, then by id), a move that unseats another aircraft is named by the preview, an aircraft within range of an airfield takes no seat, navy mastery level 2 gives 6 seats and level 10 gives 10, a sunk carrier frees nothing, no healing and no
  training, a game without a carrier computes nothing, the same unit list with an upgraded airfield gives a new allocation, a replay with a call of `carrierSeats` before the upgrade equals one without it), `transport_runway_test` (a plane unloads and loads an ordinary soldier only on an own airfield, a paratrooper jumps from anywhere, a helicopter loads
  and unloads anywhere, carries 2 and refuses a third, a closed border still blocks), `marines_landing_test` (a marine attacks on the round it lands, a soldier cannot, 0 actions stay 0), `light_tank_test` (9 actions, range 2, captures), `unit_names_test` (D-35), `exoskeleton_stride_test` (a soldier with 2 actions walks 4 tiles, a settler, a farmer and an architect too, building and harvesting cost the same, a boat and an aircraft are unchanged, the stride is 1 again without the library, the path finder caches return no stale reach, a rule-based turn walks 6 tiles with 3 actions), `reach_budget_audit_test` (6.2.11 rule 3, Appendix A), `light_tank_raid_test` (K-27),
  `heavy_bomber_test`, `jet_bomber_test` and one table test of the fuel ladder, `tank_destroyer_test`, `strike_fighter_test`, `asw_helicopter_test`, `sam_launcher_test`, `missile_submarine_test` (range 12, the
  interception factor, two rounds of exposure, no warhead, no state beyond `exposedRound`), `icbm_test` (a tile 49 away is hit and one 51 away is out of range, range 50, a large map; ballistic class, silo required), `agi_cost_test` (3 x the chapter per resource, each
  payment under `Resource.maxAmount`), `research_victory_test` (the option on and off, an ally of the victor does not win, two victors in one round both win, a library lost in the completion round, an eliminated victor, the cache refreshed
  when only the research changes, built directly), the `tradable` tests (a deal, a direct call of `TechTradeRules.problem` and a find site refuse `agi_1` and `agi_2`; the theft of stage 9 has its test there) and `setup_option_test` (hidden and true in every scenario, a
  stale `false` overridden, the free game offers the row). A free-game save without `researchVictory` is byte-identical and `GameRecorder.checksum == checksumOfText` holds for a state with the option off.
  K-21 uses `tool/agi_pace.dart --payments` to report "rounds from era VI complete to agi_2 paid" per eligible late_r300 economy. The separate `--long` run measures the first research victory in 20 free games from era I with a 600-round limit and a round 300 floor. Report the win share and training refusals. Only the free games exercise competing expenses (D-118).
- **Tests of the unit upgrade path** (D-37, stage 16, 6.2.12; section 16 lists the exit criteria): `unit_chain_test` (the 16 links, no cycle, one predecessor, same domain and trainer kind, `builtFromSpec`, a cost row per type, strength never falls, no empty price), `unit_upgrade_test` (the price as half the difference, rounded up, never below 0; id, list place, `xp`, rank, health share and the 0 actions after the upgrade;
  every refusal of rule 2; the fortress as a base for the musketeer; the hidden lists and `TrainUnit` still accepting a hidden type; `GameRng.idCalls` unchanged; a replay with an `UpgradeUnit` reproduces its checksums), `command_codec_test` (round trip of `UpgradeUnit`), `ai_unit_upgrade_test` (Medium never, Hard for idle units at a base, rank first, at most 4 a round, never in the defend phase, never a ferry, identical runs) and the widget tests of the upgrade tile,
  the three filtered lists and the army-overview need. There is no old-save test (D-17).
- **Scenario fit** (new, R-17, R-18, 6.10): `scenario_fit_test` has one table in the test file with a row per scenario of 6.10: the
  assumed start era and the unit types the scenario needs (the roster of 6.10). For each row it asserts that (1) every unit type exists,
  (2) its unlocking technology is of the row's era or lower and needs nothing of a later era (the closure under `requires` stays within the
  era), (3) a player who knows `EraPresets.techsFor(era)` plus that closure can train it (`ResearchRules.canTrain`), and (4) the set of
  combat roles of the row's units contains the roles the row lists. The test reads `EraPresets` and edits no scenario (C-13). **A row is
  added by the pull request that merges the last unit it needs** (in the default order that is the stage named below; in another order the stage that merges last among those that add one of the row's units adds the row, so no exit criterion needs a stage it does not depend on):
  stage 10 Rome and Hannibal, medieval Europe, Napoleon; stage 11 the American Civil War and the First World War; stage 13 the Second
  World War and Vietnam; stage 14 the Iraq war of 2003, modern Europe and the modern world powers.
- **Determinism and replay checks:** the standard exit criterion 3 of section 16: `packages/game_core/tool/determinism_base_vs_head.sh`
  on every pull request (**identical for stage 0**; for a content pull request the procedure of section 16 applies: the stored baselines are regenerated in the pull request with a table of why, the live job is red by design **in the sets marked `reachable by this PR: yes` and in no other** (a set marked `no` stays byte-identical), and the agent merges when it is the only red check, Q-21); `tool/determinism_check.dart` gives identical lines on **two runs of head** over the same sets (so red
  means "differs from the base on purpose", not "not deterministic"), with the late-era set of PR 3.4 (`determinism_head_twice.sh`, PR 0.3a); the replay tests `recording_test` and
  `replay_fixture_test` (the committed stage 1 command log replays to its recorded checksums, `exact`); a recorded replay including a
  `Hack` and a covert crossing reproduces its final checksum.
- **Balance and AI tournaments** (every `tool/` path here is in `packages/game_core/`; `model_report.dart` is in `flutter_app/tool/`): `tool/counter_matrix.dart` (cost-parity engagements of every unit pair with alternating first
  strikes, with the stealth strike on every second strike, prints the matrix and the dominance check over the 82 types, the missile submarine included, and runs the reach pass and the building-strike table of 6.3); `tool/tournament.dart`
  and `tool/baseline.dart` for the difficulty ladder (`difficulty_ladder_test` pattern), one measurement per stage under the tournament gate below; `tool/ai_units.dart` for
  what the AI builds; `tool/stall_probe.dart` for stalls; **the performance gate of N-02** before and after (exact per-call ratios of the fixed-call scenarios decide, wall-clock only advises; no speed-up demanded; the label-gated speed-up guard is not applied to content pull requests). Metrics and
  thresholds are in the exit criteria; thresholds are proposals.
- **Tournament gate** (decided; the one rule that every tournament threshold of this document uses, K-17; review of 2026-12-21, finding 3; the numbers are proposals, the existence of the rule is not).
  *What is played.* A tournament is `tool/tournament.dart` (its defaults of 6 games and 250 turns find crashes and stalls, not win rates) with the games of one **pairing of adjacent difficulty levels**:
  Very easy against Easy (`ve-e`), Easy against Medium (`e-m`), Medium against Hard (`m-h`), Hard against Very hard (`h-vh`), 400 turns, fog of war and deep diplomacy on, `--swap` so that each level plays both seats. Game *g* of a run uses the seed
  `--seed + g`, so **the base and the head play the same seeds in the same seats** (a *paired* run: the same map and start; after a content change the games diverge from the first changed decision, so the games are not
  identical and the statistic below is a paired difference, not a comparison of two independent rates). The result of a game is 1 when the higher level wins, 0 when it loses, and an open game at the turn limit counts by the standing at the end,
  as in `tool/MEASURING.md`. *The statistic.* Over the *n* games played so far the agent computes, per pairing, the differences `x_i = head_i - base_i`, their mean `m` (the move of the higher level's share, head minus base),
  their standard deviation `s`, and the bounds `L = m - 1.2816 s / sqrt(n)` and `U = m + 1.2816 s / sqrt(n)` of a one-sided 90 % interval. At 200 games and a spread `s` of 0.7 the standard error of `m` is about 5 points, which is why 10 points alone
  (the first draft) failed by chance in a third to a half of all measurements.
  *The rule.* A pairing **passes** when `L >= -10 points`, at the looks of 100 and of 200 games (not earlier, so that a look at 50 games cannot pass a real drop by luck). It **fails** when `U < -10 points` at a look, or when `m < -10 points`
  at the cap of 200. At the cap, a pairing that has not passed passes when `|m| <= 5 points` (no decision: the move is small and cannot be told from noise). A pairing that reaches the cap with `-10 <= m < -5 points` is the *grey zone* (a move of that size is inside
  the noise of 200 games): it is played **once more** on the seeds 201 to 400 and decided on the pooled 400 games by the same rules (pass when `L >= -10` or `|m| <= 5`, fail otherwise); this is the only repeat. The **measurement passes** when every pairing passes, no game of the
  head crashes or hangs (an agent exception, or a stall that `tool/stall_probe.dart` flags) and the **order of the levels** holds: for a pairing whose base share was at least one half, the head's mean result `h` satisfies
  `h + 1.2816 sqrt(h (1 - h) / n) >= 0.5` (the higher level is not clearly below one half); a pairing whose base share was below one half does not enter this test.
  *Cost and who stops it.* **One measurement per stage** (not per pull request), made on the head of the stage's last content slice (a slice that changes the game; the UI, model, tool and fixture slices after it are not measured). At most **200 games per pairing and side**
  (four pairings and two sides: at most 1600 games, 2400 with the one repeat), played in blocks of **50 games per pairing** (an even number, so that the seat order of `--swap` stays aligned: the next block starts at `--seed` plus the games done) and **sharded**
  (`--shard i/n`, one `--jsonl` file per shard, `--tag <stage>-<base|head>-<pairing>`), both binaries built once (`dart compile exe tool/tournament.dart`, `tool/MEASURING.md`). The **maximum wall time is 10 hours per stage** (proposal), the repeat included. The agent stops it: every shard
  command starts with `timeout 10h` (the operating system ends the run even when the agent's context is lost), the agent decides after every block, kills the shards that still run as soon as the measurement is decided, and when the time is up counts the games played so far as the cap (a pairing
  with fewer than 100 games then passes only by `L >= -10` and otherwise by `|m| <= 5`). A pairing is never played again to get a better draw (the grey-zone repeat above is the one exception and is decided by the same rule), and a gate that fails is fixed in the code of the pull request (autonomous execution, rule 3), never by a new run on other seeds.
  *Records and resumption.* The result lines are stored as `docs/concept/arsenal/analysis/tournament/<stage>-<base|head>-<pairing>.jsonl` and the partial output is **committed to the stage branch at least hourly** (a recycled container loses at most an hour; the agent resumes from the committed files
  with the next block). The **base side is the stored head side of the previous measurement** when no game has changed since: `determinism_base_vs_head.sh <measured commit> origin/main` prints identical on every set (stage 0 records its own, PR 0.3e); otherwise the base side is played again on the same seeds.
- **Reaching late eras:** nothing makes an ordinary game reach era VI inside the turn limit, and `tournament.dart` has `--alltech` but no
  start-era option. `--alltech` hands every computer player that owns a library the whole tree at once, so there is no research left to slow
  or to choose, no ladder of eras and no start in the middle of the tree. PR 0.3e therefore adds **`--start-era N`** (seeds
  `PlayerResearch.completed` with `EraPresets.techsFor(N)`, the call `scenario_start.dart:175` makes; a read-only use of the scenario
  session's helper) and **`--tech ids`** (those ids and their `requires` closure) to `tool/tournament.dart`, `tool/ai_duel.dart` and
  `tool/determinism_check.dart`; because `ResearchRules.advance` forgets the research of a player without a library, the tools seed again in
  every round for a player that owns one, as `--alltech` does (Appendix C). The tournaments of stages 3 to 16, the late-era determinism
  set (PR 3.4) and the `perf_bench` saves of N-02b (made by `ai_duel.dart --save-at`) start at era IV, V or VI this way.
- **Static checks:** `dart analyze` on the touched packages in every pull request, measured against the baseline of PR 0.3a (the
  repository's CI runs no analyzer today, Appendix C); no new lint warning in new files.
- **UI checks:** widget tests for the unit panel lines, the covert hint, the "Hangar", "Airbase" and runway lines, the cyber panel, the research-race badge, the AGI card with its one requirement label, the game-over title, the options-panel row, the upgrade tile of the unit card and the filtered training lists (derived values only);
  `dart run tool/model_report.dart` prints the kinds without a model (information only, section 16, criterion 5); screenshots of the 3D scene with the new
  models taken with the pre-installed browser through the app's web build where available, at device scale factor 2; phone and tablet
  layouts; text and icon for states (N-06).
- **Acceptance criteria (how we know it works in play):**
  1. A player who scouts a cavalry-heavy enemy and trains pikemen wins that engagement (R-02, R-03); the AI does the same from Medium upward (R-13).
  2. A submarine moved with `covert: true` can sit near a neighbour's capital for ten rounds if the neighbour has no detector in range; with a
     destroyer in range it is found and expelled in the same round and, with deep diplomacy, the opinion falls by 8 (R-05, R-06, R-07).
  3. A stealth fighter (signature 3) is found by a flak tower from 2 tiles even without radar (range 5 minus 3), from 3 tiles with
     `radar` (`detectionBonus[lowObservable]` +1: 5 + 1 - 3, the table of 6.2.2 and 6.3); the pre-war pre-positioning of the AI is visible in the game log and is answered by detectors in later games (R-07, R-13).
  4. A hacked player's research runs at about 70 % for 10 rounds, at about 85 % with cryptography; two hackers do not stack; the
     hacker is named only to a victim with cryptography, in a default game as in a deep one (R-10, D-70).
  5. Two missile defence batteries cut a cruise missile to 0.42 of its damage, against a unit and against a building alike, and a third and
     a fourth cut it further; a V2 or ballistic missile keeps 0.72 against two batteries; with deep diplomacy a nuclear strike leaves every
     AI hostile to its user (R-11, R-12).
  6. A hidden unit is invisible to the UI, to every agent and to tower fire alike, with fog of war on and off (R-04, C-11).
  7. A game seeded with the start of era II (`EraPresets.techsFor(2)`) can research and train legionaries, war elephants, catapults and
     galleys without any technology of a later era, and a pikeman beats a war elephant in an equal-cost engagement (R-17, R-18).
  8. A gas attack in a seeded First World War start (era IV) hurts the infantry within one tile of the target of every player at war with
     the attacker and no one else, an armoured unit barely, and with deep diplomacy every player not allied with the attacker loses
     opinion of it; `protective_equipment` reduces the damage (R-20).
  9. An aircraft that has no own airfield in range takes a seat on the nearest own carrier in range, as many as the carrier has (5, one more per two
     levels of the navy mastery) and in the order of the unit ids (an aircraft with only one carrier in range first); it does not lose health at round end; the sixth aircraft in range of one carrier and an aircraft whose carrier sinks are left to the
     existing attrition (R-21, R-26).
  10. The tech tree shows six eras; era VI holds 41 technologies in six branches, no placeholder, the two AGI technologies at the end of the science branch; the thresholds that open the eras are
      9, 10, 8, 11 and 13 and are shown by the same function as before (R-19).
  11. Every scenario row of 6.10 passes `scenario_fit_test`: a seeded game that starts in the row's era can reach every unit of the row by
      research alone, in an ordinary game with no scenario file changed (R-17, R-18).
  12. With the option on, every player that completes `agi_2` in the round wins (an ally of a victor does not, D-36), the game-over dialog says "Research victory", and everybody could see the race in the HUD; with the option off, `agi_2` can be researched and
      nothing happens; a player who loses the library before `agi_2` completes loses the technologies and the race; neither technology can be traded, stolen or found (R-25).
  13. A transport helicopter loads, flies and sets two soldiers down on any free walkable tile next to it; a transport plane does so only on an own airfield (R-26).
  14. A missile submarine strikes a city 12 tiles away from hiding, is found and answered by a destroyer in range in the next two rounds, and two missile defence batteries cut its strike to 0.42 of its damage; an ICBM from a silo hits a tile 45 away (R-27).
  15. Marines that land attack on the same round; a light tank walks three times as far as a tank (9 actions against 3); the three aircraft ladders have the ranges of 6.3 (R-18, R-28).
  16. With `exoskeletons` a soldier that has 2 actions reaches 4 tiles and pays 2 actions, a settler and a farmer walk twice as far too, building and harvesting cost the same, and a player without the technology (or after the library is lost) walks as before (R-29).
  17. A veteran rider at 25 of 50 health that has all its actions upgrades at an own barracks for 25 food and 18 iron into a dragoon at 45 of 90 health: same unit, still a veteran, with no actions left this round; the upgrade is refused away from a barracks, without `cavalry_tactics`, after a move this round and with too few resources; once `cavalry_tactics` is known the barracks no longer lists the rider; an `advanced` AI upgrades idle units at its bases between training and the end of its turn, a Medium AI never (R-30).


## 18. Review log

<!-- Raw reports are in reviews/. Findings that change the concept are also in History. -->

| Date | Reviewer | Scope | Finding | Resolution |
|---|---|---|---|---|
| 2026-12-20 | Author (Claude) | Whole document, against the code at `ca573ce` | Facts checked while writing: `UnitSpecs` indexing, `strongAgainst` use sites, `Vision.sight`, `PerceptionTracker`, `TerritoryExpulsion`, `IncidentKind`, `GameCommand` count, `UnitFactory` table path, `StrategyKnobs` set by the network, `EraRules` structure | Reflected in section 2.1 and the appendix; unverified points are listed in appendix C and in Q-09, Q-10 |
| 2026-12-20 | Haiku agent (raw report: `reviews/2026-12-20-haiku.md`) | Whole document, internal consistency and template fit | 40 findings (4 blocker, 13 major, 15 minor, 8 nit). The blockers: stage 1 claimed identical games while the table changes damage; the neural features would leave their range with era VI; the AI difficulty named in the text did not match the code; stealth detection ranges and the era VI size were inconsistent. | Applied after checking each against the code: the neural features are **frozen** to the 59 legacy technologies and five eras (11.4, D-07, N-05, stage 0); the detection model has a detector table and worked ranges (6.3); closed land for covert units keeps tiles with buildings closed (6.2.3); `exposedRound` against `state.turn`; stage order; sections 2.1, 6.7 and 6.8 restructured to the template; diagrams aligned; Q-15 added. **Found wrong and not applied:** the claim that era VI has no key technology (radar opens it), the missing S0 to S1 edge in 12.7 (it exists), the claim that 12.1 omits `StrikeModule`. **Superseded later:** the Haiku-round answer to the "identical games" blocker was a set of feature flags; D-17 removed them (see the next row). |
| 2026-12-20 | Opus agent, pass 1 (raw report: `reviews/2026-12-20-opus-1.md`; senior architect and Flutter/Dart specialist, code quality in focus; read-only, no analyzer or tests were run) | Whole document and its claims against the repository | Verdict **Not ready: revise and re-review**; 45 findings (2 blocker, 13 major, 21 minor, 9 nit), 8 open questions, 11 approval conditions. **Blockers:** (1) the promise "every pull request identical while a flag is off" cannot hold (`TechTree.standard` is a `const` default in 38 signatures; a technology added to an era moves the thresholds; the AI parts change Medium and above); (2) concealment was filtered in `AiView` while `Perception`, the game screen, the REST state and 66 direct reads bypass it, so R-04 was not met. **Majors:** covert crossing through live detection (leaks, breaks the path-finder caches, departs from ConceptBorder); conflict-zone contradictions; four readers of the counter factor; no counter-attack in combat; the roles of the 31 existing units; a hack that ratchets to a near-permanent malus; missile and nuclear cheese; uncovered hidden-information paths; ADR-006 on a mechanism that does not exist; AI gating by level; the motivation for stage 9; stage dependencies and sizes. | **Applied or answered in the text (pass 2 re-checked them, below); the two blockers were resolved differently from the reviewer's proposal because of a user decision.** The user ruled out on/off switches, gating and old-save compatibility (**D-17**, ADR-007): no flags, stage 0 is pure refactoring, content goes live when it merges; sections 16 and 17 and the diagrams were rewritten accordingly. Concealment is one filter in `Perception.of` and `PerceptionTracker.of`, with fog on or off, and the AI reads that state (**D-18**, ADR-003, ADR-004). Covert crossing is a static capability of the unit type, with one path-finder cache bit (**D-19**; replaced after pass 2 by the `covert` flag of the move command, **D-23**). The hack is timed and its drag derived, with `hackedUntil` as the only stored value (**D-21**, ADR-005). Missile defence is a stateless damage factor and the silo limit and the once-per-player wonder close the cheese (**D-22**, ADR-006, Q-18). The AI dial is `ArsenalSkill` as `AiProfile.arsenal`, a difficulty gradient (**D-20**, ADR-008). The four readers, the roles of the 31 types, the first-strike model of combat and the two-sided picker score are in 6.2.1, 6.3 and 6.5. The parallel-work table moved to section 3; `_buildFromJson`, `game_screen.dart` and `era_presets.dart` are named (Q-17, Q-20, K-16). Minors and nits (fourteen knobs, `Equatable`, layering, lints and CI, `ActionError` names, recorder and event log, memo, food upkeep, sea mines, diagram errors, R-06, N-05, wish lists, the unit unlocker, sight deals, fast-path cost, barracks costs, model counts, template, line references, appendix sketches, acceptance 3, the `mobileFlak` role, file-size rule, era recipe, wonder wording) were applied in the sections they name. New open questions: Q-16 to Q-20. |
| 2026-12-20 | Opus agent, pass 2 (raw report: `reviews/2026-12-20-opus-2.md`; read-only; it compiled a copy of the Appendix D sketch with a Dart SDK but ran no analyzer and no repository test) | Whole document and a check of every pass-1 fix | Verdict **Not ready: revise and re-review**; 31 findings (0 blocker, 11 major, 13 minor, 7 nit), nine approval conditions. **Majors:** the covert cache dimension sat where it separates nothing (path-finder contexts are per owner and layer, the route memo had no covert dimension); a static covert capability would route every AI's stealth units through neutral land; the concealment filter ran per query (performance); the neural era input read the live `EraRules.eraOf`; the stage 2, 4 and 5 "identical" criteria could not hold; tower fire was placed in a conflict-zone file instead of the tower classes; the ambush factor leaked through the preview; `exposedRound` and new enum values touch more files than listed (`flutter_app` switches); the stage graph missed edges for stealth drones; missile movement, targeting and the silo limit were open. | Applied: the covert capability became a **flag of the move command** with its own cache bits (**D-23**, ADR-009, A-23; D-19 superseded), so every planning call and travel order stays as it is and `CovertModule` is the only sender; an incremental concealed set and a performance requirement (**N-02b**); a frozen `_legacyEra` for the network (stage 0, golden vector at a threshold); determinism criteria by unit test and replay of a recorded stage-1 command log, with the `determinism` job as a coordination item (**Q-21**); the filter in `defensive_tower.dart` and `flak_tower.dart`; ambush defined on public state in the shared damage function; the five touch points of `exposedRound` and the two `flutter_app` switch files, with recipes in 6.9; missiles that never move, cannot be attacked, a silo limit enforced in `TrainingRules.trainUnit`, the Manhattan Project in a landmark slot (**Q-22**); the stage graph edges S2 to S6 and S5 to S6. Minors and nits (mines only at war, bump only at war and inside a layer, aggregates and `stats_3d._standing`, tech effect wording, incidents only with deep diplomacy, `trainUnit` wording, pinned mastery tests and `groupOf`, a measurement protocol with 100 games per pairing and `--start-era`, a flat counter table, no `Hack.kind`, no `autonomous` field and no source-grep lint test, `seesAll`, a draft-revision rule for decisions, references) were applied in the sections they name. Pass 3 re-reads the changed paragraphs. |
| 2026-12-20 | Opus agent, pass 3 (raw report: `reviews/2026-12-20-opus-3.md`; read-only; it compiled nothing and ran no analyzer, test, tool or determinism script, and says so) | Whole document (2297 lines) against `ca573ce`: did the pass-2 fixes land, defects introduced by them, a whole-document pass for consistency, mergeability per stage and measurability | Verdict **Not ready: revise and re-review**. Of the 31 pass-2 findings 20 were resolved, 9 partly, 1 resolved with a new defect and 1 not resolved; **19 new findings: 0 blocker, 3 major, 9 minor, 7 nit**. The reviewer agreed that `MoveUnit.covert` (per-command intent) and `ArsenalSkill` (a difficulty gradient like `TacticsLevel`) are not feature switches. **Majors:** (1) the bump and "nothing reveals a concealed unit" cannot work while the path finder's blockers and the `occupied` check come from the real state; (2) stages 4, 7 and 8 read `ArsenalSkill` of stage 1 but the graph let them merge before it; (3) missile strikes on buildings go through `CombatRules.damageToBuilding`, which the interception factor did not touch, and a captured or destroyed silo had no hook. **Minors:** a wrong legacy threshold "to open era VI" in the frozen neural era; a concealed-set design that rests on a `ListChanges` property that does not exist; the building recipe and touch map missed switches and per-trainer tables; a wrong recorder-checksum fact; a concealed unit that still reveals its owner to the catch-up rule and the era comparison; the ambush as a flat bonus; exit criteria that name tools that do not measure the claim; a role, line and group tie test that contradicts the role table; two intruder cases. | **All 19 applied in this revision.** (1) The path finder's blockers leave out units concealed from the mover's side, the target tile answers free and the bump happens on the last free tile (6.2.2 rule 10, 6.6, D-23, ADR-009, 11.4, Appendix A; `stealth_attack_test`). (2) `ArsenalSkill`, `AiProfile.arsenal` and the `AiLevels` column are part of stage 0 (D-27) and every stage lists its direct dependencies (section 16, 12.7, R-15, D-14). (3) The interception factor is also in `CombatRules.damageToBuilding`, the silo is a `UnitTrainer`, `StrikeRules.withoutMissilesAt` removes missiles with a captured or destroyed silo, and the stage 7 exit criterion is "0.42 of its damage, in the preview and in the attack" (6.2.6, D-22, ADR-006). (4) The legacy era is 8, 9, 7 and 7 to open eras II to V with a result of at most 5 (11.4, N-05, PR 0.2). (5) The concealed set is built outward from the stealth units and cached as a last value (11.4, N-02b). (6) Recipes and touch map complete, including the four app switches and the trainer cost tables (6.9, Appendix A and B). (7) `hackedUntil` is written and hashed only when above 0 (11.2). (8) `EraRules.visibleRivals` skips concealed units (6.2.2). (9) The ambush became the **stealth strike**, a flat x1.25 of an un-exposed stealth unit that `counter_matrix` models (6.2.2, glossary). (10) Exit criteria measured by what a tool can measure: three `perf_bench` runs, no speed-up guard, one criterion for stage 4 (25 to 35 % fewer technologies over the hack window), `--start-era` and `--tech` instead of `--alltech`, a committed replay fixture (sections 16 and 17, N-02, N-02b, K-08). (11) The tie test is defined once, with its exemption list (6.3). (12) Intruder cases (6.2.3, 6.6). The nits were applied in the sections they name; every border reference now says "ConceptBorder D-23". Pass 4 re-reads the stage table of section 16, the counts of Appendix E, the new rules 6.2.8 and 6.2.9 and the scenario table 6.10. |
| 2026-12-20 | Author (Claude), revision **"complete era VI, scenario ladder"** | Whole document; two scope changes from the user and the 19 findings above | The user asked (1) for era VI **complete now**, not "a first set and a later one", and for every idea of 6.8 to be decided; (2) for units that make the scenarios plausible (Rome and Hannibal, medieval Europe, Napoleon, the American Civil War, the two world wars, Vietnam, Iraq 2003, modern Europe and the modern world powers), with the rule that **no unit is unlocked or locked per scenario**: whatever is added exists in every game, and a unit that does not fit stays. | Applied: era VI is one tree of 37 technologies (D-25, resolves Q-06); the wild ideas are decided, with no fallout (D-26, resolves Q-04); the 18 units and 20 technologies of the historic ladder (D-28, 6.2.8 chemical weapons, 6.2.9 carriers and helicopters, 6.10 scenario fit); scenario-neutral content (D-24, ADR-010, C-13, A-24, A-29); `ArsenalSkill` in stage 0 (D-27); stages 0 to 13 with one approval gate (section 16, 12.7); the counts recomputed to **69 unit types, 116 technologies, 19 roles, 6 new building types** and the era sizes 14, 16, 12, 18, 19 and 37 with the thresholds 9, 10, 8, 11 and 12 (Appendix E); new ids R-17 to R-24, N-08, C-13, K-18 to K-20, Q-23 to Q-27. The wording of deferral is gone: every item is built in a named stage or "not built" with its reason. |
| 2026-12-20 | Author (Claude), revision **"AGI, units, carrier, helicopter, reference list"** | Whole document; the owner's decisions and messages of the same day | The owner decided (1) the end of the research path: two technologies of era VI that cost three times the chapter, the second one a victory, on by default and switchable only in the free game (D-29); (2) a carrier supports 5 aircraft by default, more through the masteries (D-30, closes Q-25); (3) the transport helicopter carries less and lands anywhere, the transport plane needs a runway (D-31, closes Q-27); (4) a light tank and propeller, jet and stealth aircraft ladders; (5) a unit list of a game the owner values, of which a heavy bomber, a missile submarine and an ICBM (D-32) and eight more units (D-33) are taken in; (6) the exoskeleton lets every land unit walk at least twice as far, the settler and the farmer included (D-34); (7) the owner answered every open question (D-35, D-36): the names, gas, the war elephant and the light tank on one side, the research victory (only the victor wins), the cost split, the hangar line, the ICBM and the marines on the other. | Applied: the counts are **82 unit types, 122 technologies**, 19 roles and 6 new building types in stages 0 to 15 (stage 16 followed on 2026-12-21, D-37) with the era sizes 14, 16, 12, 18, 21 and 41 and the thresholds 9, 10, 8, 11 and 13 (Appendix E); new ids D-29 to D-36, ADR-011 to ADR-013, R-25 to R-29, N-09, C-14, K-21 to K-27, A-31 to A-36 (Q-23 to Q-34 are all resolved); D-25, D-26, D-28, A-25 and A-28 changed; stage 12 split into 12 and 13, the AGI is stage 15 (it depends on 4, 6, 8 and 14); the rules are in 6.2.9, 6.2.10 and 6.2.11. **No question is open** (section 15) and the plan has one approval gate only (the owner's pre-approval for autonomous execution, 2026-12-20/21, followed: section 16). |
| 2026-12-21 | Editor (revision "unit upgrade path") | The stub of D-37 (stage 16) against the code and the unit table | The owner decided the upgrade path (D-37). Facts read before the design was written: a unit's per-resource price is **not** in `UnitSpec` (it is in `Barracks._unitTypeCosts`, `Harbour._costs` and `Airfield._costs`, with discounts on top), so "the price is a pure function of two specs" was not true as drafted; airfields never stand on city tiles, so "in a city with the fitting building" cannot hold for the air chains; `UnitFactory.createUnit` draws an id and would break the unit's identity; rank is derived from `xp` and `copyWith` keeps it; `stealth_technology` does not require `jet_engines`; the armoured car is weaker than the dragoon and the jet bomber is weaker and cheaper than the heavy bomber, so two links of the first list were not successors; the cost class of the main battle tank equalled the heavy tank's, which would make that upgrade free. | Applied: list prices and a static `listCost` on the three trainers (6.2.12 rule 4); "at an own building that trains the successor within 2 tiles" (rule 3); the unit is replaced in place with the same id, no id drawn (rule 5, ADR-014); hiding by the direct successor and per trainer (rule 8); the chain list corrected twice and `motorizedInfantry` attack 14 and `mainBattleTank` about heavyTank x1.2 in 6.3 (still eight chains); new ids R-30, A-37, K-28, ADR-014 and the sequence diagram 12.3.5; stage 16 and its dependencies (12.7); the stage count becomes **17 stages (0 to 16)** everywhere; the counts stay 122 technologies and 82 unit types; no question is added (section 15). Pass 4 of the review should re-read 6.2.12 with the rest. |
| 2026-12-21 | Haiku agent, pass 2 (raw report: `reviews/2026-12-21-haiku-2.md`, with the editor's disposition at its end; read-only, chunked) | Whole document (4910 lines) after the stage 16 revision: internal consistency, stale numbers, rule conflicts | Verdict **Not ready**; 230 findings (27 major, 163 minor, 38 nit, 2 references; the log has no F-202 to F-207). **Majors:** the research victory worded as "alone" and as "shared"; the AGI payment against `Resource.maxAmount`; the status of `anti_tank_weapons`, `rotorcraft`, `jet_engines` and `integrated_air_defence` and an inverted count in stage 14; the AI leaving an alliance (reputation floor) and the undecided espionage incident; the command count (`StealTechnology`, `LeaveAlliance`); a covert intrusion recorded twice; the bomber fuel ladder; no Europe 2020 row; "not touched" and "no question is open" against the text; the undefined blend of the counter picker; the AI reserve for the AGI. | Triaged finding by finding: **161 accepted, 20 partly, 49 rejected**. **Found wrong and not applied:** the payment cap (it is 999 999 999, so about 15 M and 30 M fit), the claim that the 22 technologies at the end of the list break the era order (the era is the `era` field of a technology), two classes `CombatRules` and `CombatSystem` named as one, D-36 with "three meanings" (it is one row with five numbered answers), `LeaveAlliance` as a new command (it exists, `game_command.dart:222`). **Applied:** one wording of the research victory (the player(s) who completed `agi_2` win, their allies do not, finishers of one round all win); the cap and one estimate range (about 15 M and about 30 M per resource); new technologies named as such in the unit rows; `IncidentKind.espionage` (weight -6, proposal) for a caught spy; the AI leaves an alliance when the ally's `agi_2` has at most 8 rounds left and ignores the reputation floor, with a decided spending reserve (a map `AiMemory.reserveAgi` in that revision, replaced by the derived `AiPlan.agiReserve` after review pass 4); a covert intrusion is recorded once (the round-end settlement; a pass-through at move time) under one key and one window; the bomber ladder 10, 14, 18 with the heavy bomber outside the chains; three new commands (`Hack`, `StealTechnology`, `UpgradeUnit`); the Europe 2020 row; D-23 always qualified; D-38 (the corrections of the D-37 chains); the laser defence numbers; the SAM launcher at x2.5; the blend formula of the picker; section 15 and 18 reworded (confirmations for the owner, not open questions); counts unchanged (122 technologies, 82 unit types, 17 stages). |
| 2026-12-21 | Opus agent, pass 4 (raw report: `reviews/2026-12-21-opus-4.md`, with the editor's disposition at its end; read-only, it ran no build and no test) | Whole document (4935 lines) against the repository: the rules 6.2.1 to 6.2.12, the AI integration, the plan of section 16, determinism and performance, the appendix sketches | Verdict **Not ready for autonomous implementation**; 30 findings (0 blocker, 11 major, 14 minor, 5 nit). **Majors:** the stride missed about 40 route-cut call sites of the AI and the app, so D-34 would not hold for any computer player; the stride's performance guard measured a save without exoskeletons; "slowest head run no slower than the slowest base run" fails half of all unchanged pull requests; the stage 4 gate (25 to 35 % fewer completed technologies) was statistically unsound; the fleet and air candidate lists would change what Very easy and Easy build; `AirModule` counted aircraft by `UnitType`; the AGI reserve covered only some spenders and left the pipeline order open; the doctrine threshold `skyAndSeaTechs` is a raw count that the 22 new technologies move; the fog-off perception lacked `playersIn`; the human and parallel-session gates of the plan could not be passed by an autonomous agent; the counter matrix models neither range nor movement. | Triaged finding by finding: **25 accepted, 5 partly, 0 rejected**. **Applied:** the full stride call-site list (Appendix A, 6.2.11 rule 3) with `MovementRules.reachBudget`, `legEnd` and `walkCost`, the guard test `reach_budget_audit_test` and stride bounds measured on a state whose owner has `exoskeletons`; **one performance gate (N-02)**: exact work counters decide, wall-clock time only advises; stage 4 measured in research ticks; candidate lists "today's list first, cut at `none`" and `AirModule` by role; the AGI reserve derived (`AiPlan.agiReserve`) and read through `AiPlan.canSpend` by every spending module; the doctrine threshold derived in stage 0; `playersIn` on the fog-off perception; **section 16 rewritten for autonomous execution** (the owner's pre-approval of 2026-12-20/21, merge rules, the determinism procedure, a coordination rule that waits for nobody, a status line); the reach pass and the building-strike table of `counter_matrix`; stage 14 depends on stage 4; exit criteria of stages 12 and 15 name no later stage; the head-twice script moves to PR 0.3; the test-duration rule per pull request and the tag `slow`; carrier seats in two passes; the blast rounding; the reveal of the space centre perception-only; an affordability criterion for stage 3; the nits. **Found while applying:** `tool/saves/big.json`, the default of `perf_bench.dart`, is not in the repository (the gate uses the committed `tool/bench/saves`), and the `determinism` job reads no stored baseline (it plays base and head live), so the stored baselines are `tool/bench/baseline/golden.json` and the replay fixture; the dependency column of the table in 6.3 was wrong for stages 9 and 15. |
| 2026-12-21 | Opus agent, pass 5 (raw report: `reviews/2026-12-21-opus-5.md`, with the editor's disposition at its end; read-only, it ran no build and no test; no Dart or Flutter SDK is installed in its container) | Whole document (5042 lines, commit `2e3b5f9`) against the repository: the pass-4 fixes one by one, the plan of section 16 walked stage by stage as the implementing agent would (stages 0, 1, 2, 5, 7, 14, 15, 16), determinism and performance, the stride sites of Appendix A, the stage 16 facts | Verdict **Not ready, narrowly**; 12 findings (0 blocker, 2 major, 6 minor, 4 nit). Of the pass-4 majors all were fixed except the performance gate (partly) and the counter matrix (fixed on paper, its tool did not exist). **Majors:** `ai_unit_mix_test` was a frozen round-by-round record that stage 1 breaks by design while the plan forbade regenerating it; on content pull requests the performance gate compared the totals of two different games. **Minors:** the stride bounds of stage 14 (what `reachNodes` counts, a twin scenario without a recipe), an allow-list longer than "exactly", two route cuts that stop one tile before the site and that a literal rewrite would extend, the 60-minute timeout of the determinism job, no SDK in the agent's container, the difference report that CI does not keep. | Triaged finding by finding: **11 accepted, 1 partly, 0 rejected**. **Applied:** the golden choices of `ai_counter_picker_test` are the only frozen record of Very easy and Easy, and the played unit mix is a tool run with a band of 10 points against the stage 0 record (6.5, stages 0 to 2 and 16, the determinism procedure); the performance gate runs a fixed set of calls on a fixed save and gates per-call ratios, with the game totals advisory (N-02, criterion 4, stage rows 2 and 14); `reachNodes` counts the start tile and the twin of `save-stride` is the same save with `stripTech`; the rewrite rule of Appendix A and a stride-1 twin for every route-cut test (the two `- 1` sites of the hunt and research code); an allow-list built from the PR 14.6 grep; the tool `counter_matrix` built by the items 1.0, 2.0 and 7.0 and `tool/agi_pace.dart` named in 15.4; the timeout, the SDK step and the difference artifact in PR 3.4, PR 0.3 and the procedure; the stage 2 fixture wording, the light tank capture by walking, the docs-only pull request. No count changes. |
| 2026-12-21 | Opus agent, pass 6 (raw report: `reviews/2026-12-21-opus-6.md`, with the editor's disposition at its end; read-only, it ran no build and no test; no Dart or Flutter SDK is installed in its container) | Confirmation pass: the pass-5 fixes, section 16 walked as the implementing agent would (stages 0 and 1), N-02 and the measurement protocol of section 17 | Verdict **Not ready, narrowly**; 5 findings (0 blocker, 1 major, 1 minor, 3 nit). **Major:** PR 1.2 (`anti_air` unlocking `mobileFlak`) could turn the frozen golden test red with no permitted remedy. **Minor:** the fixed-call scenarios were not in the quick suite of `bench.dart`. | **All 5 accepted**: the fixed states hold none of `anti_air`, `radar`, `siege_crews`, `armoured_warfare` (6.5, determinism step 2); `--suite full` and the `compare` extension (N-02); the PR 1.0 criterion reads the factor table; a pointer to PR 15.4 in 6.2.11 rule 9; stride-1 counts by hand and equality with the base by the bench gate. |
| 2026-12-21 | Fable agent (one independent pass before the implementation; raw report: `reviews/2026-12-21-fable.md`, with the editor's disposition at its end; read-only, it ran no build, no test and no git command; the container has no Dart, Flutter or Blender) | Sections 1 to 5, 6.2.2, 6.2.3, 6.2.5, 6.2.6, 6.2.9 to 6.2.12, the AGI, exoskeleton and upgrade parts of 6.5, 11.4, section 16, the measurement protocol of section 17, and the repository facts it cites (the workflows, `determinism_base_vs_head.sh`, `diplomacy_rules.dart`, `air_rules.dart`, `unit.dart`, `era_presets.dart`) | Verdict **Not ready, narrowly**; 19 findings (0 blocker, 10 major, 7 minor, 2 nit). **Majors:** the coordination rule told the agent to reorder stages that the plan forbade; PR 0.1 and 0.2 could not meet the standard criteria and PR 0.3 held about fifteen deliverables; the tournament gate failed by chance in a third to a half of all measurements and its cost was unbounded; "red by design" dropped the determinism guard for the sets that a change cannot reach; the model gate contradicted "no model is required" and Blender was in no step; a cheap partisan could take a library on the turn war is declared; an alliance shielded an AGI leader; the AGI reserve stopped every payment that would answer a rival's race; the carrier-seat cache was keyed by the unit list only; the exit criteria were single cells of several thousand characters. | Triaged finding by finding: **17 accepted, 2 partly (8 and 12), 0 rejected**. **Applied:** the stage order is a default with relative count pins and one coordination rule for every stage (section 16, R-15, 12.7, K-22); stage 0 split into 0.3a to 0.3e with inputs and outputs, 0.1 and 0.2 depending only on 0.3a (section 16); the tournament gate as a paired one-sided 90 % interval with at most 200 games per pairing and side, 10 hours, resumable, one measurement per stage (section 17); the set table "reachable by this PR: yes or no" with byte-identical `no` sets (section 16); models optional, no model gate, Blender only in an optional task after stage 16 (criterion 5, R-24, 6.4); `partisan` `captures` false and `partisan_capture_test` (6.2.2 rule 13, stage 10); the lock of `LeaveAlliance` lifted while an ally runs `agi_2`, no alliance with a leader, leaving at the start, war within a turn (6.2.10 rule 10, stage 15); the AGI reserve exempts payments against a leader (6.5); the carrier-seat cache keyed by units, buildings and navy level (6.2.9, stage 12); an exit checklist per stage (section 16); one concealed-set slot per side (11.4, N-02b); advisory test time and the half-timeout CI rule (criterion 1, N-07); expected checks by `paths` filter; the branch-protection record (PR 0.3a); the hack price of 5 % of `cyber_warfare` (6.2.5); the unarmed unit in the bump (6.2.2 rule 10); the pace report (PR 15.4); the ICBM ring as an outline (6.4); the AGI cost lookup (6.2.10 rule 2). **Open for the owner:** nothing; three rule changes that no owner decision asked for are listed under the confirmations below. |
| 2026-12-21 | Opus agent (independent read-only review of the **merged stage 3**, pull requests 335, 337, 342, 346, 348 and 350) | Stage 3 against section 16, `stages/stage-03.md`, D-43 to D-46 and the code of `main` | Three findings. **Major:** `EraRules.valueOf` (the worth of a technology in a trade) still read the era VI cost factor 1500 after D-46 cut the base costs of era VI to a twentieth, so a technology was worth 7.9 to 8.5 times the price of its research (0.35 to 0.93 in eras I to V) and a computer player offered 720 000 for `computers`. **Major (documentation untrue):** D-46, 6.2.10 and 6.3 said that the base costs of era VI were "about half of era V's" and "about 28 / 24 / 22"; the truth is about 280 / 240 / 220 for era V, about 260 to 275 for the first design, and a twentieth of that for the chosen base, so a technology costs about half of one of era V and the AGI estimate fell about 18-fold, not by half. **Minor:** two scratch tools (`s3_probe.dart`, `s3_gd.dart`) were committed. | All accepted: the trade factor of era VI is 75 (D-47, [352](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/352)); D-46, 6.2.10, 6.3, K-21, Appendix C and the analysis files state the true ratios and the reason (the first design was unreachable for any economy), D-43 to D-46 are Decided (autonomous execution, Opus-reviewed), D-46 says that the owner may revisit the cost level before stage 15, and checklist 15 gets the box "reachable in a long game by a strong player, not before round 300 (proposal)" ([353](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/353)); the scratch tools are deleted; the era help no longer says that a later era costs more. D-46 is corrected in place although section 9 says that a decision is never edited after the acceptance: the row says so itself and the owner may turn the correction into a superseding row at the next look (the confirmations below, 1). |
| 2026-12-21 | Opus agent (independent read-only review of the **merged stage 1**, pull requests 334 to 357) | Stage 1 against section 16, `stages/stage-01.md`, D-42 and D-43, 6.3 and 6.5 and the code of `main` | Four findings. **Major:** `CounterPicker.matchupPowerOf` read the picker's zero (a unit that cannot shoot at aircraft does nothing to them), so a land unit counted 0 (Hard) or half (Medium) of its strength against every aircraft of the enemy mix: an enemy air force alone raised the threat level, turned the posture defensive and tripled the army target of Hard, and Medium pinned twice as many defenders against a bomber. **Minor (documentation untrue):** the neural score freeze of D-43 is partial (the own total only; the rivals' scores and the trends read the live history); the replay fixture was said to fail on a change of what a computer player does, which it does not. **Note:** the base side of the stage 1 gate is the stage 0 record, so that measurement is confounded by the stage 3 content of the head. | **All 4 accepted** ([371](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/371)): D-71 (the comparisons read the matchup of the table, the zero stays in the score); N-05, D-43, K-05, Q-05, 11.4 and `docs/era-research.md` corrected, the bias named as an accepted limitation; the wording of `replay_fixture_test`, `record_fixture.dart` and section 16 corrected, with the re-record policy; the confound recorded in the stage file; the gate run again on the fixed head (pass on all four pairings) and the counter AI measured against itself with the new `^arsenal` suffix: **a negative result, D-72** (recorded, not hidden, not fixed here). New ids D-71 and D-72. |
| 2026-12-21 | Opus agent (independent read-only review of the **merged stage 4**, pull requests 351 to 367) | Stage 4 against section 16, `stages/stage-04.md`, D-21, D-26, D-48, D-49, 6.2.5 and 6.5 | Four findings. **Major:** the attribution of `cryptography` did nothing unless deep diplomacy was on (off by default): the victim's view of who hacked it (`CyberView.hackedBy`) and the AI grudge (`AiMemory.hackedBy`) came only from the incident `cyberAttack`, so in a default game a victim with `cryptography` never saw the culprit although the technology text and the round report say so, and a human could hack an AI at peace every 8 rounds with no consequence. **Minor:** the research view of a hacked target and the running hack showed to every player with a data centre and not to the hacker only (6.2.5 rule 3); the Cyber panel read the real state and listed players not yet met and whether they have `networks` under fog of war; `CyberModule` looked at the running research of every player and paid the hack before the defence and the training with no threat check. | All accepted (option (a) of the review for the major finding, not the change of the texts): D-70 amends D-21 (the author is stored in `PlayerResearch.hackedBy`, written only when set, and read by `CyberRules.culpritSeenBy` for a victim with `cryptography` while the hack runs, with or without deep diplomacy; the incident stays deep-diplomacy-only); 6.2.5 rules 2 and 3, 6.4, 6.5, 11.2, ADR-005, 12.3.3 and Appendix A say so; the panel shows the target's research and the running hack to the hacker only and lists, under fog, the rivals it sees (`CyberRules.knownRivals`); the AI reads the stored author, looks at the research of the players it knows only and skips the hack while its posture is `defensive`. Tests: `hack_command_test`, `cyber_rules_test`, `ai_cyber_module_test`, `cyber_panel_test` ([370](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/370)). |

**Confirmations for the owner's next look** (not design questions: each has a recorded default, no stage waits for the answer and the pre-approval of section 16 does not depend on it; a decision this review log cannot take):

1. **The draft-revision rule of section 9.** While this concept is a Draft, a *Proposed* decision may be corrected in place when a review finds it wrong (each correction is logged in section 19); `docs/concept/README.md` (Rules) and the template (section 9) say a decision is never rewritten. The deviation is not yet confirmed by the owner; if it is not, the in-place corrections are turned into superseding rows at that look, and from the acceptance of this concept (2026-12-21) on the template rule applies without exception.
2. **The things that look like switches and are not** (Opus pass 3 agreed on the first two): the `covert` flag of `MoveUnit` (D-23) is per-command intent, `ArsenalSkill` (D-20, D-27) is a difficulty gradient, and the research-victory option `GameSetup.researchVictory` (D-29, C-14) is a game option that the owner asked for, like fog of war. The owner may still strike any of them; striking `ArsenalSkill` removes the difficulty gradient of the new mechanics, striking the flag brings back a static covert capability of the unit type (D-19, superseded), striking the option makes the research victory unconditional in every game.
3. **Three rule changes of the Fable pass that no owner decision asked for** (each has a recorded default, none changes a Decided row, and the owner may strike any of them): (a) the `partisan`, like every infiltrator, never captures a building (6.2.2 rule 13); striking it brings back the library raid of a cheap unit on the turn war is declared (the research wipe of 6.2.10 rule 6); (b) the lock of `LeaveAlliance` is lifted for a player whose ally runs `agi_2`, the AI neither forms an alliance with a player that holds `agi_1` or runs `agi_2` nor stays in one, and it declares war within a turn of leaving (6.2.10 rule 10; D-36 says that an alliance does not share the victory, and this keeps it true while the lock runs); (c) the price of a hack is 5 % of `cyber_warfare` per resource instead of a flat tank (6.2.5 rule 1; the owner's "always a malus" is unchanged).

## 19. History

| Date | Change |
|---|---|
| 2026-12-21 | **Review of the merged stage 1 incorporated** (section 18; 4 accepted, 0 rejected): the strength comparisons read the matchup of the table and not the picker's zero against aircraft (D-71, 6.5, `docs/ai/counter-picker.md`, `ai_matchup_air_test`); the counter AI measured against itself with the suffix `^none|basic|advanced` of `tool/player_spec.dart`, a negative result (D-72, the stage file, `analysis/stage-01-exit.md`, the tournament record); N-05, D-43 (corrected in place), K-05, Q-05 and 11.4 say that the neural score freeze covers the own total only; the wording of the replay fixture and the re-record policy (section 16 step 2, PR 1.6); `golden.json` regenerated for 2 of 32 games; new ids D-71 and D-72. |
| 2026-12-21 | **Review of the merged stage 4 incorporated** (section 18; 4 accepted, 0 rejected): `cryptography` names the culprit in every game (D-70, which amends D-21): `PlayerResearch.hackedBy` is stored with the hack (written only when set) and read by `CyberRules.culpritSeenBy`, the incident stays deep-diplomacy-only (6.2.5 rules 2 and 3, 6.4, 6.5, 11.2, ADR-005, 12.3.3, Appendix A); the research of a hacked target and the running hack show to the hacker only, and with fog of war the Cyber panel and the AI know only the rivals they see (`CyberRules.knownRivals`); the AI skips the hack under threat; new id D-70 ([370](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/370)). |
| 2026-12-21 | **Stage 4 (Cyber warfare) implemented and merged** (section 16, status table): `PlayerResearch.hackedUntil`, the derived drag, `CyberRules.skipsTick` and the tick skip with its carry-through (4.1), the command `Hack`, the data centre, `cryptography`, `cyber_warfare`, `firewalls`, the `cyberAttack` incident and `hack_command_test` (4.2, D-48), `CyberModule` at `advanced` with the research weights, `ArsenalSkill.hacks` and `guardsResearch` and `tool/cyber_window.dart` (4.3, D-49), the Cyber panel with the research of a hacked target, the notices and the data centre's model entry (4.4), and the closing record (`stages/stage-04.md`, `analysis/stage-04-exit.md`, `analysis/cyber-window-stage-4.md`). The measured criterion: **70.0 % of the research ticks over ten rounds, 85.6 % with `cryptography`, every university within one tick, 307 windows of 50 seeded games**. Corrections of the text by the code: the price of a hack is 1 125 wood, 975 stone and 900 iron (6.2.5 rule 1, D-48), the data centre's cost and kind (6.3, D-48), the getter `guardsResearch` and the `CyberModule` of 6.5 as built (D-49), the stage columns of two rows of Appendix A. |
| 2026-12-21 | **Review of the merged stage 3 incorporated** (section 18; 3 accepted, 0 rejected): the trade value of the technologies of era VI reads `EraInfo.tradeFactor`, 75 for era VI (D-47, 6.2.4 rule 1, `era_rules_test`); D-46 corrected in place with the true ratios (the base costs of era VI are a twentieth of the first design, a technology costs about half of one of era V, the AGI estimate fell about 18-fold: 6.2.10, 6.3, K-21, Appendix C, the analysis files, `docs/era-research.md`) and D-43 to D-46 marked Decided (autonomous execution, Opus-reviewed); checklist 15 gets the reachability box (the research victory in a long game by a strong player and not before round 300, proposal) and the trade band; new id D-47; the scratch tools of stage 3 deleted. |
| 2026-12-21 | **Stage 3 (Era VI base, economy and science) implemented and merged** (section 16, status table): the sixth `EraRules` row and the counts, the tests and the UI read from the tables (3.1), the ten technologies of the economy, the science branch and `robotics` with their research weights and tests (3.2), the pace measurement of era VI, the research view tests, `neural_new_techs_test` and the documents (3.3), the late-era determinism set (3.4); new ids D-44 (no free mastery level for era VI), D-45 (the first number of the pace box measured wrong, 80 rounds become 120) and D-46 (the base costs of era VI are about a twentieth of the first design, so a technology costs about half of one of era V and the AGI estimate falls about 18-fold; the text was corrected after the review of 2026-12-21, below); 6.3 rule 3 (`robotics`), the base costs of 6.3 and the estimate of 6.2.10 changed. |
| 2026-12-21 | **Stage 1 (Counter system and land counters) implemented and merged** (section 16, status table): the engagement and reach passes of `counter_matrix` (1.0), the 52 entries of the counter table (1.1), `pikeman`, `machineGunTeam`, `antiTankGun`, `tankDestroyer`, `mobileFlak` with `pike_formations`, `machine_guns`, `anti_tank_weapons` and the unlocks of `anti_air` (1.2), `attackHelicopter` with `rotorcraft` (1.3), `CounterPicker`, `AiView.matchupPower` and `roleCount` and their calls in the training, fleet, air, threat and military modules (1.4), the role and counter lines of the unit panel and the "Counter" line of the preview (1.5), the replay fixture (1.6); the tournament gate passed on all four pairings (`analysis/tournament/`). New ids D-42 (the readings of the cross-checks, the exact costs, the machine gun against pikeman entry 1.2) and D-43 (the score input of the neural features frozen, N-05); 6.3, 6.5 and Appendix C corrected by what the code showed (the fleet and air lists at `none` are exactly today's lists; the fall-back of the air list leaves out the helicopter and the sea hunter; the first line of the replay fixture is 2.4 KB). |
| 2026-12-21 | **Stage 0 (Guardrails) implemented and merged** (section 16, status table): `CombatRole`, the empty `CounterTable` and the four readers (0.1), the neural freeze with golden vectors (0.2), the head-twice script, the `slow` tag, the `eras` line and the baseline file (0.3a), the work counters and the gate ratios (0.3b), the fixed calls (0.3c), the golden choices and the unit mix (0.3d), `--start-era` and `--tech`, the `counter_matrix` skeleton, the Q-09 test and the tournament record (0.3e), `ArsenalSkill` (0.4), the three renames (0.5) and the derived doctrine threshold (0.6). **Corrections found by the code:** `CombatRole` lives in `models/combat/` (11.1), the freeze list and the legacy era rule live in `agents/neural/legacy_techs.dart` (Appendix A), `BuildingType` has 24 values (Appendix C). A fact for the gate: `reachCalls` of a game scenario is exact on an idle machine only (`baseline-2026-12-21.md`). |
| 2026-12-21 | **Fable pass incorporated; the concept is Accepted** (section 18; 17 accepted, 2 partly, 0 rejected): the stage order as a default with relative count pins and one coordination rule (section 16, R-15, 12.7, 6.3, K-22), stage 0 split into 0.3a to 0.3e (section 16, Appendix C), the tournament gate (section 17, criterion 6, K-17, K-28, Q-16), the set table of the determinism procedure (section 16, section 17, Q-21), optional models (criterion 5, R-24, K-13, K-18, 6.4, Appendix A to C), the partisan that never captures (6.2.2 rule 13, 6.3, 6.6, K-27, stages 10 and 14, section 17), the alliance rules around the AGI leader (6.2.10 rule 10, 6.5, 6.6, Appendix A and C, stage 15), the reserve exemption (6.5, stage 15), the carrier-seat cache key (6.2.9, 11.1, 11.4, Appendix A and D, stage 12), the exit checklists and the stage files (section 16), one concealed-set slot per side (11.4, N-02, N-02b), the CI half-timeout rule (criterion 1, N-07), the expected-checks rule and the branch-protection record (autonomous execution, PR 0.3a), the hack price (6.2.5, stage 4, Appendix D), the unarmed unit in the bump (6.2.2 rule 10), the pace report (PR 15.4), the ICBM ring (6.4, stage 8), the AGI cost lookup (6.2.10 rule 2); new ids D-39 to D-41 and K-29; the status of the document is **Accepted**; no count changes (122 technologies, 82 unit types, 17 stages). |
| 2026-12-21 | **Opus pass 6 incorporated** (section 18; 5 accepted): the frozen golden states (6.5, determinism step 2), `--suite full` and the `compare` ratios (N-02), the factor table of PR 1.0, the pointer of 6.2.11 rule 9; no count changes. |
| 2026-12-21 | **Opus pass 5 incorporated** (section 18; 11 accepted, 1 partly, 0 rejected): the unit mix of Very easy and Easy as a tool run with a band, the golden choices as the only frozen record (6.5, stages 0 to 2 and 16, section 16 step 2), the performance gate on a fixed input with per-call ratios (N-02, N-02b, N-09, 11.4, K-08, section 16 criterion 4, stages 2 and 14, section 17, Appendix C), the stride bounds and the `stripTech` twin (6.2.11, stage 14), the rewrite rule and the stride-1 twins of Appendix A, the allow-list of the audit test, the light tank capture, the balance tool built by the items 1.0, 2.0 and 7.0 (6.3, stages 1, 2, 7, 15, 16, Appendix A), the determinism job timeout, the toolchain step and the difference artifact (PR 0.3, PR 3.4, the procedure), the docs-only pull request (autonomous execution); no count changes (122 technologies, 82 unit types, 17 stages). |
| 2026-12-21 | **Opus pass 4 incorporated** (section 18; 25 accepted, 5 partly, 0 rejected): the stride call sites and their guard test (6.2.11, Appendix A, stage 14), the performance gate by work counters (N-02, N-02b, N-07, N-09, 11.4, K-08, K-26, sections 16 and 17), the stage 4 gate in research ticks, candidate lists and `AirModule` by role (6.5, stages 1, 2, 13), the derived AGI reserve and its hook (6.2.10, 6.5, stage 15, Appendix A and C), the derived doctrine threshold (6.2.4 rule 6, stage 0), `playersIn` with fog off (6.2.2 rule 7, 11.4, stage 2), "Autonomous execution", the determinism procedure and the coordination rule (section 16, C-08, K-07, K-22, Q-21, section 9, header), the reach pass and the building-strike table (6.3, stages 1, 7, 8, 12, 14), stage 14 depends on stage 4 (6.3, 12.7, rollback), the head-twice script in PR 0.3, the carrier seats in two passes (6.2.9, R-26, Appendix A and D), the blast rounding (6.2.6), the perception-only reveal (6.8 idea 6), the AGI cost wording (6.2.10 rule 2, R-25), `plannedCostFactorVI` and `features.dart:178-183` in PR 3.1 and PR 0.2, the airship beside the ladder (6.1, 6.3, glossary); no count changes (122 technologies, 82 unit types, 17 stages). |
| 2026-12-21 | **Haiku pass 2 incorporated** (section 18): the research victory in one wording (R-25, glossary, 6.2.10, 6.4, 6.6, 6.7, acceptance 12), the payment cap and one estimate (6.2.10 rule 2, K-21, 11.3, ADR-011, Appendix C), technology status (6.2.4, 6.3, stages 13 and 14 of the plan in section 16, Appendix A), the espionage incident and the covert incident key (6.2.3, 6.8, 12.2, 12.3.1, Appendix A, D), the AI leaving an alliance and its reserve (6.2.10 rule 10, 6.5, stage 15, Appendix C), three new commands and `StealTechnology` (11.1 to 11.3, 12.2, 13, Appendix A), D-38 and the fuel ladder (D-28, R-18, 6.1, 6.8, glossary), the Europe 2020 row and the seeded-start notes (6.10), the laser defence, the SAM launcher, the counter-picker blend and the `ActionError` names (6.2.5, 6.2.6, 6.5, 11.3), D-23 qualified, pronouns, section 15 and 18 wording; no count changes. |
| 2026-12-21 | **Revision "unit upgrade path"** (the owner's decision D-37): `UnitSpec.successor` on 16 rows of eight chains, the command `UpgradeUnit`, the price of half the difference of the list prices, rank and health share kept, hidden training entries, `UnitUpgradeModule` at `advanced` (6.2.12, ADR-014, R-30, A-37, K-28, diagram 12.3.5, 12.7, Appendix A, C, D and E); two chain links of the first list corrected after the unit table (heavy bomber, armoured car) and two numbers of 6.3 changed (`motorizedInfantry` attack 14, `mainBattleTank` about heavyTank x1.2); the plan has **17 stages (0 to 16)**, the counts stay 122 technologies and 82 unit types. |
| 2026-12-20 | **Revision "AGI, units, carrier, helicopter, reference list"** (the owner's decisions of the same day): AGI and the research victory (D-29, ADR-011, R-25, C-14, N-09, K-21, K-22, A-31, A-32, section 6.2.10), the carrier hangar (D-30, R-26, K-23) and the transport runway (D-31), which close Q-25 and Q-27, the light tank and the aircraft ladders (D-28, D-35), the heavy bomber, the missile submarine and the ICBM (D-32, ADR-012, R-27, K-24, A-33; A-28 superseded in part) and the eight units of the second part of the reference list (D-33, R-28, K-25, A-34), the exoskeleton stride of the land units (D-34, ADR-013, R-29, K-26, A-35, A-36, 6.2.11) and the owner's answers to every open question (D-35, D-36, K-27): **no question is open** and the plan has one approval gate only (the owner's pre-approval for autonomous execution, 2026-12-20/21, followed: section 16); D-25, D-26 and D-28 changed; the counts are **82 unit types, 122 technologies**, 19 roles and 6 new building types, the plan had 16 stages (0 to 15, stage 12 split in two, AGI is stage 15; D-37 then added stage 16, so 17 stages 0 to 16), the era sizes are 14, 16, 12, 18, 21 and 41 and the thresholds 9, 10, 8, 11 and 13 (Appendix E). |
| 2026-12-20 | **Revision "complete era VI, scenario ladder"**: era VI is one tree of 37 technologies (D-25), the wild ideas of 6.8 are decided and there is no fallout (D-26), the historic ladder adds 18 unit types and 20 technologies for the scenarios (D-24, D-28, ADR-010, 6.2.8, 6.2.9, 6.10), `ArsenalSkill` moves into stage 0 (D-27), the plan has 14 stages and one approval gate (section 16, 12.7), the counts are 69 unit types, 116 technologies, 19 roles and 6 new building types (Appendix E); sections 1 to 5 and 13 to 17 were rewritten for it; new ids R-17 to R-24, N-08, C-13, K-18 to K-20, Q-23 to Q-27; Q-04 and Q-06 resolved. |
| 2026-12-20 | Opus pass 3 incorporated (section 18): concealed units and the path finder (the bump), the stage dependencies and `ArsenalSkill` in stage 0, the interception factor for buildings and the silo hooks, the legacy neural era (8, 9, 7, 7; at most 5), an incremental concealed set, the building and unit recipes, the recorder checksum of `hackedUntil`, `visibleRivals`, the stealth strike, measurable exit criteria (`--start-era`, three `perf_bench` runs, a replay fixture), the role, line and group test, the intruder cases. |
| 2026-12-20 | Opus pass 2 incorporated (section 18): the covert flag on `MoveUnit` (D-23, ADR-009, A-23; D-19 and D-03 marked Superseded), perception performance (N-02b) and an incremental concealed set, the frozen `_legacyEra` and golden vector at an era threshold, determinism by replay (Q-21), the tower classes as the place of the fire filter, ambush on public state, the five touch points of `exposedRound`, enum recipes for the app (6.9), missile rules and the silo limit (Q-22), stage graph and totals, the measurement protocol, a rule for editing Proposed decisions while the concept is a Draft; the design carries no `Hack.kind`, no `autonomous` field and no source-grep test. |
| 2026-12-20 | Opus pass 1 incorporated with the user's decision D-17 (no flags, no gating, no old-save compatibility): D-17 to D-22, A-19 to A-22, ADR-005 to ADR-008 rewritten, sections 6.2 to 6.9, 11, 12, 13, 14, 15 (Q-16 to Q-20), 16 and 17 revised, appendices A to E rewritten (see section 18). |
| 2026-12-20 | Haiku review incorporated (see section 18): frozen neural features, a counter table and AI difficulty dial (both reworked after pass 1), detector table, covert closed land, template tables for 2.1, 6.7 and 6.8, diagrams aligned, Q-15 added. |
| 2026-12-20 | Document created (first full draft: counter system, stealth, era VI, cyber, strike, AI integration, ten-stage plan). |

## 20. References

- **Code** (all under `packages/game_core/lib/src/` unless noted): `models/units/unit.dart`, `unit_spec.dart`, `unit_factory.dart`,
  `military/spec_unit.dart`; `models/combat/combat_system.dart`, `attack_breakdown.dart`, `capabilities/combat_capability.dart`;
  `models/research/technology.dart`, `player_research.dart`; `models/game/diplomacy.dart`; `rules/era_rules.dart`, `research_rules.dart`,
  `mastery_rules.dart`, `fog_of_war.dart`, `territory_rules.dart`, `territory_expulsion.dart`, `border_crossing.dart`, `path_finder.dart`,
  `movement_rules.dart`, `diplomacy_rules.dart`, `training_rules.dart`, `engineering_rules.dart`; `services/game/turn_service.dart` (read only); `models/game/game_state.dart`, `models/buildings/barracks.dart`, `building.dart`; `commands/game_command.dart`,
  `command_codec.dart`, `command_executor.dart`, `game_event_log.dart`, `game_recorder.dart`; `agents/agent_session.dart`,
  `agents/rule_based/rule_based_agent.dart`, `ai_view.dart`, `training_module.dart`, `fleet_module.dart`, `air_module.dart`,
  `research_module.dart`, `strategy_knobs.dart`, `ai_profile.dart`, `ai_levels.dart`; `agents/neural/features.dart`, `observation.dart`;
  `scenario/presets/era_presets.dart`, `scenario/scenario_start.dart`; `rules/air_rules.dart`, `naval_rules.dart`, `build_rules.dart`,
  `veteran_rules.dart`, `diplomacy_opinion.dart`, `event_rules.dart`, `tech_trade_rules.dart`, `diplomacy_deals.dart`; `scenario/setup_option.dart`, `scenario/setup_policy.dart`, `scenario/scenario.dart`, `scenario/start/setup_options.dart`, `scenario/start/start_options.dart`, `models/game/game_setup.dart`, `services/game/game_state_notifier.dart`, `agents/rule_based/diplomacy_module.dart`, `hunt_module.dart`, `siege_module.dart`, `ai_memory.dart`; `flutter_app/lib/screens/start/game_options_panel.dart`, `flutter_app/lib/ui3d/hud/game_over_3d.dart`; `models/game/game_events.dart`; tools in `packages/game_core/tool/`
  (`tournament.dart`, `ai_duel.dart`, `perf_bench.dart`, `determinism_check.dart`, `determinism_base_vs_head.sh`, `MEASURING.md`);
  `flutter_app/lib/ui3d/render/models.dart`, `flutter_app/tool/model_report.dart`; assets in `flutter_app/assets/models/`; draft
  model sources in `tools/models/`; CI in `.github/workflows/tests.yml`.
- **Code read for the unit upgrade path** (D-37, 6.2.12): `models/buildings/harbour.dart`, `airfield.dart`, `fortress.dart`, `building_abilities.dart`; `rules/rule_helpers.dart`, `rules/city_area.dart`, `rules/upkeep_rules.dart`, `services/score_service.dart`, `models/list_changes.dart`; `commands/command_executor.dart`; `agents/rule_based/upgrade_module.dart` (the existing module for building upgrades, read as the model; the new module is `unit_upgrade_module.dart`), `ai_plan.dart`, `ai_threat.dart`; `services/controlService/game_controller.dart`; `flutter_app/lib/ui3d/hud/action_panel_3d.dart`, `ui3d/widgets/game_3d_screen.dart`, `ui3d/army/army_overview.dart`, `widgets/unified_action_panel.dart`, `services/autopilot/training_runner.dart`; `docs/veterans.md`.
- **Related docs:** [ConceptBorder](../borders/ConceptBorder.md) (6.8, its D-23), [ConceptScenarioEngine](../scenario_engine/ConceptScenarioEngine.md),
  [Europe borders](../europe_borders/ConceptEuropeBorders.md), `docs/era-research.md`, `docs/tech-tree-proposal.md`, `docs/air-plan.md`,
  `docs/military-mastery.md`, `docs/veterans.md`, `docs/tower-fire.md`, `docs/ai/README.md`, `docs/ai/endless-rounds/`, `docs/ai_levels.md`,
  `docs/realistic-map/MODELS.md` (3D models and the placeholder), `packages/game_core/tool/MEASURING.md`.
- **Reviews of this document** (raw reports): `reviews/2026-12-20-haiku.md`, `reviews/2026-12-20-opus-1.md`, `reviews/2026-12-20-opus-2.md`, `reviews/2026-12-20-opus-3.md`, `reviews/2026-12-21-haiku-2.md`, `reviews/2026-12-21-opus-4.md`, `reviews/2026-12-21-opus-5.md`, `reviews/2026-12-21-opus-6.md` and `reviews/2026-12-21-fable.md` (the last five end with the editor's disposition).
- **External** (inspiration, not requirements): the unit-counter systems of historical strategy games (pikes against cavalry, escorts
  against submarines), the stealth and detection layers of modern wargames, public descriptions of missile defence saturation, and the unit list of *Conflict of Nations*, the owner's reference game, which the owner values for its balanced units and counters (D-32, D-33):
  its list was only **mapped** to this game's roster, entry by entry (6.3, 6.10); **nothing is copied** (no names, numbers, art or rules text), and what does not fit this game's rules was left out (section 3).

## 21. Appendix

### A. Code touch map (where and how)

(F = free area, C = coordinate; "append" means a one-line addition. Stage numbers are those of section 16: a row is done by the pull request of the stage it names.
Every `switch` named here is exhaustive without a default branch, so the compiler lists what a pull request has forgotten. Where a table or a list is **not** exhaustive, the row says
so and the test of 11.6 rule 4 catches it.)

**Units: types, tables, trainers**

| File | Change | Stage | Zone |
|---|---|---|---|
| `models/units/unit.dart` | append the `UnitType` values of each stage in merge order (51 new, 31 + 51 = 82 at the end) | 1, 2, 5 to 14 | F (append) |
| `models/units/unit_spec.dart` | new fields with defaults (`role`, `stealth`, `detects`, `expendable`, `splash`, `missileClass`, `hangar`, `runway`, `amphibious`); one row per new unit at the end of `UnitSpecs._byIndex` (armed units with `builtFromSpec: true`); `role` for the existing rows; `specialForces` gets `buildingDamage` 3 and `captures` false, the `partisan` `captures` false; the `carrier` row `hangar: 5`, the `marines` row `amphibious: true` (the 51 new rows are appended in the stage that adds each type); the `transportPlane` row, an **existing** unit, gets `runway: true` in stage 13 together with the runway rule; the fuel of the aircraft ladder (6.3) | 0 onward | F |
| `models/units/unit_factory.dart` | one `case` per new type in the exhaustive `createUnit`: an armed type `throw StateError('built from the unit table')`; the unarmed `awacs`, `reconDrone`, `spy`, `mobileRadar` and `transportHelicopter` join the `CivilianBoat.create` case of `scoutPlane` and `transportPlane` (the class name is misleading, it builds from the table; Appendix C) | each stage with units | F |
| `models/combat/combat_role.dart` (`gas` joins in stage 11), `models/units/stealth.dart`, `models/units/detectors.dart` | new | 0, 2, 11 | F |
| `models/buildings/barracks.dart` | the barracks units of 6.3: a row in `_unitTypeCosts` (`:11`) and the type in `trainableUnits` (`:158`); the fallback at `:133` is not reached by a listed type | 1, 5, 10, 11, 12, 14 | F |
| `models/buildings/harbour.dart` | a row in `_costs` (`:51`; its keys are the trainable list) for `submarine`, `destroyer`, `nuclearSubmarine`, `seaDrone`, `unmannedSubmarine`, `galley`, `carrier`, `missileSubmarine` | 2, 5, 6, 8, 10, 12 | F |
| `models/buildings/airfield.dart` | a row in `_costs` (`:51`) for the air units of 6.3 (`attackHelicopter`, `stealthFighter`, `stealthBomber`, `awacs`, `reconDrone`, `combatDrone`, `droneSwarm`, `airship`, `jetFighter`, `jetBomber`, `heavyBomber`, `strikeFighter`, `aswHelicopter`, `transportHelicopter`) | 1, 5, 6, 11, 13 | F |
| `models/buildings/fortress.dart` (`:54`) | the list of units a fortress trains: add the new barracks units that a fortress should train too (the list is **not** exhaustive; decide per unit and let the test of 11.6 rule 4 name the omissions) | 1, 5, 10 to 14 | F |
| `models/buildings/city_center.dart` | `spy` joins `trainableUnits` and the special case in `getTrainingCost` (the way `mercenary` does); the city-centre list in `flutter_app/lib/widgets/unified_action_panel.dart` (`:576-583`) shows it | 9 | F |
| `models/buildings/missile_silo.dart` (new) | `class MissileSilo extends Building implements UnitTrainer` (`building_abilities.dart:5` is the interface, nothing changes there) with its own cost table of the five missile types (`v2Rocket`, `cruiseMissile`, `ballisticMissile`, `icbm`, `nuclearWarhead`), a trained missile appears on the silo tile | 7, 8 | F |
| `rules/training_rules.dart` | `trainUnit`: the silo limit of missiles (`ActionError.siloLimit`, counted in `state.units` and `state.buildings`) and the wonder requirement of the nuclear warhead (`ActionError.wonderMissing`); `building is! UnitTrainer` already refuses every other building | 7, 8 | F |
| `models/units/capabilities/combat_capability.dart`, `models/units/unit.dart` (`props`, `toJson`), `unit_factory.dart` (`fromJson`), `commands/game_recorder.dart` (`_unitKeys`, hash order) | `exposedRound` in all five places (11.2); an unarmed unit has no `CombatCapability`, so it cannot be exposed (6.2.2 rule 6) | 2 | F |
| `rules/veteran_rules.dart` (`groupOf :223-231`), `rules/mastery_rules.dart` (`lineOf :202-212`) | a row for every armed, non-expendable new unit (both end in `_ => null`: **not** exhaustive, the role/line/group test of 6.3 catches a missing row) | 1 onward | F |
| `agents/rule_based/ai_memory.dart` | the memory of the new modules: `stealthSeen` (stage 2, 6.5), the hack window, strike targets and the silo site (the way `homeProject` and `buildSites` remember what an architect builds) | 2, 4, 7, 8 | F |

**Counters, roles, combat**

| File | Change | Stage | Zone |
|---|---|---|---|
| `models/combat/counter_table.dart` | new (19 roles) | 0 | F |
| `models/combat/combat_system.dart`, `attack_breakdown.dart` | `matchup` instead of `strongAgainst[domain]` (one line each); targets from the perception, the stealth strike, splash, expendable (a missile cannot be a target: `canHit`); `attackDamage` reads the `missileClass` of a ship's strike (the missile submarine) | 0, 2, 7, 8 | F |
| `agents/rule_based/tactics.dart` (~226), `air_module.dart` (~229) | the other two readers of the counter factor call `matchup` | 0 | F |
| `rules/combat_rules.dart` | `damageToBuilding(state, unit)` (`:413`; callers `_ramBuilding :393`, `_planDefensive :426`, `ai_view.dart:1303`, tests) gets an optional target building and takes the interception factor from `StrikeRules`; `_ramBuilding`, `_attackDefensive (:472)` and `captureBuilding (:548)` call `StrikeRules.withoutMissilesAt`; `blockingUnitAt (:189)` stays in step with the path finder's blocker predicate (it is documentation of `blocked`); splash and the gas incident in `attack` | 2, 7, 11 | F |
| `rules/city_fall.dart` (`take :80`), `models/buildings/defensive_tower.dart` (`_fireAtBuilding :243`), `rules/build_rules.dart` (`demolish`, ~`:615`) | each calls `StrikeRules.withoutMissilesAt` when the building is a silo (the other places that remove or hand over a building: 6.2.6) | 7 | F |
| `rules/strike_rules.dart` | new: `consumeIfExpendable`, `interceptionFactor`, `withoutMissilesAt`, `blast` | 7, 8 | F |
| `rules/air_rules.dart` | `fuelSlack :36` and `inFuelRange :49` also take the owner's carriers as an anchor within their seats: `AirRules.carrierSeats(state, ownerId)` (the aircraft with no own land airfield in range, in two passes: those with a single carrier in range first, then the others, each in unit-id order at the nearest carrier in range with a free seat; seats = `UnitSpec.hangar` + `MasteryRules.hangarBonus`; a last-value record keyed by the unit list, the building list and the owner's navy level; computed only for an owner with a carrier; Appendix D); the slack at a carrier is the fuel minus the Manhattan distance (no `fuelBonus`); a small helper `AirRules.nearestBase(state, unit)` (airfield or carrier with seat and distance) for the UI; `TerritoryExpulsion._where` (`territory_expulsion.dart:119`) and `AirRules.endOfRound` need no change; the AI's `air_module.dart` ignores carriers and seats (6.5) | 12 | F |
| `flutter_app/lib/widgets/unified_action_panel.dart` (`:200-212`), `flutter_app/lib/services/auto_harvest/auto_explore_service.dart` (`:334`) | the fuel line uses `nearestBase` and shows "Airbase" with the kind and the seat ("carrier, seat 2/5") in place of "No airfield"; the carrier's card shows "Hangar 3/5"; the load and unload buttons of a plane away from an airfield are disabled with the text of `ActionError.noRunway` ("Needs an airfield") and the plane's card shows "Runway needed"; the explore service calls `AirRules.fuelSlack(state, unit, p)` instead of its own loop over `fuelBonus` (its `:260` call of `inFuelRange` needs nothing) | 12, 13 | F |

**Technologies and research**

| File | Change | Stage | Zone |
|---|---|---|---|
| `models/research/technology.dart` | new fields with defaults (`detectionBonus`, `hackResistance`, `enablesHack`, `chapterCostShare`, `tradable`); the 22 new technologies of eras I to V **appended at the end** of `TechTree.standard`, with each requirement checked against the real ids; existing technologies that gain an unlock or an effect (`siege_crews` and `heavy_ordnance` unlock `catapult` and `howitzer`, `armoured_warfare` the light tank, the mechanized infantry and the self-propelled gun, `anti_air` the mobile flak, `radar` the mobile radar and its detection bonus); technologies of this plan with a second unlock, counted once in the stage that introduces them (`rotorcraft` the two helicopters of stage 13, `anti_tank_weapons` the tank destroyer, `jet_engines` three aircraft, `integrated_air_defence` the SAM launcher) | 1, 2, 4, 5, 7, 9 to 15 | F |
| `models/research/techs_digital_age.dart` | new file with the 41 technologies of era VI, grown stage by stage (10, +3, +6, +4, +3, +3, +10, +2 in stages 3, 4, 5, 6, 7, 8, 14, 15; the last two are `agi_1` and `agi_2` with `chapterCostShare` 1 and 2 and `tradable: false`); one append line in `TechTree.standard` | 3 onward | F |
| `models/research/player_research.dart` | `hackedUntil` in `props`, `copyWith`, `isEmpty`; `toJson` writes it **only when above 0** (like `giftEra` and `giftsPending`, `:90-99`); `hackedBy` (the author, D-70) the same way, written only when not empty | 4 | F |
| `rules/era_rules.dart` | the sixth row; literals removed, thresholds derived; the key technology of the previous era in `keyTechs`; `visibleRivals :204-223` skips concealed units (F8); the share rule of `costOf` and `_scaled` for `chapterCostShare` (a second pass over the era after the ordinary technologies are scaled; Appendix D); `skyAndSeaTechs` derived from the sizes of eras I to III (stage 0, 6.2.4 rule 6; read by `agents/rule_based/doctrine.dart:75`) | 0, 3, 15 | F |
| `rules/research_rules.dart` | tick skip by drag; `hackedUntil` (and `hackedBy`, D-70) carried through the rebuild at lines 502-505; `victoryTech`, `victors` and `raceOf` (the library rule of `advance` at `:493-505` stays as it is) | 4, 15 | F |
| `rules/tech_trade_rules.dart` (`problem :76`, `check :122`) | one more `TechTradeRule` value `notTradable` and one test in `problem`: a technology with `tradable == false` is refused; `DealRules` (`diplomacy_deals.dart:124` and `:193`), the AI's `diplomacy_module.dart` (`:243`, `:549`) and the theft of stage 9 all ask `problem`, so they need no change | 15 | F |
| `agents/neural/features.dart`, `observation.dart` | freeze: a constant list of the 59 legacy technology ids and a frozen `_legacyEra` (no size change); both live in the new `agents/neural/legacy_techs.dart` (`LegacyTechs.byEra`, `LegacyTechs.eraOf`), which the two files read | 0 | F |

**Buildings**

| File | Change | Stage | Zone |
|---|---|---|---|
| `models/buildings/building.dart` | append `BuildingType` values (`dataCentre`, `laserDefence`, `missileSilo`, `missileDefence`, `manhattanProject`, `spaceCentre`); `baseBuildingCosts`, `buildingRequiresTech` (the unlocking technology of 6.3), `landmarkTypes` and `CityBuilding.cityLifeTypes` for the two wonders, `maxBuildingLevels` where a cap is wanted; one `case` in `Building.create` (`:444`) | 4, 6, 7, 8, 14 | F (append) |
| `models/buildings/*.dart` | a class per new building that has behaviour of its own (`MissileSilo` above; the others as 6.3 decides: a building without behaviour of its own is a `CityBuilding`, like `lighthouse`) | 4, 6, 7, 8, 14 | F |
| `models/game/game_state.dart` | one `case` per new building in `createBuilding (:1146)` and in `_buildFromJson (:1452)` (Q-17); nothing else (there is no fallout, D-26) | 4, 6, 7, 8, 14 | **C** (announce) |
| `rules/territory_source.dart` (`claimFor :76`), `models/buildings/building_spec.dart` (`BuildingSpecs.of :19`, read with `!`) | a case or a row per new building (the first is exhaustive; the map crashes at the first read, so the test of 11.6 rule 4 builds one of each type) | 4, 6, 7, 8, 14 | F |
| `rules/build_rules.dart` | an entry in `_buildSpecs` (`:58`; the `CityBuilding` types are added by the loop over `cityLifeTypes`); `zoneError (:219)`: the landmark rule (`:243-249`), the silo limit `siloPerCity` (refused with the existing `ActionError.cityLimit`) | 4, 6, 7, 8, 14 | F |
| `rules/city_area.dart` | `cityOnly` and `outsideOnly` (`:68`, `:84`): the zone of each new building; `landmarkSlotsFor` is read for the two wonders (Q-17 and section 15) | 4, 6, 7, 8, 14 | F |
| `models/units/civilian/architect.dart` (`:50`) | the new buildings in the `buildableTypes` list and, where it is not 2, in `actionCosts` (`getBuildActionCost` defaults to 2) | 4, 6, 7, 8, 14 | F |
| `rules/action_result.dart` | `ActionError`: `hackUnavailable`, `hackCooldown`, `notOnline`, `hackTargetInvalid`, `siloLimit`, `wonderMissing`, `noRunway`; `cityLimit`, `alreadyBuilt`, `occupied`, `nothingToAttack` are reused | 4, 7, 8, 13 | F |
| `flutter_app/lib/ui3d/hud/building_info.dart` (`:18`), `ui3d/hud/foreign_card_3d.dart` (`:161`), `ui3d/render/models.dart` (`:220-445`), `ui3d/hud/diplomacy_details.dart` (`:175-186`) | one `case` per new `BuildingType` (the first three) and per new `IncidentKind` (the last): exhaustive switches, in the pull request that adds the value | 2, 4, 6 to 9, 11, 14 | F |
| `flutter_app/assets/models/*.glb`, `manifest.json` | optional new models; appended entries (an entry may reuse an existing `.glb`; none is required, section 16 criterion 5) | any stage, optional | **C** (append) |

**Stealth, covert use, borders, the path finder**

| File | Change | Stage | Zone |
|---|---|---|---|
| `rules/stealth_rules.dart`, `covert_rules.dart` | new: `concealedFrom`, `isConcealed` and the outward scan (11.4 (2)); `CovertRules.settle` (decides, calls `TerritoryExpulsion.expel`, returns state, incidents and unit ids) and `checkPath` | 2 | F |
| `rules/fog_of_war.dart` | the concealment filter in `Perception._of` and `PerceptionTracker` (fog on and off) | 2 | F |
| `flutter_app/lib/screens/game_screen.dart` (`_known`) | read the filtered perception (one line) | 2 | **C** (one line, announce) |
| `flutter_app/lib/ui3d/hud/stats_3d.dart` (`_standing`, line 613) | the unit counts of other players come from the filtered state; PR 2.2 greps `ui3d` and `screens` for other reads of foreign units on the real state (`foreign_card_3d.dart:194`, `diplomacy_3d.dart:255`) | 2 | F |
| `rules/territory_rules.dart` | `closedLand(state, player, {bool covert = false})` (`:22`, returns `ClosedLand`): with `covert` true only the tiles that hold a building of a land owner are closed (never decided by detection); the value is the same small `ClosedLand` with a flag, answering from the grid of building tiles that `Territory` already keeps (one accessor), so it needs no cache of its own; the default is today's function | 2 | F |
| `commands/game_command.dart`, `command_codec.dart`, `command_executor.dart` | the optional field `covert` of `MoveUnit` (default false, written only when true, passed to `MovementRules.moveUnit`) | 2 | F |
| `rules/path_finder.dart` (`blocked :53`, `reachable :58-66`, `_failedTargets :206`, route kind `:243-250`, `_sameWorld :907`, `_Context.of :919-933`, blocker test `:996-999`, reach key `:64-65` and `_ReachKey :1299`) | the optional `covert` parameter of `path` and `reachable`; the blocker predicate leaves out units concealed from the mover's side and the target tile answers free (F1, ADR-009); one bit in the route and the reach key; `_sameWorld` also compares the research maps and `turn`, and a context with a non-empty concealed set does not take over the blocker set of the previous one (`_sameBlockers :1079`); `_failedTargets` needs no covert bit (enclosures live in the context) | 2 | F (announce) |
| `rules/movement_rules.dart`, `border_crossing.dart`, `territory_expulsion.dart` | the bump (the mover stops on the last free tile); the border check and the prompt take the covert flag and ask `closedLand(..., covert)`; `TerritoryExpulsion.expel` as the one function that moves stranded units; `settle(state, {passageEnded})` skips a stealth unit unless its passage ran out this round; `NavalRules.seaIsClosed`, `spawnTile` and `terrain_events.dart` stay as they are | 2 | F (announce) |
| the UI's move handler where the border prompt is shown (`flutter_app/lib/screens/` or `ui3d/`; the file is found in PR 2.5) | the "Go covert" choice sends `MoveUnit(covert: true)`; the other callers (`auto_harvest`, `march_service`, `wall_plan`, `troop.dart`, `game_screen_army.dart`) stay as they are | 2 | F |
| `models/buildings/defensive_tower.dart`, `flak_tower.dart` | tower, fortress and flak fire skip concealed units (`services/game/turn_service.dart` is not touched) | 2 | F |
| `rules/diplomacy_rules.dart` | one call `CovertRules.settle` inside `endOfRound` (between lines 347 and 348), its incidents and unit ids handed on; a helper next to `recordCityTaken (:148)` that books the cyber, the gas and the nuclear incident (`recordCyberAttack`, stage 4); the alliance checks (lines 181, 287) stay untouched; **stage 15: one added condition in `leaveAlliance` (`:324`) that skips the `allianceLocked` test while an ally of the leaver runs `agi_2` (6.2.10 rule 10)** | 2, 4, 8, 11, 15 | F (small, announce) |
| `models/game/diplomacy.dart` | `IncidentKind` (`:104`): `covertIntrusion`, `cyberAttack`, `nuclearStrike`, the gas incident (`chemicalAttack`, 6.2.8 rule 4), the espionage incident (`espionage`, weight -6 (proposal), 6.2.3 rule 5); each with a weight | 2, 4, 8, 9, 11 | F |
| `models.dart`, other export files | export lines for new files | each stage | **C** (append) |

**Cyber, AI, UI**

| File | Change | Stage | Zone |
|---|---|---|---|
| `rules/cyber_rules.dart`, `commands/game_command.dart`, `command_codec.dart`, `command_executor.dart`, `game_event_log.dart` | `Hack(playerId, target)` (the recorder goes through the codec; the event log gets an explicit case); `CyberRules.hack(state, playerId, target)` and `CyberRules.priceOf` | 4 | F |
| `commands/game_command.dart`, `command_codec.dart`, `command_executor.dart`, `game_event_log.dart`, `rules/fog_of_war.dart` (`_actorPosition`) | `StealTechnology(playerId, spyId, techId)` (stage 9, 6.8 idea 2: one codec case, one executor arm that applies `TechTradeRules.apply` after the checks, the spy among the actors of the embarked guard, one event-log case, one arm of `_actorPosition`); `LeaveAlliance` exists and is not touched | 9 | F |

| `rules/event_rules.dart`, `models/game/game_events.dart` (`EventKind :27`) | the rogue-AI event (the event kind and its rows; which table it joins is Appendix C) | 14 | F (events) |
| `agents/rule_based/counter_picker.dart`, `covert_module.dart`, `cyber_module.dart`, `strike_module.dart` | new | 1, 2, 4, 7, 8 | F |
| `agents/rule_based/ai_view.dart` | `matchupPower` (logic in new files) and, in stage 15, `researchRace` (a getter over `ResearchRules.raceOf`); no concealment filter | 1, 15 | F |
| `agents/rule_based/training_module.dart`, `fleet_module.dart`, `air_module.dart`, `research_module.dart`, `rule_based_agent.dart` | call `CounterPicker`; wishes; pipeline entries; `research_module.dart` `_landmarks` lists four landmarks and prices all like the granary (the two wonders need their own entries: `manhattanProject` in stage 8 and `spaceCentre` in stage 14, section 16); in stage 15 `AiPlan.canSpend` also keeps the derived AGI reserve (`AiPlan.agiReserve`, 6.5) and every module that pays calls it (`training`, `air`, `fleet`, `hunt`, `expansion`, `economy`, `defence`, `fortify`, `siege`, `event_response`, `upgrade`, `research`, `trade`, the diplomacy payments and, from stage 16, `unit_upgrade_module`), and `DiplomacyModule`, `HuntModule` and `SiegeModule` read `AiView.researchRace` (basic and advanced) | 1 to 15 | F |
| `agents/rule_based/ai_profile.dart`, `ai_levels.dart` | `ArsenalSkill` enum with its getters (D-27), field `AiProfile.arsenal`, one line each in `copyWith` and `sameDials`, a value per level | 0 | F (stable API: a field with a default) |
| `flutter_app/lib/ui3d/hud/**` (unit panel, preview, tech tree, cyber panel), `foreign_card_3d.dart`, notifications | new widgets and small edits | 1 to 16 | F |
| `packages/game_core/tool/counter_matrix.dart` | new tool: the skeleton in stage 0, the engagement and reach passes in stage 1 (PR 1.0), the stealth strike in stage 2 (PR 2.0), the building-strike table in stage 7 (PR 7.0), the `--prices` mode in stage 16 | 0, 1, 2, 7, 16 | F |
| `test/era_rules_test.dart` and other pinned counts | change the pins (and `scenario/presets/era_presets.dart`, the other session's file, is announced and not edited; ConceptScenarioEngine D-81 needs no change because the roster stays scenario-neutral, D-24) | 1, 3 and each stage | **C** (announce) |

**Carriers, transports and marines (stages 12 and 13, D-30, D-31, D-33)**

| File | Change | Stage | Zone |
|---|---|---|---|
| `rules/mastery_rules.dart` (`effectText :384`) | `hangarBonus(PlayerResearch research)` = `research.levelOf(MasteryLine.navy) ~/ 2`; the navy line's `effectText` gains the sentence "+1 hangar seat per carrier" on every even level; `mastery_test.dart:680-685` pins the texts of four other lines and is extended (K-23) | 12 | F |
| `rules/naval_rules.dart` (`embark :118`, `disembark :146`) | `disembark` leaves an `amphibious` unit `actionsLeft - 1` (at least 0) instead of 0 (the marines); `embark` and `disembark` answer `ActionError.noRunway` for a transport with `UnitSpec.runway` and no own airfield on its tile (a passenger with `dropRange` above 1 is exempt on unloading); `capacity`, `boatFull` and the travel with the carrier (`movement_rules.dart:88`) stay | 12, 13 | F |
| `models/units/unit_spec.dart`, `unit_factory.dart` | the helicopter has `capacity: 2` and `fuel: 6`, the aircraft ladder values (6.3) | 12, 13 | F |

**Exoskeleton stride (stage 14, D-34, ADR-013)**

(The list below is the result of a grep of 2026-12-21 for `actionsLeft`, `maxActions`, `PathFinder.reachable`, `PathFinder.path` and `MapScan` in `packages/game_core/lib/src/agents` and `rules` and in `flutter_app/lib/services`, `ui3d` and `screens`; line numbers are those of that day; PR 14.6 redoes the grep, Appendix C. It replaces the shorter list of the first draft, which missed the route cuts.)

**Rewrite rule (review pass 5, finding 5).** A row changes **only the action count**: `actionsLeft` or `maxActions` becomes `reachBudget(state, unit, reserve)` (steps), `walkCost` (actions) or `x stride`, and **every other term of the line stays**: an offset on the route (`route.length - 1`), a `+ 1`, a factor (`2 *`, `3 *`, `* 6`), the reserve, the cost in `route.length + cost`, `+ attackRange`, `+ extraSteps`, an index `- 1`. At stride 1 a rewritten line gives the same result as the line it replaces, byte for byte; `exoskeleton_stride_test` checks it with a stride-1 twin for every row (6.2.11 rule 9). The rows below name the terms that a literal rewrite would drop.

| File | Change | Stage | Zone |
|---|---|---|---|
| `models/research/technology.dart` | `landStride` (int, default 1); `exoskeletons` has `landStride: 2` next to its `healFraction`; its description reads "Units heal faster and land units walk twice as far"; `tech_effects_test` knows the new field | 14 | F |
| `rules/research_rules.dart` | `landStride(PlayerResearch r)`: the greatest `landStride` of the completed technologies (1 without), cached per set of completed technologies like `ResearchRules._bonusesOf` (`research_rules.dart:56`); the field `Technology.landStride` | 14 | F |
| `rules/movement_rules.dart` (`:38` the Manhattan check, `:51` the reach query, `:83` the cost deducted, `:144`) | `strideOf(state, unit)`, `reachBudget(state, unit)` and the conversion `ceil(steps / stride)`; `moveUnit` charges the converted cost; the Manhattan check compares with `reachBudget` | 14 | F |
| `rules/path_finder.dart` (`reachable :56`, `path :239`, the context slots, the route key and `_ReachKey`) | the budget is `actionsLeft x stride` steps and the returned cost `ceil(steps / stride)`; the effective stride (1 or 2) is a field of `_ReachKey`, the route memo needs none | 14 | F (announce) |
| `rules/border_crossing.dart` (`:46`, `:56`) | the reach queries of the border prompt use the same budget and cost | 14 | F |
| `agents/rule_based/map_scan.dart` (`:30` `_safeStep`, `:153-159` `stepToward`, `:203-205` the step to a target) | `budget = unit.actionsLeft - reserve` and `route[min(budget, route.length) - 1]`: actions used as tiles; **becomes:** `legEnd(state, unit, route, reserve: reserve)` (`:203-205` have no reserve: `reserve: 0`; the reserve and the index `- 1` stay inside `legEnd`); `_safeStep` gets the steps from `reachBudget`; `:214` (`tileToAttackFrom`) hands actions to `PathFinder.reachable` and stays | 14 | F |
| `agents/rule_based/military_module.dart` (`:112-113`, `:157`, `:165-166`, `:180`, `:221`, `:227`) | `:113` the first leg `path[min(path.length, actionsLeft) - 1]`; `:165` and `:227` `path.length > u.actionsLeft`; `:166` `path.length <= 2 * u.actionsLeft`; `:157` `manhattanDistance(home) <= 2 * u.actionsLeft`; `:221` `<= u.actionsLeft`; `:180` `onWayPath![onWay.actionsLeft - 1]`; **becomes:** `legEnd` at `:113`; `reachBudget(state, u)` in place of `u.actionsLeft` at `:165`, `:221` and `:227`, **with the factor kept** at `:157` and `:166` (`2 * reachBudget(state, u)`); `onWayPath![reachBudget(state, onWay) - 1]` at `:180` (the index stays one below the count) | 14 | F |
| `agents/rule_based/hunt_module.dart` (`:487`, `:563`, `:761`, `:875`; `:998` is a boat, converted for uniformity) | `:487`, `:563` and `:875` `steps = min(actionsLeft, route.length)` for the walker, the builder and the settler; **`:761` is `min(builder.actionsLeft, route.length - 1)`**: the builder stops on the tile before the site (building from beside it is allowed); `:998` `route[min(boat.actionsLeft, route.length) - 1]`; **becomes:** `min(reachBudget(state, unit), route.length)` at `:487`, `:563` and `:875`; **`min(reachBudget(state, builder), route.length - 1)` at `:761`, the `- 1` stays** (a literal `min(route.length, reachBudget)` would walk the builder onto the site, and a player without the technology would play differently); `:998` the same form with the boat's `reachBudget` (stride 1) | 14 | F |
| `agents/rule_based/event_response.dart` (`:329`, `:383`, `:419`, `:435`) | `:329`, `:383` and `:419` `route.length < actionsLeft ? route.length : actionsLeft` for the architect, the seeker and the fighter; `:435` `moves = u.maxActions` in `_home` (the rounds to a city, used in `d > reach * moves + 1` and `d - moves`); **becomes:** `min(route.length, reachBudget(state, u))` at the first three (the step count of `legEnd`); `:435` `moves = u.maxActions x MovementRules.strideOf(state, u)`, the `+ 1` and the `- moves` terms unchanged | 14 | F |
| `agents/rule_based/build_helper.dart` (`:23`, `:26`), `ruin_module.dart:71`, `research_module.dart:421`, `fortify_module.dart:303`, `passage_exit.dart:62`, `erratic_agent.dart:66` | `build_helper.dart:23` `route.length + cost <= unit.actionsLeft`; a leg cut at `min(route.length, actionsLeft)` tiles at `build_helper.dart:26`, `ruin_module.dart:71`, `fortify_module.dart:303`, `passage_exit.dart:62` and `erratic_agent.dart:66`; **`research_module.dart:421` is `route.length - 1 < builder.actionsLeft ? route.length - 1 : builder.actionsLeft`** (the builder stops on the tile before the site); **becomes:** `:23` `walkCost(state, unit, route.length) + cost <= unit.actionsLeft` (the cost stays in actions); `legEnd` at the five cuts; **`research_module.dart:421` `min(route.length - 1, reachBudget(state, builder))`, the `- 1` stays**; `passage_exit.dart:47` (`actionsLeft * 6`, a budget in actions) stays | 14 | F |
| `agents/rule_based/economy_module.dart:171`, `tactics.dart:435` | `dist <= unit.actionsLeft - 1`; `limit + a` with `a = unit.actionsLeft` (the tiles one more move covers); **becomes:** `dist <= reachBudget(state, unit, reserve: 1)` (the one reserved action stays); `a = reachBudget(state, unit)` | 14 | F |
| `agents/rule_based/tactics.dart` (`reachOf :105`, `:183`, `:348`), `military_module.dart` (`:815`, `:826`, `:883`, `:957`) | the enemy-reach formula and its copies: `reachOf` `u.maxActions - 1 + attackRange` (`:105`); `d <= r + e.maxActions` (`:183`); `ms[i] = e.maxActions` (`:348`); `<= 3 * u.maxActions` (`military_module.dart:815`); `unit.actionsLeft - 1 + attackRange` (`:826`, `:883`, `:957`); **becomes:** `(maxActions - 1) x stride + attackRange` at `:105` (an own unit with its own stride, a rival with the assumed one: a rival in era VI 2, its era only through `EraRules.visibleRivals`), `r + e.maxActions x stride` (`:183`), `e.maxActions x stride` (`:348`), `3 * (u.maxActions x stride)` (`:815`) and `reachBudget(state, unit, reserve: 1) + attackRange` (`:826`, `:883`, `:957`): the `- 1`, the `+ attackRange`, the `r +` and the factor 3 stay | 14 | F |
| **No change, on the allow-list of the test:** `hazard_module.dart:21`, `:30`; `fleet_module.dart:119`, `:283`; `siege_module.dart:190-193`; `tactics.dart:577`, `:618`, `:640`; `military_module.dart:680`, `:1136`; `air_module.dart:191`, `:286-289`, `:316`, `:475`; `explore_module.dart:83-92`, `:108`, `:194`, `:198`; `border_crossing.dart:46`, `:56`; `movement_rules.dart:51`, `:144` | they hand actions to `PathFinder.reachable` and read the costs as actions (the path finder applies the stride), or concern aircraft and boats (stride 1), or are `> 0` checks and sort keys | 14 | F |
| `flutter_app/lib/services/auto_harvest/auto_harvest_service.dart` (`:235`, `:322`, `:380-385`, `:413`), `auto_travel_service.dart` (`:187-205`, `:377`), `march_service.dart:68`, `worker_autopilot.dart:131` | `:235` `limit = start.actionsLeft + extraSteps` (the step limit of a plan), `:385` `manhattanDistance(p) > unit.actionsLeft` (`:380` hands actions to `reachable` and stays), `estimateFor` (`first = unit.actionsLeft`, `per = unit.maxActions`) and `turnEnds` (`ends.add(walked - 1)`), the enemy-reach formulas (`:413` `e.maxActions + range`; `auto_travel_service.dart:377` and `march_service.dart:68` `maxActions - 1 + attackRange`, the same as `tactics.reachOf`); **becomes:** `reachBudget` / `walkCost` in place of the action count (`:235` keeps `+ extraSteps`, `turnEnds` keeps `walked - 1`, `estimateFor` counts rounds with `per = maxActions x stride`); the enemy formulas take the stride like `tactics.reachOf` (`e.maxActions x stride + range`, `(maxActions - 1) x stride + attackRange`); `:322` and `worker_autopilot.dart:131` pass a distance and ask the step variant (`PathFinder.reachableSteps`) | 14 | F |
| `flutter_app/lib/ui3d/plan/wall_plan.dart` (`:417`, `:486`), `ui3d/army/army_overview.dart:351`, `screens/game_screen_army.dart` (`:208-211`, `:723`) | route cuts and the rounds estimate at `actionsLeft` and `maxActions`: `wall_plan.dart:417` and `:486` `route.length <= unit.actionsLeft ? route.length : unit.actionsLeft` (`:486` inside `route[... - 1]`); `army_overview.dart:351` `route.length <= guard.actionsLeft ? 0 : ((route.length - guard.actionsLeft) / guard.maxActions).ceil()`; `game_screen_army.dart:208-211` `route.length > unit.actionsLeft` and `route[unit.actionsLeft - 1]`; `:723` the pace line "N tiles a turn" (`pacer.maxActions`); **becomes:** `legEnd` at the two wall-plan lines; `((route.length - reachBudget) / (maxActions x stride)).ceil()` at `army_overview.dart:351` (the subtraction and the `ceil` stay); `route.length > reachBudget(state, unit)` and `route[reachBudget(state, unit) - 1]` at `game_screen_army.dart:208-211` (the index stays one below the count); the pace line shows `maxActions x stride` | 14 | F |
| `flutter_app/lib/ui3d/hud/action_panel_3d.dart:996`, `ui3d/render/models.dart:796`, `widgets/unified_action_panel.dart:122`, `widgets/unit_widget.dart` (`:92`, `:233`), `ui3d/hud/foreign_card_3d.dart:120`, `fire_stats.dart` (`:85`, `:98`) | display of the work pool ("actions 3/3", "N moves"); **becomes:** unchanged (allow-list); the unit card of an own unit adds "Walks 6" (rule 6) | 14 | F |
| `packages/game_core/test/reach_budget_audit_test.dart` and `flutter_app/test/reach_budget_audit_test.dart` with `reach_budget_allow.txt` | new, the guard of 6.2.11 rule 3: a source line with `actionsLeft` or `maxActions` that is neither of an allowed shape nor an exact line of the allow-list (each entry with a reason) fails the test; **the allow-list is built from the grep of PR 14.6**: it holds the "no change" row above, the pool deductions and every other line of the grep that is not a route cut, a distance, a reach or a pace, each with a one-line reason (display, state diff, work-pool test, harvest amount, tuple of a render key, a pick between two units, a full-pool test); a new route cut needs `reachBudget` or a new line there | 14 | F |

**The research victory and its option (stage 15, D-29)**

| File | Change | Stage | Zone |
|---|---|---|---|
| `models/game/game_state.dart` (`isGameOver :959`, `_gameOver :989`, `winnerIds :1025`, `_lastGameOver :984`) | the field `researchVictory` (default true) in `props`, `copyWith`, `toJson` (written only when false) and `_buildFromJson`; one more test at the end of `_gameOver`; `winnerIds` returns the victors only for a research ending; the derived `victoryKind`; the last-value record gains the option and the identity of `research` | 15 | **C** (announce, K-22) |
| `models/game/game_setup.dart` (`fogOfWar :92`, `:166`, `:179`) | `researchVictory` (default true) in the constructor, `copyWith`, `props`, `toJson` (only when false) and `fromJson` | 15 | **C** |
| `scenario/setup_option.dart` | the enum value `researchVictory` and its copy function (`to.copyWith(researchVictory: from.researchVictory)`) | 15 | **C** |
| `scenario/start/setup_options.dart`, `scenario/start/start_options.dart` | `SetupOptions.researchVictory(state, on)` and its line in `applyTo`; `StartOptions.researchVictory` (default true) and its line in `StartOptions.of` | 15 | **C** |
| `scenario/scenario.dart` (`hiddenOptions :107`) | every scenario hides the option and its resolved start takes it on (Appendix C: a hidden option keeps the value of the set-up) | 15 | **C** |
| `services/game/game_state_notifier.dart` (`setFogOfWar :121`) | `setResearchVictory(bool)` through `SetupOptions` | 15 | **C** |
| `flutter_app/lib/screens/start/game_options_panel.dart` (the fog-of-war row at `:68`) | one switch row "Research victory", shown only where the option is offered | 15 | **C** |
| `flutter_app/lib/ui3d/hud/game_over_3d.dart`, the research view, the HUD | the title from `victoryKind` (an exhaustive switch over `VictoryKind` after a null check: `victoryKind` is null while the game goes on); the AGI cards as a capstone ("1 x chapter", "2 x chapter"); the "Research race" badge and the countdown banner | 15 | F |
| `rules/event_rules.dart` (`pickFind :1165`) | skip a technology with `tradable == false`: a find site picks any technology of the player's era without checking `requires` and would hand out `agi_2` | 15 | F (events) |
| `tool/tournament.dart` (`--alltech`), `tool/ai_sim.dart` and `tool/fort_sim.dart` (`alltech`) | skip `ResearchRules.victoryTech` when they grant the whole tree, or every such game ends at once | 15 | F |

**The unit upgrade path (stage 16, D-37, ADR-014)**

| File | Change | Stage | Zone |
|---|---|---|---|
| `models/units/unit_spec.dart` | `successor` (`UnitType?`, default null) in the const constructor; the 16 rows of 6.2.12 set it; the `motorizedInfantry` row gets attack 14 | 16 | F |
| `models/buildings/barracks.dart` (`:11`, `:129`, `:133`) | `_unitTypeCosts` becomes a `static const` map (only `getTrainingCost` reads it); `static listCost(type)` (null for a type the table does not list); `getTrainingCost` calls it and applies the level discount | 16 | F |
| `models/buildings/harbour.dart` (`:51`), `airfield.dart` (`:51`) | `static listCost(type)` = `_costs[type]`; `getTrainingCost` unchanged | 16 | F |
| `models/buildings/fortress.dart` (`:54`), `models/units/military/spec_unit.dart` | read, not changed: the fortress lists the musketeer, so it is a base for that link; the `SpecUnit` constructor is public (the upgrade builds the new unit with the old id) | 16 | F |
| `rules/unit_upgrade_rules.dart` (new) | `UnitUpgradeRules` (Appendix D): `baseReach`, `listCost`, `price`, `check`, `canUpgrade`, `upgrade`, `replacedIn`, `upgradeable` | 16 | F |
| `rules/action_result.dart` | `ActionError.noUpgradeBase`, `actionsSpent`, `cargoAboard` | 16 | F |
| `commands/game_command.dart` (`:60`), `command_codec.dart` (`:22`, `:69`), `command_executor.dart` (`:13`, `:51`), `game_event_log.dart` (`:42`, `:67`) | `UpgradeUnit`; its codec case; its executor arm and its place among the actors of the embarked guard; one explicit log case | 16 | F |
| `rules/fog_of_war.dart` (`_actorPosition :811`) | one arm `UpgradeUnit c => c.unitId` | 16 | F |
| `agents/agent_session.dart` (`:68`) | `upgradeUnit(unitId)` next to `upgrade(buildingId)` | 16 | F |
| `agents/rule_based/ai_profile.dart`, `ai_levels.dart` | the getter `ArsenalSkill.upgradesUnits` (true at `advanced`); `ai_levels_test` pins it | 16 | F |
| `agents/rule_based/unit_upgrade_module.dart` (new), `rule_based_agent.dart` (`:192`) | the module (6.5) and one pipeline line after the building upgrades | 16 | F |
| `agents/rule_based/training_module.dart` (`_fighters :179`), `fleet_module.dart`, `air_module.dart` | the candidate lists skip the types `replacedIn` hides, at every level | 16 | F |
| `flutter_app/lib/ui3d/hud/action_panel_3d.dart` (`_why :299`, `_unitActions :343`, the list at `:514`) | the "Upgrade" tile with its reasons, the optional callback `onUpgradeUnit`, the filter of the training list | 16 | F |
| `flutter_app/lib/ui3d/widgets/game_3d_screen.dart` (`:209-235`) | the callback sends `UpgradeUnit(me, unit.id)` through `controller.dispatch` | 16 | F |
| `flutter_app/lib/widgets/unified_action_panel.dart` (`:636`), `services/autopilot/training_runner.dart` (`:179`) | the filter of the two lists | 16 | F |
| `flutter_app/lib/ui3d/army/army_overview.dart` | `ArmyNeedKind.upgradeable` and its switch in `ArmyReminders` (default off) | 16 | F |
| `docs/veterans.md` | one sentence: an upgrade keeps the experience | 16 | F |
| `services/game/game_state_notifier.dart`, `flutter_app/lib/screens/game_screen.dart` | **not touched by stage 16** (the command uses `GameController.dispatch`; the classic panel gets no button; stage 2 and stage 15 have their one line each, above) | none | C (avoided) |

### B. How little code a unit needs (illustration, not final)

```dart
// models/units/unit.dart: append at the end of the enum
//   pikeman,

// models/units/unit_spec.dart: append the row at the same position of _byIndex (name, emoji, color and foodCost are required)
UnitSpec(
  name: 'Pikeman', emoji: '\u{1F531}', color: 0xFF8D6E63, foodCost: 110, upkeep: 2,
  builtFromSpec: true, role: CombatRole.pikeman,
  actions: 3, attack: 6, defense: 9, health: 90, range: 1,
),

// models/units/unit_factory.dart: the exhaustive switch needs one line
//   case UnitType.pikeman: throw StateError('built from the unit table');

// models/research/technology.dart: one Technology that unlocks it (name, description and turns are required). It is appended at the
// END of TechTree.standard (technology.dart:133), not into the era II block, because EraPresets.techsFor picks in tree order
Technology(
  id: 'pike_formations', name: 'Pike formations', description: 'Unlocks the pikeman.', turns: 6,
  cost: {ResourceType.wood: 60, ResourceType.stone: 40, ResourceType.iron: 50},
  requires: ['bronze_weapons', 'drill'], era: 2, branch: TechBranch.land, unlocksUnits: [UnitType.pikeman],
),

// models/buildings/barracks.dart: a cost row in _unitTypeCosts and the type in the trainable list
//   UnitType.pikeman: {ResourceType.food: 110, ResourceType.iron: 25},
// rules/mastery_rules.dart: lineOf -> MasteryLine.infantry
// rules/veteran_rules.dart: groupOf -> ArmyGroup.infantry
// the model: optional (a manifest entry that reuses an existing .glb or one made by the scripts in tools/models/ after stage 16; the capsule is the fallback and satisfies every exit criterion)
```

The counter table (stage 1) and the AI (`CounterPicker`) need no edit for this unit: they read `role: CombatRole.pikeman`. The costs in
this sketch are placeholders of the same size as their neighbours. The same recipe holds for the other trainers: a ship's cost row goes
into the `_costs` map of `harbour.dart` (`:51-60`) and a plane's into that of `airfield.dart` (`:51-58`), with the type in the
building's `trainableUnits`; a unit of a new trainer class (the missile silo, stage 7) implements `UnitTrainer` like `Barracks`
(`barracks.dart:9`). Every armed unit also needs its row in `VeteranRules.groupOf` and, for a mastery line, in `MasteryRules.lineOf`;
`unit_roster_test` (R-24) fails when one of these rows, the trainer or the unlocking technology is missing, which is what keeps the 51 new units of this concept from being added by hand and
forgotten; a model entry in the manifest is optional (section 16, criterion 5).

A capability is one more field in the same row, and the rule reads the field: the `carrier` row sets `hangar: 5`, the `marines` row `amphibious: true` and the `transportPlane` row `runway: true`; `AirRules.carrierSeats`, `NavalRules.disembark` and `NavalRules.embark` read them and nothing switches on the unit type (ADR-002).

The upgrade path (D-37) is one more field on the **older** unit's row, `UnitSpec(name: 'Rider', ..., successor: UnitType.dragoon)`: `UnitUpgradeRules` reads it with the two cost rows, and nothing else in the unit's recipe changes (6.9 step 10).

### C. Facts not verified while writing (to be checked at the start of the named stage)

Verified on 2026-12-20 by reading the code at `ca573ce` (no analyzer and no tests were run): the units and buildings are saved by name
(unknown names throw); `UnitType` has 31 and `BuildingType` 24 values; the backend decodes commands through `CommandCodec`; the
round-end chain and the place of `DealRules.settle` and `TerritoryExpulsion.settle`; the building unlock map `buildingRequiresTech`;
`canTrain` is true without an unlocker; the exhaustive `switch` in `UnitFactory.createUnit` and in `_buildFromJson`;
`EraRules.scaledAmount` is used for technology costs only; tower fire has no per-round refill state (so ADR-006 needs none); the sizes
in 11.2. **Verified for this revision:** `EraInfo` takes `costFactor`, `minTurns` and `maxTurns` as named parameters;
`ResearchRules._eraUnlocked` counts the whole previous era (`TechTree.eraProgress` 0.6) plus the key technology of
`TechTree.eraKeys` (`research_rules.dart:251-256`); `EraPresets.techsFor` is called by `scenario/scenario_start.dart:175`;
`ResearchRules.advance` forgets the research of a player without a library (`research_rules.dart:493-505`); `GameRecorder` has
`rulesVersion` 3 (`game_recorder.dart:18`), its `replay` throws for another version (`:167-169`) and returns a `ReplayResult` with
`exact`; `tool/tournament.dart` has `--alltech` and no `--start-era`, `tool/ai_duel.dart` has `--save-at`, `tool/perf_bench.dart` takes a
save and a repeat count; the landmarks are `landmarkTypes` (`building.dart:166`, one of each kind per player, checked in
`build_rules.dart:243-249`) and the AI builds them in the order of `ResearchModule._landmarks`; the AI's research order is
`ResearchModule.priority` (an unlisted technology comes last, cheapest first); `EventKind` (`game_events.dart:27`: "new kinds are only
ever added at the end"), the three tables of `EventRules` (`event_rules.dart:197-230`) and the switches of `weather_report.dart`; the
neural features read events only for plague, drought and flood (`features.dart:245-250`); **the cargo rules** (`NavalRules.capacity` reads
`UnitSpec.capacity`, `naval_rules.dart:17`; `embark`, `:118`, refuses a passenger that is naval or air and a boat of capacity 0 and puts the
passenger on the boat's tile; `disembark`, `:146`, lets it step off within its own `dropRange`; `MovementRules.moveUnit` moves the passengers
with their carrier, `movement_rules.dart:88`; the transport plane has capacity 4, `unit_spec.dart:153`), so a `transportHelicopter` with a
capacity needs no new loading rule (D-31 closes Q-27); **what reads airfields for fuel** (`AirRules.fuelSlack` and `inFuelRange`, used by
`territory_expulsion.dart:119`, `auto_explore_service.dart:260` and `unified_action_panel.dart:201-203`; `auto_explore_service.dart:334`,
`building_level_text.dart:43-49` and `air_rules.dart:65` read `fuelBonus` and `distanceToAirfield`; the AI's `air_module.dart` keeps
its own airfield list at `:137-148`), as 6.2.9 says. **Verified for the unit upgrade path (D-37, 2026-12-21):** the per-resource price of a unit is in the trainer tables and not in `UnitSpec` (`barracks.dart:11`, `harbour.dart:51`, `airfield.dart:51`), and `_unitTypeCosts` is read only by `getTrainingCost` (`barracks.dart:133`); `UnitFactory.createUnit` draws an id and the `SpecUnit` constructor is public; the rank is derived from `CombatCapability.xp`, which `copyWith` keeps and `UnitFactory.fromJson` restores; the airfield is `outsideOnly` (`city_area.dart:84`) and the fortress lists the musketeer (`fortress.dart:54`); `GameController.dispatch` exists (`game_controller.dart:127`), so no notifier method is needed; `ActionPanel3D._why` ends in a default; the strength numbers of 6.2.12 were recomputed from the unit table of 6.3 and `AiView.strengthOf`; every technology of the chain table exists in `technology.dart` or in 6.3. What follows is **not** verified.

| Item | Where it matters | Stage |
|---|---|---|
| Whether the last-value memo of `StealthRules.concealedFrom` keyed by the identity of the unit, building and research lists is sound (does every update replace those lists; `models/list_changes.dart` suggests so) | ADR-003 | 2 |
| Whether `PerceptionTracker` takes the full path of `Perception._of` while a concealable unit exists and stays equal to `Perception.of` (its `check` mode is the oracle) | 11.4, K-01 | 2 |
| How the covert variant of `closedLand` (11.3) is built from `ClosedLand` (it closes only tiles with a building of a land owner) and that `MovementRules`, the path finder and `BorderCrossing` use it for a covert move only | 6.2.3 rule 1 | 2 |
| That the covert bit in the context slots and in the route and reach keys leaves every answer for a move without the flag unchanged (the alternating-query test of 6.2.3) | A-21, 6.2.3 | 2 |
| That `RoundReport.between` is fed the perception of the viewing player, so a concealed enemy unit never shows up as an event | 6.4 | 2 |
| How a seeded start set of `--start-era N` survives `ResearchRules.advance` (a player without a library forgets it): seeding again in every round for a player with a library, as `--alltech` does (`tournament.dart:223-231`), or through the start buildings of the profile | section 16 PR 0.3e, N-02b | 0 |
| That a save made by `ai_duel.dart --save-at` with `--start-era` and `--tech` loads in the bench harness unchanged (`tool/bench/sim.dart`, the `save:` of a `GameSpec`; the stage 2, 5 and 14 saves become new scenarios, `tool/bench/README.md`: a scenario is never changed in place), that `bench.dart run --only <names>` selects them, that the fixed-call program of PR 0.3c runs on them and that `compare` prints the counters of a scenario the base lacks | N-02, N-02b | 0, 2 |
| That the commands of the determinism procedure exist as written: `dart run tool/bench/bench.dart golden --suite full --check` and `--update` (`tool/bench/golden.dart`), `tool/determinism_head_twice.sh` and `tool/record_fixture.dart` (new, PR 0.3a and PR 1.6), and that `determinism_base_vs_head.sh` prints the `diff.<set>.txt` files that the pull request attaches | section 16 | 0, 1 |
| The size of the stage 1 replay fixture (its first line holds the whole start state) and whether a seeded game of 60 rounds passes an era threshold, so that the fixture exercises it | section 16 PR 1.6 | 1 (**verified in PR 1.6:** the first line is 2.4 KB, not large: the map is written as its generator parameters, 28 bytes, and rebuilt from them; the whole file is 721 KB, 5216 lines, 5154 commands of which 720 are attacks; the game passes the first era threshold, two of the three players reach era II and each chose the era gift, and none reaches era III in 60 rounds) |
| How long the late-era set of PR 3.4 (`--start-era 5`, 120 turns) takes for base plus head: PR 3.4 measures it, raises `timeout-minutes` of the `determinism` job (60 at `tests.yml:91`) to at least twice that time and cuts the turns when that is not enough | section 16 PR 3.4 | 3 |
| Whether files under `scenario/` or tests such as `scenario_kit_test.dart` and `start_profiles_test.dart` name technology ids, era sizes or counts that this concept moves (a search for `techsFor`, `59` and the era sizes) | K-16, K-19 | 1 |
| Where `PlayerResearch` is rebuilt without carrying every field (a search for `PlayerResearch(` besides `research_rules.dart:502-505`) | 6.2.5 | 4 |
| Whether a fifth and a sixth landmark (`manhattanProject`, `spaceCentre`) fit `CityArea.landmarkSlotsFor`, and how the AI is made to build them: `ResearchModule._landmarks` prices every landmark like the granary and lists four | 6.2.6, 6.8 | 8, 14 |
| `EraRules._scaled` for era VI (minimum 14, maximum 18 rounds) and the pin `plannedCostFactorVI = 1500` at `test/era_rules_test.dart:123` | 6.2.4 | 3 |
| Which existing technology bonuses name unit types (`defenceBonus`, `attackBonus` maps) and whether the new units are added to them (the three maps of `armoured_warfare`, the maps of `drill`) | 6.3 | 1, 12 |
| Existing tests that pin counts besides `era_rules_test.dart` (a search for `59`, `31`, `5`, `60 %` and the per-era numbers) | 13 | 1, 3 |
| How many of the 63 new technologies the AI must rank explicitly in `ResearchModule.priority` and whether `research_priority_test` can pin the order | K-20 | every stage |
| Whether Blender is available to the agent (`python3 -c "import bpy"`; the scripts in `tools/models/` need it as a Python package and `docs/realistic-map/MODELS.md` says the pipeline was never run end to end without it) for the optional model task after stage 16; nothing else depends on the answer, because a unit without a manifest entry is drawn as the capsule or the generic figure | K-18 | after 16, optional |
| That the passengers of a `transportHelicopter` load, travel and unload through the existing machinery (load a land unit, move the aircraft, unload within `dropRange`; a stealth unit is refused) and that the runway test of `embark` and `disembark` (D-31) leaves the paratrooper airlift of the AI unchanged: the AI loads paratroopers at an airfield (`_paraWait`) and a jump has `dropRange` 4 | D-31, 6.2.9 | 13 |
| How a kind that touches only players with `artificial_intelligence` and a data centre fits `EventRules._raw`, which draws the kind before the players are looked at (`EventForecast.affected`), and that the schedule of games with events on stays the same before the new kind's `firstRoundOf` | 6.8 item 7 | 14 |
| Whether the reputation part of the gas incident (6.2.8 rule 4: every player not allied with the actor) can be written as the one condition in `DiplomacyOpinion` that 6.2.8 names (`rules/diplomacy_opinion.dart:125` calls `reputationOf(state, b, memory: m, except: a)`), and the weights of `IncidentKind.chemicalAttack` in the table beside `treatyBroken` | 6.2.8 | 11 |
| The `dart analyze` baseline: the root `analysis_options.yaml` includes `flutter_lints` while the pubspecs list `lints`, and CI runs no analyzer | 11.6 rule 9, 17 | 0 |
| The model library's behaviour for a missing 3D model (the coloured capsule of `docs/realistic-map/MODELS.md`) | 6.4, Q-08 | 1 |
| How `AttackBreakdown` is used outside the combat rule | C-10 | 0 |
| The widget conventions of the Flutter app (state management, text, localisation) | 11.6 rule 11 | 1 |
| Whether the API of the backend documents its commands | Q-10 | 4 |
| Whether the last-value cache of `GameState.isGameOver` keyed with the identity of the `research` map keeps hitting: which code replaces `state.research` (starting or finishing a research, a mastery purchase, a hack, a technology trade or theft, `ResearchRules.advance` at round end) and whether any of it happens per move, hit or harvest | N-09, 11.4 (7) | 15 |
| How a scenario gets the research victory forced on: `Scenario.hiddenOptions` hides an option, but `SetupPolicy.hidden` "keeps the value the set-up has" (`setup_policy.dart:6-7`) and only `SetupPolicy.fixed` takes the preset's value (`SetupPolicy.enforce`). The start of a scenario therefore copies `researchVictory: true` after `enforce` (6.2.10 rule 9); listing the option in `fixed` of every preset would change every scenario file, against C-13. The exact place is the scenario session's | C-14, K-22 | 15 |
| How the AI ends an alliance with an ally that runs `agi_2` (D-36). **Verified:** the command `LeaveAlliance` (`DiplomacyRules.leaveAlliance`, `diplomacy_rules.dart:320`) makes the player leave its **whole** alliance (peace with every ally; the player is marked a traitor and, with deep diplomacy, `allianceLeft` is booked), is refused while the alliance is locked (`ActionError.allianceLocked`, the first `Diplomacy.allianceRounds` = 15 rounds) and the AI already issues it in `DiplomacyModule._betrayIfWinning` (`diplomacy_module.dart:650`, which keeps its word below a reputation floor). **Decided (6.2.10 rule 10):** the AI ignores the reputation floor and leaves in the round after the ally starts `agi_2`; the lock of the first 15 rounds is lifted while an ally runs `agi_2` (so a locked AI never has to wait; the review of 2026-12-21, finding 7), and the AI declares war within a turn of leaving. **Not verified:** what leaving every ally costs the AI in practice | D-36, 6.5 | 15 |
| Where the display names `Galleon`, `Fighter` and `Bomber` (`UnitSpec.name`) are shown (the unit card, the 3D labels, tests: `foreign_card_test.dart:115` expects the generic label "Fighter" of `foreign_card_3d.dart:115`, which is not `UnitSpec.name`) and whether any display name enters a checksum or a log text (saves are by enum name) | D-35 | 0 |
| Whether the `lightTank` captures cities like other combat units (`UnitSpec.captures`) and whether a 9-action raid on an undefended city is an exploit; the raid scenario of K-27 measures it | K-27, D-35 | 12 |
| Whether `GameOptionsPanel` needs more than one row for a new `SetupOption` (`_shows`, `_guard`), what the remembered set-up of `settings_service.dart` stores for the new field and that `game_setup_screen.dart` needs no change | K-22 | 15 |
| Which `GameRecorder` hash covers `GameState.researchVictory` (the checksum hashes `state.toJson(...)`, 11.2; `checksum == checksumOfText` for a state with the option off) and whether a recorded game with the option off replays exactly | 11.2, 17 | 15 |
| The AGI spending reserve (decided in 6.5: derived `AiPlan.agiReserve`, one hook `AiPlan.canSpend`, exempt in the defend phase and for payments against a research leader): that every spending module of 6.5 reaches `canSpend` (the three that get no plan today are listed there), how much an `advanced` AI must hoard (the payments are about 0.85 M and about 1.7 M of wood per resource, an estimate after D-46, K-21) and that `AiMemory.reserveIron` (`ai_memory.dart:54`) stays as it is | 6.5, K-21 | 15 |
| The reference economy of K-21 ("rounds from era VI complete to agi_2 paid", at most 150): what `tool/agi_pace.dart` plays and whether 150 is reachable; the cost estimate itself rests on the ten technologies of stage 3, whose base costs are about a twentieth of era V's (D-46: 14.6 / 12.6 / 11.5 against 275 / 235 / 212 on average), and on the assumption that the 29 later ordinary technologies of era VI keep that level; their stages decide their base costs and the balance run recomputes the sum from the table, and whether the research victory falls between round 300 and round 600 (checklist 15) | K-21 | 15 |
| Where `embark` and `disembark` place the runway test (`embark` puts the passenger on the boat's tile, units trained at an airfield stand there) and whether `unified_action_panel.dart` calls `NavalRules` or its own check to enable the buttons, so that "Needs an airfield" shows | D-31 | 13 |
| The cost of `AirRules.carrierSeats` (O(aircraft x carriers) per owner and units list) against the callers of `fuelSlack` and `inFuelRange` in the app (`unified_action_panel.dart:201-203`, `auto_explore_service.dart:260`) and the round end, and whether one last-value record (key: unit list, building list, navy level) gives enough hits | D-30, N-09 | 12 |
| `MasteryRules.effectText` for the navy line: the sentence for every even level, the tail levels 11 to 30 (`perTailLevel`) and whether the mastery panel in the app reads `effectText` or builds its own text | K-23 | 12 |
| The action cost of the marines: `NavalRules.embark` sets the boarding unit's `actionsLeft` to 0 and `disembark` to 0; whether the actions of a unit on board are restored at the next round (so that `actionsLeft - 1` leaves a real action), and what the app's land-unit controls do for a unit on a boat | D-33, D-36 | 12 |
| Which key of the counter table a unit of the air domain with the role `escort` (`aswHelicopter`) reads against a `submarine`: `CounterTable.matchup` is by role, so the sub-hunter row applies to it, but its `strongAgainst` domain factor is a separate entry | D-33, 6.3 | 13 |
| That the `armoured_warfare` bonus maps (`attackBonus`, `defenceBonus`, `healthBonus`) name `lightTank`, `mechanizedInfantry`, `selfPropelledGun` and the later armour units the way they name `tank`, and that the `integrated_air_defence` tower range does not also change the SAM launcher | 6.3 | 12, 14 |
| The list of places that read the action budget (about 25, from a grep of `actionsLeft`, `maxActions` and `PathFinder.reachable`; Appendix A) is redone at the start of stage 14, and whether every cache of the path finder (the context slots per owner and layer, the route memo, the reach memo `_ReachKey`, `_failedTargets`) takes the stride as one more key part without changing an answer at stride 1 (the alternating-query test of 6.2.3, extended) | D-34, ADR-013, K-26 | 14 |
| Whether the call sites of `tactics.reachOf` can reach `EraRules.visibleRivals` (the rule of 6.2.11 rule 5 reads a rival's era only through it, and it needs the rival in sight, 6.2.10 rule 8); if not, `reachOf` assumes stride 2 for every rival once the AI itself has `exoskeletons` | D-34, 6.5 | 14 |
| Whether the autopilot's stored training lines (`training_runner.dart`, `s.line.type`) may name a type that a list now hides, and what the runner does then (proposal: it keeps training what the player set, the way `TrainUnit` still accepts a hidden type) | 6.4, 6.2.12 rule 8 | 16 |
| Whether any app code keeps a unit's `maxActions` or speed across an upgrade (the march service's groups, the estimates of `auto_travel_service.dart`): the id is unchanged and the speed is read from the unit each time, but the groups were not read | 6.6 | 16 |
| That `MasteryRules.lineOf` and `VeteranRules.groupOf` have a row for all 24 chain types (the role, line and group tie test of 6.3 catches a missing one) and that the three links that change the line (6.3) leave the pins of `mastery_test` as they are | 6.3 | 16 |
| Whether a reach of 2 tiles holds a boat on the water beside its harbour: `NavalRules.spawnTile` puts a new boat up to four tiles away when the near water is taken, and a boat may sail off; if a harbour test shows boats out of reach the reach for boats becomes 4 | 6.2.12 rule 3 | 16 |
| How `ArmyReminders` and `ArmyOverview` take one more need without touching `army_sheet.dart` (`ArmyReminders.decode` reads a missing key with its default, which was verified, so stored settings stay valid) | 6.4 | 16 |
| Whether the ranked list of the AI's idle units (rank first, then the gain in strength, then the id) is stable under `AiView`'s unit order, so that two runs give the same upgrades | 6.5 | 16 |

### D. Sketch of the central APIs (illustration, not final)

```dart
import 'dart:math' as math;

/// Damage factors between combat roles (attacker row, defender column). One table for combat, the
/// attack preview and the computer players.
class CounterTable {
  CounterTable._();

  /// The product of the domain factor and the role factor never exceeds this (proposal).
  static const double maxMatchup = 2.5;

  /// Entries different from 1.0 only: attacker, defender, factor of one strike (the rows of section 6.3).
  static const List<(CombatRole, CombatRole, double)> _entries = [
    (CombatRole.pikeman, CombatRole.cavalry, 1.6),
    (CombatRole.cavalry, CombatRole.pikeman, 0.6),
  ];

  /// A flat list indexed by `attacker.index * roles + defender.index`, built once.
  static final List<double> _matrix = _build();

  static List<double> _build() {
    final roles = CombatRole.values.length;
    final matrix = List<double>.filled(roles * roles, 1.0);
    for (final (attacker, defender, factor) in _entries) {
      matrix[attacker.index * roles + defender.index] = factor;
    }
    return List<double>.unmodifiable(matrix);
  }

  static double factor(CombatRole attacker, CombatRole defender) =>
      _matrix[attacker.index * CombatRole.values.length + defender.index];

  /// What replaces `attacker.strongAgainst[defender.domain] ?? 1.0` in the damage rule, the preview, `tactics.dart` and
  /// `air_module.dart`. With no entries it is today's factor (stage 0).
  static double matchup(UnitSpec attacker, UnitSpec defender) {
    final domain = attacker.strongAgainst[defender.domain] ?? 1.0;
    return math.min(maxMatchup, domain * factor(attacker.role, defender.role));
  }
}

class StealthRules {
  StealthRules._();

  /// Ids of the units of other sides that [side] cannot see, whatever fog of war says (D-03, D-18). A unit is concealed
  /// while it is a stealth unit, not exposed within the last `exposeRounds` rounds and not found by a detector or an
  /// adjacent unit of [side]. Found by an outward scan from each stealth unit (11.4 (2)) and kept as a last value.
  static Set<String> concealedFrom(GameState state, Set<String> side) { /* fast path, then the last-value cache */ }

  /// The one question every consumer asks: is [unit] concealed from [side]?
  static bool isConcealed(GameState state, Unit unit, Set<String> side) => concealedFrom(state, side).contains(unit.id);
}

/// The result of the round-end settlement of covert intruders (a record, not a class).
typedef SettledIntruders = ({GameState state, List<Incident> incidents, Set<String> unitIds});

class CovertRules {
  CovertRules._();

  /// Round end, inside `DiplomacyRules.endOfRound` between `DealRules.settle` and `TerritoryExpulsion.settle`: decides which
  /// stealth units on closed land are detected by the land owner's side, moves them out with `TerritoryExpulsion.expel` and
  /// returns the incidents (one per directed pair of players and `incidentCooldown` = 3 rounds, 6.2.3 rule 3) and the ids of the units it moved. [passageEnded] holds the
  /// pair keys of the passages that ran out in this round (those units are left to `TerritoryExpulsion.settle`).
  static SettledIntruders settle(GameState state, Set<String> passageEnded) { /* ... */ }
}

class TerritoryRules {
  /// Existing function, one defaulted parameter (D-23 of this document, ADR-009). With [covert] true only the tiles that hold a building of a
  /// land owner are closed; detection never decides which land is closed.
  static ClosedLand closedLand(GameState state, String player, {bool covert = false}) { /* ... */ }
}

class StrikeRules {
  StrikeRules._();

  /// 1.0 with no battery covering [target]; otherwise the product over the batteries (at most four) of the factor of the missile's
  /// class: cruise 0.65, ballistic 0.85 (D-22). Used by `CombatSystem.attackDamage` (unit targets) and by
  /// `CombatRules.damageToBuilding` (building targets), so the preview and the attack agree.
  static double interceptionFactor(GameState state, Position target, Unit missile) { /* ... */ }

  /// [state] without the missiles that stand on [position] (the tile of a silo that is destroyed, captured or lost with its city).
  static GameState withoutMissilesAt(GameState state, Position position) { /* ... */ }
}

class AirRules {
  /// Existing function, extended (6.2.9, D-30): an aircraft that holds a seat on a carrier also has the slack fuel minus the
  /// Manhattan distance to that carrier (no `fuelBonus`); the best of the airfield slack and the carrier slack counts.
  static int? fuelSlack(GameState state, Unit unit, [Position? at]) { /* airfields as today, plus the carrier of the seat */ }

  /// Aircraft id -> id of the carrier that holds its seat. An aircraft takes a seat only when no own land airfield is within its fuel
  /// range; they are allocated in two passes (the aircraft with exactly one carrier in fuel range first, then the others; each pass in unit-id
  /// order) and each takes a seat at the nearest carrier in fuel range that still has one free (ties: the lower carrier id). Derived, kept as a last-value record keyed by the identities of the unit list and the building list and the owner's navy level (not an `Expando` on the unit list: an `UpgradeBuilding` on an airfield changes the seats and leaves the unit list as it is), and computed only for an owner that has a carrier.
  static Map<String, String> carrierSeats(GameState state, String ownerId) {
    final carriers = _carriersOf(state, ownerId); // sorted by id; empty for most games
    if (carriers.isEmpty) return const {};
    final bonus = MasteryRules.hangarBonus(state.researchOf(ownerId));
    final free = {for (final c in carriers) c.id: c.spec.hangar + bonus};
        final seat = <String, String>{};
    final single = <Unit>[], others = <Unit>[];
    for (final a in _aircraftOf(state, ownerId)) { // in unit-id order
      if ((_airfieldSlack(state, a) ?? -1) >= 0) continue; // an own land airfield is in range: no seat
      (carriers.where((c) => c.position.manhattanDistance(a.position) <= a.spec.fuel).length == 1 ? single : others).add(a);
    }
    for (final a in [...single, ...others]) { // pass 1: exactly one carrier in range; pass 2: the rest
      Unit? best;
      var bestDistance = 1 << 30;
      for (final c in carriers) {
        final d = c.position.manhattanDistance(a.position);
        if (d <= a.spec.fuel && free[c.id]! > 0 && d < bestDistance) { best = c; bestDistance = d; }
      }
      if (best != null) { seat[a.id] = best.id; free[best.id] = free[best.id]! - 1; }
    }
    return seat;
  }
}

class MasteryRules {
  /// Hangar seats the navy mastery adds to every carrier: one per two levels, up to 15 seats at level 30 (20 with the carrier's 5, D-36 answer 3).
  static int hangarBonus(PlayerResearch research) => research.levelOf(MasteryLine.navy) ~/ 2;
}

class NavalRules {
  /// The runway rule (D-31): a transport with `runway` loads and unloads ordinary troops only on a tile with an own airfield.
  static ActionError? _runwayError(GameState state, Unit transport) {
    if (!transport.spec.runway) return null;
    final onAirfield = state.buildings.any((b) =>
        b.type == BuildingType.airfield && b.ownerID == transport.ownerID && b.position == transport.position);
    return onAirfield ? null : ActionError.noRunway;
  }
  // embark: every passenger needs the runway of a transport that has one (the AI loads paratroopers at an airfield today).
  // disembark: only a passenger with dropRange 1 needs it (a jump is not a landing), and an `amphibious` passenger keeps
  // `max(0, actionsLeft - 1)` actions instead of 0.
}

class ResearchRules {
  /// The technology whose completion is the research victory (D-29).
  static const String victoryTech = 'agi_2';

  /// The players still in the game that have completed [victoryTech]; empty while nobody has. Derived from
  /// `PlayerResearch.completed`, nothing is stored (ADR-011). `GameState._gameOver` asks it only with `researchVictory` on.
  static List<String> victors(GameState state) => [
        for (final id in state.playerManager.playerIds)
          if (!state.isEliminated(id) && state.researchOf(id).completed.contains(victoryTech)) id,
      ];

  /// The steps a land unit walks for one action (D-34, ADR-013): the greatest `Technology.landStride` of the completed technologies, 1 without.
  /// Derived and cached per set of completed technologies like `ResearchRules._bonusesOf` (`research_rules.dart:56`); nothing is stored. `exoskeletons` has `Technology.landStride` 2 (proposal).
  static int landStride(PlayerResearch research) { /* max over research.completed of the tree's landStride, at least 1 */ }
}

class MovementRules {
  /// Steps a unit walks for one action: the owner's land stride for a land unit that walks (not embarked, not the virtual tower), 1 for boats,
  /// aircraft, missiles and drones (D-34, ADR-013). Derived from the research, nothing is stored.
  static int strideOf(GameState state, Unit unit) =>
      unit.spec.domain == UnitDomain.land && unit.type != UnitType.virtualTower && !state.isEmbarked(unit.id)
          ? ResearchRules.landStride(state.researchOf(unit.ownerID))
          : 1;

  /// How many steps [unit] may still walk this round, keeping [reserve] actions: what every route cut and every direct comparison uses instead of `actionsLeft`.
  static int reachBudget(GameState state, Unit unit, {int reserve = 0}) => (unit.actionsLeft - reserve) * strideOf(state, unit);

  /// The tile where a leg along [route] ends this round (the last tile inside the reach budget); null for an empty route or no budget.
  static Position? legEnd(GameState state, Unit unit, List<Position> route, {int reserve = 0}) {
    final steps = reachBudget(state, unit, reserve: reserve);
    if (route.isEmpty || steps <= 0) return null;
    return route[(steps < route.length ? steps : route.length) - 1];
  }

  /// Actions charged for [steps] steps: an odd last step costs a whole action. Integer arithmetic only.
  static int walkCost(GameState state, Unit unit, int steps) {
    final stride = strideOf(state, unit);
    return (steps + stride - 1) ~/ stride;
  }
}

// GameState._gameOver, after the conquest tests (6.2.10):
//   final humans = playerManager.humanPlayers;
//   if (humans.isNotEmpty && humans.every((h) => isEliminated(h.id))) return true;
//   return researchVictory && ResearchRules.victors(this).isNotEmpty;

// EraRules._scaled, a second pass per era after the ordinary technologies are scaled (the share rule, ADR-011):
//   final ordinary = [for (final t in era) if (t.chapterCostShare == 0) t];
//   final sum = <ResourceType, int>{};
//   for (final t in ordinary) { for (final c in table[t]!.cost.entries) { sum[c.key] = (sum[c.key] ?? 0) + c.value; } }
//   for (final t in era) { if (t.chapterCostShare > 0) { table[t] = _Scaled(turns, {for (final c in sum.entries) c.key: _cap(c.value * t.chapterCostShare)}); } }
//   // agi_1 (share 1) + agi_2 (share 2) = 3 x the sum; a test pins it and the cap of Resource.maxAmount per payment

class CyberRules {
  CyberRules._();

  static const int hackDuration = 10; // rounds a hack lasts (proposal)
  static const int hackCooldown = 8; // rounds before the same target can be hacked again (proposal)
  static const int priceShare = 5; // percent of EraRules.costOf(cyber_warfare), per resource, that one hack costs (proposal; priceOf derives it)
  static const int baseDragPermille = 300; // research ticks skipped per 1000 while hacked (proposal)

  /// The research drag of [player] in per mille: zero while no hack is active. Derived, nothing is stored (D-21).
  static int dragOf(GameState state, String player, {TechTree tree = TechTree.standard}) {
    final research = state.researchOf(player);
    if (state.turn >= research.hackedUntil) return 0;
    return baseDragPermille * (1000 - _resistance(research, tree)) ~/ 1000;
  }

  /// Whether a university's research tick is skipped in [round] for a drag in per mille. Integer only, no random draw (ADR-005).
  static bool skipsTick(int round, int dragPermille) =>
      dragPermille > 0 && (round * dragPermille) ~/ 1000 > ((round - 1) * dragPermille) ~/ 1000;
}

class UnitUpgradeRules {
  UnitUpgradeRules._();

  /// How far, in tiles (Manhattan), a unit may stand from the building that trains its successor (proposal).
  static const int baseReach = 2;

  /// The next generation of [type], or null: a plain value of the table (6.2.12, D-37).
  static UnitType? successorOf(UnitType type) => UnitSpecs.of(type).successor;

  /// The row of [type] in its trainer's table before any discount. `Barracks`, `Harbour` and `Airfield` each get a static `listCost` that
  /// answers null for a type the class does not train; their `getTrainingCost` calls it and applies the level discount.
  static Map<ResourceType, int> listCost(UnitType type) =>
      Barracks.listCost(type) ?? Harbour.listCost(type) ?? Airfield.listCost(type) ?? const {};

  /// Half of the difference of the list prices, per resource, rounded up, never below 0 (D-37). A pure function of two types: no state, no discount.
  static Map<ResourceType, int> price(UnitType from, UnitType to) {
    final a = listCost(from), b = listCost(to);
    return {
      for (final r in ResourceType.values)
        if ((b[r] ?? 0) > (a[r] ?? 0)) r: ((b[r] ?? 0) - (a[r] ?? 0) + 1) ~/ 2,
    };
  }

  /// The first reason why [unitId] cannot be upgraded now, or null (the order of the table in 6.2.12 rule 2).
  static ActionError? check(GameState state, String playerId, String unitId) {
    final (unit, err) = RuleLookup.ownedUnit(state, playerId, unitId);
    if (unit == null) return err;
    final to = successorOf(unit.type);
    if (to == null || unit.combatCapability == null) return ActionError.wrongUnitType;
    if (state.isEmbarked(unit.id)) return ActionError.embarked;
    if (!ResearchRules.canTrain(state, playerId, to)) return ActionError.notResearched;
    final base = state.buildings.any((b) =>
        b.ownerID == playerId &&
        b is UnitTrainer &&
        (b as UnitTrainer).canTrainUnit(to) &&
        b.position.manhattanDistance(unit.position) <= baseReach);
    if (!base) return ActionError.noUpgradeBase;
    if ((state.cargo[unit.id]?.length ?? 0) > NavalRules.capacity(to)) return ActionError.cargoAboard;
    if (unit.actionsLeft != unit.maxActions) return ActionError.actionsSpent;
    if (!state.getPlayerResources(playerId).hasEnoughMultiple(price(unit.type, to))) return ActionError.notEnoughResources;
    return null;
  }

  static bool canUpgrade(GameState state, String playerId, String unitId) => check(state, playerId, unitId) == null;

  /// Replaces the unit in place by its successor: the same id and list place, the successor's numbers, the experience and the share of health kept,
  /// no actions left. Draws no id and no random number; stores nothing.
  static ActionResult upgrade(GameState state, String playerId, String unitId) {
    final error = check(state, playerId, unitId);
    if (error != null) return ActionResult.fail(state, error);
    final unit = GameState.unitById(state.units, unitId)!;
    final to = successorOf(unit.type)!, spec = UnitSpecs.of(to), cap = unit.combatCapability!;
    final maxHealth = (spec.health * (1 + ResearchRules.healthBonus(state, playerId, to))).round(); // as shapeNewUnit, without the arena
    final health = math.max(1, cap.currentHealth * maxHealth ~/ cap.maxHealth); // the share of health is kept
    final upgraded = SpecUnit(
      id: unit.id, type: to, position: unit.position, maxActions: spec.actions, actionsLeft: 0,
      isSelected: unit.isSelected, creationTurn: unit.creationTurn, hasBuiltSomething: unit.hasBuiltSomething, ownerID: unit.ownerID,
      combatCapability: cap.copyWith( // xp, guardRound and exposedRound stay
          attackValue: spec.attack, defenseValue: spec.defense, maxHealth: maxHealth, currentHealth: health, attackRange: spec.range),
    );
    final units = state.units.sublist(0);
    final places = GameState.placesOf(state.units, unit.id);
    for (final i in places) { units[i] = upgraded; }
    ListChanges.replaced(units, state.units, places);
    final paid = state.getPlayerResources(playerId).subtractMultiple(price(unit.type, to));
    return ActionResult.ok(state.updatePlayerResources(playerId, paid).copyWith(units: units));
  }

  /// [type] is hidden in [trainer]'s list when its direct successor can be trained there and the owner may train it (6.2.12 rule 8).
  static bool replacedIn(GameState state, String playerId, UnitTrainer trainer, UnitType type) {
    final to = successorOf(type);
    return to != null && trainer.canTrainUnit(to) && ResearchRules.canTrain(state, playerId, to);
  }
}
```

### E. Technology counts

Per stage (proposal; counted era by era from the stage table of section 16 with the rule of this appendix, so the last row is the check: 122 technologies and 82 unit types;
`era_rules_test.dart` pins change in the pull request that adds the technologies, section 16). Era sizes after everything: I 14, II 16, III 12, IV 18, V 21, VI 41 (economy 6, science 9, land 7,
defence 6, naval 6, air 7).

| After stage | Added | I | II | III | IV | V | VI | Total | Unit types | Thresholds to open II, III, IV, V, VI (a bracketed value is latent, see below) |
|---|---|---|---|---|---|---|---|---|---|---|
| today |  | 12 | 14 | 11 | 11 | 11 | 0 | 59 | 31 | 8, 9, 7, 7, (7) |
| 0 | none (guardrails, `ArsenalSkill`) | 12 | 14 | 11 | 11 | 11 | 0 | 59 | 31 | 8, 9, 7, 7, (7) |
| 1 | `pike_formations`, `machine_guns`, `anti_tank_weapons`, `rotorcraft` | 12 | 15 | 11 | 12 | 13 | 0 | 63 | 37 | 8, 9, 7, 8, (8) |
| 2 | `submarines`, `sonar` | 12 | 15 | 11 | 13 | 14 | 0 | 65 | 39 | 8, 9, 7, 8, (9) |
| 3 | ten of era VI: `computers`, `networks`, `artificial_intelligence`, `automation`, `precision_agriculture`, `smart_grid`, `smart_logistics`, `additive_manufacturing`, `vertical_farming`, `robotics` | 12 | 15 | 11 | 13 | 14 | 10 | 75 | 39 | 8, 9, 7, 8, 9 |
| 4 | `cryptography`, `cyber_warfare`, `firewalls` | 12 | 15 | 11 | 13 | 14 | 13 | 78 | 39 | 8, 9, 7, 8, 9 |
| 5 | `stealth_technology`, `special_forces`, `nuclear_propulsion`, `aesa_radar`, `sonar_networks`, `counter_intelligence` | 12 | 15 | 11 | 13 | 14 | 19 | 84 | 45 | 8, 9, 7, 8, 9 |
| 6 | `drone_warfare`, `autonomous_vessels`, `drone_swarms`, `laser_defence` | 12 | 15 | 11 | 13 | 14 | 23 | 88 | 50 | 8, 9, 7, 8, 9 |
| 7 | `liquid_rockets` (era V), `rocketry`, `missile_defence`, `hypersonics` | 12 | 15 | 11 | 13 | 15 | 26 | 92 | 53 | 8, 9, 7, 8, 9 |
| 8 | `nuclear_weapons`, `intercontinental_missiles`, `submarine_launched_missiles` | 12 | 15 | 11 | 13 | 15 | 29 | 95 | 56 | 8, 9, 7, 8, 9 |
| 9 | `espionage` (era IV) | 12 | 15 | 11 | 14 | 15 | 29 | 96 | 57 | 8, 9, 7, 9, 9 |
| 10 | `legions`, `seafaring` (era I), `war_elephants` (II), `guerrilla_warfare` (III) | 14 | 16 | 12 | 14 | 15 | 29 | 100 | 62 | 9, 10, 8, 9, 9 |
| 11 | `motorisation`, `chemical_weapons`, `protective_equipment`, `airships` (all era IV) | 14 | 16 | 12 | 18 | 15 | 29 | 104 | 67 | 9, 10, 8, 11, 9 |
| 12 | `heavy_armour`, `rocket_artillery`, `naval_aviation`, `amphibious_warfare` (all era V) | 14 | 16 | 12 | 18 | 19 | 29 | 108 | 74 | 9, 10, 8, 11, 12 |
| 13 | `jet_engines`, `strategic_bombing` (both era V) | 14 | 16 | 12 | 18 | 21 | 29 | 110 | 80 | 9, 10, 8, 11, 13 |
| 14 | ten of era VI: `exoskeletons`, `hardened_structures`, `integrated_air_defence`, `composite_hulls`, `naval_guidance`, `reactive_armour`, `smart_munitions`, `combined_arms`, `main_battle_tank`, `space_programme` | 14 | 16 | 12 | 18 | 21 | 39 | 120 | 82 | 9, 10, 8, 11, 13 |
| 15 | `agi_1`, `agi_2` | 14 | 16 | 12 | 18 | 21 | 41 | 122 | 82 | 9, 10, 8, 11, 13 |
| 16 | none (the unit upgrade path adds `UnitSpec.successor` and `UpgradeUnit`, no technology and no unit type) | 14 | 16 | 12 | 18 | 21 | 41 | 122 | 82 | 9, 10, 8, 11, 13 |

Unit types per stage: 0: none; 1: 6 (`pikeman`, `machineGunTeam`, `antiTankGun`, `tankDestroyer`, `mobileFlak`, `attackHelicopter`); 2: 2; 3: none; 4: none; 5: 6 (with `mobileRadar`); 6: 5; 7: 3; 8: 3 (`nuclearWarhead`, `icbm`, `missileSubmarine`); 9: 1;
10: 5; 11: 5; 12: 7 (`heavyTank`, `rocketLauncher`, `lightTank`, `mechanizedInfantry`, `selfPropelledGun`, `marines`, `carrier`); 13: 6 (`jetFighter`, `jetBomber`, `heavyBomber`, `strikeFighter`, `aswHelicopter`, `transportHelicopter`);
14: 2 (`mainBattleTank`, `samLauncher`); 15: none; 16: none.

The number of technologies of one era that opens the next is `ceil(0.6 x size of that era)` (6.2.4 rule 6); the last column lists it
for the eras II to VI. A value in brackets is latent: era VI does not exist before stage 3, so the number that would open it matters
only from then on. The thresholds move in seven stages (K-19): stage 1
(era IV has 12 technologies: 8 instead of 7 to open era V, and era V has 13: 8 for era VI), stage 2 (era V has 14: 9 for era VI),
stage 9 (era IV has 14: 9 for era V), stage 10 (eras I, II and III grow to 14, 16 and 12: 9, 10 and 8 for eras II, III and IV), stage 11
(era IV has 18: 11 for era V), stage 12 (era V has 19: 12 for era VI) and stage 13 (era V has 21: 13 for era VI). Stage 7 adds an era V technology (`liquid_rockets`) without
moving a threshold (15 technologies still need 9). The eight stages that add a technology of eras I to V (1, 2, 7, 9, 10, 11, 12 and 13)
change what a seeded start set contains and are announced to the scenario session (K-19): `EraPresets.techsFor` picks in tree order, so
the new technologies are appended at the end of `TechTree.standard` and the order of the old ones stays. Tests re-derive these numbers from the tables; nobody types them in. The
neural features see none of this: they keep the legacy thresholds 8, 9, 7 and 7 to open eras II to V (N-05).
