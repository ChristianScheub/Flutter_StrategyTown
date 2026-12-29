# Campaign of lives: ten chapters, each a commander's life


> Since the [central AI](../central_ai/ConceptCentralAi.md) the computer sides of a mission are no longer scripted: the computer players play them
> (`directed(...)` in `mission_kit.dart`) under the orders of the mission, and `agents/scripted/` is gone. Where this document speaks of
> scripted sides or of the roles `guard` and `assault`, it describes the state before that.

> **ACCEPTED**: go of the owner on 2026-12-25 (section 16). The engine part is being built; the campaign screens are built as agreed with the UX expert (6.4).

| | |
|---|---|
| **Status** | Accepted |
| **Created** | 2026-12-25 |
| **Last updated** | 2026-12-25 |
| **Implementation** | planned now: stages in section 16 |
| **Scope** | scenario content, scenario engine (objectives, computer sides of missions), campaign screens |
| **Related** | [Campaign mode](../campaign/ConceptCampaign.md) (its new-chapter checklist is binding), [scenario engine](../scenario_engine/ConceptScenarioEngine.md), [building blocks](building_blocks.md), [chapters](chapters/) |

## Table of contents

1. [Summary](#1-summary) · 2. [Background](#2-background-and-motivation) · 3. [Goals](#3-goals-non-goals-constraints-and-principles) · 4. [Requirements](#4-requirements) · 5. [Glossary](#5-glossary) · 6. [The concept](#6-the-concept) · 7. [Visuals](#7-visuals-mockups-and-screenshots) · 8. [Where to look](#8-where-the-content-of-this-document-lives) · 9. [Decisions](#9-design-decisions) · 10. [Alternatives](#10-alternatives-considered) · 11. [Architecture](#11-software-architecture) · 12. [Diagrams](#12-uml-and-other-diagrams) · 13. [Impact](#13-impact-analysis) · 14. [Risks](#14-risks-and-mitigations) · 15. [Open questions](#15-open-questions) · 16. [Implementation plan](#16-implementation-plan) · 17. [Test plan](#17-test-and-validation-plan) · 18. [Review log](#18-review-log) · 19. [History](#19-history) · 20. [References](#20-references) · 21. [Appendix](#21-appendix)

## 1. Summary

### 1.1 In short

Ten chapters, each the life of one commander and one step towards the present: ten missions that end in a great battle in
three acts. Chapter 1 stays; Caesar is rebuilt as a life; chapters 2, 3 and 5 to 10 are new. Every chapter starts in its
own era with research, cities and army ready, and every mission can be played at once. The scenario engine learns three
things: orders for the computer sides of a mission, a few more conditions and effects, and the breaking of an army.
The free game does not change.

### 1.2 In plain words

A mission today says who stands where and what the goal is; a computer side can only stand guard or storm the nearest
enemy. For battles with a plan, the mission file also gets a list of orders such as "this group holds here until round 9,
then attacks". Orders read only the state of the game, so a saved game plays on unchanged. A great battle is three
stages of the same mission: deploy, fight, decide; an army breaks when its general falls or half its men are gone.

## 2. Background and motivation

### 2.1 Current state

Checked in the code on 2026-12-25.

| Piece | Where | What it does today |
|---|---|---|
| Missions | `packages/game_scenarios/lib/src/campaign/` | two chapters, 20 missions: a sketch map, placed sides, objectives |
| Goals, triggers, stars | `packages/game_core/lib/src/rules/objectives/` | stages, conditions, `Spawn`, `SetRelation`, `Give`, `StartEvent` |
| Computer sides of a mission | `agents/scripted/scripted_agents.dart` | roles `guard` and `assault`, no memory |
| Campaign screen | `flutter_app/lib/screens/start/campaign_screen.dart` | one card per chapter, missions in a list |
| Stars | `flutter_app/lib/services/settings_service.dart` | best stars per mission id |

### 2.2 Problem

The owner: missions should tell the lives of commanders, each chapter ending in a great battle, not small skirmishes like
today. The computer sides cannot follow a plan, and the Caesar chapter has ten unrelated episodes of Gaul only.

### 2.3 Why now

The owner gave the go for design and construction (2026-12-25).

## 3. Goals, non-goals, constraints and principles

**Goals**

- Ten chapters, ten missions each, in the order of history.
- A great battle as the finale of chapters 2 to 10, growing to 60 against 80 units and more.
- Engine extensions that every chapter shares.

**Non-goals**

- No supply system, no morale values, no trenches as terrain, no undo of turns, no unlocking of missions.
- No change to the free game, its computer players or the capital rule.
- No new unit types unless a chapter shows it cannot work without one.

**Hard constraints**

| ID | Constraint | Source |
|---|---|---|
| C-01 | The computer players of the free game play exactly as before (determinism check green, no `game-change`) | repository rule |
| C-02 | New texts in `translations.json`, `en` and `de` | CLAUDE.md |
| C-03 | Screen and text changes only after the UX expert agrees | CLAUDE.md |
| C-04 | A save of a mission loads and plays on | campaign concept |
| C-05 | Every mission is proven by a test player; waiting never wins | campaign checklist |

**Guiding principles**

1. Extend the scenario engine; no second system.
2. An order or condition is a function of the saved state.
3. A mission stays one data file.

## 4. Requirements

| ID | Requirement | Priority | Source |
|---|---|---|---|
| R-01 | A computer side of a mission can follow orders per tagged group, switched by conditions | MUST | D-03 |
| R-02 | An army breaks when its general falls or half of it is gone; the rest flees | MUST | owner |
| R-03 | The great battle has three acts with an allied army | MUST | owner brief |
| R-04 | Each chapter starts directly in its era with research, cities and army: every mission has research and army; at least three missions of each chapter, its finale among them, give the player a city | MUST | owner, D-10 |
| R-05 | Finished stars survive the rebuild of Caesar where the mission survives | SHOULD | D-06 |
| R-06 | A save of a removed mission gives a clear message | MUST | D-07 |
| N-01 | A round of a finale stays usable on a phone: the computer turns of a finale take under 3 s in the release web build with the CPU slowed 4 times (proposal) | MUST | |
| N-02 | No new saved fields | SHOULD | D-04 |

## 5. Glossary

| Term | Meaning |
|---|---|
| Chapter | ten missions about one life |
| Great battle | a mission in three acts; a chapter may have more than one |
| Finale | the last mission of a chapter, always a great battle |
| Order | what a group of a computer side does while a condition holds |
| Army breaks | the rest of an army flees and leaves the map |

## 6. The concept

### 6.1 Overview

| # | Chapter | Finale | Start era |
|---|---|---|---|
| 1 | Foundations (exists; only checked for fit) | | I |
| 2 | Alexander | Hydaspes | I |
| 3 | Hannibal | Cannae | I |
| 4 | Caesar | Munda | I |
| 5 | Genghis Khan | the Indus | II |
| 6 | Frederick the Great | Leuthen | III |
| 7 | Napoleon | Waterloo | III |
| 8 | The First World War (Foch) | the offensive of 1918 | IV |
| 9 | The Second World War (Eisenhower) | Normandy | V |
| 10 | Modern (an invented commander) | the decisive battle | VI |

Chapter 1 has no chapter file. Each chapter from 5 on needs its reviews (story, history, checks) before it is built. The eras are the plan; each chapter file fixes its own. The antiquity chapters use technologies up to era II (6.3). The missions, story and numbers of each chapter are in
`chapters/NN-name.md`.

### 6.2 Rules

**Orders.** A mission may list orders for its computer sides. For each unit the first order whose side, group and
condition match applies; without one the side's role (`guard` or `assault`) applies. A side chooses the orders of its
units once, at the start of its turn (a condition that becomes true during the turn counts from the next); where a
ward or a target stands is looked at when the unit moves. An area is a
rectangle of tiles. An order does not break walls: a unit without a way stays where it is, and a mission that needs a
wall broken leaves that group to the `assault` role. `Protect` looks for its ward (the first living unit of the group in
the order of placement) at each unit's move.

| Order | Behaviour |
|---|---|
| `Hold(area)` | move into the area, then stand and attack what is in reach |
| `Advance(area)` | attack what is in reach, else move towards the area; also for unarmed units (carts) |
| `Protect(group)` | keep within reach of the first living unit of a group of its own side, attack what is in reach |
| `Flee(area)` | move towards the area without attacking (with a later order: a feigned flight) |
| `Assault` | storm the nearest enemy, breaking walls, as the `assault` role does (for one group of a `guard` side) |

A role never starts a move later: a side that moves in a given round, arrives or wakes is written as an order with `when`
(or a `Spawn`). Unarmed units move only by an order.

**New conditions and effects:** `GroupIn(groups, area, min)`, `GroupLeft(groups, min)`, `GroupBroken(groups, fewerThan)` (false while a group was
never placed or spawned), `Fired(trigger)`, `InStage(stage)`, `ChangeSide(side, to)` (the side takes over every
relation of `to`, and is allied with it), `Rout(groups)`. A unit has one tag, so these take a set of groups ("the army"
is its wings and general together).

**Mission-wide triggers.** `Objectives.triggers` are checked in every stage, after the stage's own, so an army can break
in any act.

**Shipped missions keep their ids.** A save stores the map id and the stage ids. A change to a shipped mission that
touches its map, stage ids, trigger ids or tags, or adds orders or triggers that act on a running game, needs a new
mission id.

**Army breaks.** A mission-wide trigger "general beaten or fewer than N left" (id `break`) with the effect `Rout`: the
remaining units of the groups, and what they carry, leave the map. It can happen in any act. The break satisfies only the goals
about the broken army (`AnyOf([goal, Fired('break')])`); a goal about a place, a unit of the player or another army still
has to be reached. Defeat conditions are the mission's, so they hold in every stage. A trigger that spawns enemies holds
only while it has not (`Not(Fired('break'))`). A trigger with a `warning` checks this only when it gives notice: a
notice is not taken back, so enemies announced before the break still arrive. A mission that must not let them come
gives no warning to a group that may be announced just before the break, or routs it again with a later trigger. A mission may keep a last goal on purpose (take the camp). The groups of
the break name no late reinforcements. A test breaks an army in act 1. `Rout` works on computer sides with a role only. It counts as
beaten for goals, not as a loss for stars.

**Computer sides in later eras.** A scripted side can be given technologies (and then needs a library). Its stock is
large enough that it cannot starve before the round limit.

**Three acts.** Stage 1 deploy (reach a landmark the player can see, a building or a piece of terrain the text names,
with named groups, or a round passes), stage 2 battle (the orders of the
enemy act by section; an allied side fights with its own orders), stage 3 decision (flank attack, fallen general or
reinforcements), then the army breaks.

### 6.3 Numbers and tuning values

Locks: only technologies of eras after the chapter's era; training and building stay open. The antiquity chapters (1 to 4) lock what is after era II, as the campaign does today: pikemen, elephants, catapults and rams are researched in era II. Food of a scripted side:
99999 (proposal), so it never starves. Elephants are `warElephant`. Every mission's chapter file states its defeat conditions (the round limit is one), goals and two bonus stars. Where the
player cannot train, a defeat by losses strikes as soon as fewer units are left than a goal asks to bring home (else the
mission is a dead end); the margin is in the starting strength above that number. Waiting wins nothing: the existing test plays every mission to its round limit plus
five rounds without a command of the player and asserts that it is not won.

Armies (proposal): 10 to 20 a side at the start of a chapter, 60 against 80 or more in finales. Army breaks at half of the
army or at the general's death (owner). Maps up to about 48 x 32 (proposal). Round limits generous, as today.

### 6.4 User interface and interaction

Three screen flows were drawn (section 7) and judged by the UX expert. The coordinating session first chose the
expert's combination (D-09); then **the owner decided** (D-11): the chapter choice by swiping and the road of missions of
flow B, the rest as recommended, with the coordinator's changes. The UX expert agrees with conditions.

- **Chapters:** pages to swipe, **[list of all chapters] [chapter 1 … 10]** (owner). The screen opens at the last opened
  chapter card (the first time: chapter 1), never at the list. The list is page 1: rows of at least 48 dp with a sign and
  a word for open, in progress and done, the current chapter marked and in sight; a tap jumps to that card. The last opened chapter is marked with a word ("Last played"), not only a colour. On the list page there is no list
  button, only the arrow forward. The peeking cards show the chapter's number and name. The list does
  not count as a chapter (the counter says 1 to 10, the list has its own list sign). The counter "4 of 10" is a button
  that goes to the list (in landscape it reads "All chapters · 4 of 10"), so the list is not found by swiping only; on
  chapter 1 it peeks out on the left and the arrow leads there. Neighbour cards peek out at least 24 dp; arrows are
  buttons of at least 48 dp with names for screen readers. Back from a card goes to the list only if the player came from
  it, else to the start menu. On large text and in landscape list and card content scroll, buttons stay; vertical
  scrolling and horizontal swiping do not disturb each other.
- **Missions:** a road, its line joining the circles in a zigzag, vertical in both orientations, scrolling with a mark, at the current mission; the name beside each
  circle (at most two lines), circle and name one target of at least 48 dp; states not by colour alone; the finale marked
  with a sword and "Great battle". Portrait: "Briefing" fixed at the bottom. Landscape: the road on the left, the chosen
  mission with "Briefing" on the right. From font scale 1.35 the zigzag may become a straight line. With reduced motion
  nothing glides. Back goes one level up.
- **Briefing:** full screen; "How to win" (with the rule of fleeing and the defeat conditions, for all acts) above the story, the map right below it
  (a still picture from the mission data, no enemies under fog); it scrolls, "Start mission" stays. In landscape two
  columns that scroll on their own: how to win and lose on the left; map, bonus stars and story on the right. Wherever
  campaign text scrolls, the scroll mark has a strip of its own below it.
- **Battle:** an act panel, open at most 25 % of the height in portrait and 45 % in landscape, scrolling; closed it
  still shows one line with the open goal ("Act 2 · Hold the ring · Enemy 41/58", "Feind 41/58"); a goal tap moves the
  camera so that neither the goal nor the general is under the panel; a tap on a goal moves the camera there and the goal is marked on the map; the round limit only in
  the open panel (with a warning shortly before it); the fleeing rule in words and the general marked on the map. The
  enemy strength is shown only in missions without fog (finales have none).
- **Act panel over the map:** in landscape it ends above the bottom bar and scrolls (the same must hold for today's
  mission panel, which the bar covers at 844x390).
- **A new act:** once as a full screen (built from the era stamp) that names what changed and the new goal, after the
  enemy's turn, never in the middle of it.
- **The army flees:** a message that blocks nothing, naming its cause (general fallen, or too few left).
- **End:** menu, results, next mission. After mission 10: the chapter's epilogue on this screen, "Next chapter" and
  "Menu"; there is no epilogue screen of its own.
- All chapters and missions are open. Targets at least 48 dp, text at least 12 sp, stars and win or loss not by colour
  alone. No time line and no pictures per chapter.

Before the merge of screens: real screenshots at 390x844, 844x390, 800x330 and 360x640 with font scale 1.3 and 2.0 in
`en` and `de`.

A mission with an army that breaks or with acts is added to `campaign.dart` only when the message the player sees for it
(agreed with the UX expert) is in the same pull request.

**Late chapters (D-15).** Triggers (`Spawn`, `SetRelation`, `ChangeSide`, `Rout`, `StartEvent`) and conditional orders
give arrivals, betrayals, ambushes, flights and events in the middle of a fight. Changing the map (a bridge blown, a
building placed or removed by a trigger) is not there; a chapter that needs it asks for that effect.

### 6.5 Computer players and AI behaviour

Orders replace nothing of the free game's computer players. A rival (a full computer player) in a mission is unchanged.

### 6.6 Special cases and edge cases

- A group with no living unit: its orders match nobody.
- `Protect` without a living ward falls back to the role; the ward does not guard itself.
- Orders also move unarmed units (carts); the role alone moves only fighters, as before.
- A holding group can be shot down from range: a chapter adds "once it has lost N, assault".
- A content test checks every mission: each order names a side with a role, every group is placed or spawned, every
  `Fired` and `InStage` names a real id, and trigger ids are unique across stages and the mission.
- A save of a removed mission: the map is read first and would fail as "map not loaded". The scenario id is checked
  before the map, a typed error is thrown and the app says that the mission was rebuilt (text with the UX expert).
- Orders and air units: scripted sides do not manage fuel; enemy planes stay `guard` next to an airfield.
- A rout of the player's own side is not offered.

### 6.7 Comparison matrix

| | Today | With this concept |
|---|---|---|
| Chapters / missions | 2 / 20 | 10 / 100 |
| Computer behaviour | guard, assault | plus orders by group and condition |
| End of a battle | hunt the last unit | army breaks |

### 6.8 Future scope

A second human side; computer landings by ship; a terrain bonus.

### 6.9 How to extend it later

A mission is one file and one line in `campaign.dart`; a new order is a class in `orders.dart` and a case in the scripted
agent; a new condition or effect is one class.

Research behind the chapters: `research/` (00-arc, 02 to 10).

## 7. Visuals: mockups and screenshots

Mockups drawn by `analysis/mockups.py` (not screenshots of the app). Each image shows one flow: chapters, missions,
briefing, great battle, end.

| # | Image | What it shows |
|---|---|---|
| A | `images/flow-a-portrait.png`, `images/flow-a-landscape.png` | time line of chapters, mission list, briefing sheet, act panel with the enemy army's strength |
| B | `images/flow-b-portrait.png`, `images/flow-b-landscape.png` | one chapter card at a time, road of missions, full-screen briefing with a map, "the army breaks" message, epilogue |
| C | `images/flow-c-portrait.png`, `images/flow-c-landscape.png` | today's cards and dialog, grown: full-screen act moment |
| Chosen | `images/chosen-portrait-13.png`, `-20.png`, `images/chosen-landscape-13.png`, `-20.png` (`analysis/mockups_chosen.py`) | the flow of D-11 at 360x640 and 640x360, font scale 1.3 and 2.0 |

The UX verdict and the decisions are in 6.4.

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
| D-01 | 2026-12-25 | Ten chapters, one life each, ten missions, a great battle last | owner | Decided |
| D-02 | 2026-12-25 | The Phalanx is replaced by existing units (pikemen); elephants exist | owner | Decided |
| D-03 | 2026-12-25 | Orders live in the mission definition and read only the game state | saves unchanged, no memory | Decided |
| D-04 | 2026-12-25 | No new saved fields: switches are conditions on triggers already saved | compatibility | Decided |
| D-05 | 2026-12-25 | New mission ids `<chapter>_NN` (`caesar_01` ... `caesar_10`, `alexander_01` ...) | ids never reused | Decided |
| D-06 | 2026-12-25 | Gergovia keeps `caesar_19` (map unchanged, stars and saves stay). The rebuilt Alesia is a new id and takes over the stars of `caesar_20`. All other old Caesar stars are ignored | a new map under an old id would corrupt an old save; `caesar_11` is not Bibracte but the grain road | Decided |
| D-07 | 2026-12-25 | Removed missions are deleted; their saves show a clear message | no dead files to maintain | Decided |
| D-09 | 2026-12-25 | Screens: the combination of 6.4 (chapter list, mission list or two columns, full briefing, act panel, act moment, message, end) | UX verdict; confirmed with the UX expert before it is built | Superseded by D-11 |
| D-11 | 2026-12-25 | Screens: swipe through the chapters and a road of missions as in flow B, the rest as in 6.4; supersedes D-09 | the owner: "charming" | Decided (owner) |
| D-12 | 2026-12-25 | The list of all chapters is the first page left of the chapter cards; the screen opens on the last card | the owner; replaces the separate overview of the UX conditions | Decided (owner) |
| D-13 | 2026-12-25 | Waterloo stays a historical defeat with a goal that can be won (the army saved), said in the briefing before the start | coordinator: history is not rewritten, the player still has something to win | Decided |
| D-14 | 2026-12-25 | Second World War: the enemy is named by formations ("Panzerarmee Afrika", "Heeresgruppe B"), never "the Germans" or "Nazis" as a target; Vichy French and Italians where history has them; briefing and epilogue name Nazi Germany, its war and its crimes plainly, no crime is a game mechanic; no swastikas, SS runes, salutes, slogans or similar signs and no picture of Hitler (store pictures too); neutral colours and markers; no depiction of violence; the store text notes the historical setting | coordinator | Decided |
| D-15 | 2026-12-25 | From chapter 7 on, and most of all in chapter 10, there is no tutorial or routine mission: each has a turn in the fight | owner: "no lame stuff" at the end | Decided (owner) |
| D-10 | 2026-12-25 | Field missions need no city; three missions per chapter, the finale among them, have one | the owner asked for cities; a battle far from home has none | Decided |
| D-08 | 2026-12-25 | Broken armies leave the map at once; how it is shown is a screen question for the UX expert | simplest rule the player can read | Decided |

The Caesar chapter's ids (position in the chapter, new id, what happens to today's mission):

| # | Mission | Id | Today's mission |
|---|---|---|---|
| 1 | The Pirates | `caesar_01` | new |
| 2 | Bibracte | `caesar_02` | new |
| 3 | The White Cliffs | `caesar_03` | new (parts of `caesar_16`'s map) |
| 4 | Gergovia | `caesar_19` | kept, map and ids unchanged |
| 5 | Alesia | `caesar_05` | rebuilt, takes the stars of `caesar_20` |
| 6 to 10 | The Rubicon, Pharsalus, Alexandria, Thapsus, Munda | `caesar_06` to `caesar_10` | new |

`caesar_04` is not used. `caesar_11` to `caesar_18` and `caesar_20` are removed.

## 10. Alternatives considered

| ID | Alternative | Why considered | Why not chosen |
|---|---|---|---|
| A-01 | Computer players with plans and memory | richer play | saves and determinism; far more code |
| A-02 | More `SeatRole` values (holdUntil ...) | small | no groups, no conditions, a new value per case |
| A-03 | Keep old missions hidden so old saves load | no lost saves | nine dead files; a mission save is short to replay |
| A-04 | Broken army walks to the edge of the map | nicer to see | needs extra turns and state; can be added as a `Flee` order before the `Rout` |

## 11. Software architecture

### 11.1 Components and responsibilities

| Component | Change |
|---|---|
| `rules/objectives/orders.dart` (new) | `Order` and `Behaviour` values |
| `Objectives` | fields `orders` and `triggers` (mission-wide), both default empty |
| `rules/objectives/conditions.dart`, `effects.dart` | the new conditions and effects of 6.2 |
| `agents/scripted/scripted_agents.dart` | one agent that applies the orders, else the role; reads the definition by scenario id |
| `game_scenarios` | chapter folders, `campaign.dart`, star aliases |
| `flutter_app` campaign screens | built as agreed (6.4) |

The data stays owned by the mission definition; the save keeps only tags and fired triggers as today.

### 11.2 Data model and persistence

No new saved fields. Stars: `Campaign.formerIds` maps a new id to the old one whose stars it takes over; the app reads
the better of the two. A save of a removed mission fails as an unknown definition does today, with a message of its own.

### 11.3 Interfaces and commands

No new commands: computer sides use the same commands as before. `Rout` and `ChangeSide` are effects of the objective
rules; `ChangeSide` settles borders like `SetRelation` does (the existing `TerritoryExpulsion` path).

### 11.4 Determinism, performance and platform constraints

Orders use no randomness, ties are broken by position, so replays and checksums stay reproducible. The free game calls
none of the new code (no orders, no mission). Today the assault role can cost several dozen path searches per unit
(four targets, each with walls and moves tried from far to near), too much for 80 units. An order looks up the reachable
tiles once per unit and tries at most four goals of its area with one path search each (not shared across a group, so
finales may need that later); finales are measured in a test (N-01).

### 11.5 Architecture decision records

#### ADR-001: Orders are data, the agent stays without memory

- **Status:** Accepted · **Date:** 2026-12-25
- **Context:** a loaded game must play on as before; missions are data files.
- **Decision:** an ordered list of `Order` in `Objectives`; the first match per unit wins.
- **Consequences:** no save change; behaviour can only depend on what is saved (position, round, stage, fired triggers).
- **Alternatives:** A-01, A-02.

## 12. UML and other diagrams

### 12.1 Overview

```mermaid
flowchart LR
    M[Mission file] --> O[Objectives: stages, triggers, orders]
    O --> R[ObjectiveRules]
    O --> A[Scripted agent]
    S[GameState] --> R
    S --> A
    A --> C[Commands]
    C --> S
```

### 12.2 Structure

```mermaid
classDiagram
    class Objectives { stages; defeat; orders; triggers }
    class Order { side; group; when; behaviour }
    class Behaviour
    Objectives o-- Order
    Order o-- Behaviour
    Behaviour <|-- Hold
    Behaviour <|-- Advance
    Behaviour <|-- Protect
    Behaviour <|-- Flee
    Behaviour <|-- Assault
```

### 12.3 Behaviour

```mermaid
sequenceDiagram
    participant T as Turn orchestrator
    participant A as Scripted agent
    participant O as Objectives
    T->>A: playTurn(side)
    loop each unit
        A->>O: first order matching unit and state
        A->>T: move / attack
    end
```

### 12.4 Life cycle of a great battle

```mermaid
stateDiagram-v2
    [*] --> Deploy
    Deploy --> Battle
    Battle --> Decision
    Decision --> Won: enemy army breaks
    Deploy --> Lost
    Battle --> Lost
    Decision --> Lost
```

### 12.5 Logic

```mermaid
flowchart TD
    U[unit of a computer side] --> Q{order matches?}
    Q -->|yes| B[follow the behaviour]
    Q -->|no| R[role: guard or assault]
```

## 13. Impact analysis

| Area | Impact | Action |
|---|---|---|
| Game rules | new conditions and effects | unit tests |
| Computer players | only scripted mission sides | determinism check unchanged |
| Saves | removed Caesar missions | message |
| Replays, determinism | none for the free game | check |
| Backend | none | |
| UI | campaign screens for ten chapters, acts | built as agreed (6.4) |
| Balance | each mission with a test player | |
| Performance | large finales | measure |
| Docs and tests | campaign concept row, win tests for every mission | |

## 14. Risks and mitigations

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| K-01 | Finales too slow on a phone | medium | high | measure in the prototype (Alesia) |
| K-02 | A test player cannot win big battles | medium | medium | wins scripted per act, orders tuned |
| K-03 | 90 new missions: balance weak | high | medium | prototype first, the owner plays |
| K-04 | Parallel changes to main (own land doubles movement) | medium | medium | merge main before every check |

## 15. Open questions

| ID | Question | Options | Recommendation | Needed by | Status |
|---|---|---|---|---|---|
| Q-01 | Screen flow for ten chapters | three flows of section 7 | the flow of 6.4 | screens | Closed: D-11 |
| Q-02 | Enemy army leaves at once or walks off | D-08 | at once, with a message | Alesia | Closed: D-08 |

## 16. Implementation plan

| Stage | Scope | Exit criteria | Must not change | Depends on |
|---|---|---|---|---|
| 1 | Orders, new conditions and effects, army break | tests; determinism green | free game | concept |
| 2 | Alesia as a great battle (prototype), with the act panel and the break message | test player wins, waiting does not; N-01 met as defined there, also with a synthetic army as large as the largest finale (else: smaller finales or cheaper orders before stage 5); UX agreement | | 1 |
| 3 | Caesar as a life | all ten won by the test player; stars and saves as D-06, D-07 | | 2, the act panel and break message of 6.4 |
| 4 | Screens for ten chapters | UX agreement, screen tests | | UX |
| 5 | Chapters 2, 3, 5 to 10, one pull request each | as stage 3; chapters 5 to 10 first need their reviews | | 2, 4 |

**Approval gate.** `Go: 2026-12-25, design and construction of all chapters`, given by the owner to the coordinating
session, which passed it on with: merge without waiting for the owner. The owner keeps the last word and plays the
result afterwards. What stays a gate: every screen or text change waits for the UX expert's agreement, and every pull
request for a review of its head and a green CI.

**Slicing into pull requests:** concept (architecture, chapters 2 to 4, research); a second one with chapters 5 to 10 (and the rule of 6.2 about broken armies); enemy orders; the Alesia prototype; one per chapter; the screens.

Feature flags and compatibility: none; a chapter is added to `campaign.dart` when done. Rollback: revert its pull request.

## 17. Test and validation plan

- Unit tests: each order and condition; army break; save and load in the middle of a finale.
- Determinism and replay checks: CI `determinism` stays green.
- Balance: a test player wins every mission; waiting wins none.
- Per mission, the new-chapter checklist of the campaign concept is binding: played once in the app (on a phone size, a
  newcomer can tell where to go from the first screen), every bonus star earned by the test player, waiting loses where
  the briefing promises pressure. The era lock does not force a way to win: training and building stay open.
- UI checks: screenshots portrait and landscape; the text tests of CLAUDE.md.
- Acceptance: the owner plays the Alesia battle.

## 18. Review log

| Date | Reviewer | Scope | Finding | Resolution |
|---|---|---|---|---|
| 2026-12-25 | Automated review of the concept | concept | early break, invisible areas, chapters 8 to 10, cities, performance gate, open decisions, index | accepted: 6.2, R-04, D-09, D-10, stage table |
| 2026-12-25 | Automated challenge round 3 | chapters 2 to 4 | no defeat conditions | accepted: fixed in the chapter files |
| 2026-12-25 | Automated challenge round 3 | chapters | roles cannot time a move, unarmed units need orders | accepted: 6.2; orders written in the chapter files |
| 2026-12-25 | Automated challenge round 3 | chapters | escape goal equals defeat threshold | accepted: 6.3; fixed in the chapter files |
| 2026-12-25 | Automated challenge round 3 | concept | names (`ChangeSide`, `Assault`, `GroupLeft`) | accepted: renamed in the chapter files |
| 2026-12-25 | Automated challenge round 3 | chapter 5 | the cart of mission 1 has no place | accepted: fixed in the chapter file |
| 2026-12-25 | Automated challenge round 2 | concept | Caesar ids differ in chapter 4 | D-06 stands; the chapter file is aligned |
| 2026-12-25 | Automated challenge round 2 | concept | two meanings of great battle | accepted: glossary |
| 2026-12-25 | Automated challenge round 2 | concept | order timing, "then assault", names | accepted: 6.2; the relation effect is `ChangeSide` |
| 2026-12-25 | Automated challenge round 2 | concept | enemy strength leaks through fog, break message wrong for half | accepted: 6.4 |
| 2026-12-25 | Automated challenge round 2 | concept | panel covers the map on a phone | accepted: UX conditions |
| 2026-12-25 | Automated challenge round 2 | concept | epilogue on every end screen | accepted: 6.4 |
| 2026-12-25 | Automated challenge round 2 | concept | screens needed before Caesar | accepted: section 16 |
| 2026-12-25 | Automated challenge round 2 | concept | checklist not in the test plan | accepted: section 17 |
| 2026-12-25 | UX expert | screen flows | A and C with conditions, B rejected | 6.4 |
| 2026-12-25 | Automated challenge round 1 | concept | approval gate unclear | accepted: section 16 |
| 2026-12-25 | Automated challenge round 1 | concept | finales before their messages | accepted: 6.4 |
| 2026-12-25 | Automated challenge round 1 | concept | changed missions can break saves | accepted: frozen ids |
| 2026-12-25 | Automated challenge round 1 | concept | Caesar ids unclear | accepted: table in 9 |
| 2026-12-25 | Automated challenge round 1 | concept | order timing, areas, blocked paths | accepted: 6.2 |
| 2026-12-25 | Automated challenge round 1 | concept | finale stars, defeat, wait test | partly: 6.3; stars live in the chapter files |
| 2026-12-25 | Automated challenge round 1 | concept | performance measured on the wrong device | accepted: N-01 |
| 2026-12-25 | Automated challenge round 1 | concept | German texts, lock rule, numbers | accepted: C-02 stands (en and de), 6.3 |
| 2026-12-25 | Automated architecture review | architecture | one tag per unit cannot express sections and army | accepted: sets of groups |
| 2026-12-25 | Automated architecture review | architecture | `Not(GroupLeft)` true before a spawn | accepted: `GroupBroken` |
| 2026-12-25 | Automated architecture review | architecture | triggers run only in their stage | accepted: mission-wide triggers |
| 2026-12-25 | Automated architecture review | architecture | `Rout` can leave cargo ids, must not touch the player or a rival | accepted |
| 2026-12-25 | Automated architecture review | architecture | wrong references fail silently | accepted: content test |
| 2026-12-25 | Automated architecture review | architecture | changing one relation does not change sides | accepted: `ChangeSide` |
| 2026-12-25 | Automated architecture review | architecture | scripted sides have no techs and can starve in finales | accepted |
| 2026-12-25 | Automated architecture review | architecture | cost claim of orders was wrong | accepted: 11.4 |
| 2026-12-25 | Automated architecture review | architecture | removed mission fails on the map first | accepted: check the id first |
| 2026-12-25 | Automated architecture review | architecture | Caesar chapter proposes other ids than D-06 | accepted: D-06 stands, chapter file aligned |

## 19. History

| Date | Change |
|---|---|
| 2026-12-25 | Campaign screens built as agreed with the UX expert (6.4: two briefing columns in landscape, scroll mark below the text). |
| 2026-12-25 | Chapters 5 to 10 added; a broken army satisfies only the goals about that army. |
| 2026-12-25 | Chapters 5 to 7 moved to the second pull request (open review findings). |
| 2026-12-25 | Chapters 2 to 7 refreshed after the reviews; defeat rule of 6.3 corrected; D-15; act panel above the bottom bar. |
| 2026-12-25 | Reviewed chapters 2 to 7 and research added; Waterloo and Second World War decisions (D-13, D-14); UX conditions of the list. Chapters 8 to 10 follow in a second pull request before they are built. |
| 2026-12-25 | List as first page (D-12); concept PR waits for the review of all chapters and the history facts. |
| 2026-12-25 | Screen flow of the owner (D-11) and new drawings. |
| 2026-12-25 | Review of the concept incorporated; status Accepted. |
| 2026-12-25 | Challenge round 3 incorporated. |
| 2026-12-25 | Challenge round 2 and the UX verdict incorporated (`Assault`, `GroupLeft`, great battle vs finale, screens). |
| 2026-12-25 | Challenge round 1 incorporated (order timing and areas, frozen ids, Caesar id table, finale messages, performance target). |
| 2026-12-25 | Architecture review incorporated (sets of groups, `GroupBroken`, mission-wide triggers, `ChangeSide`, rout limits, unknown-mission error, performance). |
| 2026-12-25 | Document created (architecture and plan; chapters added from the authors' files). |

## 20. References

- Code: `packages/game_core/lib/src/rules/objectives/`, `agents/scripted/`, `packages/game_scenarios/lib/src/campaign/`
- Related docs: [campaign concept](../campaign/ConceptCampaign.md), [building blocks](building_blocks.md)

## 21. Appendix

Not applicable yet: the calculations of each chapter are in its chapter file.
