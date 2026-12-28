# Concept: One computer player for everything (central AI)

> **DRAFT**: this is a concept, not a specification. Nothing described here is implemented.

| | |
|---|---|
| **Status** | Draft |
| **Created** | 2026-12-28 |
| **Last updated** | 2026-12-28 |
| **Implementation** | Not planned (no Go yet, see section 16) |
| **Scope** | Computer players of the free game, the scenarios, the campaign and the autopilots: `packages/game_core` (`agents/`, `rules/objectives/`, `scenario/`, `services/game/`), a new package `packages/game_ai`, `packages/game_scenarios` (missions), the start-up code of `flutter_app` and `backend_service`, CI. No screen changes. |
| **Related** | [Campaign of lives](../campaign_lives/ConceptCampaignLives.md) (orders, D-03 to D-07), [Scenario engine](../scenario_engine/ConceptScenarioEngine.md) (packages, layers), [Local LLM opponent](../llm_opponent/ConceptLlmOpponent.md) and [Online multiplayer](../multiplayer/ConceptMultiplayer.md) (both call the computer players), [`docs/ai/README.md`](../../ai/README.md), [`docs/ai_levels.md`](../../ai_levels.md), [`docs/combat-autopilot.md`](../../combat-autopilot.md) |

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

The game has two computer players today. The **central AI** plays the free game, the scenarios and the autopilots; it has been
tuned for a long time. A small **script AI** plays 233 of the 237 computer sides of the campaign. It fights with its own, much
simpler code, so the same situation plays out differently in a mission than on a free map.

This concept makes the central AI the only one. A mission hands it a short **directive**: level and play style, a quiet start,
and a few **orders** ("hold this ford until round 20"). A unit without an order plays exactly as on the free map, decided by the
same code. The script AI is deleted at the end.

The code of the computer players moves out of the engine into a package of its own, `game_ai`, with layers that CI checks. The
engine then knows the computer players only through one small interface.

Cost: seven stages (section 16). Stages 1 to 4 do not change any game; one small, separate change (4b) concerns rivals without a
city. Then come three pilot missions and the campaign chapter by chapter; by a trial about half of the 100 missions need rework
(section 21.1). The largest risks are an unnoticed change of the free game and missions that become unfair (section 14).

### 1.2 In plain words

Think of one experienced general who already plays every free game. Until now the campaign hired extras instead: they stand where
they were put, shoot at the first thing in reach and never think. We send the extras home and give the general a note for each
battle: "Your men hold the bridge until the enemy crosses, after that do what you think is right." He reads the note at the start
of each turn, moves the men the note talks about, and leads the rest as he always does.

The picture of this is in [section 12.1](#121-overview-block-diagram).

## 2. Background and motivation

### 2.1 Current state

Checked in the code of `main` at `5c712ebb` on 2026-12-28. Paths are relative to `packages/game_core/lib/src/` unless stated.
"Measured" means a script ran; everything else was read.

| Piece | Where | What it does today |
|---|---|---|
| Central AI | `agents/rule_based/` (52 files) | `RuleBasedAgent.playTurn` builds an `AiPlan` from an `AiView` and its `AiMemory`, then runs about 25 modules in a fixed order (diplomacy, research, training, economy, military, air, ...). |
| Network player | `agents/neural/` | Sets 14 strategy dials every three rounds; the rule AI carries them out. Contains the training environment too. |
| Script AI | `agents/scripted/scripted_agents.dart` (448 lines) | One role per side (`SeatRole.assault` or `guard`) and orders per unit group. Keeps no memory. Attacks the first target of its list that is in reach, without moving for it. |
| The switch between them | `agents/turn_orchestrator.dart:146` | A side listed in `ScenarioState.seats` is played by the script AI, every other one by the central AI. |
| Orders | `rules/objectives/orders.dart` | `Order(side, behaviour, {groups, when})` with `Hold`, `Land`, `Advance`, `Protect`, `Flee`, `Assault`. Data of the mission, never saved ([ADR-001 of the campaign](../campaign_lives/ConceptCampaignLives.md)). |
| Triggers | `rules/objectives/objective_rules.dart` | `Trigger(id, when, then)` fires once; its id is saved in `ObjectiveState.fired`. |
| Combat autopilot | `agents/combat_session.dart`, `flutter_app/lib/services/autopilot/combat_runner.dart` | A session that refuses commands for units the player steers (`reserved`) and, on request, everything away from home (`defendOnly`). `RuleBasedAgent` skips diplomacy and economy when it sees this session type. |
| Whole side by computer | `TurnOrchestrator.playPlayer` | The autopilot "Full": the central AI plays the human's side. |
| Level and style | `agents/rule_based/ai_difficulty.dart`, `scenario/start/ai_seat.dart` | `AiSeat.resolve(level, style)` gives an `AiProfile` (all dials). Names are saved in `GameState.aiLevels` and `aiStyles`. |

Size of `agents/`: 70 files, 22,062 lines, a third of the engine (65,539 lines). 184 commits touched it in the last 14 days, 5 in
the last 3.

What the campaign uses (measured over all 100 missions with [`analysis/count_missions.dart`](analysis/count_missions.dart)):

| Fact | Number |
|---|---|
| Sides by the script AI / by the central AI | 233 (154 guard, 79 assault) in 96 missions / 4 |
| Script sides that own a city | 5 |
| Missions with fog of war | 10 |
| Orders | 237 in 70 missions: Assault 131, Hold 49, Advance 41, Flee 8, Protect 8, Land 0 |
| Triggers without an effect, written only to remember that something happened | 105 in 45 missions |
| Missions where an enemy starts within 5 tiles | 27 of 88 with enemies on the map at the start (median distance 8) |

How the code hangs together (measured with [`analysis/layers.py`](analysis/layers.py)):

- 13 files outside `agents/` import it: one of `rules/`, five of `scenario/`, five of `services/` and two barrels.
- The other way round `agents/` imports 92 engine files, four of them services.
- So there are import cycles across layers: one of 140 files (12 of `agents/`), one of 57 (40 of `agents/`). Inside `agents/`
  there is one of 9 files (`ai_view`, `ai_plan`, `ai_memory`, ...) and one of 2.

### 2.2 Problem

1. **The same situation plays out differently.** Next to an enemy on the free map, the central AI weighs all targets, takes a good
   tile and strikes. In a mission the script AI takes the first target in the list, and a guard does not step towards an enemy
   that is one tile out of reach. The player notices ("I stand next to it and it does nothing").
2. **Two code bases for one thing.** Target choice, marching, breaching walls, ships and aircraft exist twice. A new unit or rule
   has to be taught to both; improvements of the central AI never reach the campaign.
3. **Four ways to tell the computer player something.** A level goes through profiles, a role through `SeatRole`, orders through a
   list, the autopilot through a session type that `RuleBasedAgent` asks about in 24 places. None can be combined with another: a
   side with orders cannot also have an economy.
4. **Hand-made memory.** 105 triggers exist only because an order cannot say "until".
5. **The AI cannot be taken out of the engine.** Rules and services import it, it imports services. Nothing in CI stops a new
   dependency in either direction.

### 2.3 Why now

The campaign has its ten chapters with 100 missions and is still young enough to be converted; the owner asked for one clean code base with
consistent behaviour before more missions and more autopilot features are built. Two other concepts (language model opponent,
multiplayer) will call the computer players: one clean entry saves both of them work. The number of changes to `agents/` has
dropped, so a large move is possible.

## 3. Goals, non-goals, constraints and principles

**Goals**

- One code base for every computer opponent, which behaves the same everywhere.
- A mission describes *what* a side wants (orders, level, style), never *how* to fight.
- Clear modules with one direction of dependencies, checked by CI.
- Every piece of tactics exists once and is used by free play, orders and autopilots alike.

**Non-goals** (explicitly out of scope, so nobody has to ask)

- Making the central AI stronger or re-tuning levels, styles, research or speed.
- A new AI technique (behaviour trees, planners, search). See A-03.
- More enemy cities in missions (owner, D-06).
- Making missions harder. The aim is about today's difficulty; a mission that ends up a little harder is accepted (owner, D-05).
- Undoing the remaining import cycle between `models`, `rules` and `commands` (126 files without the AI).
- New screens or settings for the player.

**Hard constraints** (things that must stay true; each with its source: a decision, a rule of the repository, a platform limit)

| ID | Constraint | Source |
|---|---|---|
| C-01 | The free game, the scenarios and the autopilots play move for move as before in stages 1 to 4 and 7 (determinism check green without the label `game-change`). | `CLAUDE.md` |
| C-02 | The weights of the network and its input (`Observation`, 54 numbers) stay as they are. `agents/neural/`, `tool/train_es.dart` and `tool/saves/*` are not edited without the owner's word. | [`docs/ai/README.md`](../../ai/README.md); see Q-01 |
| C-03 | A mission stays winnable: its model solution wins with the same number of stars. Waiting never wins. | campaign checklist, [C-05 of the campaign](../campaign_lives/ConceptCampaignLives.md) |
| C-04 | Saved games of the free game and of missions that are not converted load and play on. | campaign C-04 |
| C-05 | Missions and rules stay free of AI code: nothing in the `lib/` of `game_scenarios` or `game_core` imports `game_ai`. Tests and tools may (development dependency): the test players of the missions need computer opponents. | `tool/arch` (package direction), D-10 |
| C-06 | Pure Dart, deterministic, fit for the web build: no clock that influences a decision (measuring is allowed), no unseeded random numbers, no `dart:io` in `lib/`. | `tool/arch`, determinism |
| C-07 | The path `packages/game_core/tool/determinism_check.dart` stays: CI runs the same path on both sides of a pull request. | `packages/game_core/tool/determinism_base_vs_head.sh` |

**Guiding principles** (the few rules that keep the design coherent when details change; testable where possible)

1. **Without an order, as on the free map.** The same situation gives the same commands. Tested by playing one situation twice
   (section 17).
2. **Orders say what, the AI knows how.** No order carries a tactical parameter beyond its place and its leash.
3. **One mechanism per idea.** "Until", "quiet start" and "release" are one latch, not three features (6.2.3).
4. **Facts below, decisions above.** A layer imports only its own layer and those below. A script checks it.
5. **The engine does not know who thinks.** It asks an interface for the round of the computer players.
6. **Everything the AI is told follows from the saved state** and is worked out anew each turn. Nothing of a directive is saved.

## 4. Requirements

| ID | Requirement | Priority | Source / decision |
|---|---|---|---|
| R-01 | The computer players are called in one way: `playTurn(session, directive)`, for free game, mission and autopilot. | MUST | D-01, D-08 |
| R-02 | A unit without an order of a directed side gives the same commands as in a free game with the same state, level, style and memory. | MUST | D-02 |
| R-03 | Orders: Stand, Hold, Guard, Assault, Advance, Flee, Protect, Free. The first that applies to a unit counts. | MUST | D-03 |
| R-04 | An order can be limited by `when` (while a condition holds) and `until` (ends for good). | MUST | D-03, D-09 |
| R-05 | A unit with an order cannot be commanded by any other part of the AI. The session refuses such a command. | MUST | D-12 |
| R-06 | Each directed side has a quiet start of 8 rounds (proposal), which ends early when the player attacks it or comes close. A mission can set another length or none. | MUST | D-04 |
| R-07 | A mission sets level and style per side. Without them the side plays Medium and chooses its style itself. | MUST | D-07 |
| R-08 | The economy of a directed side runs from the start, from the release or never. | SHOULD | D-03 |
| R-09 | A directed side sees the whole map; stealth units stay hidden from it. | MUST | D-05 |
| R-10 | A directed side neither offers nor accepts diplomacy: alliances and wars are the mission's. | MUST | D-03 |
| R-11 | A side without a city chooses its target from where its army stands and attacks only when strong enough. | MUST | D-14 |
| R-12 | The stars of a converted mission are kept. | MUST | D-13 |
| R-13 | The combat autopilot and "AI defends" use the same directive (`reserved`, `defendOnly`). | MUST | D-01 |

Non-functional requirements (determinism, performance, compatibility with saves, web build, accessibility):

| ID | Requirement | Priority |
|---|---|---|
| N-01 | The determinism check covers missions and the combat autopilot, not only free games. | MUST |
| N-02 | No new saved field. New values only where names are saved already (`ObjectiveState.fired`, `ScenarioState.seats`). | MUST |
| N-03 | A round of a mission costs at most half more than today (proposal). Measured in the trial on a development machine: 1.35 → 1.40 ms per round with the model solution, 0.59 → 0.78 ms with an idle player. | SHOULD |
| N-04 | Free game: no measurable change of the time per round (`speedup-guard`). | MUST |
| N-05 | Nothing in the engine, the missions or the backend imports a file of the AI below its public library. | MUST |
| N-06 | No import cycle inside `game_ai`; no import against the order of its layers. | MUST |

## 5. Glossary

| Term | Meaning in this concept |
|---|---|
| Central AI | The rule AI with all its modules (`RuleBasedAgent`), with or without the network on top. |
| Script AI | `ScriptedAgent`, which plays most campaign sides today. |
| Directive | What the computer player is told for one turn (`AiDirective`). |
| Order | One line of a mission: which units do what, while or until something. |
| Behaviour | What an order makes a unit do (Hold, Guard, ...). |
| Directed side | A computer side of a mission that the central AI plays under a directive. |
| Brief | The parameters a mission sets for one directed side (`SideBrief`). |
| Latch | A saved mark that something has happened once. Stays set when the condition is no longer true. |
| Quiet start | The first rounds of a mission, in which a side without other orders only stands and shoots back. |
| Released | A side is released in a turn when its quiet start is over and no order for the whole side applies. A question to the state, not a mark of its own. |
| Post, leash | The place a guard returns to, and how many tiles it may leave it. |
| Lock | The refusal of commands for units that somebody else steers. |
| Port | An interface the engine defines and another package fills in. |
| Dials | The numbers and switches of a level or style (`AiProfile`, `StrategyKnobs`). |
| Setting | The *names* of level and style of one side (`AiSetting`). The engine knows settings, only the AI knows dials. |
| Medium, Hard, Adaptive AI | Levels by their menu names: `AiDifficulty.medium`, `hardRules`, `hard`. The last one is the rule AI steered by the network. |
| "AI defends" | The combat autopilot that starts nothing away from home (`defendOnly`). |
| Whole side by computer | The autopilot "Full": the central AI plays the human's side. |
| Model solution, blunt, idle | The three test players of a mission: a written plan that wins, one that simply attacks, one that does nothing. |
| Free game | Also stands for the scenarios (Europe): both are played by the central AI without orders. |

## 6. The concept

### 6.1 Overview

Every turn of a computer player has two inputs:

- the **situation**: `AgentSession`, which exists today: the state as the player knows it, and the way to give commands;
- the **directive**: new, a small value that says how this side is meant to play this turn.

```dart
/// What a computer player is told for one turn. Worked out from the game each turn, never saved.
final class AiDirective {
  final AiSetting setting;              // level and play style
  final bool economy;                   // may it build, train, research and trade this turn? (worked out from the brief)
  final bool diplomacy;                 // may it offer and accept treaties?
  final Map<String, Behaviour> orders;  // unit id -> what it does this turn
  final Behaviour otherwise;            // what the units without an order do: Free as a rule
  final Set<String> reserved;           // units somebody else steers (the player's own, on autopilot)
}
```

| Who calls | Level, style | Economy | Diplomacy | Orders | Otherwise | Reserved |
|---|---|---|---|---|---|---|
| Free game, scenario | from the menu | yes | yes | none | Free | none |
| Mission | from the mission, else Medium | by the brief | no | from the mission | Free, or as the brief says | none |
| Combat autopilot | Hard, as today | no | no | none | Free, or Free with `defendOnly` | units the player steers |
| Whole side by computer | chosen by the player | yes | yes | none | Free | none |

`AiSetting` is the pair of names (`AiDifficulty level`, `Doctrine? style`). What the side sees belongs to the situation, not to the
directive: the session of a directed side is opened with `AgentSession(real, playerId, ignoresFog: true)` (6.6).

A turn then runs in four steps, in every mode:

1. **Read.** Resolve which order applies to each unit (`OrderRules`, engine) and build the directive. Reserved units are locked.
2. **Execute the orders**, unit by unit, with the tactics of the central AI (6.2.2).
3. **Lock** the units that have an order. From here on the session refuses every command for them.
4. **Play on.** When units are left under Free, the central AI makes its plan and runs its modules exactly as today. The modules of
   economy and diplomacy are skipped when the directive says so. If nothing is left under Free, step 4 is left out.

### 6.2 Rules

#### 6.2.1 Orders

| Order | Meaning | Status |
|---|---|---|
| `Stand()` | Stays on its tile and strikes what it reaches from there. | new as an order; today the role `guard` |
| `Hold(area)` | Goes to the area, stays in it and strikes what it reaches from a tile of the area. | exists; may step inside the area to strike (new) |
| `Guard(area, leash)` | Watches a post. Strikes whatever it reaches without leaving the area by more than the leash, then goes back. | new |
| `Assault()` | Storms the nearest enemy, through walls if need be. | exists |
| `Advance(area)` | Marches to the area and fights what is in reach on the way. | exists |
| `Flee(area)` | Marches to the area without fighting. | exists |
| `Protect(group, reach)` | Stays within reach of a unit of the group and strikes what is in reach. | exists |
| `Free({defendOnly})` | No order: the central AI decides. As an order it frees a group early. | new |

- For each unit the **first** order of the list that applies counts. Order of the list = priority, as today.
- A unit under an order fights with the same target choice as a free unit, but does not follow the habits that belong to free
  play: it does not go home when wounded, does not wait for reinforcements and does not avoid towers.
- The leash limits where a unit may *stand*, not what it may hit from there.
- `Land` is not carried over: no mission uses it (2.1). It comes back when a mission needs it (6.8).

#### 6.2.2 One executor, one table

The orders differ in four values only. So there is **one** executor and a table, not one class per order:

| Order | Goal | May stand | Strikes | Without a target |
|---|---|---|---|---|
| Stand | own tile | own tile | everything in reach | stays |
| Hold | area | the way to it, then inside | everything in reach | goes to the area |
| Guard | area | area + leash | everything reachable from there | goes back to the area |
| Assault | nearest enemy | anywhere | everything in reach | goes for the goal, breaches walls |
| Advance | area | anywhere | everything in reach | goes to the area |
| Flee | area | anywhere | nothing | goes to the area |
| Protect | tiles around the ward | within `reach` of it | everything reachable from there | follows the ward |

Special kinds of units follow the table with the rules they have today (they must not get lost, see 21.3): unarmed carts only
march; aircraft fly a strike under Assault and else keep one patrol over their base; ships that are ordered onto land take the
nearest water they can fire from; units aboard a boat wait. When the ward of `Protect` is gone, the order no longer applies and the
next one counts.

#### 6.2.3 While, until, quiet start, release: one latch

- `when: condition` – the order applies **while** the condition holds. It can come back. Exists today.
- `until: condition` – the order ends **for good** once the condition has held. New.

`until` needs memory. That memory exists: a trigger fires once and its id is saved. `until` is therefore only a short way to write
what 105 triggers do by hand today:

| Written in the mission | What the engine makes of it |
|---|---|
| `Order(side, Hold(post), id: 'ford', until: X)` | trigger `until:ford` with the condition X and no effect; the order applies while it has not fired |
| `quietRounds: 8` | trigger `quiet:<side>` with "attacked, or enemy near, or round 8 is over"; until it fires, units without an order stand |

The **quiet start** thus has no code of its own in the AI: while it lasts, `otherwise` is `Stand` instead of `Free`. Three rules
follow:

- An explicit order always wins over the quiet start: a mission that wants an attack in round 2 orders it.
- The quiet start ends when a unit of the side is wounded or lost, or when a unit of the player comes within 5 tiles (proposal). When
  the armies already start closer than that, "near" means one tile closer than at the start.
- A side is **released** in every turn in which its quiet start is over and no order for the whole side applies.
  `Economy.fromRelease` means: the directive says `economy: true` in exactly these turns. This needs no mark of its own. When a mission
  orders the whole side again later, the economy pauses.

Conditions are checked after every command and at the end of a round, as today. A side that is attacked in the player's turn
therefore reacts in the same round.

#### 6.2.4 What a mission sets for a side

| Parameter | Default | Values |
|---|---|---|
| Level | Medium | every level offered in the menu |
| Style | chosen by the AI | the six styles |
| `quietRounds` | 8 (proposal) | 0 = no quiet start |
| Orders | none | 6.2.1 |
| `otherwise` | `Free()` | `Free()`, `Stand()`, `Assault()`, or `Guard(area, leash)` with its own area and leash |
| `economy` | `Economy.fromRelease` | `fromStart`, `fromRelease`, `never` |

Level and style sit where they sit today: at the seat, saved in `aiLevels` and `aiStyles`. The others form the `SideBrief` in the
mission's `Objectives`. A directed side gets the *dials* of its level, not its **head start** (double resources, second settler):
the strength of a mission side is written in its pieces.

What a mission looks like (the army of Prague, `frederick_06`; the second half is a sketch):

```dart
// Today: a role, a trigger that only remembers, and a helper that turns it into two conditional orders.
scripted('army', 'Austrians', SeatRole.guard, [...]);
Trigger('armyStruck', GroupStruck({'army'}), []);
...sally('army', 'army', 'armyStruck', post: const Area(28, 6, 31, 20));

// With this concept: what the side wants. It holds until it is hit, then guards its post with a leash.
directed('army', 'Austrians', [...], style: 'turtle');
Order('army', Hold(post), groups: {'army'}, id: 'stand', until: GroupStruck({'army'}));
Order('army', Guard(post, leash: 8), groups: {'army'});
```

Which style fits which task (a guide for authors, no rule in the code):

| The side is meant to | Style |
|---|---|
| storm, break through | Rusher |
| hold a fortress | Turtle |
| raid, pick off the weak | Raider |
| build up (own city) | Boomer |
| fight at sea and in the air (own city) | Sky and sea |
| nothing special | none set |

The style mostly shifts *when* a free side strikes on its own (section 21.1). Who wants an early attack orders `Assault`.

### 6.3 Numbers and tuning values

| Value | Start | Where from |
|---|---|---|
| Quiet start | 8 rounds (proposal) | Trial: idle players hurt by round 8 stay at today's number (27 against 23 of 100). |
| "Near" for the quiet start | 5 tiles (proposal) | Trial with this value. The rule "one tile closer than at the start" is **not** tested. |
| Leash of `Guard` | per order, no default | A matter of the map. In a trial a leash of 6 made missions a little harder than one of 3 ([`trial_notes.md`](analysis/trial_notes.md)). |
| Retreat of a wounded free unit | below 35 % health and only towards an own city, as today | `MilitaryModule.retreatBelow` |
| First own attack of a free side | about round 17 (Rusher), 23 (Balanced), 26 (Turtle) on Medium, as today | `AiProfile.earliestAttackTurn` |
| Default level of a directed side | Medium | D-07 |

Nothing else is a new number. All other values are those of the central AI.

### 6.4 User interface and interaction

No screen changes. The player sees the effect: enemies react. Texts of converted missions (briefing, hints) can change with the
mission; such texts and any change on a screen go to the UX expert first (`CLAUDE.md`). One place needs a look during the pilot:
the diplomacy window forecasts an answer for computer sides; a directed side never negotiates (Q-05).

### 6.5 Computer players and AI behaviour

This is the subject of the whole concept. What changes for whom:

| Player of | Change |
|---|---|
| Free game, scenarios, Adaptive AI | none in stages 1 to 4. One small, separate change for rivals who lost their last city (stage 4b). |
| Combat autopilot, whole side | none |
| Converted missions | central tactics everywhere; free play where no order applies |
| Missions not yet converted | none, the script AI plays them until stage 7 |

**The side without a city (stage 4b).** Almost all mission sides have no city. For them the central AI goes into the phase "found"
today: every unit storms the best target it knows, however weak the army is, and `AiView.weakestNeighbour` finds nobody because it
measures from its own cities. Two changes: measure from the army, and weigh strength like a side with a city. In the trial, sides that
never did anything against an idle player went from 71 of 97 to 6 of 76 ([`trial_notes.md`](analysis/trial_notes.md)). On the free map this touches only rivals who have lost their last city but still have
soldiers. It is a pull request of its own with the label `game-change`.

### 6.6 Special cases and edge cases

| Case | Rule |
|---|---|
| Fog missions (10) | A directed side sees the whole map (`Perception.conceal(real, player, real)`): stealth units stay hidden. The player's fog is untouched. This is the session's own parameter `ignoresFog`. The existing static switch `PerceptionTracker.seesAll` is something else (it applies to whole programs and shows stealth units too) and stays a tool for simulations. |
| Ordered unit in a group or on a ship | The lock looks at cargo and at aircraft on a carrier, as `CombatSession` does: a ship with an ordered passenger is locked too. |
| Unit with an order dies, is captured or joins later (spawn) | Orders name groups, not units: resolved anew each turn. |
| Two orders with the same `id` | Refused by a test over all missions, and by an assertion when the mission is registered. |
| Order edited after a release | Allowed as long as ids stay. Another map or other ids need a new mission id (D-13). |
| Side changes hands (`ChangeSide`) | The unit follows the directive of its new side from the next turn on. |
| Directed side with an economy | `Locks` of a mission close technologies, units and buildings for the player's side only. A side that may build and research gets its limits from the technologies and stocks the mission gives it; test it in the pilot (only 5 script sides own a city). |
| Directed side without a library builds one | Today its technologies do not count without a library (`ResearchRules._done0`). When it builds one they do. Wanted; watch it in the pilot. |
| Load a saved mission | Orders, quiet start and release go on exactly (they follow from the state). A *free* side has no memory after a load, like every computer player of the free game today. In 210 of 211 test games the result was the same with the memory wiped every round ([`trial_notes.md`](analysis/trial_notes.md)). |
| Free units next to ordered ones | The plan sees the whole army of the side, ordered units included, and may judge an attack stronger than the free units are. The combat autopilot has the same effect today with the player's units. See Q-07 and K-11. |
| Network level for a directed side | Allowed, not planned. The network sees no orders. |
| An error in the AI | Caught per player as today, the round goes on. |

### 6.7 Comparison matrix

| | Today | With this concept |
|---|---|---|
| Code that fights | 2 (central, script) | 1 |
| Ways to instruct the AI | 4 (profile, role, orders, session type) | 1 directive |
| Next to an enemy in a mission | strikes the first target in reach | weighs targets, takes a tile, strikes – as on the free map |
| Wounded unit without an order | stays | goes home if the side has a city, as on the free map |
| "Hold until ..." | trigger + condition + second order | `until:` |
| Orders and economy in one side | impossible | yes |
| Who decides which order applies | AI code | a rule of the engine, tested without the AI |
| Engine → AI | 13 importing files | none; one interface |
| Direction inside the AI | none, cycles of 9 and of 2 files | 9 layers, checked |
| Computer sides in fog missions | read the real state, stealth units included | see everything but stealth units |

### 6.8 Future scope (named, not forgotten)

- **Orders for the player's own units** ("guard this ford"): the same executor with a directive for only these units. The largest gain
  beyond the campaign, and why orders know nothing of missions. Needs a screen concept of its own.
- `Land` (put troops ashore) and `Patrol` (walk a route), when a mission needs them.
- Language model opponent: its dials can come in through the setting instead of the global `externalKnobs`.
- Multiplayer: a bot seat is `playSide` with a setting; that call stays.
- Scenarios (Europe) with orders for single nations.
- Briefs for custom maps of the map editor.

### 6.9 How to extend it later

- **A new mission:** pieces, `directed(...)`, orders where the story needs them. No AI code.
- **A new condition** ("the bridge is gone"): one class in `rules/objectives/conditions.dart`. Works in `when` and `until` at once.
- **A new order:** one class in `orders.dart`, one row in the executor's table, one row in the test table. The compiler finds every
  place, because `Behaviour` is sealed.
- **A new unit with a special way to fight:** the tactics of the `combat` layer. Free play, orders and autopilots get it together.
- **A new kind of brain:** implement `PlayerAgent` in the `brains` layer. The engine does not change.

## 7. Visuals: mockups and screenshots

Not applicable: no screen changes. Structure and flow are drawn in section 12.

## 8. Where the content of this document lives

<!-- Keep this section as it is. It tells every reader where to look. -->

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
| D-01 | 2026-12-28 | One computer player for free game, missions and autopilots. The existing central AI is the base; missions only lay orders and parameters over it. | Owner: it has been tuned for a long time (levels, speed, research); that work is kept. | Decided (owner) |
| D-02 | 2026-12-28 | Without an order a unit behaves exactly as on the free map. | Owner: consistent behaviour ("I stand next to a unit and it attacks me"). A default guard with a leash of 3 was proposed and rejected (A-05). | Decided (owner) |
| D-03 | 2026-12-28 | Missions hand over orders (hold, guard, assault, march, ...), economy and diplomacy as parameters. | Owner: "just pass a few parameters or the mission script". | Decided (owner) |
| D-04 | 2026-12-28 | Quiet start: an enemy does not open the battle in the first rounds by itself, but defends itself. | Owner: the player is still sorting the troops. Length and distance are proposals (6.3). | Decided (owner) |
| D-05 | 2026-12-28 | Missions may become harder, but need not. The computer sides of missions play without fog. | Owner | Decided (owner) |
| D-06 | 2026-12-28 | No new enemy cities for this. | Owner: the aim is clean, central code and consistent behaviour. | Decided (owner) |
| D-07 | 2026-12-28 | Level and style can be set per side and fit its task; default Medium with a free choice of style. | Owner: "a rusher here, a turtle there". | Decided (owner) |
| D-08 | 2026-12-28 | The interface is `playTurn(session, directive)`. | Situation and instruction are two things; agreed with the owner. | Decided (owner) |
| D-09 | 2026-12-28 | `until` and the quiet start are triggers the engine adds by itself. Neither is a field of the directive. | One mechanism, saved already; 105 hand-written triggers show the need. | Proposed |
| D-10 | 2026-12-28 | Orders, conditions, briefs and the question "which order applies" stay in the engine; `game_ai` only executes. | Missions need no AI package; the rule is testable without the AI; the player's own units can use it later. | Proposed |
| D-11 | 2026-12-28 | The computer players become the package `packages/game_ai` (ADR-001). | Asked by the owner whether it makes sense; it does, because the compiler then enforces the direction. Moment: Q-02. | Proposed |
| D-12 | 2026-12-28 | A hard lock in the session protects ordered and reserved units. | With a soft mark only, the central AI still tried to command ordered units, 176 times in one of 100 missions ([`trial_notes.md`](analysis/trial_notes.md)). | Proposed |
| D-13 | 2026-12-28 | A converted mission gets a new id; its stars move over (`Campaign.formerIds`), a running game of the old one shows the existing message. | Same rule as [D-06 and D-07 of the campaign](../campaign_lives/ConceptCampaignLives.md): orders are looked up by mission id. | Proposed |
| D-14 | 2026-12-28 | The change for sides without a city is a separate pull request before the pilot. | It is the only change of the free game; it must be measurable alone. | Proposed |
| D-15 | 2026-12-28 | A directed side gets the dials of its level but no head start. | The trial ran like this; a mission writes its strength in pieces. | Proposed |
| D-16 | 2026-12-28 | Files of the AI move once: stage 2 cuts dependencies in place, stage 3 moves everything. | 184 commits in 14 days: two moves mean two rounds of conflicts. | Proposed |
| D-17 | 2026-12-28 | Level and style have one owner: the engine (`GameState.aiLevels`, `aiStyles`, and a default for seats without a level). The AI reads them; neither the port nor `StartedGame` keeps a second table. | Today the state and the orchestrator hold both, and `adoptGame` asserts that they agree. | Proposed |

## 10. Alternatives considered

| ID | Alternative | Why it was considered | Why it was not chosen |
|---|---|---|---|
| A-01 | Leave the AI in `game_core` and only add layer rules to `tool/arch` | Far cheaper: no moved tests, tools or CI | The engine could still import the AI wherever a list forgets it; 57 files stay one block until the port exists. The port and the cuts (stage 2) are the same work in both cases, so this remains the **fallback** if stage 3 turns out too costly. |
| A-02 | Improve the script AI (better targets, stepping up) | Smallest change; missions stay fair | Two code bases for ever, which is the problem (2.2) |
| A-03 | A new mission AI (behaviour trees, goal planner) | Common in games, made for scripts | A third code base; the tuning of the central AI would be lost |
| A-04 | Orders as mere goals that the central plan weighs with its own | No executor needed | A plan may ignore a goal: "hold the ford" must be reliable, or the mission tells a different story |
| A-05 | Without an order: guard with a leash of 3 | Keeps missions closest to today | Rejected by the owner: not how the free map plays |
| A-06 | Quiet start by a later "first attack" of the profile | No new idea | Does nothing for sides without a city; with the change of stage 4b the value hardly matters either (idle players hurt by round 15: 28 with it, 32 to 37 without) |
| A-07 | Save the memory of the AI | Exact continuation after a load | Large and private data in the save for a difference seen in 1 of 214 games; the free game does not do it either |
| A-08 | Put the directive into the session | No new parameter | Mixes what is with what is wanted; the session type is exactly today's problem |
| A-09 | Inject the computer players through a Riverpod override | Usual in Flutter | 212 test and tool files create a container or scope; the engine already has two registries (`ObjectiveLibrary`, `Maps`) that are filled at the start (ADR-002) |
| A-10 | Give enemies cities so that the central AI works unchanged | No change for sides without a city | Rejected by the owner |
| A-11 | Keep the fog for the AI in missions | Fairer in theory | Sides would stand around in ten missions; rejected by the owner |
| A-12 | One class per order | Familiar pattern | Eight classes that differ in four values (6.2.2) |
| A-13 | Convert all missions in one pull request | Script AI gone at once | 49 missions need rework and a play test |
| A-14 | Two packages, tactics and strategy | Even stronger border | One package with checked layers gives the same with less overhead; can be split later along the layer |

## 11. Software architecture

### 11.1 Components and responsibilities

**Packages.** An arrow means "may import".

| Package | Contains | May import |
|---|---|---|
| `game_world` | terrain, maps | – |
| `game_core` | models, rules, commands, services; **orders, briefs, conditions; level and style names; head start; the port `ComputerPlayers`** | `game_world` |
| `game_ai` (new) | everything that thinks | `game_core`, `game_world` |
| `game_scenarios` | missions, scenarios, bulk data | `game_core`, `game_world` (**not** `game_ai`) |
| `flutter_app`, `backend_service` | put the parts together at start-up | all they need |

**What the engine keeps, and why.** Data that rules, starts, saves and missions need is not AI:

| Moves out of `agents/` into the engine | To | Why |
|---|---|---|
| `AiView.powerOf`, `strengthOf` | `rules/unit_strength.dart` | A rule about units; used by `army_strengths`, `stats_service` and the app |
| `AiDifficulty`: names, labels, `available`, `allowsPlaystyle` | `models/ai/ai_difficulty.dart` | Saved names, menu. `available` and `allowsPlaystyle` ask the network and the dials today; in the engine they are **constants of the enum**. A test in `game_ai` compares them with the dials and checks that the network of "Adaptive AI" is built in. |
| `Doctrine`: names, labels | `models/ai/doctrine.dart` | Saved names, leaders, menu |
| `AiHandicap`, and as a constant of `AiDifficulty` which level has which | `scenario/start/ai_handicap.dart` | A rule of the start. Written once: `AiLevels` takes the value from the enum. |
| new `AiSetting(level, style)` | `models/ai/ai_setting.dart` | Replaces `AiProfile` in `AiSeat`, `StartPlan` and `GameStateNotifier`; `StartedGame.profiles` is no longer needed (D-17) |

The dials stay in `game_ai` and are attached by extensions, so existing calls keep compiling with one more import:

```dart
extension AiDials on AiDifficulty { AiProfile get profile => ...; }
extension DoctrineDials on Doctrine { StrategyKnobs get knobs => ...; }
```

**Layers inside `game_ai`**, from the bottom up. A folder imports itself and the folders below it. Lines are
today's, rounded.

| Layer | Folder | Contains | Lines |
|---|---|---|---|
| 1 | `dials/` | levels, profile, strategy dials, deal policy | 970 |
| 2 | `session/` | `AgentSession`, `UnitLock`, `CombatSession`, `PlayerAgent`, `AiDirective`, timing | 430 |
| 3 | `picture/` | what is on the map: `AiView`, map scan, land search, counter table, fort memory | 4,130 |
| 4 | `mind/` | what the AI makes of it: memory, threat, plan, doctrine chooser | 2,380 |
| 5 | `combat/` | fighting: **`Engagement`**, tactics, military, fleet, air, siege, defence, covert | 5,990 |
| 6 | `empire/` | everything else: economy, research, training, expansion, diplomacy, hunt | 5,490 |
| 7 | `orders/` | **`OrderExecutor`**, **`DirectiveReader`** | 450 → about 400 |
| 8 | `brains/` | `RuleBasedAgent`; the network player with its input, weights and arithmetic; erratic player; settler pilot; **`CentralPlayers`** (today `TurnOrchestrator`) | 1,370 |
| 9 | `training/` | training environment of the network; own library `training.dart`, the only one with Riverpod | 860 |

This is not a wish: [`analysis/layers.py`](analysis/layers.py) assigns all 70 files to these layers and checks today's imports.
Two imports point upwards today. After six cuts there are none, and no cycle is left inside the AI:

| Cut | What moves |
|---|---|
| `ai_view` → `ai_plan` | one constant (`AiPlan.capitalBonus`) to `picture/` |
| `ai_view` → `counter_picker` | two forwarding methods; callers ask `CounterPicker` |
| `ai_memory` → `doctrine` | the enum (to the engine, see above); the chooser stays in `mind/` |
| `ai_memory` → `idle_army` | the small class `LandReach` to `picture/` |
| `idle_army` → `ai_plan` | the land search (about 440 of the 1,284 lines of `ai_plan.dart`) to `picture/land_field.dart` |
| `air_module` → `rule_based_agent` | the static helper `timed` to `session/` |

One rule goes beyond the order of the layers: `orders/` and `empire/` do not import each other (drawn side by side in 12.1). The executor
needs `combat/` and below; a side without a city never needs the economy code.

**New building blocks** (small on purpose):

| Block | Layer | Responsibility | Made from |
|---|---|---|---|
| `Engagement` | combat | "Strike the best target this unit can reach, among tiles it may stand on." Target choice, tile choice, command. | `MilitaryModule._engage` and helpers; `MilitaryModule` calls it too |
| `March` | combat | "Get this unit towards a place", with walls, passages, ships | `MapScan.stepToward`, `landStep`, the marching parts of the script AI |
| `OrderExecutor` | orders | The table of 6.2.2: chooses goal and limits, calls the two above | replaces `ScriptedAgent` |
| `DirectiveReader` | orders | State → `AiDirective` for free game and mission | new |
| `UnitLock` | session | Refuses commands for locked units, with cargo and carriers. Filled from the directive: `reserved` at the start of the turn, the ordered units after the executor has run. So the executor needs no special right, and `CombatSession` keeps no list of its own. | taken out of `CombatSession` |
| `CentralPlayers` | brains | Implements the port: order of the players (rotating by `turn % count`), agents and their memory, errors, log | `TurnOrchestrator`, renamed; the old name goes |
| `AiInsight` | brains | What a screen may ask about a computer player: forecast of an answer, present style | `DiplomacyModule.prognosis`, `ruleAgents` |
| `OrderRules` | engine, `rules/objectives/` | State → which behaviour applies to which unit | `ScriptedAgent._orders` |
| `SideBrief` | engine, `rules/objectives/` | Parameters of a directed side | new |

The code that becomes `Engagement` reads four things from `AiPlan` today (`focusedFire`, `fullTactics`, `allFronts` and the profile). All
four come from the level, none from the plan of the turn. They become constructor parameters, so an ordered unit needs no plan. This is what makes "same code decides" true: `MilitaryModule` and
`OrderExecutor` differ in *which* targets and tiles they allow, never in how one is chosen.

### 11.2 Data model and persistence

| Data | Owner | Saved? |
|---|---|---|
| Orders, briefs, implied triggers | mission definition (`ObjectiveLibrary`) | no, looked up by mission id, as today |
| "Until" and "quiet" have happened | `ObjectiveState.fired` (`until:<order id>`, `quiet:<side>`) | yes, existing field |
| That a side is directed | `ScenarioState.seats`, new value `SeatRole.directed` | yes, existing field |
| Level and style | `GameState.aiLevels`, `aiStyles` | yes, as today |
| `AiDirective` | nobody: worked out each turn | no |
| `AiMemory` | `CentralPlayers`, per game | no, as today |

Old saves need no migration. `seats` stays, because three rules ask it too: a mission side is not eliminated without units
(`GameState.isEliminated`), `Rout` only takes such sides from the map, and their technologies need a library to count. The values
`assault` and `guard` stay readable after stage 7, so that an old save reaches the message "this mission no longer exists" instead
of a parse error. An older app version cannot read a save with `directed`; that is accepted, as with every new unit.

### 11.3 Interfaces and commands

No new command: the AI uses the commands that exist. The replay format and `rulesVersion` stay.

**The port** (engine, `services/game/computer_players.dart`), as small as the engine needs it:

```dart
/// The computer players as the engine sees them. The package game_ai fills it in.
abstract interface class ComputerPlayers {
  /// One state after each computer player has moved, so that a screen can draw in between. Level and style of each
  /// come from the state; [fallback] is for seats without a level.
  Iterable<GameState> playRound(GameState state, {required AiSetting fallback});

  /// Plays one side for its owner (autopilot "Full"); [releaseSide] ends it.
  GameState playSide(GameState state, String playerId, AiSetting setting);
  void releaseSide(String playerId);

  /// Forgets everything (new game, load).
  void reset();

  /// Filled once at start-up, like `ObjectiveLibrary` and `Maps`.
  static void install(ComputerPlayers Function() create) { ... }
}
```

`TurnService` creates its own instance from the installed factory, so each game keeps its own memory. Without an installation a
stand-in takes its place and throws a clear error when a computer player has to move: a silent no-op would hide a forgotten call.
`CentralPlayers` drops the agent of a player whose setting has changed since its last turn, as the orchestrator does today.

**What the app needs beyond the port.** `flutter_app` depends on `game_ai` directly; the port keeps the *engine* free of the AI, not the
app. Most of the about 30 app files that name an AI type only use names and labels (`AiDifficulty`, `Doctrine`), which come from the
engine. These use the AI itself: `main.dart`, `screens/game_screen.dart`, `services/autopilot/combat_runner.dart` and `settler_runner.dart`,
`widgets/combat_autopilot_sheet.dart`, `ui3d/army/army_overview.dart` (strength, from then on an engine rule), and under `ui3d/hud/` the diplomacy
window (`diplomacy_forecast`, `diplomacy_details`, `diplomacy_country_card`, `diplomacy_countries`, `diplomacy_3d`). They get what they ask today (the
forecast of an answer, the present style, the diplomacy memory of a level) from **one** class of `game_ai`, `AiInsight`, built from the
`CentralPlayers` of the running game. The reach into `ruleAgents[...].memory` ends.

**Entry points that change**

| Entry | Change |
|---|---|
| `flutter_app/lib/main.dart`, `main_3d.dart`, `flutter_app/test/flutter_test_config.dart` | one line: `CentralAi.install();` next to `Campaign.install()` |
| `backend_service/bin/server.dart` | the same line. The backend installs nothing today (it only offers the free game); a test starts a game over the API and ends a round, so a forgotten line shows in CI |
| `GameStateNotifier.setAiProfile`, `setAiPlayerProfile` (29 test files, 19 tools) | take an `AiSetting`; tools and tests with hand-made dials use an extension of `game_ai` with today's names |
| `GameStateNotifier.ruleAgents`, `allRuleLogic`, `aiPhases`, `aiDoctrines` | leave the engine; tools ask `CentralPlayers` |
| `CombatRunner`, `SettlerRunner` | build a directive instead of relying on the session type |
| `PlayerAgent.playTurn(session)` | `playTurn(session, directive)`; the network player passes it on (one line, Q-01) |

**Public surface of `game_ai`:** `game_ai.dart` exports `CentralAi`, `CentralPlayers`, `AiDirective`, `AgentSession`,
`CombatSession`, `RuleBasedAgent`, `SettlerPilot`, the dials and `AiInsight`. Eight engine files the AI needs are not exported by
`game_core` today (`rule_helpers`, `tile_area`, `list_changes`, ...). They go into a second library `package:game_core/ai_support.dart`, so
that the main library does not grow.

### 11.4 Determinism, performance and platform constraints

- **Determinism.** The directive is a pure function of state and mission. Units are visited in the order of the state's list, as today.
- **Static state.** `agents/` has about 130 static variables that are not constants. Caches keyed by the state they were made from are
  fine and stay. Trial switches (`AiExperiment`) and counters are empty in play and stay for the tools. What carries a *decision* from one
  place to another must go: `AiView.visionBonus` becomes a field of the view. `externalKnobs` and `neuralPlayers` belong to the network's
  interface and stay (C-02). Stage 2 writes this list down and adds a check to `tool/arch` that refuses a new one.
- **The check itself.** `determinism_check.dart` plays three sets of free games. Stage 1 adds a set of missions and one with the combat
  autopilot. The comparison must skip a set that the base does not know yet, or its own pull request would fail.
- **Performance.** A side whose units all have orders makes no plan and stays as cheap as today. A free side costs what a small free
  player costs. The view is built once per turn and shared by executor and plan.
- **Web.** No new platform library, no isolates.
- **Architecture check** (`tool/arch/lib/rules.dart`): entries for `game_ai` in `mayUse`, `externalPackages`, `publicLibraries` and
  `_gamePackages`; the search for unseeded randomness and clocks covers it; new table for its layers; `agents` disappears from
  `engineFolders`, so nobody can add it again.
- **CI:** a job `game-ai` in `tests.yml` and its mirror in `tool/check.sh` (a test compares the two), the path in `deploy-pages.yml`.

### 11.5 Architecture decision records (ADR)

#### ADR-001: The computer players are a package of their own

- **Status:** Proposed
- **Date:** 2026-12-28
- **Context:** `agents/` is a third of the engine, in cycles with rules and services. The engine is already split (`game_world`,
  `game_core`, `game_scenarios`) and the owner wants more packages in the long run
  ([D-56 of the scenario engine](../scenario_engine/ConceptScenarioEngine.md)).
- **Decision:** `packages/game_ai` depends on `game_core`. The engine defines a port. Tests and tools that need both use
  `game_ai` as a development dependency of `game_core`, as they do with `game_scenarios` today.
- **Consequences:** + the compiler refuses a rule that asks the AI; + engine tests and AI tests run in separate CI jobs; + multiplayer and
  the language model get one entry. − about 112 of 241 test files of `game_core` use AI classes or play rounds: those about the AI
  move, the others get one line; − 32 tools change imports; − 51 documents name paths.
- **Alternatives:** A-01 (fallback), A-14.

#### ADR-002: The computer players are registered at start-up

- **Status:** Proposed
- **Date:** 2026-12-28
- **Context:** `TurnService` creates its orchestrator itself. 212 files of tests and tools create a container or scope.
- **Decision:** a static factory, filled once per program, like `ObjectiveLibrary.register` and `Maps.register`.
- **Consequences:** + one line per program, one pattern for all three registries; + each game still has its own instance. − A global:
  a test that wants other players must set and restore it; the stand-in reports a forgotten call.
- **Alternatives:** A-09.

#### ADR-003: Orders are resolved in the engine and executed in the AI

- **Status:** Proposed
- **Date:** 2026-12-28
- **Context:** `ScriptedAgent` does both today. Conditions need the state of the objectives, which is engine data.
- **Decision:** `OrderRules` answers "unit → behaviour"; the directive carries only the answer. Extends
  [ADR-001 of the campaign](../campaign_lives/ConceptCampaignLives.md) (orders are data), which stays valid.
- **Consequences:** + `game_ai` knows no conditions, triggers or missions; + the same executor can take orders of the player later;
  + script AI and central AI share the resolution while both exist. − One more class.
- **Alternatives:** resolve in `DirectiveReader`: the AI would depend on the mission rules.

#### ADR-004: Latches are implied triggers

- **Status:** Proposed
- **Date:** 2026-12-28
- **Context:** "until" and the quiet start need one saved bit each; a loaded game must play on.
- **Decision:** `Objectives` derives a trigger without effects from each `until` and each quiet start. Ids are explicit and stable.
- **Consequences:** + no new saved field, no new evaluation code, same timing as all triggers; + 105 hand-written triggers can go when
  their mission is converted. − An order with `until` needs an id; changing the id in a released mission forgets the mark.
- **Alternatives:** a saved field of its own; an id from the position in the list (breaks when an order is inserted).

#### ADR-005: A lock in the session instead of agreements between modules

- **Status:** Proposed
- **Date:** 2026-12-28
- **Context:** `AiMemory.drafted` marks units for the modules; not every module asks it, and some take marks away.
- **Decision:** `AgentSession` refuses commands of locked units (`UnitLock`). The mark stays as a hint, so that modules do not plan with
  units they cannot move.
- **Consequences:** + holds for every module, also future ones; + the executor runs before the units are locked, so it needs no key;
  + `CombatSession` shrinks to "dispatch through the player's controller" and its rules about what may be done in the player's name. − A refused command costs a little time; tests expect zero of them.
- **Alternatives:** check in each module.

## 12. UML and other diagrams

### 12.1 Overview (block diagram)

Packages and the way of a mission's orders to the units.

```mermaid
flowchart TB
    subgraph apps [Programs]
        APP[flutter_app]
        BE[backend_service]
    end
    subgraph scen [game_scenarios]
        MIS[Missions: pieces, orders, briefs]
    end
    subgraph ai [game_ai]
        CP[CentralPlayers]
        DR[DirectiveReader]
        OE[OrderExecutor]
        RB[RuleBasedAgent]
    end
    subgraph core [game_core]
        PORT([port ComputerPlayers])
        TS[TurnService]
        OR[OrderRules and triggers]
        CMD[Commands and rules]
    end
    WORLD[game_world]

    APP -->|install| CP
    BE -->|install| CP
    APP --> MIS
    TS --> PORT
    CP -.->|implements| PORT
    MIS -->|registers| OR
    CP --> DR
    DR --> OR
    CP --> RB
    RB --> OE
    RB --> CMD
    OE --> CMD
    CMD --> WORLD
```

Layers inside `game_ai` (an arrow means "uses"; every layer may use all below it).

```mermaid
flowchart TB
    T[training] --> B[brains]
    B --> O[orders]
    B --> E[empire]
    O --> C[combat]
    E --> C
    C --> M[mind]
    M --> P[picture]
    P --> S[session]
    S --> D[dials]
```

### 12.2 Structure (class diagram)

```mermaid
classDiagram
    class ComputerPlayers {
        <<interface, game_core>>
        +playRound(state, fallback)
        +playSide(state, id, setting)
        +releaseSide(id)
        +reset()
    }
    class CentralPlayers {
        <<game_ai>>
        -agents
    }
    class PlayerAgent {
        <<interface>>
        +playTurn(session, directive)
    }
    class AgentSession {
        +state
        +real
        +issue(command)
    }
    class UnitLock {
        +close(unitIds)
        +allows(state, command)
    }
    class AiDirective {
        +setting
        +economy
        +diplomacy
        +orders
        +otherwise
        +reserved
    }
    class Behaviour {
        <<sealed, game_core>>
    }
    class OrderExecutor {
        +run(units)
    }
    class Engagement {
        +strike(unit, allowedTiles)
    }
    class March {
        +towards(unit, place)
    }
    ComputerPlayers <|.. CentralPlayers
    CentralPlayers o-- PlayerAgent
    PlayerAgent <|.. RuleBasedAgent
    PlayerAgent <|.. NeuralAgent
    NeuralAgent --> RuleBasedAgent
    PlayerAgent ..> AgentSession
    PlayerAgent ..> AiDirective
    AgentSession *-- UnitLock
    AgentSession <|-- CombatSession
    AiDirective o-- Behaviour
    RuleBasedAgent --> OrderExecutor
    RuleBasedAgent --> MilitaryModule
    OrderExecutor --> Engagement
    OrderExecutor --> March
    MilitaryModule --> Engagement
    MilitaryModule --> March
```

Mission data in the engine.

```mermaid
classDiagram
    class Objectives {
        +stages
        +triggers
        +orders
        +briefs
        +impliedTriggers
    }
    class Order {
        +side
        +groups
        +behaviour
        +when
        +id
        +until
    }
    class SideBrief {
        +quietRounds
        +otherwise
        +economy
    }
    class OrderRules {
        +of(state, playerId)
    }
    class ObjectiveState {
        <<saved>>
        +fired
    }
    Objectives o-- Order
    Objectives o-- SideBrief
    Order o-- Behaviour
    Order o-- Condition
    OrderRules ..> Objectives
    OrderRules ..> ObjectiveState
```

### 12.3 Behaviour (sequence diagram)

One turn of a directed side.

```mermaid
sequenceDiagram
    participant TS as TurnService
    participant CP as CentralPlayers
    participant DR as DirectiveReader
    participant OR as OrderRules
    participant AG as RuleBasedAgent
    participant OE as OrderExecutor
    participant S as AgentSession
    TS->>CP: playRound(state)
    loop each computer player
        CP->>DR: directive for the player
        DR->>OR: which order applies to which unit?
        OR-->>DR: unit to behaviour
        DR-->>CP: AiDirective
        CP->>AG: playTurn(session, directive)
        AG->>S: lock the reserved units
        AG->>OE: run(orders)
        OE->>S: move and attack
        AG->>S: lock the ordered units
        opt units are left under Free
            AG->>AG: view, memory, plan
            AG->>S: commands of the modules
            S-->>AG: refused for locked units
        end
        CP-->>TS: next state
    end
    TS->>TS: end of round, triggers are checked
```

### 12.4 Life cycle (state diagram)

A directed side. Orders per group go on beside it.

```mermaid
stateDiagram-v2
    [*] --> Quiet: mission starts
    [*] --> Released: quietRounds is 0
    Quiet --> Released: attacked, or player near, or time is up
    Quiet: Quiet start
    Quiet: units without an order stand and strike in reach
    Released: Released
    Released: units without an order play as on the free map
    Released --> Ordered: an order for the whole side applies
    Ordered --> Released: its until has fired, or its when no longer holds
    Quiet --> Ordered: an order for the whole side applies
    Ordered --> Quiet: it ends and the quiet start is not over
```

### 12.5 Logic (flowchart)

What a unit does in a turn.

```mermaid
flowchart TD
    U[unit] --> R{steered by the player?}
    R -->|yes| X[left alone]
    R -->|no| O{does an order of the list apply?}
    O -->|first one| F0{is it Free?}
    F0 -->|no| E[executor: table of 6.2.2]
    O -->|none| Q{quiet start over?}
    Q -->|no| ST[Stand]
    Q -->|yes| W{otherwise}
    W -->|Free| F[central AI as on the free map]
    W -->|Guard, Stand, Assault| E
    F0 -->|yes| F
    ST --> E
```

## 13. Impact analysis

| Area | Impact | Action needed |
|---|---|---|
| Game rules (`packages/game_core`) | `agents/` leaves. New: port, `OrderRules`, briefs, `until`, two conditions, unit strength as a rule | stages 2 to 4 |
| Computer players / AI | New home, layers, directive. Same moves in the free game except for rivals without a city (4b) | determinism check; owner's word on `neural/` (Q-01) |
| Saves and migration | No new field, one new role value, new trigger ids | test: old saves load, `assault` and `guard` stay readable |
| Replays, commands, determinism | No new command, `rulesVersion` stays. Replays record commands, so they do not depend on the AI | extend the check first (stage 1) |
| Backend / multiplayer | Backend installs the AI. Multiplayer concept: `TurnOrchestrator.playPlayer` becomes `playSide` | one line; note in that concept when it is built |
| UI and rendering | Imports in about a dozen files; the diplomacy window asks `AiInsight` | no UX approval needed for imports; Q-05 |
| Balance | Free game: only stage 4b. Campaign: 49 of 100 missions need rework by the trial | chapter by chapter with play tests |
| Performance | Free game none; missions up to a third more in the trial (idle player), still below 1.5 ms per round | N-03, measured per chapter |
| Documentation and tests | 51 documents name `agents/` paths; about 112 engine test files are affected | fix living documents (`docs/ai`, `ai_levels.md`); old concepts keep their paths and get one note |

## 14. Risks and mitigations

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| K-01 | The free game changes unnoticed while the code is untangled | medium | high | stage 1 before everything; every slice of stages 2 to 4 green without `game-change`; network golden test |
| K-02 | Converted missions become unfair or lose their story | high | high | model solution must win with the same stars; pilot played by the owner; one chapter per pull request; orders where the story needs them |
| K-03 | The move collides with parallel work on the AI | medium | medium | stage 3 is one mechanical pull request (`git mv` and imports) on a day without open AI work; announce it to running sessions |
| K-04 | The central AI commands ordered units anyway (seen in the trial) | medium | medium | hard lock (ADR-005); test expects no refused command |
| K-05 | A forgotten special case of the script AI (carts, ships, breach per unit) | medium | medium | list in 21.3 becomes a test table before the script AI is touched |
| K-06 | Double effort while both AIs exist | certain | low | they share `OrderRules` at once; no new features for the script AI from stage 4 on |
| K-07 | The conversion stops half-way | medium | medium | each stage is useful alone: after stage 3 a clean package, after stage 5 consistent new missions; mixed campaigns work |
| K-08 | Idle or lost players are attacked too early | low | medium | quiet start; the idle player is one of the three test players |
| K-09 | `Engagement` changes the order of equal targets | medium | high (determinism) | moved, not rewritten; the check compares move for move |
| K-10 | A hand-written trigger is removed that another condition still names (`Fired('...')`) | medium | medium | triggers go only together with the conversion of their mission; a test over all missions refuses `Fired` with an unknown id |
| K-11 | The plan of the free units counts ordered ones and attacks too boldly | medium | low | Q-07; pilot missions with both kinds of units |
| K-12 | A player loses a running game of a converted mission | certain for games in progress | low | known rule (D-13); say it in the release notes; one release per chapter, not per mission |

## 15. Open questions

| ID | Question | Options | Recommendation | Needed by | Status |
|---|---|---|---|---|---|
| Q-01 | May `agents/neural/` and the imports of `tool/train_es.dart` be touched for the move (paths, imports, one parameter passed on)? | yes, mechanically / leave the network in place | yes: weights, inputs and training logic stay byte for byte, the golden test proves the same decisions | stage 3 | Open (owner) |
| Q-02 | Is stage 3 (package) wanted at once or only after the pilot? | before / after / never (A-01) | before: every later file is then born in the right place | Go | Open (owner) |
| Q-03 | "Near" when armies start close together | one tile closer than at the start / only when attacked | the first; test it in the pilot | stage 5 | Open |
| Q-04 | Should a side that loses its last ordered goal (post taken) stay under its order? | yes / free it | yes: the mission says it with `until` if it wants more | stage 5 | Open |
| Q-05 | What does the diplomacy window show for a directed side? | as today / "does not negotiate" | look in the pilot; a new text goes to the UX expert | stage 5 | Open |
| Q-06 | Do blunt test players need to win as often as today (27 of 100)? | yes / fewer is fine | fewer is fine (23 in the trial): the model solution is the yardstick | stage 6 | Open |
| Q-07 | Should the plan of the free units leave ordered units out when it weighs strength? | yes, for directed sides / as the autopilot does today | yes, by a list handed to the view that is empty in the free game; the autopilot stays as it is (C-01) | stage 5 | Open |

## 16. Implementation plan

| Stage | Scope | Exit criteria | Must not change | Depends on |
|---|---|---|---|---|
| 1 Measure | Determinism check plays missions and the combat autopilot too. Figures of the trial as a tool. | Both new sets run in CI, twice with the same result | any game | – |
| 2 Untangle | The port, engine data out of `agents/`, one owner for settings, the six cuts, `Engagement` and `March`, list of static state, layer check as a table of file names | `layers.py` reports no upward import and no cycle inside the AI; nothing of the engine imports `agents/` except the public library | any game | 1 |
| 3 Package | `packages/game_ai`, tests and tools follow, CI, `tool/arch`, `docs/ai` | all jobs green; `agents/` is gone; network golden test unchanged | any game; content of `neural/` | 2, Q-01 |
| 4 Orders | `OrderRules`, `until`, briefs, `AiDirective`, `UnitLock`, `OrderExecutor`, `SeatRole.directed`. No mission uses them. Autopilots switch to the directive. | parity test (R-02), order table test, lock test | any game | 2 (3 recommended) |
| 4b Side without a city | target and strength from the army | before and after in 200 free games: no level or style shifts beyond noise | games in which nobody loses the last city | 1 |
| 5 Pilot | Three missions: The Persian Gates (`alexander_05`, fog, fortress), Prague (`frederick_06`, sallies), Vimy Ridge (`foch_05`, fog, trenches) | model solutions win with the same stars; idle player never wins; **the owner has played them** | other missions | 4, 4b |
| 6 Chapters | One pull request per chapter, easy ones first (varga, foundations, hannibal) | as 5, for each mission | finished chapters | 5 |
| 7 Clean up | Delete `ScriptedAgent`, `SeatRole.assault/guard` as playable roles, `Land`, unused triggers | no reference left; old saves get the message | any game | 6 |

**Approval gate.** Nothing is built before an explicit "Go". Not approved yet.

**Slicing into pull requests** (each slice small and, until the first behaviour change, behaviour-preserving):

1. Stage 1: determinism sets for missions and autopilot.
2. Stage 2a: unit strength to `rules/`. 2b: level, style, handicap and `AiSetting` to the engine. 2c: port and registration, settings
   only in the state. 2d: the six cuts, layer table and static state in `tool/arch`. 2e: `Engagement` and `March` out of `MilitaryModule`.
3. Stage 3: one pull request, only `git mv`, imports, `pubspec`, CI. Nothing else, so that a reviewer can check it by tool.
4. Stage 4a: `OrderRules` (the script AI uses it at once), `until`, briefs, test for unique ids. 4b as above, on its own. 4c: `UnitLock`,
   directive, autopilots. 4d: executor, `directed`, parity test.
5. Stage 5: one pull request per pilot mission. Stage 6: one per chapter. Stage 7: one.

Every pull request is written in a session of its own, reviewed, and merged only when `ci-ok` is green.

Feature flags and compatibility: none needed. `SeatRole.directed` is the switch, per side and per mission: both AIs can live side by side
in one release.

Rollback: stages 1 to 4 and 7 are reverted as pull requests without effect on saves. A converted mission is reverted by restoring the
old definition under its old id; stars follow through `formerIds`. Stage 4b is a revert with the label `game-change`.

## 17. Test and validation plan

- Unit tests:
  - `OrderRules`: first match, groups, `when`, `until` before and after the latch, unique ids over all missions (no AI needed).
  - `OrderExecutor`: a table test, one small map per row of 6.2.2 and per special case of 21.3.
  - `UnitLock`: every command type with a locked unit, a locked passenger, a locked aircraft on a carrier.
  - **Parity** (R-02): about 20 situations (enemy beside me, enemy one tile out of reach, wounded, tower ahead, outnumbered, ship, aircraft).
    Each is set up as a free game and as a directed side without orders (`quietRounds: 0`), with the same level, style and memory; the lists
    of commands must be equal. What differs on purpose is switched to the same value in both: no fog, no economy, no diplomacy.
  - Engine data: every offered level has dials; `allowsPlaystyle` and handicap agree with the profile.
- Determinism and replay checks: three sets of today plus missions and autopilot; the same game twice; loading in the middle of a mission
  gives the same directives; network golden tests (`features_golden_test.dart`, `tool/neural_golden.dart`); no unseeded randomness (`tool/arch`).
- Balance and AI tournaments: stage 4b only, by the protocol in [`docs/ai/measuring.md`](../../ai/measuring.md). Missions: the three test
  players of the trial (model solution, blunt, idle) before and after each conversion.
- UI checks (screenshots, devices): none, no screen changes. The app tests run in CI.
- Acceptance criteria (how we know the concept works in play):
  - The owner plays the three pilot missions and finds the enemies react as on the free map.
  - No enemy opens the battle in the first 8 rounds while the player keeps away, unless the briefing says so.
  - After stage 7 a search for tactics (target choice, marching) finds one place each.

## 18. Review log

Raw reports: [`reviews/`](reviews/).

| Date | Reviewer | Scope | Finding | Resolution |
|---|---|---|---|---|
| 2026-12-28 | AI reviewer 1, architect ([report](reviews/2026-12-28-architect-1.md)) | whole concept against the code | `available` and `allowsPlaystyle` cannot move to the engine as they are | Accepted: constants of the enum plus a test (11.1) |
| 2026-12-28 | AI reviewer 1 | economy | "Released" was described as a moment, which the state does not tell | Accepted: a question to the state, no mark (6.2.3) |
| 2026-12-28 | AI reviewer 1 | port | Too wide; settings are kept twice; what the app needs is unclear | Accepted: four members, D-17, `AiInsight`, list of app files (11.3) |
| 2026-12-28 | AI reviewer 1 | lock | How does the executor pass its own lock? Free plans count ordered units | Accepted: units are locked after the executor has run (6.1); K-11, Q-07 |
| 2026-12-28 | AI reviewer 1 | static state | About 100 static variables, only one was named | Accepted: groups, list and check (11.4) |
| 2026-12-28 | AI reviewer 1 | numbers | Several figures were not in the repository | Accepted: [`trial_notes.md`](analysis/trial_notes.md), four more columns in the results. One claim (leash makes no difference) was wrong and is corrected (6.3) |
| 2026-12-28 | AI reviewer 1 | risks | Removed triggers, running games, set-up of the parity test | Accepted: K-10, K-12, section 17 |
| 2026-12-28 | AI reviewer 1 | entry points | `main_3d.dart` missing; the backend installs nothing today | Accepted (11.3) |
| 2026-12-28 | AI reviewer 1 | handicap | One level described in two packages | Accepted in part: the value must be in the engine (start), written once and read by the dials (11.1) |
| 2026-12-28 | AI reviewer 1 | fog | Contradiction between `seesAll` and the static of the same name | Rejected as a contradiction (two different things); renamed to `ignoresFog` |
| 2026-12-28 | AI reviewer 1 | counts | Other numbers for changed files | Rejected after a recount (19 + 10 test files, 19 tools; 241 test files directly in `test/`) |
| 2026-12-28 | AI reviewer 1 | wording, glossary | About ten small points | Accepted. The stale sentence on app tests in `docs/ai/README.md` is corrected with stage 3 |

## 19. History

| Date | Change |
|---|---|
| 2026-12-28 | Document created from the talks with the owner on 2026-12-28 and the trials of the same day. |

## 20. References

- Code: `packages/game_core/lib/src/agents/`, `packages/game_core/lib/src/rules/objectives/`,
  `packages/game_core/lib/src/services/game/turn_service.dart`, `packages/game_scenarios/lib/src/campaign/mission_kit.dart`,
  `flutter_app/lib/services/autopilot/`, `tool/arch/lib/rules.dart`
- Related docs: see the header; also [`docs/ai/levels-and-styles.md`](../../ai/levels-and-styles.md),
  [`docs/ai/measuring.md`](../../ai/measuring.md), [`docs/backlog.md`](../../backlog.md) (three missions with passive guards)
- External (papers, games, articles): none used

## 21. Appendix

### 21.1 The trial

On 2026-12-28 a throw-away change let the central AI play the script sides: [`analysis/trial.patch`](analysis/trial.patch) on
`5c712ebb`, driver [`analysis/trial.dart`](analysis/trial.dart). All 100 missions, unchanged, with three test players each: the model
solution, a blunt attacker, an idle player. One seed per mission. No agent error in any game. Raw results in
[`analysis/trial_results.csv`](analysis/trial_results.csv), figures from [`analysis/summary.py`](analysis/summary.py),
which also shows the variants without an earliest round for an attack (A-06).

| Variant | Solution wins | Same or better | Fewer stars | Loses | Blunt wins | Idle first hurt by round 8 / 9–15 / 16+ / never |
|---|---|---|---|---|---|---|
| Today | 100 | 100 | 0 | 0 | 27 | 23 / 16 / 12 / 49 |
| **As proposed** (quiet 8, orders kept, `assault` sides storm, then free on Medium) | 68 | 51 | 17 | 32 | 23 | 27 / 19 / 24 / 30 |
| All sides free after the quiet start | 63 | 45 | 18 | 37 | 22 | 16 / 12 / 31 / 41 |
| … Rusher | 60 | 43 | 17 | 40 | 21 | 16 / 12 / 40 / 32 |
| … Turtle | 63 | 45 | 18 | 37 | 22 | 16 / 12 / 22 / 50 |
| … Raider | 60 | 44 | 16 | 40 | 22 | 16 / 12 / 40 / 32 |
| … Very easy | 66 | 54 | 12 | 34 | 25 | 14 / 10 / 25 / 51 |
| … Hard | 50 | 40 | 10 | 50 | 20 | 17 / 44 / 12 / 27 |

What follows from it:

- About half of the missions work without rework, before anybody has adapted a single order.
- The quiet start works: idle players are hurt early about as often as today.
- Style shifts when a free side strikes by itself, hardly what happens before. Level matters from Medium to Hard, not below.

Rework by chapter (loses / fewer stars / same): foundations 2/0/8, alexander 5/1/4, hannibal 1/2/7, caesar 7/2/1, genghis 5/1/4,
frederick 2/2/6, napoleon 3/3/4, foch 4/4/2, ike 3/2/5, varga 0/0/10.

Limits: one seed; the "assault" sides still fought with the old code in the proposed variant; the trial had a leash and target choice of
its own, not the planned `Engagement`; the rule for armies that start close together was not in it.

### 21.2 Checked and not checked

- Checked by script: all counts in 2.1, layers and cuts (11.1), trial figures (21.1). Single figures of earlier runs are in
  [`analysis/trial_notes.md`](analysis/trial_notes.md); their raw logs are not kept.
- Read in the code: the way of a turn, the lock of `CombatSession`, rules that ask `seats`.
- **Not** checked: how many of the 112 engine test files really move; the effect of the head start on a directed side; how the diplomacy
  window looks in a mission (Q-05); time per round on a phone.

### 21.3 What the script AI can do that must not get lost

| Special case | Today in `scripted_agents.dart` | Kept by |
|---|---|---|
| Unarmed units (carts) march, never charge | `_storm` returns without a combat capability | executor table |
| Each unit finds its own wall to breach | `findBreach` per unit | `March` |
| Ships ordered onto land take water they can fire from | `_firingWater` | `March` |
| Aircraft: one patrol per base, strike under Assault, rest when badly damaged | `_fly`, `_strikeByAir` | executor |
| Protect without a living ward falls back | to the role of the side | the order no longer applies, so the next one or `otherwise` counts (a wanted change: there is no role any more) |
| Orders are read once per turn | `_orders` | `OrderRules`, called once |
| Units aboard are left alone | `isEmbarked` | executor and lock |

### 21.4 How to run the scripts

```bash
python3 docs/concept/central_ai/analysis/layers.py
```

```bash
python3 docs/concept/central_ai/analysis/summary.py
```

`count_missions.dart` and `trial.dart` are copied into `packages/game_scenarios/test/` to run (they import its test support); the trial needs
`trial.patch` applied first.
