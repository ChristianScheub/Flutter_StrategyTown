# Campaign mode


> Since the [central AI](../central_ai/ConceptCentralAi.md) the computer sides of a mission are no longer scripted: the computer players play them
> (`directed(...)` in `mission_kit.dart`) under the orders of the mission, and `agents/scripted/` is gone. Where this document speaks of
> scripted sides or of the roles `guard` and `assault`, it describes the state before that.

> **ACCEPTED**: this is a concept, not a specification. Nothing described here is implemented.

| | |
|---|---|
| **Status** | Accepted |
| **Created** | 2026-12-23 |
| **Last updated** | 2026-12-24 |
| **Implementation** | not built yet; approved by the owner (section 16) |
| **Scope** | game_core (small additive hooks), game_world (one world type), game_scenarios (content), flutter_app (screens) |
| **Related** | [Scenario engine](../scenario_engine/ConceptScenarioEngine.md), `docs/i18n.md` |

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

A campaign of 20 missions in two chapters: chapter 1 teaches the game step by step, chapter 2 follows Caesar in Gaul.
A mission **is a scenario** with an optional block of **objectives** (locked things, staged goals, defeat rules, stars,
triggers). The free game and the existing scenarios do not change. The computer players' characteristic (level and
play style such as Turtle) is set per mission. Cost: a few small hooks in the engine, one evaluation module, three
scripted opponents, one hand-drawn map type, the content, and the campaign screens.

### 1.2 In plain words

A scenario already says how a game **starts**. A mission also says what you **may** do, what you **should** do and what
**happens** on the way. All of that is data in one file per mission. The engine only learns to read it.

```mermaid
flowchart LR
  S[Scenario: the start] --> M[Mission file]
  O[Objectives: locks, stages, triggers, stars] --> M
  M --> G[Ordinary game]
```

## 2. Background and motivation

### 2.1 Current state (read in the code on 2026-12-23, `origin/main` f864e99a; nothing measured)

| Piece | Where | What it does today |
|---|---|---|
| Scenario kit | `packages/game_core/lib/src/scenario/` | `Scenario` value, `CircleStart` or `SiteStart`, era, city presets, alliances, wars, `SetupPolicy` |
| Scenario content | `packages/game_scenarios/` | `europe2020`, `europeMedieval`, `ScenarioCatalog` |
| End of game | `models/game/game_state.dart` (`isGameOver`, `isEliminated`) | conquest or research victory; false with fewer than 2 players; a side without a base and without settler or fighter is eliminated from round 2 |
| Unlocks | `rules/research_rules.dart` (`canBuild`, `canTrain`, `available`, `startResearch`) | one place the player, the AI and the UI ask |
| Opponents | `agents/player_agent.dart`, `agents/turn_orchestrator.dart` | `PlayerAgent.playTurn(AgentSession)`; rule based, neural, erratic |
| Round end | `services/game/turn_service.dart` (`finishRound`), also used by replays | upkeep, research, events, fog, stats |
| Commands | `commands/command_executor.dart` | every move of a player or an AI |
| Texts | `flutter_app/assets/i18n/translations.json` | all player texts, one file |

### 2.2 Problem

There is no guided start and no reason to come back after a free game. A new player meets the whole arsenal and
technology tree at once. The scenario engine excludes by decision what a campaign needs (D-03, D-08, R-04 there).

### 2.3 Why now

The scenario engine is in place. A comparison with other strategy games (2026-12-23, kept outside the repository) named
onboarding and long-term motivation as the largest gaps.

## 3. Goals, non-goals, constraints and principles

**Goals**

- A mission is one file plus its texts; a chapter is one folder plus one line.
- No rule, screen or condition exists twice.
- The free game behaves byte for byte as today.
- Each mission chooses its opponents' level and play style, or a scripted role.

**Non-goals**

- No new peoples or factions with special powers, no supply or weather mechanics, no carry-over of units between missions.
- No mission editor, no data file format for missions, no plug-in system.
- No new units, buildings or technologies.
- No sound, no voice, no cut scenes.

**Hard constraints**

| ID | Constraint | Source |
|---|---|---|
| C-01 | Free game and existing scenarios keep their behaviour: `packages/game_core/tool/determinism_check` identical. | Owner, CI |
| C-02 | The engine block (models, rules, commands, agents, providers) never imports the scenario kit. | `packages/game_core/test/structure/import_closure_test.dart` |
| C-03 | `allowed_internal_edges.txt` only shrinks. | same |
| C-04 | Player texts only in `translations.json`. | `CLAUDE.md` |
| C-05 | `game_core` stays pure Dart, deterministic, no `dart:io` reachable from the web. | scenario concept |
| C-06 | New `GameState` data is optional and absent from JSON when unused. | scenario concept C-04 |

**Guiding principles**

1. Definition is code, state is data.
2. Build a thing only when a mission of section 6.3 needs it.
3. Extend by adding a class or a file, not by adding a branch in a central switch.
4. One source: if the UI shows a rule, it asks the engine; it never decides.
5. Reuse first: rules, events, path finder, seat resolution, start steps.

## 4. Requirements

| ID | Requirement | Priority | Source / decision |
|---|---|---|---|
| R-01 | A mission can lock buildings, units and research. | MUST | D-04 |
| R-02 | Goals come in stages; all goals of a stage are needed; any defeat condition ends the mission. | MUST | D-05 |
| R-03 | Up to 3 stars: one for winning, two for named extras. | MUST | D-05 |
| R-04 | Triggers fire once: spawn units, set war or peace, give resources, start an event. | MUST | D-06 |
| R-05 | Per computer side: AI level and play style, or a scripted role. | MUST | Owner |
| R-06 | Hand-drawn maps with exact terrain, the same map at every start. | MUST | D-08 |
| R-07 | Saving and loading in the middle of a mission; replays reproduce it. | MUST | |
| R-08 | Chapter cards, mission list, briefing, goal panel with hints, end screen with stars, progress stored. | MUST | D-02 |
| R-09 | 20 missions in 2 chapters. | MUST | Owner |

| ID | Non-functional requirement | Priority |
|---|---|---|
| N-01 | Deterministic: same mission, same commands, same state (ids seeded in tests). | MUST |
| N-02 | Free-game saves and checksums unchanged. | MUST |
| N-03 | Works on phone width and web. | MUST |
| N-04 | A missing mission definition fails loudly, never silently plays without rules. | MUST |
| N-05 | Goals and stars are readable without colour (tick and text) and fit 360 px width (proposal). | MUST |
| N-06 | A mission starts in under 2 s on the web release build (proposal; to be measured). | SHOULD |

## 5. Glossary

| Term | Meaning |
|---|---|
| Mission | a `Scenario` with `objectives` |
| Chapter | an ordered list of mission ids |
| Stage | a set of goals that must all hold; then the next stage begins |
| Trigger | condition plus effects, fires once |
| Seat role | scripted behaviour of a computer side: assault, guard |
| Hint | condition, text key, optional map position |
| Verdict | won or lost, the round, the stars |
| Keep, camp | an ordinary tower or city, named by its place on the sketch |
| Ruin | an ordinary find site, placed by the start |
| Commander, Architect, Pikeman, Knight, Rider, Archer, Battering Ram, Catapult, Galley, Legionary | existing units (`UnitType` commander, architect, pikeman, knight, rider, archer, ram, catapult, galley, legionary) |
| Autopilot, market | existing features of the game; the mission only points the player to them |
| Locks | the buildings, units and technologies closed in a mission |
| Star | a rating mark: 1 for winning, up to 2 extras |

## 6. The concept

### 6.1 Overview

```mermaid
flowchart TB
  subgraph app[flutter_app]
    UI[Chapter cards, briefing, goal panel, end screen, progress]
  end
  subgraph content[game_scenarios]
    CAT[ScenarioCatalog]
    CH[Campaign: chapters]
    MI[mission files]
  end
  subgraph core[game_core]
    KIT[scenario kit: Scenario, PlacedStart]
    OBJ[rules/objectives: Condition, Effect, Stage, ObjectiveRules]
    AG[agents/scripted: Assault, Guard]
    ST[models: ScenarioState, ObjectiveState]
    ENG[rules, commands, services]
  end
  UI --> CAT
  UI --> CH
  CH --> MI
  MI --> KIT
  KIT --> OBJ
  ENG --> OBJ
  OBJ --> ST
  AG --> ENG
```

### 6.2 Rules

1. **Start.** A mission uses `PlacedStart`: a sketch map with a **fixed world seed**, sides, wars and alliances, find
   sites, and every city, building and unit at a named place. Every side meant as an enemy starts **at war** (the
   default is peace). A side that has preset technologies also gets a library, otherwise the build throws: without one the engine
   forgets all research at round end. Random events are off in missions (`SetupPolicy`), so only triggers start
   them; find sites still work.
2. **Locks.** `canBuild`, `canTrain` and `available` answer no for the mission side (first line: without objectives the
   old path, `canTrain` is a hot path); their callers keep their existing error, and only `startResearch` returns a new
   `ActionError.missionLocked`. Unit upgrades are locked with them (`UnitUpgradeRules` asks `canTrain`). Locks bind the **mission side only** (player, autopilot and UI alike), not the opponents. Accepted gaps:
   dams, city founding, and technologies gained by ruin, trade or theft.
3. **Stages.** After each command of any side and at each round end the current stage is checked: count, fire
   triggers, check defeat, check goals. **Defeat beats victory** in the same check.
4. **Verdict.** Set once. With objectives, `isGameOver` is "verdict set", answered **before** its early return and its
   cache (also with a single side). Conquest and research victory are off, and research victory is not forced on for
   missions. Won: `winnerIds` is the mission side; lost: empty. `VictoryKind` gets the value `mission`.
5. **Human eliminated** (no base, no settler or fighter) is always a defeat. The homeless countdown (10 rounds
   without a city or settler) does not run in missions: several missions have no city.
6. **Scripted sides** (sides in `seats`) are never eliminated: `isEliminated` answers no for them. Their buildings stay
   when their last unit falls, and a side may have no units between two waves.
7. **Stars.** Read when the mission is won.
8. **Hints.** A hint is a condition, a text key and an optional place. The app shows the first hint whose condition
   holds. Hints are not saved and can be switched off.
9. **No unlocking.** Every mission of every chapter can be started at any time. The order is a recommendation (the
   lessons build on each other), so each chapter card and each chapter end has its own framing text (6.3).
10. **Rounds.** "hold to round N" is a goal that holds from the start of round N. "hold N rounds" holds when N rounds
    have passed since the stage began and the thing to hold is still so. "by round N" as a star means the win comes
    before round N ends. "round N" in the column Defeat is a limit: the end of round N without a win is a defeat (a
    `Condition` like any other). A check at round end counts for the round that just ended, for the stars
    and for `Verdict.round`. The round limit is the one exception to "defeat beats victory": it is checked after the
    goals. All round numbers are proposals.

### 6.3 Numbers and tuning values: the missions (all numbers are proposals)

Stars: the first is for winning; the two named ones are extras. "AI x/y" means level x, play style y.

#### Chapter 1: Foundations (a young realm, no historical claim)

Story: a wandering clan settles in the valley of the Aar, learns to feed itself, survives its first raid, grows up and
meets its rival, the house of Varn.

Round limits in these tables are the first draft; the missions now allow about twice as long (the code counts).

| # | Title | Teaches | Start | Opponents | Goals by stage | Defeat | Extra stars |
|---|---|---|---|---|---|---|---|
| 1 | The First Houses | found, end turn, workers | one settler, green valley | none | city; farm and lumber camp | none | by round 10; harvest at least once |
| 2 | Full Stores | upkeep, mine, city level, housing | village, little food | none | city level 3; food balance not negative | round 40 | nobody starved; 12 people (proposal) |
| 3 | Smoke in the East | wall, tower, soldiers | town without army, a pass to the east | assault | hold to round 18 | city lost | no building lost; a defensive tower standing |
| 4 | The Right Weapon | counters: pike, horse, bow | barracks, fixed stock | guards in three camps | beat camp 1; camp 2; camp 3 | no army and cannot train | lose at most 2 units; by round 15 |
| 5 | The Scholars | library, university, research | grown town | assault (small) | research 8 technologies (4 were done within 7 rounds when built) | last library lost | by round 35; two universities busy at the same time once |
| 6 | The Robbers' Keep | attack, ram, taking a tower | town with barracks | guards in a walled camp | the robbers no longer hold the keep | home city lost; round 40 | capture the keep instead of razing it; the ram survives |
| 7 | Three Neighbours | diplomacy | own town between three, clearly stronger than the first neighbour | AI easy/turtle, AI easy/balanced, AI medium/rusher | ally with one neighbour; the strong one at peace | home city lost | an alliance by round 20; never declared war on anyone |
| 8 | Across the Water | harbour, galley, exploring | coast town with library and harbour, two isles, fog, a ruin placed on the far isle | guards on the far isle | find the ruin; found a city on the far isle | no settler and cannot train | no ship lost; by round 30 |
| 9 | The Broken Realm | the drought event, market, autopilot | three run-down cities, too large an army, a drought from round 17 | assault at the border, a last raid after the drought | hold to round 21 (the drought is over); one last announced raid from the east, beaten and no enemy unit in your land | any city lost; food stock empty after round 10 | nobody starved; by round 35 |
| 10 | The Rival | everything | small map; the house of Varn starts ahead: it has a settler and double stock (level medium) | AI medium/balanced (house of Varn) | take the city of Varnheim | your first city lost | by round 60; keep all your libraries |

Briefing and first hint (the full texts live in `translations.json`):

| # | Briefing | Hint |
|---|---|---|
| 1 | "Your people are tired of walking. Find good ground and stay." | Found the city with the settler. |
| 2 | "They keep coming. Feed them and give them a roof." | Every city level needs people; housing brings them. |
| 3 | "Scouts report smoke in the east. You have a few rounds." | A wall in the pass buys time; an Architect builds a tower next to your land. |
| 4 | "Old Marshal Ida: pikemen stop riders, riders run down archers, archers thin out pikemen." | Look at the enemy before you choose. |
| 5 | "What is not written is lost," says the scribe Oren. | Research with the flask button; without a library it is forgotten. |
| 6 | "The robbers have a house. Take it." | Only a ram or a long siege opens a wall quickly. |
| 7 | "Three banners, one of them yours. Words first." | Open Diplomacy: offer an alliance and peace, and look at their offers. |
| 8 | "Beyond the water the old tales speak of a house full of knowledge." | A harbour needs sawmilling and seafaring. |
| 9 | "Your cousin ruled. Now clean up." | Rounds 1 to 3: the Autopilot takes over routine. Then: feed before you build. |
| 10 | "Varn says the valley is his. Ida says otherwise." | Choose your own way; all of it is yours now. |

Epilogue of chapter 1: "Varn lowers the banner. The valley of the Aar is yours."
Card of chapter 2: "Far from the valley, in the year 58 before our era, a Roman governor reads alarming reports."

#### Chapter 2: Caesar in Gaul (58 to 52 BC, historically inspired, simplified)

The player commands Rome. Legions are the `legionary` unit. Places and years follow Caesar's account; forces,
distances and goals are game-sized and the missions are "inspired by", not a reconstruction. The thread through the
chapter is Vercingetorix: rumoured in mission 17, named in 18, faced in 19 and 20 (see the briefings).

| # | Title | Map sketch | Opponents | Goals by stage | Defeat | Extra stars |
|---|---|---|---|---|---|---|
| 11 | Bibracte (58 BC) | hill above a road | Helvetii: assault, two columns | hold the hill to round 14; break the columns | hill camp lost | no legion lost; by round 20 |
| 12 | Ariovistus (58 BC) | plain at the foot of the Vosges | Suebi: AI medium/rusher | take his camp | own camp lost | by round 30; no rider or knight lost |
| 13 | The Sabis (57 BC) | river, woods, half-built camp | Nervii: assault from the woods | build the wall at the marked places; drive them off | camp lost | the baggage camp is still yours; a commander survives |
| 14 | The Veneti (56 BC) | ragged coast, harbours and library on both sides, their ships already afloat | AI medium/skyAndSea | build a fleet; take their harbour town | own harbour lost | sink two of their ships; by round 35 |
| 15 | The Rhine Crossing (55 BC) | broad river, one ford | Germans: guard | hold the bridgehead tower (it stands on the far bank from the start) 6 rounds; bring your units back | home bank lost | raze their outpost; by round 25 |
| 16 | Across the Ocean (55 BC) | channel, chalk coast | Britons: guard on the beach, assault inland | land 4 units; hold the beach 6 rounds | no galley left and no unit ashore | no galley lost; take their village |
| 17 | The Winter Camp (54 BC) | walled camp in woods | Eburones: assault in four waves | hold to round 24 | camp lost | wall never breached; a commander survives |
| 18 | Avaricum (52 BC) | walled town in marshland | AI medium/turtle | bring up siege engines; take the town | own camp lost; round 50 | by round 40; keep your granaries (farms) |
| 19 | Gergovia (52 BC) | steep hill fort | Arverni: guard above, assault on the flank | take the outwork; bring 6 units back to camp | camp lost, or fewer than 6 units left at any time | keep 10 units; no commander lost |
| 20 | Alesia (52 BC) | hill town inside two rings | AI medium/turtle inside, assault outside from round 10 | hold both rings to round 20; take Alesia | the city of your inner ring lost | no ring wall breached; by round 35 |

| # | Briefing | Hint |
|---|---|---|
| 11 | "A whole people is on the road with its carts. They must not reach the plain." | Fight from the hill. |
| 12 | "The legions whisper about the German giants. Lead the tenth yourself." | Riders run down archers. |
| 13 | "We were still digging when the woods began to shout." | Close the wall first. |
| 14 | "No legion can catch a sail. Build your own." | Galleys carry three units. |
| 15 | "Boats are for merchants. Rome walks across." | Leave a guard at the near end. |
| 16 | "The chalk cliffs are full of spears." | Land where the coast is flat. |
| 17 | "Ambiorix promises safe conduct. Do not trust him. And the Arverni, they say, have a young new chief." | Repair walls between the waves. |
| 18 | "Vercingetorix wanted Avaricum burned. The townspeople begged, and he gave way." | Fill the gap with a ram or catapult. |
| 19 | "Vercingetorix holds the heights and our allies waver. Know when to turn back." | The goal is to return, not to storm. |
| 20 | "He is inside. All Gaul is coming to free him." | Look outward as well as inward. |

Caesar crossed on a bridge; the game has no bridge building, so mission 15 uses a ford. A tower must touch own land, so the bridgehead tower is part of the start.

Chapter 2 is Era I and II content: missions preset the needed technologies (legions, horseback riding, seafaring,
siege engineering) and close everything later.

### 6.3a Missions after the redesign (supersedes the Caesar rows of the mission tables)

Every map is its own drawing (rivers with fords, ridges, coves, a plateau) and every Caesar mission has its own task.
Training and building are never locked (only what comes after antiquity, `antiquity`): the player may
buy their way through. New in the engine: the condition `Lasting` (holds N rounds
in a row, counter in the mission state and on the mission panel), `Spawn` on the nearest free tile of the unit's
domain, and the assault script taking the next target when the nearest has no way to it.

| # | Title | Task |
|---|---|---|
| 11 | The Grain Road | escort carts over a ford and round a ridge |
| 12 | Into the Unknown | scout three valleys in the fog, then strike |
| 13 | The Sabis | gather a scattered army against two fords |
| 14 | Sails of the Veneti | hunt squadrons in the inlets |
| 15 | Across the Rhine | raid three watch posts and get back |
| 16 | The White Cliffs | land through a gap and win a tribe over |
| 17 | Cicero's Camp | relieve a besieged camp by the short or the safe road |
| 18 | The Granaries | hold three grain fields ten rounds in a row |
| 19 | Gergovia | take the outwork and get down while the ally turns |
| 20 | Alesia | close the ring, then beat the relief army |

### 6.4 User interface and interaction

Start screen gets "Campaign". Then: chapter cards, mission list (stars), briefing (story, goals, star goals),
game. In the game a goal panel lists the stage's goals with a tick each, and one hint line below it. The end screen
shows stars, "next mission" and "again". All texts by key: `campaign:<missionId>.title|brief|goal.<id>|hint.<id>`.
Closed things are not offered (the UI asks `canBuild`/`canTrain`).

### 6.5 Computer players and AI behaviour

Each computer side of a mission is one of:

- **AI**: `level` (an `AiDifficulty` name) and `style` (a `Doctrine` name: rusher, turtle, boomer, skyAndSea, raider,
  balanced, or no style), resolved by the existing `AiSeat.resolve`, exactly as a rival of the free game.
- **Assault**: moves its units on the nearest enemy building or unit and attacks; does not build. When the way is
  walled in it attacks the wall the existing breach search names (`AiView.findBreach`; the path finder alone returns
  nothing). (Not to be
  confused with the play style "raider" of the AI.)
- **Guard**: holds its place; attacks what is in reach; does not build.

Assault and guard are `PlayerAgent`s using `AgentSession`, the path finder and the existing combat commands. The rule based AI is not changed.

A side has one seat role. A people that both guards and attacks is two sides, allied with each other and both at
war with the player (missions 16 and 19).

### 6.6 Special cases and edge cases

- A find site a mission needs is written by the start itself; random ruin placement is not used for goals.
- A goal already true when its stage starts is ticked at once. A group counts as beaten only when it has been placed
  or spawned and none of its units is left.
- Losses are counted per side and type from one typed change list (ADR-005). A unit used up by founding or building
  is not a loss. Starved units are included (the upkeep's deserter list is kept for missions too).
- A trigger whose spawn tile is taken uses the nearest free tile; with none it spawns nothing and stays fired.
- Loading a save of a mission whose definition is gone fails with a message.

### 6.7 Comparison matrix

| | Today | With this concept |
|---|---|---|
| Guided start | checklist | chapter 1 |
| Victory | conquest, research | plus staged goals in missions |
| Unlocks | technologies | plus mission locks |
| Opponents | AI level and style | plus assault, guard |
| Maps | generated, Europe | plus sketch maps |

### 6.8 Future scope

More chapters (Napoleon, the wars of Wilhelm I.); a map view for chapter choice; daily challenge built from
conditions; objectives for free scenarios ("Europe without nuclear weapons").

### 6.9 How to extend it later

A mission: one file in `game_scenarios/lib/src/campaign/<chapter>/`, its texts, one line in the chapter list. A new
kind of goal: one class implementing `Condition`. A new effect: one class implementing `Effect`. A new behaviour: one `PlayerAgent`, one `SeatRole` value and its case in the one exhaustive `scriptedAgentFor(SeatRole)` in
`agents/scripted/`; the orchestrator only calls it. Scripted sides are never written to `aiLevels`.

## 7. Visuals: mockups and screenshots

| # | Image | What it shows | Based on |
|---|---|---|---|
| 1 | diagram below | the screen flow chosen by the owner (chapter cards) | mockup |

```mermaid
flowchart LR
  Start[Start screen] --> Chapters[Chapter cards] --> List[Mission list] --> Brief[Briefing] --> Game --> End[Stars] --> List
```

## 8. Where the content of this document lives

| Looking for | Section |
|---|---|
| What was decided, when and why | 9 |
| What was considered and rejected | 10 |
| Why the software is built this way | 11 (ADRs) |
| Pictures of structure and flow | 12 |
| What is unclear | 15 |
| What reviewers found and what was done | 18 |
| What changed in this document and when | 19 |

## 9. Design decisions

| ID | Date | Decision | Rationale | Status |
|---|---|---|---|---|
| D-01 | 2026-12-23 | A mission is a `Scenario` with optional `objectives`. | one concept, one start, one lookup by id (`byId`); the scenario menu does not list missions | Decided |
| D-02 | 2026-12-23 | Screen flow with chapter cards. A map view may come later. | owner's choice | Decided |
| D-03 | 2026-12-23 | For missions, the scenario concept's D-03, D-08, R-04, its constraint C-01 and its principle 3 ("no file under `agents/` changes") are lifted. Scenarios without objectives stay as decided there. | a campaign needs them | Decided |
| D-04 | 2026-12-23 | Locks are part of the definition, read by the research rules, and bind the mission side only. | one source; the AI cannot be blocked | Decided |
| D-05 | 2026-12-23 | Goals, defeat and stars are `Condition` objects. | one vocabulary | Decided |
| D-06 | 2026-12-23 | Evaluation lives in `rules/objectives/`, not in the kit. | C-02, C-03 | Decided |
| D-07 | 2026-12-23 | No peoples, supply, carry-over, plug-in system or data format. | owner: do not over-engineer | Decided |
| D-08 | 2026-12-23 | Mission maps are character sketches, a `SketchWorld` that also gives the ground of each tile. | exact, readable, reviewable maps | Decided |
| D-09 | 2026-12-23 | Neighbours use the normal AI with level and style; no scripted diplomat. | reuse, less code | Decided |
| D-10 | 2026-12-23 | 20 missions: Foundations and Caesar in Gaul. | owner asked for 20 with historical flavour | Decided |
| D-11 | 2026-12-23 | The owner approves building the whole plan once the concept is reviewed and merged. | owner | Decided |

## 10. Alternatives considered

| ID | Alternative | Why it was considered | Why it was not chosen |
|---|---|---|---|
| A-01 | Separate package `game_missions` | strict separation | two catalogs, two ways; the core needs an interface and registration anyway (replay calls `finishRound`) |
| A-02 | Composable rule modules for all games | one path only | large rework of the free game; the AI reads the research victory directly; ordering between modules |
| A-03 | One trigger engine for everything | very flexible | goals need to be shown and counted; opponents are not triggers |
| A-04 | Missions as JSON | editor later | a codec per condition with no user today |
| A-05 | All definitions inside the saved state | no lookup table | same codec cost; checksums grow |
| A-06 | Tile overrides on a blank world for maps | no registration | water kind and relief would not match the tiles |

## 11. Software architecture

### 11.1 Components and responsibilities

| Component | Where (`game_core/lib/src` unless said) | Responsibility |
|---|---|---|
| `Objectives`, `Stage`, `Trigger`, `Condition`, `Effect` | `rules/objectives/` | definition types and their evaluation |
| `ObjectiveRules` | same | the two hooks: after a command, at round end |
| `ObjectiveLibrary` | same | id to `Objectives`; filled once by the content package |
| `GameChanges.between(before, after)` | `rules/` | typed list of destroyed, captured, died; extracted from `GameEventLog.describeChanges`, which then only formats it |
| `ObjectiveState`, `SeatRole` | `models/game/` | data in `ScenarioState` |
| `isGameOver`, `winnerIds`, `victoryKind`, `isEliminated`, `withHomelessTracked` | `models/game/game_state.dart` | read the verdict; scripted sides stay; no homeless countdown in missions |
| `AssaultAgent`, `GuardAgent` | `agents/scripted/` | behaviour of scripted sides |
| agent choice | `agents/turn_orchestrator.dart`, `runAiPlayersSteps` | a side with a seat role gets its scripted agent (the state is known there; the factory only gets an id) |
| `PlacedStart`, `PlacedPlan` | `scenario/` | a third `StartKind`; reuses `Seat` (level, style), player creation, `AiSeat.recordIn`, the handicap step and the research seeding of the circle start; `CityBuilder`'s place and level helpers are extracted, not copied |
| `EventRules.start(state, kind, player, rounds)` | `rules/event_rules.dart` | the activation step extracted from the planned event path, used by it and by the event effect; checked in stage 1 to work with random events off |
| start stock and side ids | `PlacedPlan` | each side names its start resources (default: the free game's); a side's id is the faction id of `Alliance` and `War`, so `_relate`, `factionOf` and `_seedResearch` are called unchanged |
| `_seedResearch` | `scenario/scenario_start.dart` | takes a set of technology ids besides whole eras |
| ground layer | `game_world`: `WorldSource.ground`; `models/map/tile_map.dart` | a world may name each tile's type and resource; the generator then does not invent one |
| `SketchWorld`, `Maps.register(id, source)` | `game_world` | a world from character rows; outside its frame is sea; no random fish; a registered map counts as built in (`isBuiltIn`), so `ensureLoaded` reads no file |
| missions, `Campaign` | `game_scenarios` | content only; missions are **not** in `ScenarioCatalog.all` (the scenario menu lists that), `byId` searches both |
| screens, progress store, `VictoryKind.mission` on the end screen | `flutter_app` | presentation only; no setup screen for missions (`SetupPolicy` fixes all); first-steps list off in missions |

The switches over the sealed `StartKind` and `StartPlan` get a case each (scenario, scenario start, game starter, setup screen).

### 11.2 Data model and persistence

```dart
final class ScenarioState {   // exists; regions becomes optional (GameState.regionLayer already handles null)
  String id; String? regions; Map<String,String> factionOf; int? allianceLimit;
  Map<String, SeatRole> seats;      // new, empty = absent in JSON
  ObjectiveState? objectives;       // new, absent for scenarios and the free game
}
final class ObjectiveState {
  String side; String stage; int since;              // mission side, current stage, round it began
  Map<String, Map<String,int>> lost;                 // side -> unit or building type -> count
  Set<Counter> done;   // things that happened once: harvested, ruinFound, warDeclared, unitStarved, twoUniversitiesBusy
  Set<String> fired;                                 // triggers already fired
  Map<String, List<String>> tags;                     // unit groups, also filled by the spawn effect
  Verdict? verdict;                                   // won, round, stars
}
```

Buildings are named by their place (they do not move). All maps and sets are written sorted, because the determinism
checksum hashes in order. Locks are not saved (they are part of the definition). Progress (app): mission id to best
star count, in the existing settings store.

`GameState.fromJson` and the start check that a mission's definition is registered and has the saved stage, and throw
otherwise. A check inside a command would be swallowed: the orchestrator catches what an agent throws.

### 11.3 Interfaces and commands

```dart
abstract interface class Condition { bool holds(ObjectiveView view); }
abstract interface class Effect { GameState apply(ObjectiveView view); }
final class Goal { String id; Condition when; }          // shown with text goal.<id>
final class Trigger { String id; Condition when; List<Effect> then; }
final class Stage { String id; List<Goal> goals; List<Trigger> triggers; }
final class Objectives {
  List<Stage> stages; List<Condition> defeat; List<Goal> stars; Locks locks; List<Hint> hints;
}
```

`ObjectiveView` gives a condition the state and the objective state. `Locks` is three sets (building types, unit types,
technology ids). `Hint` is a condition, a text key and an optional position. Level and style of an AI side are the
existing `AiDifficulty` and `Doctrine` names, resolved by `AiSeat.resolve` (scenario concept). No new player commands.

Where the two hooks sit is fixed:
- **command hook**: in `CommandExecutor`, after `EventRules.afterCommand` and **before** `_bordersSettled`, so that a
  war or peace effect settles borders and drops the path memo like any command;
- **round hook**: in `TurnService.finishRound`, after `nextTurn().withoutEliminatedAssets()` and before
  `FogRules.endOfRound` and `withRoundStats`; a diplomacy effect there also runs `TerritoryExpulsion.settle`. Its `before` is the state `finishRound` was called with, so
  tower fire is included, and it gets the upkeep's deserter list, which `finishRound` then collects for missions too and
  not only while the event log is on.

Both return at once when `scenario?.objectives` is null.

### 11.4 Determinism, performance and platform constraints

- Conditions and effects are pure; no randomness. New unit ids come from `GameRng` like any training.
- Without objectives the hooks cost one null check.
- Replays run `finishRound` and the recorded commands, so they pass through the same hooks.
- Scripted agents keep no memory; everything is read from the state (agents are recreated after a load).

### 11.5 Architecture decision records (ADR)

#### ADR-001: Definition is code, state is data
- **Status**: Accepted
- **Date**: 2026-12-23
- **Context**: saves must stay small and loadable.
- **Decision**: the state holds ids, counters and verdict; the definition is looked up by scenario id.
- **Consequences**: a changed mission can change the outcome of an old save; a missing one must fail loudly.
- **Alternatives**: A-05.

#### ADR-002: A lookup table filled by the catalog
- **Status**: Accepted
- **Date**: 2026-12-23
- **Context**: static rule functions and replays have no provider.
- **Decision**: `ObjectiveLibrary` and the sketch worlds (`Maps.register`) are filled once by `Campaign.install()`: in `main.dart` and `main_3d.dart` before `runApp` (saves are loaded with `GameState.fromJson` from several screens and by the replay), and in tools and tests. `backend_service` does not know missions; loading one there fails.
- **Consequences**: one global, written once and only read afterwards; tests reset it (risk K-06).
- **Alternatives**: passing the definition through every call; rejected, `finishRound` and the command executor are static and used by replays.

#### ADR-003: Scripted sides are `PlayerAgent`s chosen by seat role
- **Status**: Accepted
- **Date**: 2026-12-23
- **Context**: some sides must behave predictably.
- **Decision**: the orchestrator's agent choice reads `seats`.
- **Consequences**: no change in the rule based AI.
- **Alternatives**: scripted moves inside triggers; rejected, a second way to move units.

#### ADR-004: One gate for locks
- **Status**: Accepted
- **Date**: 2026-12-23
- **Context**: player, autopilot and UI must agree.
- **Decision**: the research rules read the locks of the mission from the library, for the mission side.
- **Consequences**: the UI hides nothing on its own.
- **Alternatives**: hiding in the UI only; rejected, the autopilot and the commands would ignore it.

#### ADR-005: One typed change list
- **Status**: Accepted
- **Date**: 2026-12-23
- **Context**: the event log already works out what was destroyed, captured or killed, but returns text.
- **Decision**: extract `GameChanges.between` and use it for the log and for the objective counters.
- **Consequences**: the log's output must stay unchanged; units used up by a command are marked as such.
- **Alternatives**: a second comparison in the objective rules; rejected, duplicated logic.

### 11.6 Layering and the import rules

Unchanged rules (C-02, C-03). `rules/objectives` uses models, rules, commands and services as `rules/` already does.
No new folder edge.

## 12. UML and other diagrams

### 12.1 Overview

See 6.1.

### 12.2 Structure

```mermaid
classDiagram
  Scenario --> StartKind
  StartKind <|-- CircleStart
  StartKind <|-- SiteStart
  StartKind <|-- PlacedStart
  Scenario --> Objectives : optional
  Objectives --> Stage
  Stage --> Goal
  Stage --> Trigger
  Goal --> Condition
  Trigger --> Condition
  Trigger --> Effect
  PlayerAgent <|-- AssaultAgent
  PlayerAgent <|-- GuardAgent
```

### 12.3 Behaviour

```mermaid
sequenceDiagram
  participant P as Player or AI
  participant X as CommandExecutor
  participant O as ObjectiveRules
  participant T as TurnService.finishRound
  P->>X: command
  X->>O: afterCommand(before, after, command)
  O-->>X: state with counters, stage, verdict
  P->>T: end turn
  T->>O: endOfRound(before, after)
  O-->>T: spawns, stage, verdict
```

### 12.4 Life cycle

```mermaid
stateDiagram-v2
  [*] --> Stage1
  Stage1 --> StageN : all goals hold
  StageN --> Won : all goals of the last stage
  Stage1 --> Lost : a defeat condition
  StageN --> Lost : a defeat condition
```

### 12.5 Logic of one check

```mermaid
flowchart TD
  A[verdict set?] -->|yes| Z[stop]
  A -->|no| B[count losses and actions] --> C[fire triggers] --> D{defeat?}
  D -->|yes| L[lost]
  D -->|no| E{all goals?}
  E -->|yes, last stage| W[won + stars]
  E -->|yes| N[next stage]
  E -->|no| R{round limit passed?}
  R -->|yes| L
  R -->|no| Z
```

## 13. Impact analysis

| Area | Impact | Action needed |
|---|---|---|
| Game rules | locks, game over, elimination of scripted sides | small hooks, tests |
| Computer players / AI | rule based AI unchanged; the orchestrator picks scripted agents for seat roles | tests for the choice |
| Saves and migration | new optional fields | round-trip tests |
| Replays, determinism | same hooks | replay test per mission type |
| Backend / multiplayer | none | compile check |
| UI and rendering | campaign screens, goal panel, end screen | widget tests |
| Balance | 20 new setups | human playtests |
| Performance | one check per command in missions only | none |
| Documentation and tests | this concept, mission tests | |

## 14. Risks and mitigations

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| K-01 | Missions not winnable or far too easy | high | high | automatic reachability tests; numbers in one file per mission; playtests |
| K-02 | The full AI behaves oddly on small maps | medium | medium | simple roles where possible; the per-mission test of section 17 |
| K-03 | The load path ignores sketch maps | medium | high | one install call; save and load test |
| K-04 | Parallel work on `main` | high | medium | small pull requests, rebase often |
| K-05 | Chapter 2 texts wrong on history | medium | low | "inspired by", simple claims only |
| K-06 | The registry of ADR-002 is forgotten in one entry point | medium | high | fail loudly (N-04); a test per entry point |

## 15. Open questions

| ID | Question | Options | Recommendation | Needed by | Status |
|---|---|---|---|---|---|
| Q-01 | German texts now? | now / with the app's German | with the app's German | release | Open |
| Q-02 | Difficulty choice per mission? | none / easy-normal | none in version 1 | after playtests | Open |

## 16. Implementation plan

| Stage | Scope | Exit criteria | Must not change | Depends on |
|---|---|---|---|---|
| 1 | objective types, state, hooks, locks | unit tests; determinism identical; `flutter_app` compiles (`game_over_3d.dart` gets its `mission` case here) | free game | concept merged |
| 2 | `SketchWorld`, `PlacedStart`, scripted agents, AI seats per side | tests; a sample mission runs; every `StartKind` and `StartPlan` switch in `game_core` and `flutter_app` has its case | existing scenarios | 1 |
| 3 | missions 1 to 10 | reachability and smoke tests | | 2 |
| 4 | campaign screens, goal panel, hints, progress | widget tests; played in the browser | other screens | 3 |
| 5 | missions 11 to 20 | as stage 3 | | 4 |

**Approval gate.** Go: 2026-12-24, the whole plan: approved in advance by the owner (D-11), effective with the merge of
this concept after the reviews of section 18.

**Pull requests**: one per stage. Feature flags: none; the campaign is a new menu entry. Rollback: revert the menu entry.

## 17. Test and validation plan

- Unit tests per condition, effect, agent and hook.
- Determinism: `tool/determinism_check` unchanged; a mission played twice with seeded ids gives the same state.
- Per mission (one parametrised test): builds, names only known texts, runs to its round limit plus 5 without error,
  each defeat is reachable, save and load keep the objective state.
- Proof that a mission can be won. Missions with scripted opponents only, and mission 7 (diplomacy): a **winning command
  list** run through `executeCommand` and `finishRound` and replayed. Missions against the full AI (10, 12, 14, 18,
  20): the rule based agent plays the mission side through `TurnOrchestrator` (locks bind it) and wins before the round
  limit with seeded ids. If mission 7 has no stable list, its goal becomes "a pact with one neighbour, no war at
  round 25" (proposal).
- UI: widget tests for the screens; screenshots on phone width.
- Acceptance: a new player finishes missions 1 to 3 without outside help (human playtest, not automated).

## 18. Review log

| Date | Reviewer | Scope | Finding | Resolution |
|---|---|---|---|---|
| 2026-12-23 | AI review 1, general and storytelling | whole document | approval gate and unlock rule contradict themselves | fixed (16, 6.2 rule 9) |
| | | | missions 15 and 16 invented a fortress and a hill fort | rewritten; bridge limitation stated |
| | | | armies called "raiders", name collision with the play style | role renamed to assault |
| | | | finale easier than mission 7; repetitive stars | mission 10 medium; stars varied |
| | | | briefings and hints missing for chapter 2; no thread | added; Vercingetorix as thread |
| | | | terms and types undefined; round limit not a rule | glossary, 11.3, 6.2 rule 10 |
| | | | stringly typed counters duplicating statistics | enum; reuse `Player.losses` |
| | | | global registry risk; TOC; unsourced claim | ADR-002, K-06, TOC, appendix reworded |
| | | | stars used by the named games (unsourced) | claim removed |
| 2026-12-23 | AI review 2, general and storytelling | whole document, spot checks in code | status wording; "equal start" false at level medium | fixed |
| | | | goal of mission 7 contradicts its star; vague goals in 9, 16, 19, 20; round vocabulary | fixed (6.2 rule 10, tables) |
| | | | unit names not those of the code; wrong style for a fleet | glossary, names, skyAndSea |
| | | | thread and chapter bridge missing from the texts; Avaricum loose | texts added |
| | | | passive role unused; single side game over; ADR form | role removed; rule 4; ADRs in template form |
| 2026-12-23 | AI architecture review, round 1 (against code at f864e99a) | design and missions | M1-M2 cached game over, homeless countdown | rules 4 and 5 |
| | | | M3-M5 research lost without library; no exact terrain; no registration path | rule 1; ground layer; `Maps.register`, `Campaign.install` |
| | | | M6-M7 failures swallowed; hook order | load check; 11.3 |
| | | | M8-M9 state too weak; second change detection | 11.2; ADR-005 |
| | | | M10-M11 missions against rules; no breach behaviour | 6.3; `findBreach` |
| | | | M12 lifted decisions incomplete | D-03, section 13 |
| | | | S13-S18 reuse seats, menu, research victory, locks, setup, winning tests | 11.1, rules 2 and 4, 17 |
| 2026-12-23 | AI architecture review, round 2 | changes of round 1 | scripted sides would lose buildings; mission 5 star unreachable | rule 6; star reworded |
| | | | counters, round limit order, lock wording, two-role peoples, empty groups, registered maps | fixed as proposed |
| 2026-12-24 | AI architecture review, final (against code at f864e99a) | whole design | stage 1 would not compile; round hook missed tower kills | section 16; 11.3 |
| | | | random events left on; locks could not give a reason | rules 1 and 2; `EventRules.start` |
| | | | no start stock; seat roles and layering; command lists brittle against the AI | 11.1, 6.9, section 17 |

## 19. History

| Date | Change |
|---|---|
| 2026-12-24 | Final architecture review: build order, tower kills, random events off, lock reasons, start stock, proofs. |
| 2026-12-23 | Architecture review, round 2: scripted sides never eliminated, round limit order, counters, waves. |
| 2026-12-23 | Architecture review, round 1: hooks, game over, research without library, ground layer, change list, mission fixes. |
| 2026-12-23 | Second review: status wording, round vocabulary, unit names, goals of missions 7, 9, 15, ADR format. |
| 2026-12-23 | First review: unlock and gate rules, chapter 2 rewritten, briefings and hints, glossary, typed counters. |
| 2026-12-23 | Document created. |

## 20. References

- Code: see 2.1.
- Related docs: `docs/concept/scenario_engine`, `docs/i18n.md`.
- External: Caesar, *Commentarii de Bello Gallico* (books 1 to 7) for places and dates.

## 21. Appendix

Genre notes behind the choices: standalone missions with preset starts and special goals are the common pattern
(for example Age of Empires II campaigns and Wargroove). Stars for extra goals are a design choice of this concept.

## Checklist for new chapters

Learned from playing and reviewing the first two chapters. Go through it for every new mission.

**The player knows what to do**
- A place to reach is visible on the map: a building that fits the story (fortress, camp, town, harbour), not an
  invisible area.
- Briefing or hint say where it is and why one has to go there.
- No compass words (north, east ...): the map lies at an angle on the screen. Name what one sees ("beyond the
  mountains", "over the ford", "the right post": map north is up right on screen, map east down right).
- The goal area sits tightly around its building, so arriving means arriving there.
- The text names things as the player sees them ("carts, your four farmers"), and says what loses the mission.
- A hidden goal is fine only where searching is the task, and the text says so.

**Every mission is its own**
- Its own drawn map and its own task; no run of "beat the enemy".
- A small twist or decision (ambush, ally changing sides, second front).

**No shortcuts, no traps**
- Do not lock training, research or buildings to force a solution: the player may buy their way through. Plan the
  enemy strength with that in mind.
- Without a city nobody can bring food in: the start stock must feed the army to the round limit.
- Round limits are generous: they end a stalled game, they do not push a careful player. Speed is what stars are for.
- "Get back" goals also require that nobody is left behind.
- A briefing that promises pressure has it: a player who only waits loses before the round limit.
- Every bonus star can really be earned (goals are checked after every command).
- Rings and barriers are closed: test that no path leads through.

**Proof**
- A scripted player wins every mission, waiting wins none.
- Play each mission once in the app: can a newcomer tell where to go from the first screen?
