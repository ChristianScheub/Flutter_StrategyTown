# Concept: One computer player for everything (central AI)

> **IMPLEMENTED**: built as described here; the log of the work stands in [progress.md](progress.md).
>
> Where this document says "today", it means the state before the rebuild. How things are now stands in the code and in the
> [README of the package](../../../packages/game_ai/README.md).

| | |
|---|---|
| **Status** | Implemented |
| **Created** | 2026-12-28 |
| **Last updated** | 2026-12-29 |
| **Implementation** | Stages 0 to 8 built, log in [progress.md](progress.md) |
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

The game had two computer players. The **central AI** played the free game, the scenarios and the autopilots; it had been
tuned for a long time. A small **script AI** played 233 of the 237 computer sides of the campaign. It fought with its own, much
simpler code, so the same situation played out differently in a mission than on a free map.

This concept made the central AI the only one. A mission hands it a short **directive**: a quiet start and a few **orders** ("hold this
ford until round 20"), and picks its level and play style. A unit without an order plays as on the free map, decided by the same code.
Target choice exists once. Marching under an order stays a small piece of its own, because free marching gathers and waits and an
order does not. The script AI is deleted.

**Who reaches what.** You play through the screens straight into the game engine. The computer players sit in a package of their own, `game_ai`,
and give the engine the same commands from the other side. Missions hand the engine their orders as data and know nothing of the AI. No screen
imports the AI, and CI checks these borders (11.1, 12.1).

**The order of work** (owner, D-26): first the whole existing AI moves into its package. Then come the orders, three pilot missions and the campaign
chapter by chapter. The free game keeps its strength; single moves may change, an overall acceptance checks that it still fits (D-35). One fault
goes first, in a small pull request of its own: on the two lowest levels units overlook an enemy beside them (6.5).

Cost: in a trial the model solution lost or got fewer stars in 61 of the 100 missions, and mission tests failed in at least 68. Those missions are
adapted one by one, with more units on their posts or more pieces for the player (D-28). The largest risks are missions that become unfair and,
later, that a change of the AI moves finished missions (section 14). What is left to decide is listed at the start of section 15.

### 1.2 In plain words

Think of one experienced general who already plays every free game. Until now the campaign hired extras instead: they stand where
they were put, shoot at the first thing in reach and never think. We send the extras home and give the general a note for each
battle: "Your men hold the bridge until the enemy crosses, after that do what you think is right." He reads the note at the start
of each turn, moves the men the note talks about, and leads the rest as he always does.

The picture of this is in [section 12.1](#121-overview-block-diagram).

## 2. Background and motivation

This section describes the state **before** the rebuild.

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
| Triggers | `rules/objectives/objectives.dart`, fired by `objective_rules.dart` | `Trigger(id, when, then)` fires once; its id is saved in `ObjectiveState.fired`. |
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
dropped lately (a weak sign: it covers three days with a weekend).

## 3. Goals, non-goals, constraints and principles

**Goals**

- One code base for every computer opponent, which behaves the same everywhere.
- A mission describes *what* a side wants (orders, level, style), never *how* to fight.
- Clear modules with one direction of dependencies, checked by CI, from the screen down to the map (11.1).
- The human player and the computer players reach the engine on separate ways and with the same commands.
- What to strike, and from which tile, is decided in one place for free play, orders and autopilots. (Marching under an order remains a
  second, small implementation by design, see 11.1.)

**Non-goals** (explicitly out of scope, so nobody has to ask)

- Making the central AI stronger or re-tuning levels, styles, research or speed (the corrected fault of the two lowest levels aside, 6.5).
- A new AI technique (behaviour trees, planners, search). See A-03.
- More enemy cities in missions (owner, D-06), neither placed by authors nor founded by the AI (D-22).
- Making missions harder. The aim is about today's difficulty; a mission that ends up a little harder is accepted (owner, D-05).
- Undoing the remaining import cycle between `models`, `rules` and `commands` (126 files without the AI).
- New screens or settings for the player.

**Hard constraints** (things that must stay true; each with its source: a decision, a rule of the repository, a platform limit)

| ID | Constraint | Source |
|---|---|---|
| C-01 | The free game, the scenarios and the autopilots play as well as before in every stage. Single moves may change, if the pull request says why (D-35). | Owner; `CLAUDE.md` for the label `game-change` |
| C-02 | The weights of the network and its input (`Observation`, 54 numbers) stay as they are. `agents/neural/`, `tool/train_es.dart` and `tool/saves/*` are not edited without the owner's word. | [`docs/ai/README.md`](../../ai/README.md); see Q-01 |
| C-03 | A mission stays winnable: its model solution wins with the same number of stars. Waiting never wins. | campaign checklist, [C-05 of the campaign](../campaign_lives/ConceptCampaignLives.md) |
| C-04 | Saved games of the free game and of missions that are not converted load and play on. | campaign C-04 |
| C-05 | Missions and rules stay free of AI code: nothing in the `lib/` of `game_scenarios` or `game_core` imports `game_ai`. Tests and tools may (development dependency): the test players of the missions need computer opponents. | `tool/arch` (package direction), D-10 |
| C-06 | Pure Dart, deterministic, fit for the web build: no clock that influences a decision (measuring is allowed), no unseeded random numbers, no `dart:io` in `lib/`. | `tool/arch`, determinism |
| C-07 | The path `packages/game_core/tool/determinism_check.dart` stays: CI runs the same path on both sides of a pull request. | `packages/game_core/tool/determinism_base_vs_head.sh` |
| C-08 | The way of the human player into the engine never leads through `game_ai`. No screen imports it. | owner, D-27 |

**Guiding principles** (the few rules that keep the design coherent when details change; testable where possible)

1. **Without an order, as on the free map.** The same situation gives the same commands. Tested with expectations
   ("enemy beside me: attack") and by playing one situation twice (section 17).
2. **Orders say what, the AI knows how.** No order carries a tactical parameter beyond its place and its leash.
3. **One mechanism per idea.** "Until", "quiet start" and "release" are one latch, not three features (6.2.3).
4. **Facts below, decisions above.** A layer imports only its own layer and those below. A script checks it.
5. **The engine does not know who thinks.** It asks an interface for the round of the computer players.
6. **Everything the AI is told follows from the saved state** and is worked out anew each turn. Nothing of a directive is saved.

## 4. Requirements

| ID | Requirement | Priority | Source / decision |
|---|---|---|---|
| R-01 | The computer players are called in one way: `playTurn(session, directive)`, for free game, mission and autopilot. | MUST | D-01, D-08 |
| R-02 | A unit without an order of a directed side gives the same commands as in a free game with the same state, level, style and memory. Three things are not part of this: a side without a city judges from its army (D-20), and two rules of the engine for mission sides stay (their technologies count only with a library, and they are never eliminated). | MUST | D-02 |
| R-03 | Orders: Stand, Hold (with a leash), Assault, Advance, Flee, Protect, Free. The first that applies to a unit counts. | MUST | D-03 |
| R-04 | An order can be limited by `when` (while a condition holds) and `until` (ends for good). | MUST | D-03, D-09 |
| R-05 | A unit with an order cannot be commanded by any other part of the AI. The session refuses such a command. | MUST | D-12 |
| R-06 | Each directed side has a quiet start of 8 rounds (proposal), which ends early when an enemy attacks it or comes close. A mission can set another length or none. | MUST | D-04 |
| R-07 | A mission sets level (every level of the menu but the Adaptive AI) and style per side. Without them the side plays Medium and chooses its style itself (Balanced without a city). | MUST | D-07, D-30 |
| R-08 | A directed side has no economy unless the mission says so. It never founds a city. | MUST | D-03, D-22 |
| R-09 | A directed side sees the whole map; stealth units stay hidden from it. | MUST | D-05 |
| R-10 | A directed side neither offers nor accepts diplomacy: alliances and wars are the mission's. | MUST | D-03 |
| R-11 | A directed side without a city chooses its target from where its army stands and attacks only when strong enough. | MUST | D-20 |
| R-12 | The stars of a converted mission are kept. | MUST | D-18 |
| R-13 | The combat autopilot and "AI defends" use the same directive (`reserved`, `defendOnly`). | MUST | D-01 |

Non-functional requirements (determinism, performance, compatibility with saves, web build, accessibility):

| ID | Requirement | Priority |
|---|---|---|
| N-01 | The determinism check covers Hard, Very hard, missions and the combat autopilot too, not only free games on the levels it plays today. | MUST |
| N-02 | No new saved field. New values only where names are saved already (`ObjectiveState.fired`, `ScenarioState.seats`). | MUST |
| N-03 | The computer turns of a finale stay under 3 s in the release web build with the CPU slowed 4 times: [N-01 of the campaign](../campaign_lives/ConceptCampaignLives.md). Measured in the pilot and for each finale. First sign from the trial (`mapped`, development machine): 1.34 → 1.43 ms per round with the model solution, 0.58 → 0.79 ms with an idle player; finales 0.7 to 8.1 ms, at most about twice today's. | MUST |
| N-04 | Free game: at most 15 % slower per round than before the pull request, best of three runs, measured with a new mode of `speedup_check.sh` (11.4). In the overall acceptance the same limit holds against the state before stage 1, so that small steps do not add up. | MUST |
| N-05 | Nothing in the engine or the missions imports the AI. In the app only the start-up code, the autopilots and one file for questions do, in the backend only the start-up code; all through its public library. | MUST |
| N-06 | No import cycle inside `game_ai`; no import against the order of its layers. | MUST |
| N-07 | The AI sees of the engine only models, rules, commands and the port, never the controller, the state notifier or Riverpod. | MUST |

## 5. Glossary

| Term | Meaning in this concept |
|---|---|
| Central AI | The rule AI with all its modules (`RuleBasedAgent`), with or without the network on top. |
| Script AI | `ScriptedAgent`, which played most campaign sides before the rebuild. Deleted. |
| Directive | What the computer player is told for one turn (`AiDirective`). |
| Order | One line of a mission: which units do what, while or until something. |
| Behaviour | What an order makes a unit do (Hold, Assault, ...). |
| Directed side | A computer side of a mission that the central AI plays under a directive. |
| Brief | The parameters a mission sets for one directed side (`SideBrief`). |
| Latch | A saved mark that something has happened once. Stays set when the condition is no longer true. |
| Quiet start | The first rounds of a mission, in which units without an order stand still and hold their fire until the player attacks, comes near or time is up. |
| Released | A side is released in a turn when its quiet start is over and no order for the whole side applies. A question to the state, not a mark of its own. |
| Post, leash | The area of a `Hold` order, and how many tiles a unit may leave it to strike. A "guard" is a `Hold` with a leash. |
| Lock | The refusal of commands for units that somebody else steers. |
| Port | An interface the engine defines and another package fills in. |
| Dials | The numbers and switches of a level or style (`AiProfile`, `StrategyKnobs`). |
| Setting | The *names* of level and style of one side (`AiSetting`). The engine knows settings, only the AI knows dials. |
| Medium, Hard, Very hard, Adaptive AI | Levels by their menu names: `AiDifficulty.medium`, `hardRules`, `mediumEnhanced`, `hard`. The last one is the rule AI steered by the network. |
| "AI defends" | The combat autopilot that starts nothing away from home (`defendOnly`). |
| Whole side by computer | The autopilot "Full": the central AI plays the human's side. |
| Model solution, blunt, idle | The three test players of a mission: a written plan that wins, one that simply attacks, one that does nothing. |
| Free game | Also stands for the scenarios (Europe): both are played by the central AI without orders. |

## 6. The concept

### 6.1 Overview

Every turn of a computer player has two inputs:

- the **situation**: `PlayerSession` (before the rebuild `AgentSession`), handed in by the engine: the state as the player knows it, and the way to give commands;
- the **directive**: new, a small value that says how this side is meant to play this turn.

```dart
/// What a computer player is told for one turn. Worked out from the game each turn, never saved.
final class AiDirective {
  /// The free game: play as always. One constant, so a free side costs nothing per turn.
  static const free = AiDirective(economy: true, expansion: true, diplomacy: true);

  final bool economy;                   // may it build, train, research and trade this turn? (worked out from the brief)
  final bool expansion;                 // may it found cities? Never in a mission
  final bool diplomacy;                 // may it offer and accept treaties?
  final bool fieldArmy;                 // a side that may have no city: it judges from where its army stands (6.5)
  final Map<String, Behaviour> orders;  // unit id -> what it does this turn
  final Behaviour otherwise;            // what the units without an order do: Free as a rule
  final Set<String> reserved;           // units somebody else steers (the player's own, on autopilot)
  final bool defendOnly;                // "AI defends": start nothing away from home
}
```

| Who calls | Level, style | Economy | Expansion | Diplomacy | Field army | Orders | Otherwise | Reserved | Defend only |
|---|---|---|---|---|---|---|---|---|---|
| Free game, scenario | from the menu | yes | yes | yes | no | none | Free | none | no |
| Mission | from the mission, else Medium | by the brief | no | no | yes | from the mission | Free, or as the brief says | none | no |
| Combat autopilot | Hard, as today | no | no | no | no | none | Free | units the player steers | the player's choice |
| Whole side by computer | chosen by the player | yes | yes | yes | no | none | Free | none | no |

Level and style are not in the directive. They decide **who** plays: `CentralPlayers` picks the agent for the setting of the seat, and a changed
setting gives a new agent with an empty memory, as today. The directive says **how** that agent plays this turn. What the side sees belongs to
the situation: the session of a directed side is opened by the engine with `PlayerSession(real, playerId, ignoresFog: true)` (6.6).

`RuleBasedAgent` asks in 24 places today whether it sees a `CombatSession`. Each of them becomes one question to the directive:

| Part of the turn | Field |
|---|---|
| Treaties (`DiplomacyModule`) | `diplomacy` |
| Settlers and new cities (`ExpansionModule`, training of settlers), the hunt over the water (it founds cities), exploring, ruins | `expansion` |
| Events that need a decision, capital, saving up for purchases, trade, research, hacking, defence works, fortifying, training on land and in the air, economy, upgrades | `economy` |
| The parts of missiles, covert actions and fleet that build or train (`combatOnly` today) | `economy` |
| Military, siege, flying, firing missiles, covert strikes, sea lift with existing ships, getting out of danger, leaving foreign land | always, for units under Free |
| Plan without campaigns (`AiPlan.defendingOnly`) | `defendOnly` |
| Better sight of a level (`visionBonus`) | none: it belongs to the level and stays the static it is, set at the start of each turn. For the units of a human on combat autopilot it is zero today; the session keeps saying so (`levelSight`, false there), because it depends on whose turn it is, not on the task |

A turn then runs in four steps, in every mode:

1. **Read.** Resolve which order applies to each unit (`OrderRules`, engine) and build the directive. Reserved units are locked, and while
   `otherwise` is not Free the lock also holds every armed unit that did not exist at this moment (D-53).
2. **Execute the orders**, unit by unit, with the tactics of the central AI (6.2.2).
3. **Lock** the units that have an order. From here on the session refuses every command for them. A unit that is aboard a boat is the
   exception: it is not locked, so that the boat stays free to land it, and its order applies from then on.
4. **Play on.** The central AI makes its plan and runs its modules exactly as today, as far as the directive allows. So a side whose soldiers
   all hold a wall can still build and train, and on a side with an economy its farmers and architects keep working unless an order names
   their group (D-54). A unit trained this turn gets its order next turn; an armed one does nothing until then where `otherwise` is not Free.

One shortcut saves time in missions: when every unit of a side is taken by orders, or by an `otherwise` that is not Free, and the side has no
economy and no diplomacy either, step 4 is left out. There is no half shortcut (fighting modules only): that would be a decision inside the brain,
and the lock refuses those commands anyway. It never applies to a side without orders and with `otherwise: Free()`, whatever is reserved: there the
brain always runs, because its memory of the game must go on as today, also on autopilot.

One function outside the brain does steps 1 to 3 and then calls the brain: `DirectedTurn.play(agent, session, directive)`. `CentralPlayers` and
the combat autopilot both go through it. No brain has to know orders or locks, so none, present or future, can ignore them.

### 6.2 Rules

#### 6.2.1 Orders

| Order | Meaning | Status |
|---|---|---|
| `Stand({holdFire = false})` | Stays on its tile and strikes what it reaches from there; with `holdFire` it does nothing. | new as an order; today the role `guard` |
| `Hold(area, {leash = 0, meets = false})` | Goes to the area and stays in it. Strikes what it reaches from a tile of the area or, with a leash, from a tile at most that far outside; then it goes back. With `meets` it also goes up to an enemy in or beside that ground, never outside it: a garrison (D-60). Not every leash meets: at Munda the leashed line would then let a play without a plan win. | exists; may step to strike (new), leash (new), `meets` (D-60) |
| `Assault()` | Storms the nearest enemy, through walls if need be. | exists |
| `Advance(area)` | Marches to the area and fights what is in reach on the way. | exists |
| `Flee(area)` | Marches to the area without fighting. | exists |
| `Protect(group, reach)` | Stays within reach of a unit of the group and strikes what is in reach. | exists |
| `Free()` | No order: the central AI decides. As an order it frees a group early. | new |

- For each unit the **first** order of the list that applies counts. Order of the list = priority, as today.
- On a side with an economy a unit without a weapon (farmer, architect) is only under an order that names its group: neither the quiet start,
  nor `otherwise`, nor an order for the whole side holds it (D-54). On a side without an economy such units are ordered like any other.
- While `otherwise` is not `Free`, an armed unit trained in this turn does nothing: it is under its order from the next turn on (D-53).
- A unit under an order fights with the same target choice as a free unit, but does not follow the habits that belong to free
  play: it does not go home when wounded, does not wait for reinforcements and does not avoid towers. A tower in its reach is a target,
  also when the army cannot bring it down or a comrade could take it over (a free unit then holds its fire).
- The leash limits where a unit may *stand*, not what it may hit from there.
- `Land` is not carried over: no mission uses it (2.1) and no save holds it. It is deleted with stage 5, before the executor is written, because the
  `switch` over the sealed `Behaviour` would have to handle it. It comes back when a mission needs it (6.8).

#### 6.2.2 One executor, one table

The orders differ in four values only. So there is **one** executor and a table, not one class per order:

| Order | Goal | May stand | Strikes | Without a target |
|---|---|---|---|---|
| Stand | own tile | own tile | everything in reach, or nothing | stays |
| Hold | area | the way to it, then area + leash | everything reachable from there | goes to the area, or back to it |
| Assault | nearest enemy | anywhere | everything in reach | goes for the goal, breaches walls |
| Advance | area | anywhere | everything in reach | goes to the area |
| Flee | area | anywhere | nothing | goes to the area |
| Protect | tiles around the ward | within `reach` of it | everything reachable from there | follows the ward |

Special kinds of units follow the table with the rules they have today (they must not get lost, see 21.3): unarmed carts only
march; aircraft fly a strike under Assault and else keep one patrol over their base; a ship under Assault takes the
nearest water it can fire from; units aboard a boat wait. When the ward of `Protect` is gone, the order no longer applies and the
next one counts. Units of the quiet start hold their fire; a fighter still patrols over its base, which only answers what the player
flies.

`expansion` is always false for a directed side: it founds no city (R-08), and its brief has no field for it.

As built (`orders/order_executor.dart`): units act in the order of the state's list. A unit on its way (`Hold`, `Protect`) strikes from where it stands
or from a permitted tile, then marches, then may strike from where it arrived. An ordered unit takes every tower in reach and leaves none to a comrade: a ranged unit shoots a
building in breach too, which a free one leaves to a melee unit.
A unit with a way ahead passes walls by; a wall counts only when it bars the way (the breach `March` names) or when the unit stands at its goal with
nothing else to strike (D-55). Gas never strikes a building, under an order or not. Ships take the nearest water they can fire from only under
`Assault`; `Hold`, `Advance` and `Flee` need an area with water for a ship. A missile in its silo does nothing under an order: whoever
wants it fired leaves its group under `Free()`.
An unarmed unit marches under `Hold`, `Advance`, `Flee` and `Protect` and does nothing under `Stand` and `Assault`.

Where a directed side differs from a side of the former script, on purpose: target and tile are weighed (`Engagement`) instead of the first target in reach
being taken from the own tile; a unit may step to strike as its order allows (`Hold` inside its area and leash, `Advance` and `Assault` anywhere,
`Protect` within reach of the ward); `Protect` without a living ward does not fall back to a role (21.3).

#### 6.2.3 While, until, quiet start, release: one latch

- `when: condition` – the order applies **while** the condition holds. It can come back. Exists today.
- `until: condition` – the order ends **for good** once the condition has held. New.

`until` needs memory. That memory exists: a trigger fires once and its id is saved. `until` is therefore only a short way to write
what 105 triggers do by hand today:

| Written in the mission | What the engine makes of it |
|---|---|
| `Order(side, Hold(post), id: 'ford', until: X)` | trigger `until:ford` with the condition X and no effect; the order applies while it has not fired |
| `quietRounds: 8, near: 5` | trigger `quiet:<side>` with `AnyOf([SideStruck(side), EnemyNear(side, 5), RoundReached(9)])` and no effect; until it fires, units without an order stand and hold their fire |

The **quiet start** thus has no code of its own in the AI: while it lasts, `otherwise` is `Stand(holdFire: true)`. Rules:

- An explicit order always wins over the quiet start: a mission that wants an attack in round 2 orders it.
- Units of the quiet start hold their fire, so the first shot is the player's. The moment the player attacks or comes near, the mark is
  set, and the side answers in the same round.
- The quiet start ends for the whole side, for good, by one of two new conditions or by time:
  - `SideStruck(side)`: a unit or building of the side is wounded, damaged or lost (`ObjectiveState.lost` counts both).
  - `EnemyNear(side, tiles)`: a unit **at war with the side** and not hidden from it by stealth stands within `tiles` of one of its units. Allies of the
    player next to the player's army do not wake each other. It does not matter who came closer: a group that marches into the enemy by an
    order has opened the battle.
- `near` is 5 tiles (proposal). A condition cannot know the distance at the start. Where armies start closer, the mission writes a
  smaller number. **A test over all missions refuses an implied trigger that already holds in the first state**, for the quiet start and
  for every `until`; its message names the distance.
- A side is **released** in every turn in which its quiet start is over and no order for the whole side applies.
  This is a word for the reader, no mark and no switch.

Conditions are checked after every command and at the end of a round, as today. A side that is attacked in the player's turn
therefore reacts in the same round.

The triggers the engine adds are made by `ImpliedTriggers` when the mission is registered; `ObjectiveLibrary` keeps them beside the definition, so
`Objectives.triggers` holds only what the mission wrote down. A trigger of a mission may not use the names `until:` and `quiet:`.

#### 6.2.4 What a mission sets for a side

| Parameter | Default | Values |
|---|---|---|
| Level | Medium, written into the seat by `directed(...)`. (A seat without a level plays what the player last chose in the menu.) | every level of the menu but the Adaptive AI (D-30) |
| Style | chosen by the AI. For a side without a city that is always Balanced (`DoctrineChooser`), so for 228 of the 233 sides: who wants a character sets a style | the six styles |
| `quietRounds` | 8 (proposal) | 0 = no quiet start |
| `near` | 5 tiles (proposal) | distance that ends the quiet start |
| Orders | none | 6.2.1 |
| `otherwise` | `Free()` | `Free()`, `Stand()`, `Assault()`, or `Hold(area, leash: n)` |
| `economy` | off, as today | on, from the start of the mission (D-41) |

**The player may change the level in a running mission, exactly as today (D-37).** "More → AI difficulty" stays as it is: the same window, the same
levels, the same function, no rule of its own for missions. Before the rebuild it hardly did anything there, because the script AI knew no levels; with directed
sides it works by itself. It counts from the next turn of a side on. In the trial the level alone moved little (63 missions won on Medium, 66 on Very
easy, 50 on Hard, 21.1); that is accepted. So is what the window does today: "all" sets every computer side, the player's allies included, and deletes the
styles, those a mission chose included; the choice is kept for the next free game; and the Adaptive AI can be given to a side without a city.

Level and style sit where they sit today: at the seat, saved in `aiLevels` and `aiStyles`. The others form the `SideBrief` in the
mission's `Objectives`. A directed side gets the *dials* of its level, not its **head start** (double resources, second settler):
the strength of a mission side is written in its pieces. `_placedStart` gives the head start to every seat with a level and
leaves out `directed` ones. `directed(...)` gives a side 99,999 food, so that nobody starves, only without an
economy. A side with one gets its stocks from the mission, and a test refuses an economy on the default stock.

What a mission looks like (`frederick_06`, shortened):

```dart
// Before the rebuild: a role, a trigger that only remembers, and a helper that turns it into two conditional orders.
scripted('army', 'Austrians', SeatRole.guard, [...]);
Trigger('armyStruck', GroupStruck({'army'}), []);
...sally('army', 'army', 'armyStruck', post: const Area(28, 6, 31, 20));

// Now: it holds until it is hit, then the computer player decides for it, as in the free game.
directed('army', 'Austrians', [...]);
Order('army', Hold(post), groups: {'army'}, id: 'armyStands', until: GroupStruck({'army'}));

// A body whose story promises a counter-charge (the wing: "After a few losses it charges") keeps sally.
...sally('wing', 'wing', 'wingStruck', post: const Area(22, 5, 23, 16));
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

#### 6.2.5 What became of the missions of before

The starting point of every conversion. It gives a playable mission without any thought; the author then changes what the story needs.

| Before | Converted | Sides |
|---|---|---|
| `SeatRole.guard`, units no order applies to | A garrison (walls, tower, ford, fort): `otherwise: Stand()`, it strikes what it reaches (since D-60: `garrison`). A field army: nothing, so quiet start, then Free. Which first? See Q-08 | 154 |
| `SeatRole.assault` | `otherwise: Assault()`: the quiet start, then it storms. A side that has to storm at once: `quietRounds: 0` | 79 |
| `Order(..., Hold / Advance / Flee / Protect / Assault)` | unchanged; `Hold` may now step inside its area to strike | 237 orders |
| Trigger without effect + `when: Fired(...)` / `Not(Fired(...))` | `until:` on the first order; the trigger goes when nothing else names it | 105 triggers |
| `sally(...)` | first try `Order(Hold(post), id: ..., until: GroupStruck(...))` and nothing after it: the body is free once hit (pilot Prague, army and reserve). Keep `sally(...)` where the story promises a counter-charge or the model solution needs it (the wing of Prague: free, it does not come forward, and the model solution never wins). `Hold(post, leash: n)` is no replacement: a body under a leash lets itself be shot from afar (8 cannons four tiles off, leash 8: the army loses 14 of 22 and takes 2 of the guns; free once hit it loses 1 and takes all 8) | the helper stays |
| `Rout`, `ChangeSide`, spawns, goals, stars | unchanged | – |
| Briefing, hints, notices | read against the new behaviour (6.4) | all |
| `rival(...)`: played by the central AI already, with a city, economy and treaties (three sides in `foundations/m07.dart`, one in `m10.dart`) | stays as it is: a free computer player, no directed side | 4 |
| A side **allied with the player** (in 32 missions) | by the same rule as every other side (D-40); an order where the story needs the ally in its place. Each of the 32 is looked at: it must neither win the battle for the player nor leave the flank it is there for | in 32 missions |

All sides of a mission are converted together. The mission keeps its id (D-18). The trial measured this table with every `guard` side free, and once
more with every `guard` side on its post, but not the mix (21.1); a `Hold` could not yet step inside its area.

### 6.3 Numbers and tuning values

| Value | Start | Where from |
|---|---|---|
| Quiet start | 8 rounds (proposal) | Trial: idle players hurt by round 8 in 12 of 100 missions, 23 today. In all 12 an explicit order attacks, in the same round as today (`napoleon_09` one later): `alexander_06`, `_07`, `hannibal_06`, `_08`, `_10`, `caesar_02`, `_09`, `frederick_02`, `_05`, `napoleon_03`, `_09`, `ike_10`. |
| `near` | 5 tiles (proposal); one less than the start distance where armies start closer | Trial: with one fixed value of 5, 17 instead of 12 idle players are hurt by round 8 ([`trial_notes.md`](analysis/trial_notes.md)). |
| Leash of `Hold` | per order, 0 without | A matter of the map. In a trial a leash of 6 made missions a little harder than one of 3 ([`trial_notes.md`](analysis/trial_notes.md)). |
| Retreat of a wounded free unit | below 35 % health and only towards an own city, as today | `MilitaryModule.retreatBelow` |
| First own attack of a free side | from round 20 (Rusher), 25 (Balanced), 29 (Turtle) on Medium; 17, 23, 26 on Hard and Very hard; as today | `AiProfile.earliestAttackTurn` |
| Default level of a directed side | Medium | D-07 |

Nothing else is a new number. All other values are those of the central AI.

### 6.4 User interface and interaction

One screen change, in the diplomacy window (below). Else the player sees the effect: enemies react. Texts of converted missions (briefing, hints) can change with the mission; such texts
and any change on a screen go to the UX expert first (`CLAUDE.md`). Several texts say what an enemy does ("Fabius will not fight, and his men hold
the pass", "let them walk into your fire"). A model solution that wins does not prove that they are still true, so each converted mission is read
against its own play, in both languages; the mission is adapted to the text rather than the text to the mission. A side of a mission with a role
never negotiates, so nothing can be offered to it (`DiplomacyRules.negotiates`, asked by `propose` and by the screens), and the
diplomacy window says so instead of forecasting an answer (Q-05).

### 6.5 Computer players and AI behaviour

This is the subject of the whole concept. What changes for whom:

| Player of | Change |
|---|---|
| Free game, scenarios, Adaptive AI | none in strength and manner; single moves may change (D-35); only Very easy and Easy get the correction below (stage 0) |
| Combat autopilot | none |
| Whole side by computer | none, but for the correction if it plays on Very easy or Easy |
| Converted missions | central tactics everywhere; free play where no order applies |

**The side without a city.** Almost all mission sides have no city, and the central AI was made for sides that have one. Three things follow:

1. *It does not know whom to attack.* It goes into the phase "found": every unit storms the best target it knows, however weak the army is,
   and `AiView.weakestNeighbour` finds nobody because it measures from its own cities. With `fieldArmy` it measures from the army and weighs strength
   like a side with a city. The rule applies to a side with **no city, no settler and an army**. In the trial, sides that never did anything
   against an idle player went from 71 of 97 to 6 of 76 ([`trial_notes.md`](analysis/trial_notes.md)). Only directed sides have this field, so the free
   game stays as it is (D-20). There the storm is right: a side without a city and settler has 15 rounds to take one, or it has lost
   (`GameState.homelessLimit`; missions have no such countdown). Waiting for strength would only cost it time.
2. *Its defence is tied to buildings.* `AiView.threatsNear` looks for enemies around buildings and workers. Without any, a calm side strikes only
   because levels from Medium up also strike whatever they reach (`strikeAll`, bound to `TacticsLevel.standard`). Measured with an idle player,
   share of side-turns with an enemy within 2 tiles in which the side did **not** attack: Very easy 58 %, Easy 56 %, Medium 4 %, Hard and Very hard
   10 %. On the two lower levels the owner's sentence "I stand next to it and it attacks me" does not hold. That is a fault, not a level: the
   code itself describes them as "hits the nearest enemy in reach". It is corrected in the AI for every game, before everything else (stage 0,
   D-30, merged with [PR 895](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/895)): these levels also strike an enemy within 2 tiles.
   In the trial, turns without an attack went from 58 and 56 % to 6 % in missions and from 7 and 8 % to 6 and 4 % in the free game. The strength is
   unchanged: against their old selves with fog, 1000 rounds, Easy holds 52.1 ± 1.7 % and Very easy 49.8 ± 0.9 % of the cities. For the strike a
   unit does not leave a city or step into the reach of a tower, and with fog scouts still walk on, on every level. Lookouts
   strike what they reach from their post ([PR 896](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/896)).
3. *It has no home to return to.* A free unit that was drawn out stays where it is. A home area around the start pieces was tried: 3 of 100
   missions change their stars, two of them are lost, and it does not cure the lower levels (50 % and 49 %). Not worth a concept of its own
   (A-17). Who must come back has a `Hold`.

### 6.6 Special cases and edge cases

| Case | Rule |
|---|---|
| Fog missions (10) | A directed side sees the whole map (`Perception.conceal(real, player, real)`): stealth units stay hidden. The player's fog is untouched. This is the session's own parameter `ignoresFog`. The existing static switch `PerceptionTracker.seesAll` is something else (a static set of players for tools, which shows stealth units too) and stays a tool for simulations. |
| Ordered unit in a group or on a ship | The lock looks at cargo and at aircraft on a carrier, as `CombatSession` does. An ordered unit that is aboard is the exception: it waits and is not locked, so that the boat can land it, and its order applies from then on. The player's reserved units stay locked, aboard or not. |
| Unit with an order dies, is captured or joins later (spawn) | Orders name groups, not units: resolved anew each turn. |
| Two orders with the same `id` | Refused by a test over all missions, and by an assertion when the mission is registered. |
| Order edited after a release | Allowed as long as ids stay. Another map needs a new mission id, as today. |
| Running game of a mission that has been converted since | Refused with the message that exists ("This mission was rebuilt ..."): a side is directed in the save (`seats`) and not in the mission, or the other way round (D-18). Only this difference counts: a role changed from `guard` to `assault` in an older release must not refuse a save that loads today. One function, `Campaign.isOutdated(savedScenario)`, answers it for both places that ask: the load, and the clean-up of automatic saves, which must not throw such a save away (`SaveGameService._isNoLongerLoadable`). The clean-up does not read the save: the list entry of a game with directed sides says so (`directed`), and no older entry can belong to one. |
| `until` or quiet start that is already true at the start | Refused by a test over all missions (6.2.3). A negative condition about a group that has not appeared yet is the usual cause. |
| Side changes sides (`ChangeSide`, five missions) | Only who is its enemy changes: the units keep their owner, the side keeps its seat, its orders and its brief. A side that turns against the player beside the player's units ends its quiet start at once (`EnemyNear`). |
| Directed side with an economy | `Locks` of a mission close technologies, units and buildings for the player's side only. A side that may build and research gets its limits from the technologies and stocks the mission gives it; test it in the pilot (only 5 script sides own a city, among them the pilot `alexander_05`). |
| Directed side without a library builds one | Today its technologies do not count without a library (`ResearchRules._done0`). When it builds one they do. Wanted; watch it in the pilot. |
| Load a saved mission | Orders, quiet start and release go on exactly (they follow from the state). A *free* side has no memory after a load, like every computer player of the free game today. In 210 of 211 test games the result was the same with the memory wiped every round ([`trial_notes.md`](analysis/trial_notes.md)). |
| Free units next to ordered ones | The plan sees the whole army of the side, ordered units included, and may judge an attack stronger than the free units are. The combat autopilot has the same effect today with the player's units. See Q-07 and K-11. |
| Network level ("Adaptive AI") for a directed side | No mission may set it: refused by a test over all missions (D-30). If the player picks it in the window, it plays as in the free game (D-37). |
| An error in the AI | Caught per player as today, the round goes on. |

### 6.7 Comparison matrix

| | Today | With this concept |
|---|---|---|
| Who chooses target and tile | 2 pieces of code (central, script) | 1 |
| Who marches | 2 (central by plan, script) | 2 (central by plan, `March` by order) |
| Ways to instruct the AI | 4 (profile, role, orders, session type) | 1 directive |
| Next to an enemy in a mission | strikes the first target in reach | weighs targets, takes a tile, strikes – as on the free map |
| Wounded unit without an order | stays | goes home if the side has a city, as on the free map |
| "Hold until ..." | trigger + condition + second order | `until:` |
| Orders and economy in one side | impossible | yes |
| Who decides which order applies | AI code | a rule of the engine, tested without the AI |
| Engine → AI | 13 importing files | none; one interface |
| Direction inside the AI | none, cycles of 9 and of 2 files | 9 layers, checked |
| The app and the AI | 11 screens and widgets ask AI code | one file of the app asks for them |
| Rules, models, commands → services | 6 imports | none |
| Computer sides in fog missions | read the real state, stealth units included | see everything but stealth units |

### 6.8 Future scope (named, not forgotten)

- **Orders for the player's own units** ("guard this ford"): the same executor with a directive for only these units. The largest gain
  beyond the campaign, and why orders know nothing of missions. Needs a screen concept of its own.
- `Land` (put troops ashore) and `Patrol` (walk a route), when a mission needs them.
- Language model opponent: its dials can come in through the setting instead of the global `externalKnobs`.
- Multiplayer: a bot seat is `playTurn` with a setting; that call stays.
- Scenarios (Europe) with orders for single nations.
- Briefs for custom maps of the map editor.

### 6.9 How to extend it later

- **A new mission:** pieces, `directed(...)`, orders where the story needs them. No AI code.
- **A new condition** ("the bridge is gone"): one class in `rules/objectives/conditions.dart`. Works in `when` and `until` at once.
- **A new order:** one class in `orders.dart`, one row in the executor's table, one row in the test table. The compiler finds every
  place, because `Behaviour` is sealed.
- **A new unit with a special way to fight:** `analysis/tactics` or `actions/engagement`. Free play, orders and autopilots get it together.
- **A new kind of brain:** implement `PlayerAgent` in `agents/`. The engine does not change, and orders work at once (`DirectedTurn`).

### 6.10 Cookbook for converting a mission

What the three pilots taught. Start from here, not from the mission that happens to be next.

#### The three pilots, before and after

| Mission | Before | After | Model solution: stars, round, losses |
|---|---|---|---|
| `alexander_05` The Persian Gates | `gates`: `scripted(..., guard)` | `directed(..., otherwise: const Stand())` | 3, 20, 1 → 3, 20, 2 |
| `frederick_06` Prague | four `guard` sides, `sally` for the three Austrian groups | wing: `sally(...)`; army and reserve: `Hold` until hit, then free; Schwerin's orders unchanged; player +3 cannons, +4 musketeers; new model solution | 3, 19, 11 → 3, 22, 12 |
| `foch_05` Vimy Ridge | `guard` line and battery, `assault` reserve | line and battery `otherwise: Stand()`; reserve `quietRounds: 0, otherwise: Assault()`; raid +4 dragoons, train +1 | 3, 32, 11 → 3, 32, 12 |

In all three the idle player never wins, and no text changed.

#### Patterns

**The rule (D-60).** Garrisons react. Whoever guards something comes out to who comes near or shoots at it, strikes and goes back:
`garrison(side, post, groups: ..., leash: ...)` of `mission_kit.dart`, which is `Hold(post, leash, meets: true)`. Draw the post round what is
guarded, not only round the guards. In the open the leash is one less than the longest range of the player (2 against archers); behind walls or on an
island 1 does. A garrison that only strikes next door
needs some shooters of its time, or a reason why not: else archers who step back after each shot wear it down for free. `Stand()` is no longer the order of a garrison: a fort could be shot down beside it. Where it is still used, the
test `garrisons_test.dart` lists the mission with its reason. Everything else, in this order:

1. no order: free, as in the free game;
2. where the table or history does not allow that: `Hold(post), until: GroupStruck(...)`, free afterwards;
3. then `sally`;
4. `Stand()` for a field army only with one sentence that says what was measured otherwise.

If the losses of the model solution rise by more than half **and** by more than 4 units, the player gets more pieces.

**Garrison** (behind a wall, in a tower, fort, ford or city): it comes out a short way and goes back (D-60).

```dart
orders: [garrison('persians', const Area(28, 6, 31, 16), groups: {'camp'}, leash: 2)],
```

**Field army** (in the open): take the first of these that fits.

1. **History does not make it wait:** no order. It has the quiet start and is free afterwards.
2. **It stands until it is hit:** `Hold` until then, free afterwards. The computer player decides as in the free game.

```dart
Order('army', Hold(post), groups: {'army'}, id: 'armyStands', until: GroupStruck({'army'})),
```

3. **A text promises a counter-charge, the model solution needs it to come on, or the free group lets itself be shot:** `sally`.

```dart
Trigger('wingStruck', GroupBroken({'wing'}, fewerThan: 13), []),
...sally('wing', 'wing', 'wingStruck', post: const Area(22, 5, 23, 16)),
```

`sally` holds the post from the first round: without that the group would go free after the quiet start.

4. **`Hold` with a leash** only as an exception: where a group must never leave its place and the player has no weapon that reaches past the leash.

An ally of the player follows the same rules; what the pilots add for allies is in [`analysis/allies.md`](analysis/allies.md).

**Ally who opens the battle:** orders from round 1 (`Advance` to where it has to be, `Protect` for the column round the commander). Ordered units fight with central target choice on the way.

**Arrival that has to attack** (train, raid, anything announced, and anything before round 9):

```dart
directed('reserve', 'Reserve', [house(41, 3)], quietRounds: 0, otherwise: const Assault()),
```

**Early attack of a side on the map:** an order. A free side on Medium attacks by itself only from round 20 to 29 (6.3); before that it strikes what comes near.

#### What the measurements said

| Question | Answer |
|---|---|
| Garrison: `Stand` or `Hold` with a leash? (`alexander_05`) | `Stand`. `Hold` over the area of the posts with a leash of 1 to 3, and `Hold` for the four at Persepolis, cost the model solution its third star. `Hold` exactly on the posts, leash 0, kept it but lost 4 fighters, the limit of the bonus star. Overruled for garrisons in general by D-60 |
| Field army: `Hold` with a leash instead of `sally`? (`frederick_06`, 8 cannons of the player firing from 4 tiles; fallen of the group, cannons lost) | No. `sally`: wing 6/15, 8/8; army 0/22, 8/8; reserve 2/14, 8/8. Leash 8: 9/15, 8/8; 14/22, 2/8; 13/14, 5/8 |
| Field army: free once hit instead of `sally`? (same set-up) | Army yes: 1/22, 8/8. Reserve acceptably: 12/14, 5/8, it falls back first and then returns; the players of the report play the same. Wing no: 10/15, 8/8, and the model solution, which waits for the charge, never wins |
| Schwerin | Fell with every side converted and the pieces unchanged: the reserve storms into his post. More pieces and another way to play, not another order, saved him |

#### Numbers that worked

Level Medium, no style, `quietRounds: 8` and `near: 5` untouched, no leash anywhere. To make a mission fair again: more pieces on the player's side (Prague +7 units in 34, about a fifth) or more attackers where a mission got too easy (Vimy +5).

#### How to convert

1. Table before: `dart run tool/mission_report.dart --missions <id> --out before.csv` (`. tool/sdk_env.sh` for Dart).
2. All sides of the mission at once. Read `history_of_missions.md` and the texts.
3. Table after and `compare`; then **the whole test suite of `game_scenarios`**, then `determinism_base_vs_head.sh`.
4. Too hard or too easy: try variants with a small script in `test/` (`Bot`, the solutions, `support/sniper.dart`); a run takes seconds. Delete it afterwards.

#### Mistakes to expect

- **The table looks fine and the mission is too easy.** Central target choice let two plan-less plays of Vimy win; only `ww1_test` ("is not won by stupid play") saw it.
- **A group without an order goes free** after the quiet start, also between two conditional orders.
- **The enemy hits harder** than the script did: focused fire on the weakest. Count on more losses for the player.
- **`until` makes a new trigger** (`until:<id>`); tests that name the old trigger change with it.
- **Shot from afar without a reply.** A body under `Hold` cannot reach long guns. Check with `support/sniper.dart` where the player has them.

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
| D-09 | 2026-12-28 | `until` and the quiet start are triggers the engine adds by itself. Neither is a field of the directive. | One mechanism, saved already; 105 hand-written triggers show the need. | Built |
| D-10 | 2026-12-28 | Orders, conditions, briefs and the question "which order applies" stay in the engine; `game_ai` only executes. | Missions need no AI package; the rule is testable without the AI; the player's own units can use it later. | Built |
| D-11 | 2026-12-28 | The computer players become the package `packages/game_ai` (ADR-001). | Asked by the owner whether it makes sense; it does, because the compiler then enforces the direction. Moment: Q-02. | Decided (owner, with D-26) |
| D-12 | 2026-12-28 | A hard lock in the session protects ordered and reserved units. | With a soft mark only, the central AI still tried to command ordered units, 176 times in one of 100 missions ([`trial_notes.md`](analysis/trial_notes.md)). | Built |
| D-13 | 2026-12-28 | A converted mission gets a new id; its stars move over (`Campaign.formerIds`), a running game of the old one shows the existing message. | Same rule as [D-06 and D-07 of the campaign](../campaign_lives/ConceptCampaignLives.md): orders are looked up by mission id. | Superseded by D-18 |
| D-14 | 2026-12-28 | The change for sides without a city is a separate stage before the pilot. | It is the only change of the free game; it must be measurable alone. | Superseded by D-20 |
| D-15 | 2026-12-28 | A directed side gets the dials of its level but no head start. | The trial ran like this; a mission writes its strength in pieces. | Built |
| D-16 | 2026-12-28 | Files of the AI move once: dependencies are cut in place first, then one stage moves everything. | 184 commits in 14 days: two moves mean two rounds of conflicts. | Built |
| D-17 | 2026-12-28 | Level and style have one owner: the engine (`GameState.aiLevels`, `aiStyles`, and a default for seats without a level). The AI reads them; neither the port nor `StartedGame` keeps a second table. Hand-made dials exist only for tools and tests, as an override of `CentralPlayers` that is empty in play. | Today the state and the orchestrator hold both, and `adoptGame` asserts that they agree. | Built |
| D-18 | 2026-12-28 | A converted mission keeps its id. A running game of the old version is recognised by its saved roles and shows the existing message. | A new id costs translations (16 keys per language), the model solution, a chain of former ids, and strands games again on a rollback. The map does not change, which is the campaign's rule for keeping an id ([D-06](../campaign_lives/ConceptCampaignLives.md)). Works in both directions. | Built |
| D-19 | 2026-12-28 | The package comes after the pilot, not before. | The pilot answers whether the idea works in play; the move brings nothing the player sees. | Superseded by D-25, which goes further |
| D-20 | 2026-12-28 | The change for sides without a city applies to directed sides only (`fieldArmy`). | The free game then does not change at all, and needs no tournament. A rival of the free game that has lost its last city plays on as today. | Decided (owner, after Q-09) |
| D-21 | 2026-12-28 | Directed sides play Medium, Hard or Very hard. A test over all missions refuses the others. | Narrows D-07. Measured: the two lower levels ignore an enemy beside them in more than half of the turns when they own no building (6.5). The Adaptive AI has never been trained on such a game. | Superseded by D-30 |
| D-22 | 2026-12-28 | A directed side has no economy by default and never founds a city. | Faithful to today and to D-06: the central AI would otherwise train settlers and expand, on 99,999 food. | Built |
| D-23 | 2026-12-28 | Units of the quiet start hold their fire; a fighter still patrols over its base, which only answers what the player flies. | D-04: the enemy does not open the battle. Without this, ranged units would fire first where armies start close together. | Built |
| D-24 | 2026-12-28 | `MapScan` (steps towards a place) and the question "is this tile flooded" become rules of the engine. | Three autopilots of the app use them (harvest, march, worker), and `MapScan` imports nothing of the AI already. | Built |
| D-25 | 2026-12-28 | Two tracks with a Go of their own: A, one AI for all missions; B, the AI as a package. B is decided after the pilot, with everything that only serves it (port, settings, cuts). | The pilot answers whether the idea works in play and needs of B nothing but the one parameter in `neural/` (Q-01). The package brings nothing the player sees. Files still move only once. | Superseded by D-26 |
| D-26 | 2026-12-28 | One line of work: the package first, then the missions. The owner plays the finished whole at the end; there are no trial builds before. | Owner. Nothing is built twice, the large move can be proved to change nothing, and after it there is a clean place to stop (table in 16). | Decided (owner) |
| D-27 | 2026-12-28 | Human player and computer players enter the engine on separate ways that meet at `executeCommand`. In the app only the start-up code, the autopilots and one file for questions know `game_ai`; screens never do (ADR-006). | Owner: "the package holds the control of the AI, not my control". CI can check it, because it is a list of files. | Direction decided (owner), files proposed |
| D-28 | 2026-12-28 | A mission that has become too hard is adapted in the mission: more units under `Hold`, or more pieces for the human player. Never by bending the AI. | Owner: harder missions are accepted, and these are the two means. | Decided (owner) |
| D-29 | 2026-12-28 | The game rules (`models`, `rules`, `commands`) import nothing from above. Points, statistics and the end of a round move down to them. | Six imports point upwards today, and the network needs the statistics. All three are pure calculations. | Built |
| D-30 | 2026-12-28 | Very easy and Easy are corrected in the AI for every game, in a pull request of its own before stage 1. Missions may then use every level but the Adaptive AI. | Owner: "that is a bug". The Adaptive AI has never been trained on a game without a city. | Decided (owner) |
| D-31 | 2026-12-28 | The AI writes nothing into the state by itself. Upgrades of several buildings become a function of the engine, applied by the session. | It is the only place that goes past the common way; ADR-005 would have missed it. | Built |
| D-32 | 2026-12-29 | The port plays one turn of one player. Who moves when, who is skipped and the start of a turn stay in the engine, as `ComputerRound`. | These are rules of time, not thinking. Every other filler of the port (test double, bot of a multiplayer game, language model) would otherwise have to copy them, and the AI would still write a state outside its session. | Built |
| D-33 | 2026-12-29 | Level and style of the sides of a mission are fixed while it runs. | Stars and the tuning of 100 missions rest on them (D-28); the Adaptive AI is not allowed there (D-30). | Superseded by D-34 the same day |
| D-34 | 2026-12-29 | The player may change the level of the enemies in a running mission, but not to the Adaptive AI; the style stays. On Easy and Very easy the sides without an order stay on their posts. | Owner: it would be good to make a mission easier when one is stuck. Nothing serious speaks against it: there is nobody to compare stars with. The second half makes the lower level worth choosing (trial: 76 instead of 60 missions won, against 66 instead of 63 by the level alone). | Superseded by D-37 the same day |
| D-35 | 2026-12-29 | Single moves of the free game may change during the rebuild. What counts is one overall acceptance at the very end, when the AI and all missions are converted (stage 8). | Owner: small changes are fine, at the end it has to fit roughly. The comparison in CI stays, because it is there already and finds mistakes of a move of code at once. | Decided (owner) |
| D-36 | 2026-12-29 | The limit for the speed is 15 %, not 3 %. | Owner: the machines of CI vary. | Decided (owner) |
| D-37 | 2026-12-29 | "AI difficulty" in a running mission stays exactly as it is today. No rules of its own for missions: no other list of levels, no other behaviour of the units on Easy and Very easy, no new screen. | Owner: leave the switch as it is, nothing special for it now. | Decided (owner) |
| D-38 | 2026-12-29 | The work is cut into eight pull requests, not 27. Each step inside stays a commit of its own. Two builder sessions work side by side, with one coordinator and an independent reviewer (16). | Owner: nobody else works on it, so many small pull requests make no sense. | Decided (owner) |
| D-39 | 2026-12-29 | After the Go nothing waits for the owner: no approval and no question in between. The coordinator decides, hard questions together with an independent strong reviewer, does the overall acceptance and merges everything into `main`, the branch with the missions included. The owner gets the finished whole and plays it then. | Owner: wants to be away until it is done. Narrows D-26 and D-35: playing comes after the last merge, not before it. | Decided (owner) |
| D-40 | 2026-12-29 | Sides allied with the player follow the same rule as enemies; an order where the story needs them in their place. | 32 missions have such sides and the document spoke of enemies only. No special case. | Built |
| D-41 | 2026-12-29 | `economy` is on or off for a directed side; "from the release on" is dropped. | At most five sides have a city. It comes back when a mission needs it. | Built |
| D-42 | 2026-12-29 | After the last merge other work on the AI and the missions goes on at once; nothing waits for the owner to have played. | Owner: several reverts are no problem, being fast, efficient and good matters more. | Decided (owner) |
| D-43 | 2026-12-29 | Every pull request goes into `main` as soon as it is finished, the converted missions too; no long-lived branch that collects the campaign. Each still has its own branch and its review. The large ones keep their steps as commits on `main`. | Owner: the game online may be half-way or broken for a while, as long as everything is in the repository. Simpler: one place for every mission, no merge at the end. Replaces the branch in D-39. | Decided (owner) |
| D-44 | 2026-12-29 | The historian of the campaign is asked when a converted mission changes the course of a battle or a text about it (16). | Owner: wants them within reach for changes of missions. The enemies move more freely than before, so a battle can drift away from what happened. | Decided (owner) |
| D-45 | 2026-12-29 | The tag `before-central-ai` is set on the merge of pull request 1, not before it. | That pull request changes no game, and from there on the tag has the new sets and tools, so the later comparisons can use them on both sides. | Decided (coordinator) |
| D-46 | 2026-12-29 | Commit `8e4f6945`, the merge of pull request 1, is the state before the rebuild; there is no tag. | The sessions may push branches but no tags, and a tag would only be a second name for the commit. Replaces the tag in D-45, the point in time stays. | Decided (coordinator) |
| D-47 | 2026-12-29 | The package gets a folder for every layer and every topic in it, tests in the same folders, and a README as its map (11.1, "Folders"). One architecture review by an independent strong reviewer comes before the move. | Owner: a clean build-up and a clear, sensible folder structure, not the chaos of before. Before the move a change of the tree costs nothing, afterwards it is a second move. | Decided (owner); the tree is the coordinator's |
| D-48 | 2026-12-29 | Inside the package the first level of folders is the **kind** of building block (model, session, perception, memory, analysis, planner, module, agent), the topic comes second. Every kind has one job, a way to be named and things it must not do (11.1, "Kinds of building blocks"). The code is brought to these rules after the move, in commits of its own. | Owner: folders by topic alone are not yet an architecture. Counted at `f23985af`: sorted by kind, one import of all files points upwards, so the kinds are in the code already, only unnamed and mixed. | Decided (owner: by kind); the kinds are the coordinator's proposal until the review |
| D-49 | 2026-12-29 | `packages/game_ai/README.md` describes the architecture for somebody who has never read this concept (contents in 11.1). It begins with the move and is brought up to the final state in stage 8; the overall acceptance checks it against the code. | Owner: a README that fits, at the end, with the architecture. | Decided (owner); contents by the coordinator |
| D-50 | 2026-12-29 | Layers and kinds are one thing: `dials` → `perception` → `analysis` → `memory` → `planning` → `session` → `actions` → `modules` → `orders` → `agents` → `learning` (11.1). Inside `modules/` eight topics, no `combat/` and `empire/` above them. | Architecture review, recounted by the coordinator: with whole files as they are no import points upwards. The session stands above everything that judges, so "who judges cannot command" is a matter of imports and needs no search in the text. `actions/` gives orders and modules the same small acts, so `orders/` needs no module. | Decided (coordinator) |
| D-51 | 2026-12-29 | The engine opens the session of a turn and hands it to the port: `playTurn(PlayerSession session, AiSetting setting)`. The class (today `AgentSession`) and later the lock live in `ports/`, beside `ComputerRound`, which catches a player that throws. | Architecture review: before, the port gave back any state, and "only commands change the game" was a rule of another package. Now the type says it, the owner's "the same interface for the AI and me" is true by construction, and a bot or a language model needs nothing of `game_ai`. Cheap before the move, dear after it. | Decided (coordinator) |
| D-52 | 2026-12-29 | The code is brought to the rules of the kinds in a pull request of its own after the move (3B in 16): one context of the turn, one base for the modules, one list of steps. What is **not** done, and why, stands in 11.1. | Architecture review. The two sessions would otherwise build the orders on the old shape. | Decided (coordinator) |
| D-53 | 2026-12-29 | While a side is not free otherwise, an armed unit trained in this turn does nothing until the next one. | Else it acts under no order: in the quiet start fresh archers shot down the army of the player. | Decided (coordinator) |
| D-54 | 2026-12-29 | On a side with an economy a unit without a weapon is only under an order that names its group. | Else the quiet start and `otherwise` stop every harvest and building, which 6.1 promises such a side. | Decided (coordinator) |
| D-55 | 2026-12-29 | An ordered unit on its way passes walls by; a wall counts only when it bars the way, or when the unit is where it belongs and has nothing else to strike. | Else an order to march ends at the first wall beside the road. | Decided (coordinator) |
| D-56 | 2026-12-29 | A free unit takes the next target when it cannot get at the best: a second look at the targets it has a tile for, only where the first gives no strike. | Owner: a unit with an enemy beside it strikes. Measured against the old way, 4 players, radius 22, 1000 rounds, seats mirrored, share of the cities with and without fog: Very easy 52.8 ± 1.2 %, Easy 51.9 ± 0.6 %, Medium 51.8 ± 2.0 %, Hard 50.5 ± 1.5 %, Very hard 50.9 ± 2.0 %. Strikes on enemy units left out at the end of a turn (16 games of 300 rounds): Easy 653 → 369, Medium 2,775 → 35, Hard 3,516 → 388. Time per round +0.0 %. | Decided (coordinator) |
| D-57 | 2026-12-29 | Where no test player can earn a bonus star for few losses any more with the central AI: first up to 6 more units or a new model solution; if that does not help, the number of the star rises to the best measured value plus 1 (text in every language). The model solution must win; idle and blunt players must not. | No mission stays on the script AI (stage 8 deletes it). | Decided (coordinator) |
| D-58 | 2026-12-29 | A ship under an order does not make for a building it cannot harm (harbour, library and the like). | It would lie beside it for good: the six submarines of `ike_08` lay at the harbour from round 12 to the end. | Decided (coordinator) |
| D-59 | 2026-12-29 | A unit that has spent its shot at aircraft this round (a SAM launcher, mobile flak that fired at one passing) does not choose an aircraft as its target, nor a unit that shares its tile with one. | The rules let it aim at the aircraft of a tile first and refuse the attack then, and the unit let its turn pass: 9 times in 300 games of all missions. The rules are asked, not copied (`CombatRules.spentOnAircraft`, `targetAt`). | Decided (coordinator) |
| D-60 | 2027-01-02 | Garrisons react: whoever guards something comes out to an enemy who comes near or shoots at it, strikes and goes back, and cannot be drawn further than its leash (`garrison`, `Hold` with `meets`). `Stand()` is no longer the rule for a garrison (changes Q-08 (c)). | Owner, having played the Granicus and Tyre: the guards watched their fort being shot down and no ship or man at Tyre moved. A charge while the player is near ran out onto the mole; plain `Hold` with a leash got 6 of 10 guards at the Granicus to strike. | Decided (owner) |

## 10. Alternatives considered

| ID | Alternative | Why it was considered | Why it was not chosen |
|---|---|---|---|
| A-01 | Leave the AI in `game_core` and only add layer rules to `tool/arch` | Far cheaper: no moved tests, tools or CI | The engine could still import the AI wherever a list forgets it; 57 files stay one block until the port exists. The port and the cuts (stage 2) are the same work in both cases, so this remains the **fallback** if stage 3 turns out too costly. |
| A-02 | Improve the script AI (better targets, stepping up) | Smallest change; missions stay fair | Two code bases for ever, which is the problem (2.2) |
| A-03 | A new mission AI (behaviour trees, goal planner) | Common in games, made for scripts | A third code base; the tuning of the central AI would be lost |
| A-04 | Orders as mere goals that the central plan weighs with its own | No executor needed | A plan may ignore a goal: "hold the ford" must be reliable, or the mission tells a different story |
| A-05 | Without an order: guard with a leash of 3 | Keeps missions closest to today | Rejected by the owner: not how the free map plays |
| A-06 | Quiet start by a later "first attack" of the profile | No new idea | Does nothing for sides without a city; with the change of 6.5 the value hardly matters either (idle players hurt by round 15: 28 with it, 32 to 37 without) |
| A-07 | Save the memory of the AI | Exact continuation after a load | Large and private data in the save for a difference seen in 1 of 211 games; the free game does not do it either |
| A-08 | Put the directive into the session | No new parameter | Mixes what is with what is wanted; the session type is exactly today's problem |
| A-09 | Inject the computer players through a Riverpod override | Usual in Flutter | 212 test and tool files create a container or scope; the engine already has two registries (`ObjectiveLibrary`, `Maps`) that are filled at the start (ADR-002) |
| A-10 | Give enemies cities so that the central AI works unchanged | No change for sides without a city | Rejected by the owner |
| A-11 | Keep the fog for the AI in missions | Fairer in theory | Sides would stand around in ten missions; rejected by the owner |
| A-12 | One class per order | Familiar pattern | Seven classes that differ in four values (6.2.2) |
| A-13 | Convert all missions in one pull request | Script AI gone at once | 61 missions need rework and a play test |
| A-14 | Two packages, tactics and strategy | Even stronger border | One package with checked layers gives the same with less overhead; can be split later along the layer |
| A-15 | `Guard` as an order of its own next to `Hold` | Reads well | It is `Hold` with a leash; two rows with the same four values |
| A-16 | Package after the pilot (D-19, D-25) | The pilot answers first whether the missions play well | Turned round by the owner (D-26): the work on the turn, the session and the autopilot would be done twice, and half-way three ways to fight stand side by side |
| A-17 | A home area for each directed side (box around its start pieces) | A free garrison would defend and return as if it had a city | Tried in the trial: 3 of 100 missions differ, and the levels below Medium stay passive (6.5). `Hold` says the same thing in one line |
| A-18 | Change the side without a city for the free game too | One rule for all | In the free game such a side has 15 rounds to take a city, so storming is right (6.5, D-20) |
| A-19 | Screens and autopilots reach the AI only through the port of the engine | Then the app would import `game_ai` at the start only | The engine would carry questions it never asks itself (forecast of a treaty, settler sites, the combat autopilot's limits). One file in the app does the same job (ADR-006) |
| A-20 | Leave the screens as they are, asking the AI directly | No work | The border exists only on paper: 11 screens and widgets do it today, and the next one would follow |
| A-21 | Convert missions on a branch of their own, or on `main` beside their old definition | Players see only the finished campaign | Every correction would have to be made in two places, and a large merge waits at the end (D-43) |
| A-24 | One pull request per step (27) | Each is small, each has its own commit on `main`, a mistake is found and taken back quickly | 27 rounds of checks and reviews for sessions that work alone on it (D-38). The steps stay as commits, so most of the gain stays |
| A-22 | Fix the level of the enemies in a mission (D-33) | Stars mean the same for everybody; the tuning holds | Who is stuck has no way on but to give up; the owner wants the way out |
| A-23 | On Easy and Very easy enemies without an order stay on their posts (D-34) | A lower level would really help: 76 instead of 60 missions won in the trial | The owner wants nothing special for the switch. Can come later without touching anything else: one line in `DirectiveReader` |
| A-25 | Folders by topic only ("feature first") | Usual for screens of an app: everything about one feature lies together | A module of the AI shares nearly everything with the others (view, memory, tactics); the shared part would have no home. Used one level lower, inside `modules/` |
| A-26 | Folders by kind only, all 25 modules side by side | Simplest rule | That is the folder with 53 files again |
| A-27 | Clean Architecture in full: an interface for every service, a container for dependencies | Well known, everything can be swapped | Nothing here has a second implementation but the player itself (`PlayerAgent`) and the port. Every interface more is a file to keep and a slower call in hot loops |
| A-28 | Choose every action by a score (utility AI, as the candidate actions of Wesnoth) | One uniform loop, new behaviour is one more candidate | A new AI; the tuning of the old one would be lost (as A-03). Its best rule is taken over: who judges may only read, who acts may write |

## 11. Software architecture

### 11.1 Components and responsibilities

**The layers of the whole game**, from the top down (pictures in 12.1). A layer uses the layers below it and nothing
above. The two parts of layer 4 stand side by side and do not know each other.

| Layer | Part | Where | What it is for | Must never import |
|---|---|---|---|---|
| 7 | Start-up | `flutter_app/lib/main.dart`, `main_3d.dart`; `backend_service/bin/` | The one place that puts the parts together: registers maps, missions and computer players | – |
| 6 | Screens | `flutter_app/lib/`: `ui3d`, `ui_scene`, `screens`, `widgets`; the API in `backend_service/lib/` | Shows the state, turns a tap into a command | `game_ai` |
| 5 | Services of the app | `flutter_app/lib/services`, `providers` | Autopilots, saving, settings, music | screens; `game_ai`, but for `combat_runner.dart` and `settler_runner.dart` in `services/autopilot/` and one new file, `services/computer_players.dart` |
| 4 | Computer players | `packages/game_ai` (new) | Everything that thinks | the app, `game_scenarios`, layer 3 |
| 4 | Missions and scenarios | `packages/game_scenarios` | Maps' start positions, pieces, orders, briefs, as data | the app, `game_ai` |
| 3 | Entrances of the engine | `game_core`: `services/`, `providers/` | `GameController`, `GameStateNotifier`, `TurnService`: holds the running game, runs the round | everything above |
| 2 | Start of a game | `game_core`: `scenario/` | Turns a scenario or mission into a first state | everything above |
| 1 | Game rules | `game_core`: `commands/`, `rules/`, `models/`; `ports/` (new) | What a move is and what it does; orders and triggers; **the port `ComputerPlayers`** | everything above |
| 0 | World | `packages/game_world` | Terrain, maps | everything above |

The app's `l10n`, `utils` and `theme` (texts, small helpers, colours) serve layers 5 and 6 and know neither the AI nor the entrances.

**Who gives commands.** Every move, of a person or of a computer player, goes through the same function, `executeCommand`, which checks the
rules. (Many equal moves of one stack take its faster twin `executeMovesAlike` in the same folder.)

| Who | Way into the engine | Does `game_ai` take part? |
|---|---|---|
| You, by hand | screen → `GameController.dispatch` → `GameStateNotifier.dispatch` → `executeCommand` | no |
| Autopilots that follow plain rules (workers, marches, training, research, repair, architect) | service of the app → the same `dispatch` | no |
| Autopilots for combat and settlers | service of the app asks `game_ai` what to do → the same `dispatch`, in your name | yes, because you switched it on |
| Autopilot "Full" (whole side) | `GameController.playSide` → port → `game_ai` → `executeCommand` | yes, because you switched it on |
| Computer players | `TurnService` → port → `game_ai` → `PlayerSession.issue` → `executeCommand` | yes |

A mission gives no commands. It hands the engine its pieces, orders and briefs, and does not know who will play them.

Besides moves, a running game changes only by the rules of time (the start of a turn, the end of a round with income, towers and triggers) and by
what you do as the owner of the game rather than as a player in it: load, undo giving up, change the level of an opponent, move the camera.

**Where the layers are broken today, and what happens to it** (every import of `lib/` counted at `5c712ebb` with
[`analysis/layers_game.py`](analysis/layers_game.py)):

| Break | Today | Afterwards |
|---|---|---|
| Engine asks the AI | 13 files of `rules`, `scenario`, `services` and the public barrels | none: the port, and the data listed below moves into the engine |
| Rules use entrances | 6 imports: five of `score_service.dart`, one of `TurnService.finishRound` | none (D-29, see below) |
| AI uses entrances | 3 files, all under `neural/`: one needs the statistics, two are the training environment | none in play; the training environment is the one named exception (layer 9 below) |
| AI changes the state by itself | 1 file: `upgrade_batch.dart` pays for and raises several buildings at once, for speed | none (D-31) |
| Screens use the AI | 11 files: the diplomacy window (7), the sheet of the combat autopilot, the chip of the settler autopilot, the army overview, `game_screen.dart` | none: names and strength come from the engine, answers from `services/computer_players.dart` |
| Services of the app import a screen part | 6 files (`architect_runner`, `research_planner`, `blueprint_rules`, `save_game_service`, `services/game/game_state_notifier`, `scenario_providers`) | unchanged, not a matter of the AI; the check keeps the six as a list, so that no seventh joins |
| `models`, `rules` and `commands` import each other | one block of 126 files | unchanged (non-goal, section 3) |

**Six imports less for the rules (D-29).** `score_service.dart` (96 lines) and `stats_service.dart` (260 lines) only calculate. They become
`rules/score.dart` and `rules/stats.dart`; the classes keep their names. The end of a round
(`TurnService.finishRound` with the statistics and the fire of the towers, about 75 lines, static; the same state always gives the same result) becomes
`commands/end_of_round.dart`. `TurnService.finishRound` stays as a call to it, because tools and tests use it, and
keeps the one line that tells the recorder of a finished round. The logs it writes to lie in `commands/` and `rules/` already.

**The round of the computer players is a rule too (D-32).** Who begins (`turn % count`), who is skipped because he is out, and the command `BeginTurn`
before each of them stand in `TurnOrchestrator` today, that is in the AI. They become `ports/computer_round.dart` beside the port (above the commands,
which must not know it):
`ComputerRound` walks over the players and asks the port for one turn after the other. It opens the session of the turn (D-51), notes a player that
throws and goes on with the next, and hands on one state per player, so that the screen can draw in between, as today.

**One exception less for the AI (D-31).** `UpgradeBatch` writes upgraded buildings straight into the state, because one command per building was too
slow. The calculation moves to `commands/`, beside `executeMovesAlike`, and the session puts the result in. So the AI has no way of its own into the
state any more, and the speed stays (N-04).

**What CI checks** (`tool/arch`, job `architecture`; a rule starts with the stage that makes it true). A second test exists already:
`packages/game_core/test/structure/import_closure_test.dart` pins the edges between the folders of the engine in lists that may only shrink, and it
also fails when an edge disappears. So there is one home for each border: the folders **inside** the engine stay with that test, and the slices
2a, 2d and 3b shorten its lists; the borders **between** packages and the layers **inside** `game_ai` go to `tool/arch`.

| Rule | From |
|---|---|
| `models/`, `rules/`, `commands/` and `ports/` import neither `services/` nor `scenario/` nor the AI; `scenario/` does not import `services/` | stage 2 |
| Only `services/game/default_players.dart` imports `agents/` (gone with the move) | stage 2 only |
| The layers inside the AI (table below) | stage 2 |
| `game_core` and `game_scenarios` do not import `game_ai`; `game_ai` does not import `game_scenarios` | stage 3 |
| `game_ai/lib` imports of the engine only `package:game_core/ai_support.dart`, and no Riverpod (one named exception: `learning/`) | stage 3 |
| In `flutter_app/lib` only `main.dart`, `main_3d.dart`, `combat_runner.dart`, `settler_runner.dart` and `services/computer_players.dart` import `game_ai` | stage 3 |
| In `backend_service` only `bin/` imports `game_ai` | stage 3 |
| Services of the app import no screen, but for the six files above | stage 3 |
| In `game_ai` nobody calls `executeCommand` or `executeMovesAlike` or sets a state: the session of the engine is the only way | stage 3 |
| A folder of `modules/` imports no other topic, but for the 14 imports in the list, which may only shrink; `orders/` imports no module | stage 3 |

**What the engine keeps, and why.** Data that rules, starts, saves and missions need is not AI:

| Moves out of `agents/` into the engine | To | Why |
|---|---|---|
| `AiView.powerOf`, `strengthOf` | `rules/unit_strength.dart` | A rule about units; used by `army_strengths`, `stats_service` and the app. |
| `MapScan`; `EventResponse.floodSite` | `rules/map_scan.dart`; `rules/event_report.dart` (with the weather report the answer is worked out from) | Steps towards a place and flooded land: used by three autopilots of the app (`auto_travel_service`, `march_service`, `worker_autopilot`). `MapScan` imports only the engine today (D-24) |
| `AiDifficulty`: names, labels, `available`, `allowsPlaystyle` | `models/ai/ai_difficulty.dart` | Saved names, menu. `available` and `allowsPlaystyle` ask the network and the dials today; in the engine they are **constants of the enum**. A test in `game_ai` compares them with the dials and checks that the network of "Adaptive AI" is built in. |
| `Doctrine`: names, labels | `models/ai/doctrine.dart` | Saved names, leaders, menu |
| `AiHandicap`, and as a constant of `AiDifficulty` which level has which | `models/ai/ai_handicap.dart` | The level names it, so it lies beside the level; it uses only models. Written once: `AiLevels` takes the value from the enum. |
| new `AiSetting(level, style)` | `models/ai/ai_setting.dart` | Replaces `AiProfile` in `AiSeat`, `StartPlan` and `GameStateNotifier`; `StartedGame.profiles` is no longer needed (D-17) |

The dials stay in `game_ai` and are attached by extensions, so existing calls keep compiling with one more import:

```dart
extension AiDials on AiDifficulty { AiProfile get profile => ...; }
extension DoctrineDials on Doctrine { StrategyKnobs get knobs => ...; }
```

A static cannot be attached: `AiDifficulty.of(profile)` becomes `AiProfile.level` in `dials/` (about 30 callers, most of them tests).

**Layers inside `game_ai`: one kind of building block each** (D-48, D-50; reasons and sources in ADR-007). A turn of the computer player is one flow in one
direction: **look → judge → remember → plan → act**. From the bottom up; a folder imports itself and what stands above it in this table:

| Folder | Known as | Job | Must not | Lines |
|---|---|---|---|---|
| `dials/` | configuration | Fixed values: level, style, profile, what a level accepts in a deal | look at the game | 960 |
| `perception/` | sensors | Answers what is on the map and keeps the answers while the state is the same | remember beyond the turn | 3,500 |
| `analysis/` | domain service, calculator | Judges without a memory: same question, same answer (tactics, counter table, ring of walls) | remember | 1,510 |
| `memory/` | state, blackboard | What one player knows from round to round, one part per topic | judge | 470 |
| `planning/` | use case | Judges with a memory (threat, idle army, choice of style) and makes the plan of the turn | write into parts of the memory that belong to a module | 1,470 |
| `session/` | unit of work | What belongs to one turn: `TurnContext`, `AiDirective`, `PlayerAgent`, the session of the combat autopilot, timing. The door itself, `PlayerSession`, is handed in by the engine (D-51) | decide anything | 300 |
| `actions/` | command | One act of one unit, the same for a free and an ordered one: **`Engagement`**, **`March`**, build something here | know a plan or a module | 170 → about 700 |
| `modules/` | manager | Acts in one field, one folder per topic | use a module of another topic; keep anything beyond the turn | 10,800 |
| `orders/` | command handler | Carries out what a mission orders: **`DirectiveReader`**, **`OrderExecutor`**, **`DirectedTurn`** | use a module | 450 → about 350 |
| `agents/` | controller | Puts a turn together: which steps in which order. **`CentralPlayers`** (today `TurnOrchestrator`), `AiInsight`, the rule-based, network and erratic player, the settler pilot | contain rules of its own (`ErraticAgent` gives commands on purpose) | 1,300 |
| `learning/` | tool | Trains the network; the only part with Riverpod, for tools only, not exported (until the move `neural/`) | be imported by anything else | 860 |

Only what stands from `actions/` on can give commands, because nothing below `session/` can see a session. There is no user interface in this package,
so no
widgets, containers or view models; those kinds live in the app (first table of 11.1). `tool/arch` holds the table since slice 2d, until the move with
the older names (`picture`, `mind`, `combat`, `empire`, `brains`, `training`); the six cuts that were needed for it are done.

**Folders: by kind where a thing is shared, by topic where it belongs to one field** (D-47). Before: 53 files side by side in `agents/rule_based/`, 41
tests of
the AI between 200 others. In brackets what comes later.

```
packages/game_ai/
  README.md
  lib/
    game_ai.dart      for the app and the backend; exports name by name (`show`)
    internals.dart    for tests and tools only
    src/
      dials/          ai_profile  ai_levels  ai_difficulty  strategy_knobs  deal_policy  (doctrine_dials)
      perception/     ai_view  unit_places
        grid/         cell_index  (the grids out of ai_view and the military)
        land/         land_field  land_parts  land_set  land_reach
      analysis/       tactics  counter_picker  ring_planner  work_sites  (event_outlook)
      memory/         ai_memory  air_intel  fort_memory  (hunt, planner, stealth sightings)
      planning/       ai_threat  idle_army  doctrine -> doctrine_chooser  ai_plan  (purchase_guard)
      session/        combat_session  player_agent  ai_timing  (turn_context, ai_directive)
      actions/        build_helper  march  (engagement)
      modules/        (ai_module, the base)
        army/         military_module  front_builder  siege_module
        sea_air/      fleet_module  air_module  carrier_module
        arsenal/      strike_module  covert_module  cyber_module
        safety/       hazard_module  event_response  passage_exit
        economy/      economy_module  training_module  research_module  trade_module  upgrade_module  unit_upgrade_module  capital_module
        expansion/    expansion_module  explore_module  ruin_module  hunt_module  settle_water
        defence/      defence_module  fortify_module
        diplomacy/    diplomacy_module  diplomacy_texts
      orders/         directive_reader  order_executor  directed_turn
      agents/         central_ai  central_players  ai_insight  ai_forecast  rule_based_agent  erratic_agent
                      settler_pilot  combat_turn
        network/      neural_agent  observation  legacy_techs  mlp  hard_weights
      learning/       game_env  episode  features  extended_model
                      notifier_dials  (for tools and tests; it extends the notifier of the services)
  test/               the same folders as lib/src; support/ and fixtures/ beside them
```

All 72 files of today are in this tree, whole and uncut: no import points upwards. 14 imports go from one topic of `modules/` to another; they are
listed in `tool/arch`, and the list may only shrink.

**The README of the package** (D-49), short and with links to `docs/ai/` instead of copies of it:

1. What the package is for, and what it is not for (no rules of the game, no screen, no missions).
2. Picture of the packages: who knows whom, and the one port to the engine.
3. How to use it: register it at the start, play a turn, level and style; a few lines of code that a test runs.
4. The kinds of building blocks, with their one job and what they must not do.
5. One turn from beginning to end, as a sequence diagram: free game, side of a mission, autopilot.
6. The map of the folders, with the main classes.
7. Recipes: a new module, a new order for missions, a new style or level, a new question from a screen.
8. The rules that CI checks, and how to test, compare moves and measure the speed.

- Nothing lies loose in `src/`, no folder holds more than about ten files, a file is called like its main class, tests mirror `lib/src/`.
- A small result type stays beside the class that makes it. The plan stays with the planner: it answers questions about the view.
**As built in 3d** (where it differs from the sketch above): `AiDirective` exists since step 2 with `economy`, `expansion`, `diplomacy`,
`defendOnly` and `reserved`; stage 5 adds the orders. `Step` and `Needs` lie in `session/`, the list of steps in
`RuleBasedAgent`. `EventResponse`'s questions are `analysis/event_outlook.dart` (`EventOutlook`), the research wishes of the arsenals
`analysis/research_wishes.dart`. A file right in `modules/` (`ai_module.dart`) is the base of all topics: it is imported freely and imports none.
The parts of the memory are `HuntMemory` and `PlannerMemory`.

- **Memory:** a part belongs to the topic that writes it (91 of 101 fields have one writing file already). The few shared ones are named in the README.

**Where the code breaks these rules, and what is done about it (D-52).** After the move, in pull request 3B, each a commit of its own with the
comparison of
moves; none changes a move.

| Step | Today | Afterwards | Check of the speed |
|---|---|---|---|
| 1 Base and context | 25 modules, constructors in six orders, 11 copies of the search for a unit | `AiModule` with a `TurnContext` (session, memory, dials, directive, plan, view). Constructors only, the bodies stay | yes |
| 2 One list of steps | a method of 170 lines asks 24 times "is this the combat autopilot?" | one list; each step says what it needs of the directive and when it runs. No second list for the autopilot: two lists drift apart | yes |
| 3 Rules out of the agent | the guard over purchases, the upgrades with the surplus, the choice of the dials | `planning/` and a module | – |
| 4 Knowledge between modules | 14 imports from topic to topic; 13 are constants or questions of one line | to `dials/`, `analysis/` or a part of the memory. The last one, the hunt making a military module for its landing, went in stage 8: the strike of one soldier and the judgement of what is worth hitting lie in `actions/`. |
| 5 What lives for one turn | `drafted` and `homeBusy` lie in the memory and are cleared every turn | in the `TurnContext` | – |
| 6 Parts of the memory | one class with 101 fields | a part for the hunt (about 40 fields) and one for the planner (about 17); the others when they are touched | – |

**Later, when a change needs it:** dividing `ai_view` (2,740 lines whose lazy answers build on one another, used by 96 files) and `hunt_module`; the
judge of
treaties out of `diplomacy_module`, for `AiInsight`; the caches of `military_module` to `perception/`, with stage 4; the statics that hold something per
player id (`externalKnobs`, `neuralPlayers`, `visionBonus`) into `CentralPlayers`.

**Not at all, looked at and dropped:** a planner that writes nothing (its 15 writes are what it knows from the rounds before; moving them changes moves);
one `run()` for every module (aircraft are trained and flown at two places of the turn); an interface or a container per module (A-27).

```dart
/// Everything one turn of one player works with. Made once per turn.
final class TurnContext {
  TurnContext(this.session, this.memory, this.profile, this.directive);
  final PlayerSession session;
  final AiMemory memory;
  final AiProfile profile; // the dials as this turn bends them
  final AiDirective directive;
  late final AiPlan plan; // set by the step 'plan'
  final Set<String> drafted = {}, homeBusy = {};
  AiView get view => ...; // the same one until a command changes the state
}

abstract base class AiModule {
  AiModule(this.t) : s = t.session, mem = t.memory;
  final TurnContext t;
  final PlayerSession s; // copies: a hot loop reads a field of its own object
  final AiMemory mem;
}

/// One step of the turn. [needs] is asked of the directive (economy, expansion, diplomacy), [when] of level, plan and events.
final class Step {
  const Step(this.name, this.run, {this.needs = Needs.always, this.when});
  ...
}
```

**New building blocks** (small on purpose):

| Block | Layer | Responsibility | Made from |
|---|---|---|---|
| `Engagement` | actions | "Strike the best target this unit can reach", and among which targets, from which tiles. Target choice, tile choice, command. | the target search of `MilitaryModule._engage` with its helpers; `MilitaryModule` calls it too |
| `March` | actions | "Get this unit towards a place whatever is in the way": breach a wall, take passages, sail to water it can fire from. The marching code of the former script AI; it judges the state of the session | the marching parts of the script AI |
| `DirectedTurn` | orders | `play(agent, session, directive, dials:)` (the dials of the level, which the executor chooses targets with): locks reserved units, runs the executor, locks ordered units, calls the brain. The executor runs in a window of its own in which routes are remembered (`PathFinder.memoize`, `AiView.forgetLists`); the brain keeps its own, as today, so it never uses a route from before the executor's strikes. Without orders and reserved units it only calls the brain. | the start of `RuleBasedAgent.playTurn`, `CombatRunner` |
| `OrderExecutor` | orders | The table of 6.2.2: chooses goal and limits, calls the two above | took the place of the script AI |
| `DirectiveReader` | orders | State → `AiDirective` for free game and mission | new |
| `UnitLock` | engine, `ports/` | Knows for each command which units it moves (with cargo and carriers) and refuses it when one is locked. Filled from the directive: `reserved` at the start of the turn, the ordered units after the executor has run. So the executor needs no special right, and `CombatSession` keeps no list of its own. | taken out of `CombatSession` |
| `CentralPlayers` | agents | Implements the port: one turn of one player; agents and their memory, errors, log | `TurnOrchestrator`. |
| `AiInsight` | agents | What a screen may ask about a computer player: forecast of an answer, present style. `AiInsight.of(players)` takes the port and answers "not known" when somebody else than `CentralPlayers` fills it. | `DiplomacyModule.prognosis`, `ruleAgents` |
| `OrderRules` | engine, `rules/objectives/` | State → which behaviour applies to which unit; lists only units under an order, a free one is not in it | the script AI |
| `ComputerRound` | engine, `ports/` | The round of the computer players: order, who is skipped, start of each turn (D-32) | `TurnOrchestrator.runAiPlayersSteps` |
| `SideBrief` | engine, `rules/objectives/` | Parameters of a directed side | new |
| `SideStruck`, `EnemyNear` | engine, `rules/objectives/conditions.dart` | The two conditions of the quiet start; missions may use them too | `GroupStruck`, `Units` as patterns |

**What exists twice at the end, and why.** Free marching belongs to a plan: gather, wait for the others, go round towers, turn back. An order says
"go there". So `March` stays a second, small way to march (about 200 lines). The executor also keeps its two rules for
aircraft (one patrol, strike under Assault) and the search for water a ship can fire from. What is shared is the part the player notices: whom a
unit strikes and from where.

The code that becomes `Engagement` reads four things from `AiPlan` today (`focusedFire`, `fullTactics`, `allFronts` and the profile). All
four come from the level, none from the plan of the turn. They become constructor parameters, so an ordered unit needs no plan.

```dart
final class Engagement {
  Engagement(this.session, this.profile, {required this.mayBreak});

  /// Strikes the best target of [units] and [buildings] this unit can reach. With [mayStand] only targets count that it can
  /// hit from a permitted tile. [mayBreak] says whether a tower is worth it: the army's strength for a free unit, always
  /// for an ordered one.
  /// [scan] is the caller's look at the map, with the tiles it avoids.
  Struck strike(Unit unit, List<Unit> units, List<Building> buildings, {MapScan? scan, bool Function(Position)? mayStand});
}
```

- **Free units** pass no `mayStand`. They get today's code line by line: the best target is chosen first, then the tile; when there is none,
  the unit does not strike. This must not be "improved" on the way, or the free game changes.
- **Ordered units** pass `mayStand`. A target only takes the lead when a permitted tile to hit it from exists; the search for the tile runs
  only for targets that would take the lead. So a unit on its post hits the second best target when the best is out of its reach. The two
  searches for a tile (`MapScan.tileToAttackFrom`, `Tactics.standFor`) already take a filter of forbidden tiles (`danger`); `mayStand` goes
  in there, and nothing changes in them. The rule that siege units spare a breached tower for a comrade counts for free units only: the
  comrade may be under an order.
- What the module keeps of its own turn (`_struck`, `_stack`) stays there; `Struck` (none, refused, hit) tells it what happened. The grids of the last
  lists and the battlefield arithmetic (`Tactics`, which the module also asks to keep a unit out of reach) are used by the strike, so they live in
  `Engagement`.

It is a move plus one branch the free game never takes, not a pure move. The slice needs the determinism check **and** the check of the speed (N-04),
because this is one of the hottest places of the AI. `MilitaryModule` and `OrderExecutor` then differ in *which* targets and tiles they
allow, never in how one is chosen.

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
`assault` and `guard` stay readable after stage 8, so that an old save reaches the message "This mission was rebuilt" (D-18) instead
of a parse error. An older app version cannot read a save with `directed`; that is accepted, as with every new unit.

### 11.3 Interfaces and commands

No new command: the AI uses the commands that exist. The replay format and `rulesVersion` stay.

**The port** (engine, folder `ports/`, above `commands/` and below `services/`, so that the AI needs nothing of them), as small as the engine needs it:

```dart
/// The computer players as the engine sees them. The package game_ai fills it in.
abstract interface class ComputerPlayers {
  /// Plays the turn of the player of [session] with the level and style of [setting]. A turn never waits: a player that has to wait for a
  /// network or a person is a seat that sends its commands from outside, like you do.
  void playTurn(PlayerSession session, AiSetting setting);

  /// The player plays this side again (autopilot "Full" switched off).
  void handBack(String playerId);

  /// Forgets everything (new game, load).
  void reset();

  /// Filled once at start-up, like `ObjectiveLibrary` and `Maps`. Returns what was installed before, so that a test can put it back.
  static ComputerPlayers Function()? install(ComputerPlayers Function()? create) { ... }
}
```

**The session belongs to the engine (D-51).** `PlayerSession` (before the rebuild `AgentSession`) is what a computer
player gets for one turn: the state as the player knows it, and `issue` for commands. `ComputerRound` opens it, hands it to the port, and takes the
new state out of it afterwards. So whoever fills the port can only play by commands, and a player that throws is caught, noted and counted in one
place: what it has done so far stays, the next one moves.

There are two callers, and both go through `ComputerRound.turn`: the round for every computer player (D-32), and `GameController.playSide` for the
autopilot "Full". A person's side gets no `BeginTurn`, as today: that happened when the round began.

`TurnService` gets its own instance from the installed factory when the first computer player has to move, so each game keeps its own memory and the
order of installing and creating does not matter. Without an installation a stand-in takes its place and throws a clear error when a computer player
has to move: a silent no-op would hide a forgotten call. `CentralPlayers` drops the agent of a player whose setting has changed since its last turn,
as the orchestrator does today. Seats without a level get the default from `ComputerRound`. `GameStateNotifier.computerPlayers` hands out the port
of the running game. Two places in `game_ai` know that it is a `CentralPlayers`: `AiInsight.of(players)` for the app, and the extension for tools
and tests below.

Between stages 2 and 3, while the AI still lived in the engine, one file, `services/game/default_players.dart`, filled the port by
itself; it went with the move.

**The lock and the ways into a session.** `CombatSession` and the settler pilot override `issue` today, and `moveAlike` moves followers
without it. A lock in `PlayerSession.issue` alone would miss all three. (Upgrades of several buildings move no unit; they get a method of the
session too, D-31.) `issue` therefore becomes the only door for a single command. `PlayerSession` becomes a `final class`, so nobody can override it and no
check is needed; the kinds of session differ in two functions that are handed in, `permits` and `send`. It asks three questions in a fixed order:

```dart
ActionResult issue(GameCommand command) {
  if (lock.refuses(real, command)) return ActionResult.fail(real, ActionError.cannotAct);
  final refusal = permits(command); // null: allowed
  return refusal != null ? ActionResult.fail(real, refusal) : send(command);
}
```

`moveAlike` asks the lock for each follower. Its fast path (`executeMovesAlike`) writes into the session's own state, so **only the usual `send` may use
it**: a session with a `send` of its own moves a stack one unit after the other through `issue`, as `CombatSession.moveAlike` does today. Otherwise the
followers of a stack on autopilot would move in the session only and jump back, in every free game without fog. The same holds for several upgrades
(D-31). Which units a command moves is one `switch` over the sealed `GameCommand` without a default,
so a new command does not compile until somebody has decided it. (Five test doubles override `issue` today; they hand in a `send` that writes down
what it sees.)

| Commands | Units the lock looks at |
|---|---|
| `MoveUnit` | the unit, its cargo, aircraft based on it |
| `Attack`, `Harvest`, `FoundCity`, `BuildWithUnit`, `BuildOnWater`, `UpgradeUnit`, `LayMine`, `Demolish`, `StealTechnology` (the spy) | the unit and its cargo |
| `Embark` | the unit, its cargo, the boat and who is aboard already |
| `Disembark` | the unit (and, as for every unit aboard, its boat) |
| `AirAttack`, `AirLift` | all aircraft, escorts and passengers |
| `AirScout`, `AirPatrol`, `AirRelocate`, `AirJump` | the aircraft |
| all others (buildings, research, treaties, ...) | none |

Every named unit counts with its group: what it carries and the boat it is aboard. So a free passenger does not step off a locked boat, as on
autopilot today. The computation of several upgrades at once is `UpgradeBatch` in `commands/`; it writes into a session through `UpgradeHost`,
and a session with a `send` of its own gets one command for each.

Two things, not one: `actorOf(command)` names the single unit that acts, exactly the cases `executeCommand` has today (it refuses them for a unit
aboard a boat, so `Disembark` must not be added there). The lock takes its single-unit rows from it and has the rows with several units and aircraft
in its own `switch`. What `issue` does today moves without loss: the usual `permits` is `allowsPurchase` (and keeps its own error,
`notEnoughResources`), the usual `send` executes and counts `accepted` and `rejected`; `CombatSession`, which now makes a session instead of being
one, brings a `permits` with its rules about the player's name (which kinds of units it may command, passengers included: `supports`; what counts as
defence, for which it gets `defendOnly` from the directive) and a `send` with the dispatch through the player's controller without covert moves.

**What the app needs beyond the port.** Your own moves need nothing of the AI. Most of the about 30 app files that name an AI type only use names
and labels (`AiDifficulty`, `Doctrine`), which come from the engine from stage 2 on. What is left goes through two places:

| Place in the app | Uses of `game_ai` | For |
|---|---|---|
| `services/autopilot/combat_runner.dart`, `settler_runner.dart` | `DirectedTurn`, `CombatSession`, `SettlerPilot` | the two autopilots that think. The sheet of the combat autopilot asks `CombatRunner` which units it can steer; `settler_runner.dart` hands on the outcomes the settler chip shows |
| `services/computer_players.dart` (new) | `AiInsight` | what a screen may ask about a computer player: forecast of an answer, present style, what a level remembers in diplomacy |

```dart
/// The one door from the screens to the computer players. It only answers; it never moves anything.
final computerPlayersProvider = Provider<AiInsight>((ref) => AiInsight.of(ref.read(gameStateProvider.notifier).computerPlayers));
```

The file also hands on the few type names a screen needs (`export ... show`, for example the occasions of a leader's words). The seven files of the
diplomacy window ask this provider instead of `DiplomacyModule` and `ruleAgents[...].memory`. `army_overview.dart` takes the strength of a unit from
the engine rule, `game_screen.dart` asks the provider for the name of a level (a seat without one plays the default, which the state does not record).
Tools and tests reach the computer players themselves through `notifier.centralPlayers`, an extension of `game_ai` like `setAiProfile`,
`setAiPlayerProfile` and `forgetDials`. It lies in `learning/`, the one folder that may see the services; `internals.dart` hands it on.

**Entry points that change**

| Entry | Change |
|---|---|
| `flutter_app/lib/main.dart`, `main_3d.dart` (stage 3) | one line: `CentralAi.install();` next to `Campaign.install()` |
| Tests (stage 3) | `flutter_app/test/flutter_test_config.dart` runs before every test of the app and gets the line once (it installs nothing today). `package:test` has no such file: in `game_core` and `game_scenarios` the line goes into the support files the tests share, and into each file that plays a round without them |
| `backend_service/bin/server.dart` (stage 3) | the same line. The backend installs nothing today (it only offers the free game). It has no tests either, its CI job only analyses and compiles. Stage 3 adds the first one: it starts `bin/server.dart` as a program, starts a game over the API and ends a round, so a forgotten line shows; `dart test` joins the job `backend-service` and `tool/check.sh` |
| `GameStateNotifier.setAiProfile`, `setAiPlayerProfile` (29 test files, 19 tools) | New beside them: `setAiSetting(AiSetting)`, for the app. Hand-made dials land in `CentralPlayers.dialsOverride`, which wins over the setting and is empty in play (a test checks it). They last until `reset`, `handBack` of the player or a tool drops them (`forgetDials`, `setDefaultProfile`); choosing a level does not, so the engine tells the port nothing about it. From stage 3 on the two old names are an extension in `game_ai`, so callers only change an import |
| `GameStateNotifier.aiProfile`, `aiProfileOf`, `playSide(..., AiProfile)` | the first two leave: a screen reads the name of the level from the state and asks `AiInsight` for the rest; `playSide` takes an `AiSetting` and calls `playTurn` of the port |
| `GameStateNotifier.ruleAgents`, `allRuleLogic`, `aiPhases`, `aiDoctrines` | leave the engine; tools ask `CentralPlayers` |
| `CombatRunner` | its turn (`startTurn`: held units, session, agent) becomes one function without Flutter beside `CombatSession` in stage 1, which the app and the determinism check both call; in stage 5 that function builds a directive (`economy`, `expansion` and `diplomacy` off, `reserved`, `defendOnly`) instead of relying on the session type, and plays through `DirectedTurn` |
| `auto_travel_service`, `march_service`, `worker_autopilot` (app) | import the engine rule instead of a file below `src/agents/` (D-24) |
| `PlayerAgent.playTurn(session)` | `playTurn(session, directive)`; the network player passes it on (one line, Q-01) |

**Public surface of `game_ai`:** two libraries.

| Library | For | Exports |
|---|---|---|
| `game_ai.dart` | app and backend | `CentralAi`, `AiInsight`, `DirectedTurn`, `AiDirective`, `CombatSession`, `PlayerAgent`, `RuleBasedAgent`, `SettlerPilot` with `SettlerOutcome` and `SettlerReport`, `DealPolicy`, `SayOccasion`, the dials, `CentralPlayers` (the switch of the event log) |
| `internals.dart` | tests and tools only (`tool/arch` checks it) | the above and `CentralPlayers`, `AiMemory`, `AiExperiment`, `StrategyKnobs`, `externalKnobs`, plan, view and the modules that tests ask today |

66 test files and 16 tools of the engine import files under `src/agents/` today. They change that one import to `internals.dart`.

**What `game_ai` sees of the engine:** one library, `package:game_core/ai_support.dart`. It exports `models`, `rules`, `commands`, `ports`
and eight files that `game_core.dart` does not export today (`rule_helpers`, `tile_area`, `list_changes`, ...). It does not export `services/`:
the AI cannot reach the controller, the notifier, the selection or Riverpod even by mistake. Only the training environment uses
`game_core.dart`; its folder is the one named exception (layer 9 in 11.1).

### 11.4 Determinism, performance and platform constraints

- **Determinism.** The directive is a pure function of state and mission. Units are visited in the order of the state's list, as today.
- **Static state.** `agents/` has about 130 static variables that are not constants. Caches keyed by the state they were made from are
  fine and stay. Trial switches (`AiExperiment`) and counters are empty in play and stay for the tools. `AiView.visionBonus` is set
  by each turn for its player before it is read and stays too (`AiView` is built in 99 places). `externalKnobs` and `neuralPlayers` belong to the network's
  interface and stay (C-02). One coupling crosses the border: a turn switches the memory of the engine's `PathFinder` on and off. A remembered
  route does not notice that a unit in the way has fallen, so the window is part of the behaviour: `RuleBasedAgent` keeps its window as it is,
  `DirectedTurn` has a second one around the executor, and the script AI stays without. Stage 2 writes this list down and adds a check to
  `tool/arch`: a static field in `game_ai/lib` that is not `const` or `final` and not on the list is refused.
- **The check itself.** `determinism_check.dart` plays three sets of free games, with Medium, Easy, Very easy and the Adaptive AI. The menu levels
  Hard and Very hard are in none of them. Stage 1 adds one small set each: Hard with Very hard, missions, the combat autopilot, and a side played by
  `playSide` ("Full", which step 2c rewrites). For the missions the test players of `packages/game_scenarios/test/support` are not needed (a driver
  of the tool plays the human's side: every unit strikes what it reaches, else walks at the nearest enemy). Fixed styles and Europe are looked at in
  the overall acceptance (17).
- **When a move changes (D-35).** The comparison is a detector, not a ban. A step that only moves code should not change a move, so a difference is
  looked at first: a mistake is repaired; a small, understood change stays and is named in the pull request. Such a step is measured once against
  the commit before it (paired games, `docs/ai/measuring.md`); a step without a difference needs no measurement. One to three such steps are expected.
- **The label `game-change`** switches the comparison off for a whole pull request. So each step is compared with the one before it and the
  output is written into the pull request, whatever the label says. Only the coordinator sets the label, for a change that D-35 allows; `CLAUDE.md`
  keeps its rule that nobody sets it just to turn a check green.
- **The free game stays guarded while missions change.** `game-change` waives every set. A converted mission gets another label, `mission-change`, which
  waives the set of missions only. The check lists the missions that differ, and the pull request has to name exactly these: a change of any other
  mission is a mistake.
- **Check of the speed.** `speedup-guard` does not answer "not slower": it runs only with the label `speedup`, measures a gain, merges by itself
  from 20 % on and never turns red. Stage 1 gives `speedup_check.sh` a mode `--no-slower 15`: the same games on both sides, best of three, red above
  15 % (N-04). It is run by hand for the steps that touch the hot places (2c, 2d, 4, 5b, 5c), against the step before and against the commit of 17, so
  that the sum shows at once; the result goes into the pull request. These get no label `speedup`.
- **Performance.** A side whose units all have orders and that has no economy makes no plan and stays as cheap as today. A free side costs what a
  small free player costs. A view belongs to one state: the plan needs a new one after the executor has moved units, as every module does today.
  `EnemyNear` is asked like every condition, after each command and at the end of a round, until it fires; it stops at the first pair that is close
  enough. A condition sees the state and not the command, so "only after a move" would need new code (ADR-004); the pilots measure whether it is
  worth it.
- **Web.** No new platform library, no isolates.
- **Architecture check** (`tool/arch/lib/rules.dart`): entries for `game_ai` in `mayUse`, `externalPackages`, `publicLibraries` (there also
  `ai_support.dart` of `game_core`) and `_gamePackages`; the search for clocks and hash sets covers it (unseeded randomness it does not find; that
  shows when the same game is played twice); new table for its layers and the rules listed in 11.1; the check learns to read the imports of
  `flutter_app/lib`; `ports` joins `engineFolders` and `agents` disappears from it, so nobody can add it again.
- **CI:** a job `game-ai` in `tests.yml` and its mirror in `tool/check.sh` (a test compares the two), the path
  `packages/game_ai/**` in `deploy-pages.yml`, `release-android.yml` and `release-ios.yml`.

### 11.5 Architecture decision records (ADR)

#### ADR-001: The computer players are a package of their own

- **Status:** Accepted (owner, D-26)
- **Date:** 2026-12-28
- **Context:** `agents/` is a third of the engine, in cycles with rules and services. The engine is already split (`game_world`, `game_core`,
  `game_scenarios`) and the owner wants more packages in the long run ([D-56 of the scenario engine](../scenario_engine/ConceptScenarioEngine.md)).
- **Decision:** `packages/game_ai` depends on `game_core`. The engine defines a port. Tests and tools that need both use
  `game_ai` as a development dependency of `game_core`, as they do with `game_scenarios` today.
- **Consequences:** + the compiler refuses a rule that asks the AI; + engine tests and AI tests run in separate CI jobs; + multiplayer and
  the language model get one entry. − about 112 of 241 test files of `game_core` use AI classes or play rounds: those about the AI
  move, the others get one line; − 32 tools change imports; − 51 documents name paths.
- **Alternatives:** A-01 (fallback), A-14.

#### ADR-002: The computer players are registered at start-up

- **Status:** Accepted, built
- **Date:** 2026-12-28
- **Context:** `TurnService` creates its orchestrator itself. 212 files of tests and tools create a container or scope.
- **Decision:** a static factory, filled once per program, like `ObjectiveLibrary.register` and `Maps.register`.
- **Consequences:** + one line per program, in the engine's tests one per support file (from stage 3 on), one pattern for all three registries; +
  each game still has its own instance. − A global: a test that wants other players must set and restore it; the stand-in reports a forgotten call.
- **Alternatives:** A-09.

#### ADR-003: Orders are resolved in the engine and executed in the AI

- **Status:** Accepted, built
- **Date:** 2026-12-28
- **Context:** `ScriptedAgent` did both before the rebuild. Conditions need the state of the objectives, which is engine data.
- **Decision:** `OrderRules` answers "unit → behaviour"; the directive carries only the answer. Extends
  [ADR-001 of the campaign](../campaign_lives/ConceptCampaignLives.md) (orders are data), which stays valid.
- **Consequences:** + `game_ai` knows no conditions, triggers or missions; + the same executor can take orders of the player later;
  + script AI and central AI shared the resolution while both existed. − One more class.
- **Alternatives:** resolve in `DirectiveReader`: the AI would depend on the mission rules.

#### ADR-004: Latches are implied triggers

- **Status:** Accepted, built
- **Date:** 2026-12-28
- **Context:** "until" and the quiet start need one saved bit each; a loaded game must play on.
- **Decision:** `Objectives` derives a trigger without effects from each `until` and each quiet start. Ids are explicit and stable.
- **Consequences:** + no new saved field, no new evaluation code, same timing as all triggers; + 105 hand-written triggers can go when
  their mission is converted. − An order with `until` needs an id; changing the id in a released mission forgets the mark.
- **Alternatives:** a saved field of its own; an id from the position in the list (breaks when an order is inserted).

#### ADR-005: A lock in the session instead of agreements between modules

- **Status:** Accepted, built
- **Date:** 2026-12-28
- **Context:** `AiMemory.drafted` marks units for the modules; not every module asks it, and some take marks away.
- **Decision:** `PlayerSession` is the only door: `issue` for one command, `moveAlike` for a stack, one method for several upgrades (D-31). It
  refuses commands of locked units (`UnitLock`, 11.3). The mark stays as a hint, so that modules do not plan with units they cannot move.
- **Consequences:** + holds for every module, also future ones; + the executor runs before the units are locked, so it needs no key;
  + `CombatSession` shrinks to "dispatch through the player's controller" and its rules about what may be done in the player's name.
  − A refused command costs a little time; tests expect zero of them.
- **Alternatives:** check in each module.

#### ADR-006: Two ways into the engine, one door to the AI

- **Status:** Accepted in its direction (owner, D-27); the files are proposed
- **Date:** 2026-12-28
- **Context:** Your moves already go straight into the engine. But 11 screens and widgets call AI code to show a forecast, a style or a strength, and
  nothing stops the next one. The AI in turn sees everything of the engine, its controllers included.
- **Decision:** Human and computer players meet only at `executeCommand`. In the app, `game_ai` is known to the start-up code, to
  the two autopilots that think and to `services/computer_players.dart`, which answers questions and moves nothing. The AI sees the engine through
  `ai_support.dart`, without `services/`.
- **Consequences:** + a screen can be built and tested without the AI; + the AI can be exchanged without touching a screen; + both borders are short
  lists that CI compares. − One more file in the app; − a new question about a computer player takes two steps (answer in `AiInsight`, then the screen).
- **Alternatives:** A-19 (all through the port), A-20 (as today).

#### ADR-007: One flow through the package, one kind of building block per step

- **Status:** Accepted (owner: a clear architecture by kinds, D-48), reviewed (D-50 to D-52)
- **Date:** 2026-12-29
- **Context:** The files are sorted by nothing at all today. The kinds exist in the code, but nobody can see them, and nothing stops a module from
  keeping a
  memory or a planner from writing one.
- **Decision:** *Functional core, imperative shell* with the flow that AIs of games commonly use (perceive, judge, remember, plan, act). Folders by kind
  for what is shared, by topic inside `modules/`. `tool/arch` checks the direction
  of imports; that thinking gives no command follows from it, because the session stands above all layers that think. A list of the imports between
  topics of
  `modules/` may only shrink.
- **What was looked at:**
  - The Flutter team recommends classes by responsibility and *a combination* of folders by type (what is shared) and by feature (what one feature
    owns), tests with the structure of `lib/`, helpers for tests apart. A domain layer is for complex logic only, because each layer costs something.
  - The Dart team recommends many small libraries, usually one class per file, no `part`, code under `lib/src/`, one main library that exports it.
  - *Battle for Wesnoth* separates evaluation, which may only read, from execution, which may write; its dials ("aspects") stand apart from both.
  - *0 A.D.* (Petra) has a headquarters that decides, managers per field below it, and one place that shares out the resources between them.
- **Two names avoided for folders:** "view" is a widget in Flutter (the class `AiView` keeps its name), and a "service" is the way to an outside
  source there and an entrance of the engine in `game_core`.
- **Consequences:** + a new thing has one obvious place; + judgement can be tested without a turn; + orders and the free turn share the same
  actions. − some passing of values that a module simply looked up before; − the cleaning takes steps of its own after the move.
- **Alternatives:** A-25 to A-28.

## 12. UML and other diagrams

### 12.1 Overview (block diagram)

**Picture 1: the layers.** Who may import whom, from the top down (table in 11.1). There is no arrow from the screens to `game_ai`.

```mermaid
flowchart TB
    START[7 Start-up<br/>main.dart, server.dart]
    UI[6 Screens<br/>ui3d, screens, widgets]
    subgraph L5 [5 Services of the app]
        APPS[Saving, settings,<br/>plain autopilots]
        GATE[Thinking autopilots,<br/>computer_players.dart]
    end
    subgraph L4 [4 Side by side]
        AI[game_ai<br/>computer players]
        MIS[game_scenarios<br/>missions as data]
    end
    subgraph CORE [game_core]
        ENT[3 Entrances: services/]
        SCN[2 Start of a game: scenario/]
        RUL[1 Game rules: commands/, rules/, models/<br/>ports/ with the port ComputerPlayers]
    end
    W[0 game_world]

    START -.->|registers| AI
    START -.->|registers| MIS
    START --> UI
    UI --> APPS
    UI --> GATE
    UI ==>|your moves| ENT
    APPS --> ENT
    GATE --> ENT
    GATE --> AI
    AI ==>|only the rules| RUL
    UI -->|menu, briefing| MIS
    MIS --> SCN
    ENT --> SCN
    SCN --> RUL
    RUL --> W
```

How to read it: every arrow points down, so a part never knows who uses it. The engine can be built and tested
without screens, missions and AI; only a round with computer players needs somebody behind the port.
The thick line "your moves" is your own way: from the screen past everything else straight into the engine. The two dotted arrows are used once,
when the program starts: somebody has to tell the engine which computer players and missions there are. The only arrow from the app to `game_ai`
starts at two named places: the autopilots you can switch on, and one file that answers questions of the screens ("would this country accept a
pact?").

**Picture 2: who moves what in play.** Your way is on the left, the way of the computer players on the right. They meet at `executeCommand`.

```mermaid
flowchart TB
    YOU((You))
    UI[Screens]
    AP[Autopilots of the app]
    GC[GameController and<br/>GameStateNotifier]
    TS[TurnService]
    PORT([Port ComputerPlayers])
    AI[game_ai]
    X[executeCommand:<br/>checks the rules]
    ST[(New state)]

    YOU --> UI
    UI ==>|your command| GC
    UI -->|you switch one on| AP
    AP ==>|command in your name| GC
    AP -.->|combat and settlers only:<br/>what to do?| AI
    GC ==>|your command| X
    GC -->|you end the round| TS
    TS -->|computer players, your turn| PORT
    PORT -->|filled by| AI
    AI ==>|commands of the<br/>computer players| X
    X --> ST
    ST -->|is drawn| UI
```

How to read it: a thick arrow is a command, for example "move this unit there". Yours comes from the screen, the computer player's from `game_ai`.
Both end at the same function, which checks the same rules, so the AI has no command that you do not have. The computer players move when you end
the round, one after the other. During your own turn the AI is only asked when you want it: an autopilot for combat or settlers asks what to do and
gives the command in your name (dotted arrow), the autopilot "Full" plays your whole side, and the diplomacy window asks how a country would answer,
which moves nothing.

**Picture 3: inside `game_ai`, two that decide and one way out.**

```mermaid
flowchart TB
    Q{Is the unit bound?<br/>By an order, the quiet start<br/>or the rule for the rest}
    OE[OrderExecutor decides<br/>keeps to what it is told:<br/>hold the ford]
    RB[RuleBasedAgent decides<br/>by its own plan,<br/>as on the free map]
    EN[Engagement<br/>whom to strike,<br/>from which tile]
    S[PlayerSession<br/>the one way out]
    X[executeCommand<br/>in game_core]

    Q -->|yes| OE
    Q -->|no| RB
    OE -->|strike| EN
    RB -->|strike| EN
    OE ==>|move| S
    RB ==>|move, build, train, ...| S
    EN ==>|attack| S
    S ==> X
```

How to read it: there are two parts that *decide*, but only one way on which commands are *carried out*. Whatever is decided leaves through the
session (`PlayerSession`). It is also the place of the lock, so a unit never gets commands from both (ADR-005). In the free game no unit is bound,
so the `OrderExecutor` never has anything to do there. In a mission a unit is bound by an order ("hold the ford"), by the quiet start ("stand"), or
by what the side does with units that have no order (`otherwise`, 6.2.4).

Why two that decide? The `RuleBasedAgent` weighs everything against everything: it leaves a ford when a better target shows up. That is right on
the free map and wrong for "hold the ford until round 20". Orders as mere wishes to its plan were considered and dropped for this reason (A-04).
So the `OrderExecutor` leads the bound units, and the `RuleBasedAgent` all others. The name means that it carries out an order of the
mission, not that it is a second way into the engine. What you notice as a player, whom a unit strikes and from where, is the same code for both
(`Engagement`). Only marching under an order stays a small piece of its own (11.1).

**Picture 4: one turn through the layers inside `game_ai`.** An arrow means "uses"; every layer may use all below it.

```mermaid
flowchart TB
    L[learning<br/>trains the network] --> A
    A[agents<br/>put the turn together] --> O[orders<br/>do what the mission says]
    A --> M[modules<br/>act by the plan, one folder per topic]
    O --> C[actions<br/>one act of one unit: strike, march]
    M --> C
    C --> S[session<br/>what belongs to this turn]
    S --> P[planning<br/>threat, plan of the turn]
    P --> R[memory<br/>what is known from before]
    R --> N[analysis<br/>tactics, counters, walls]
    N --> V[perception<br/>what is on the map]
    V --> D[dials<br/>level and style]
```

How to read it: from the bottom to `planning` the AI looks and thinks, and cannot give a command, because it cannot see the session. From `actions` on it
acts. A free unit comes from the modules, one with an order from `orders`, and both strike with the same action.

### 12.2 Structure (class diagram)

**One interface for you and the computer players.**

```mermaid
classDiagram
    direction TB
    class GameController {
        <<your side>>
        +dispatch(GameCommand) ActionResult
    }
    class GameStateNotifier {
        <<your side>>
        +state
        +dispatch(GameCommand) ActionResult
    }
    class PlayerSession {
        <<computer player's side>>
        +state
        +issue(GameCommand) ActionResult
    }
    class executeCommand {
        <<function of game_core>>
        +executeCommand(GameState, GameCommand) ActionResult
    }
    class GameCommand {
        <<sealed: MoveUnit, Attack, ...>>
        +playerId
    }
    class ActionResult {
        +state
        +error
    }
    GameController --> GameStateNotifier
    GameStateNotifier --> executeCommand : same function
    PlayerSession --> executeCommand : same function
    executeCommand ..> GameCommand : takes
    executeCommand ..> ActionResult : answers
```

How to read it: two ways from above, your side and the computer player's, and one function below. They differ only in who holds the running game: the
`GameStateNotifier` for the screens, an `PlayerSession` for one computer player during its turn. Both hand over the same `GameCommand`, for example
`MoveUnit(playerId, unitId, target)`, to the same function, and get the same `ActionResult` back: a new state, or the reason why the rules refuse it.
There is no command that only the AI has, and no second set of rules. This is so in the code today and stays so.

**The computer player inside.**

```mermaid
classDiagram
    class ComputerPlayers {
        <<interface, game_core>>
        +playTurn(session, setting)
        +handBack(id)
        +reset()
    }
    class ComputerRound {
        <<game_core>>
        +steps(state)
        +turn(state, id)
    }
    class CentralPlayers {
        <<game_ai>>
        -agents
    }
    class PlayerAgent {
        <<interface>>
        +playTurn(session, directive)
    }
    class PlayerSession {
        <<game_core, handed to the port>>
        +state
        +real
        +issue(command)
    }
    class executeCommand {
        <<function of game_core, the same you use>>
    }
    class UnitLock {
        +close(unitIds)
        +refuses(state, command)
    }
    class DirectedTurn {
        +play(agent, session, directive)
    }
    class AiDirective {
        +economy
        +expansion
        +diplomacy
        +fieldArmy
        +orders
        +otherwise
        +reserved
        +defendOnly
    }
    class Behaviour {
        <<sealed, game_core>>
    }
    class OrderExecutor {
        +run(units)
    }
    class Engagement {
        +strike(unit, targets, mayStand)
    }
    class March {
        +towards(unit, place)
    }
    ComputerRound --> ComputerPlayers : one turn after the other
    ComputerRound --> PlayerSession : opens
    ComputerPlayers <|.. CentralPlayers
    CentralPlayers o-- PlayerAgent
    PlayerAgent <|.. RuleBasedAgent
    PlayerAgent <|.. NeuralAgent
    NeuralAgent --> RuleBasedAgent
    PlayerAgent ..> PlayerSession
    PlayerAgent ..> AiDirective
    PlayerSession *-- UnitLock
    PlayerSession --> executeCommand
    CombatSession ..> PlayerSession : makes
    AiDirective o-- Behaviour
    CentralPlayers --> DirectedTurn
    DirectedTurn --> OrderExecutor
    DirectedTurn --> PlayerAgent
    DirectedTurn ..> AiDirective
    RuleBasedAgent --> MilitaryModule
    OrderExecutor --> Engagement
    OrderExecutor --> March
    MilitaryModule --> Engagement
    Engagement ..> PlayerSession
    March ..> PlayerSession
```

How to read it: from `CentralPlayers`, which the engine calls through the port, down to `executeCommand`. Everything between them only decides. The
last step, from the `PlayerSession` to `executeCommand`, is the one of the picture above. (`CombatSession` is the combat autopilot: it hands its
commands to your `GameController`, because they are given in your name.)

**Mission data in the engine.** A mission fills these in; it contains no command and no AI.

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
        +near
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

**Your move.** The AI takes no part.

```mermaid
sequenceDiagram
    actor Y as You
    participant UI as Screen
    participant GC as GameController
    participant N as GameStateNotifier
    participant X as executeCommand<br/>(shared)
    Y->>UI: tap a unit, then a tile
    UI->>GC: dispatch(MoveUnit)
    GC->>N: dispatch(MoveUnit)
    N->>X: executeCommand(state, MoveUnit)
    X-->>N: ActionResult
    alt the rules allow it
        N-->>UI: draw the new state
    else they do not
        N-->>UI: show the reason
    end
```

**The same move by a computer player.** The last two steps are the same, line by line.

```mermaid
sequenceDiagram
    participant CR as ComputerRound
    participant AI as game_ai
    participant S as PlayerSession
    participant X as executeCommand<br/>(shared)
    CR->>AI: playTurn(state, player, setting)
    AI->>AI: decide what to do
    AI->>S: issue(MoveUnit)
    S->>X: executeCommand(state, MoveUnit)
    X-->>S: ActionResult
    alt the rules allow it
        S-->>AI: go on with the new state
    else they do not
        S-->>AI: the reason, state unchanged
    end
```

**You end the round.** Only now is the AI asked, and only for the computer players.

```mermaid
sequenceDiagram
    actor Y as You
    participant UI as Screen
    participant N as GameStateNotifier
    participant TS as TurnService
    participant CR as ComputerRound
    participant AI as game_ai (PlayerSession)
    participant X as executeCommand<br/>(shared)
    Y->>UI: End turn
    UI->>N: endTurnAsync, by the GameController
    N->>TS: nextTurnAsync
    TS->>CR: play(state)
    loop each computer player
        CR->>X: BeginTurn
        CR->>AI: playTurn(state, player, setting)
        loop each of its commands
            AI->>X: executeCommand(state, command)
            X-->>AI: ActionResult
        end
        AI-->>CR: state after this player
    end
    CR-->>TS: state after all of them
    TS->>TS: end of round: towers, income, triggers
    TS-->>N: new state
    N-->>UI: draw the new state
```

**One turn of a directed side**, the inside of `game_ai` in the picture above.

```mermaid
sequenceDiagram
    participant CR as ComputerRound
    participant CP as CentralPlayers
    participant DR as DirectiveReader
    participant OR as OrderRules
    participant DT as DirectedTurn
    participant OE as OrderExecutor
    participant AG as RuleBasedAgent
    participant S as PlayerSession
    participant X as executeCommand<br/>(shared)
    loop each computer player
        CR->>CP: playTurn(state, player, setting)
        CP->>DR: directive for the player
        DR->>OR: which order applies to which unit?
        OR-->>DR: unit to behaviour
        DR-->>CP: AiDirective
        CP->>DT: play(agent, session, directive)
        DT->>S: lock the reserved units
        DT->>OE: run(orders)
        OE->>S: issue(move or attack)
        S->>X: executeCommand(state, command)
        X-->>S: ActionResult
        DT->>S: lock the ordered units
        opt unless orders took every unit and there is no economy or diplomacy
            DT->>AG: playTurn(session, directive)
            AG->>AG: view, memory, plan
            AG->>S: issue(any command)
            Note over AG,S: refused for locked units
            S->>X: executeCommand(state, command)
            X-->>S: ActionResult
        end
        CP-->>CR: next state
    end
```

How to read it: the units with an order move first, by the `OrderExecutor`; then they are locked, and the `RuleBasedAgent` plays the rest. Both use the
same `issue`, and behind it the same `executeCommand` as you.

### 12.4 Life cycle (state diagram)

A directed side. Orders per group go on beside it.

```mermaid
stateDiagram-v2
    [*] --> Quiet: mission starts
    [*] --> Released: quietRounds is 0
    Quiet --> Released: attacked, or enemy near, or time is up
    Quiet: Quiet start
    Quiet: units without an order stand and hold their fire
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
    Q -->|no| ST[Stand, hold fire]
    Q -->|yes| W{otherwise}
    W -->|Free| F[central AI as on the free map]
    W -->|Hold, Stand, Assault| E
    F0 -->|yes| F
    ST --> E
```

## 13. Impact analysis

| Area | Impact | Action needed |
|---|---|---|
| Game rules (`packages/game_core`) | `agents/` leaves. New: port, `OrderRules`, briefs, `until`, two conditions, unit strength, `MapScan`, floods, points, statistics and the end of a round as rules | stages 2, 3 and 5 |
| Computer players / AI | New home, layers, directive. Same moves in the free game | determinism check; owner's word on `neural/` (Q-01) |
| Saves and migration | No new field, one new role value, new trigger ids; `SaveGameService` asks `Campaign.isOutdated` in two places | test: old saves load, `assault` and `guard` stay readable |
| Replays, commands, determinism | No new command, `rulesVersion` stays. Replays record commands, so they do not depend on the AI | extend the check first (stage 1) |
| Backend / multiplayer | Backend installs the AI. Multiplayer concept: `TurnOrchestrator.playPlayer` becomes `playTurn` of the port, and the order of the computer players stays a rule of the engine | one line and the first test of the backend; note in that concept when it is built |
| Language model opponent (concept) | It builds on `allRuleLogic`, `externalKnobs` and on the agent being discarded when the level changes. The first becomes a question to `CentralPlayers`, the other two stay. Its service in the app writes `externalKnobs`, so it will be a sixth file there that knows `game_ai`; the list of 11.1 grows by it then | note in that concept with stage 2 |
| UI and rendering | 11 files change where they ask; new file `services/computer_players.dart`. On screen nothing changes | no UX approval needed for imports; Q-05 goes to the UX expert |
| Balance | Free game: only the correction of Very easy and Easy (stage 0). Campaign: 61 of 100 missions need rework by the trial, 46 with *all* `guard` sides on their posts, 59 with a leash of 3 for them | chapter by chapter with play tests; D-28, Q-08 |
| Mission tests | `packages/game_scenarios/test` holds 1,410 tests (3,844 lines, 2,855 lines of helpers). They describe the missions against the script AI: no way past the army, no win without a plan, stars, saves. On the trial 146 fail, in at least 68 missions; 99 tests with all `guard` sides on their posts | part of the rework of each mission (stages 6 and 7) |
| Autopilots of the app | Harvest, march and worker autopilots use `MapScan` and the flood question directly | engine rules (D-24), stage 2 |
| Later tuning of the AI | Finished missions depend on it from then on | K-13 |
| Performance | Free game none; missions about a third more with an idle player, 7 % more with the model solution (development machine) | N-03: the campaign's own limit, measured in the web build |
| Documentation and tests | 51 documents name `agents/` paths; about 112 engine test files are affected | fix living documents (`docs/ai`, `ai_levels.md`); old concepts keep their paths and get one note |

## 14. Risks and mitigations

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| K-01 | The free game changes unnoticed while the code is untangled | medium | high | stage 1 before everything; the comparison of moves after every step, each difference explained (D-35); converted missions use a label of their own; network golden test |
| K-02 | Converted missions become unfair or lose their story | high | high | model solution must win with the same stars; one commit per chapter, with a report of what changed; orders where the story needs them (D-28) |
| K-03 | The move collides with parallel work on the AI | medium | medium | stage 3 is one mechanical pull request (`git mv` and imports) on a day without open AI work; announce it to running sessions |
| K-04 | The central AI commands ordered units anyway (seen in the trial) | medium | medium | hard lock (ADR-005); test expects no refused command |
| K-05 | A forgotten special case of the script AI (carts, ships, breach per unit) | medium | medium | list in 21.3 becomes a test table before the script AI is touched |
| K-06 | Double effort while both AIs exist | certain | low | they share `OrderRules` at once; no new features for the script AI from stage 5 on; it calls `March` |
| K-07 | The conversion stops half-way | medium | high | After stage 3 is a good place to stop: the package stands on its own. The worst one is **after the pilot**: script AI, executor and central AI side by side, and three missions that play differently. So the pilot ends with a check (16): go on, or take the pilots and the executor back (one revert per mission) |
| K-08 | Idle or lost players are attacked too early | low | medium | quiet start; the idle player is one of the three test players |
| K-09 | `Engagement` changes the order of equal targets | medium | high (determinism) | free units run today's lines, one extra branch for ordered ones (11.1); the check compares move for move, and what remains is weighed by D-35 |
| K-10 | A hand-written trigger is removed that another condition still names (`Fired('...')`) | medium | medium | triggers go only together with the conversion of their mission; a test over all missions refuses `Fired` with an unknown id |
| K-11 | The plan of the free units counts ordered ones and attacks too boldly | medium | low | Q-07; pilot missions with both kinds of units |
| K-12 | A player loses a running game of a converted mission | certain for games in progress | low | known behaviour (D-18); say it in the release notes; it happens once, because the campaign goes into `main` as one piece (16) |
| K-13 | A later change of the AI moves finished missions; tuning the free game becomes slower | high | medium | Measured: small steps of eight constants moved at most 1 win and 3 star results of 100 missions each. **A real change of tactics moves far more**: the central target choice instead of the old one turned 14 missions round (10 lost, 4 won) and changed the result of 26. Three commits of the last week changed nothing, but none of them was meant to change how land armies fight; the one that did much (air force) could not be tried. The mission tests run on every pull request already, so it is seen at once. Rule (proposal): who changes the AI repairs up to 3 missions in the same pull request, with orders, never by bending the AI towards a mission; more than 3, which a real change of tactics will cause, needs a decision of its own: rework the missions with it, or leave it out (the owner's; during the rebuild the coordinator's, D-39) |
| K-14 | During the conversion, passive and reacting enemies alternate from chapter to chapter in the web version | certain | low | accepted by the owner (D-43); it ends with the last chapter |
| K-15 | The owner plays the missions only at the end (D-26), so a wrong general choice (quiet start, guards, fire held) would show late and in all chapters | medium | medium | these choices are defaults in one place, the mission kit, not written into each mission: changing one is one line and a run of the test players. Each chapter comes with a short report: what became harder, what was adapted. The pilots can be played any time after stage 6. Every chapter is a commit of its own on `main`, so it can be taken back alone, before the script AI is deleted, or together with that deletion (D-42, D-43) |
| K-17 | The missions become easier or emptier without anybody noticing: every exit criterion can also be met by a weaker mission, a new model solution or a changed test | medium | high | the table per chapter and its limits (16) |
| K-16 | The whole package and all orders are built before the first pilot shows anything (four of the eight pull requests), and the missions might then not play well | low | medium | the package is worth having on its own; the trial over 100 missions has shown that most can be won with the central AI |

## 15. Open questions

**Decided by the owner so far:** package first, then missions, played as a whole at the end (D-26); separate ways for the human player and the AI
(D-27); harder missions are accepted and adapted with orders or pieces (D-05, D-28); sides without a city stay as they are in the free game
(D-20); the two lowest levels are corrected (D-30).

**What came with the Go.** These recommendations were built; all of them can still be changed in one place:

| What | Recommendation | Where |
|---|---|---|
| Units that only stand guard today | play freely after the quiet start; put on their post where the story needs it | Q-08 |
| Length of the quiet start and the distance that ends it | 8 rounds, 5 tiles | 6.3 |
| Enemies hold their fire during the quiet start | yes | D-23 |
| Who changes the AI later repairs the missions it moves; more than 3 are the owner's decision (during the rebuild the coordinator's) | yes | K-13, D-39 |
| The level of the enemies can be changed in a running mission | yes, exactly as today | D-37 (decided) |
| Computer sides that fight **with** the player (32 missions) | the same rule as for enemies, an order where the story needs them | D-40 |
| Converted missions reach the players all at once, or chapter by chapter | as they are finished, chapter by chapter | D-43 (decided) |
| May the files under `agents/neural/` be moved, and one line pass the directive on? | yes, the network itself stays as it is | Q-01 |

All questions:

| ID | Question | Options | Recommendation | Needed by | Status |
|---|---|---|---|---|---|
| Q-01 | May `agents/neural/` and the imports of `tool/train_es.dart` be touched for the move (paths, imports, one parameter passed on)? | yes, mechanically / leave the network in place | yes: weights, inputs and training logic stay byte for byte, the golden test proves the same decisions. The network moves to `brains/`, its training environment to `training/`, `train_es.dart` stays where it is and changes two imports | stage 5 (parameter), stage 3 (move) | Answered: yes; the files moved into `agents/network/` of the package, the network itself is unchanged |
| Q-02 | Which comes first: the package or the missions? | (a) missions, package after the pilot / (b) package first / (c) no package (A-01) | (b). For and against: end of section 16 | – | Answered by the owner: (b), D-26 |
| Q-03 | "Near" when armies start close together | smaller `near` written in the mission / only when attacked | the first, one tile less than the start distance; tried out (6.3) | stage 6 | Answered: `near` is written in the mission where armies start closer than 5 tiles |
| Q-04 | Should a side that loses its last ordered goal (post taken) stay under its order? | yes / free it | yes: the mission says it with `until` if it wants more | stage 5 | Answered: built as recommended, the unit stays under its order unless an `until` ends it |
| Q-05 | What does the diplomacy window show for a side of a mission? | as today / "does not negotiate" | "does not negotiate": no forecast, no offer by any way, nothing about its opinion; war, leaving an alliance and the history stay (UX expert) | stage 6 | Answered |
| Q-06 | Do blunt test players need to win as often as today (27 of 100)? | yes / fewer is fine | fewer is fine (17 in the trial): the model solution is the yardstick | stage 7 | Answered: fewer is fine, the model solution is the yardstick of the tests |
| Q-07 | Should the plan of the free units leave ordered units out when it weighs strength? | yes, for directed sides / as the autopilot does today | yes, by a list handed to the view that is empty in the free game; the autopilot stays as it is (C-01) | stage 5 | Answered: not built; the plan of the free units weighs strength as in the free game, and the lock refuses commands to ordered units |
| Q-08 | What do the sides do that only stand guard today, when their mission is converted? | (a) free after the quiet start / (b) free, but at most 3 tiles from their post / (c) on their post: they strike what they reach, but **do not step towards** an enemy one tile out of reach, as today | (a) as the rule, (c) where the story needs a garrison that stays or the mission becomes too hard. It follows what the owner said: enemies react as on the free map (D-02), harder missions are accepted, and more holding is the means to adapt them (D-28). Missions that need rework if *all* guards did the same: (a) 61, (b) 59, (c) 46. Whom a unit strikes, and how, is the same code in all of them | with the Go | Answered: built as recommended, (a) as the rule and (c) as `Stand()` for garrisons; for garrisons changed by D-60 |
| Q-09 | Should the change for sides without a city (6.5, point 1) also hold in the free game? | missions only / everywhere | Missions only. An *enemy* without a city is attacked in the free game already: in 24 games 9 sides lost their last city while they still had an army; 8 were gone within 3 rounds, one when its 15 rounds were over. The change is about how a side *itself* plays without a city; in those games it made no difference | – | Answered by the owner: missions only, D-20 |
| Q-10 | Very easy and Easy overlook an enemy beside them, far from their own buildings. What to do? | (a) missions from Medium up (D-21) / (b) correct it in the AI for every game: these levels also strike an enemy within 2 tiles | (b), as a small pull request of its own that needs no other stage (stage 0). The code describes this level as "hits the nearest enemy in reach", so it is a fault. Turns without an attack: in missions 58 and 56 % → 6 %, in the free game 7 and 8 % → 6 and 4 %. Easy did not get stronger against its old self (49.9 % of the cities, ± 1.6, 80 games). To be measured properly before it is merged. D-21 then only excludes the Adaptive AI | – | Answered by the owner: (b), D-30 |
| Q-11 | How does "More → AI difficulty" look in a mission? | – | – | – | Decided: as today (D-37) |

## 16. Implementation plan

One line of work (D-26). The owner plays the finished whole at the end, after the last merge (D-39).

| Stage | Scope | Exit criteria | Must not change | Depends on |
|---|---|---|---|---|
| 0 Low levels (**done**, PR 895) | Very easy and Easy strike an enemy within 2 tiles (6.5). A pull request of its own, outside this plan; label `game-change`, `docs/ai_levels.md` | expectation test for every level; measured by `docs/ai/measuring.md`: neither level clearly stronger or weaker; tests of the missions green, `m07` looked at | Medium and above; missions of the script AI | – |
| 1 Measure | Determinism check plays Hard, Very hard, missions and the combat autopilot too; label `mission-change`; check of the speed (N-04). Test players of the trial as a tool. | All new sets run in CI, twice with the same result; a slowdown built in on purpose turns the check of the speed red | any game | – |
| 2 Untangle | The port; engine data out of `agents/`; `MapScan`, floods, points, statistics and the end of a round down to the rules (D-24, D-29); one owner for settings; the six cuts inside the AI; layers in `tool/arch` (for the AI a table of file names for the time being); list of static state | the test in `tool/arch` finds no upward import and no cycle inside the AI; `models`, `rules` and `commands` import nothing from above; `default_players.dart` is the only engine file that imports `agents/` (the two public exports stay until stage 3); nothing under `neural/` has changed | any game | 1 |
| 3 Package | `packages/game_ai` with everything of `agents/`, the script AI included; `ai_support.dart`; `services/computer_players.dart` in the app, screens ask it; tests and tools follow; `TurnOrchestrator` becomes `CentralPlayers`; install lines, CI, `docs/ai`, all rules of 11.1 in `tool/arch` | all jobs green; `agents/` and `default_players.dart` are gone; no screen imports `game_ai`; network golden test unchanged | any game; content of `neural/` | 2, Q-01 |
| 3d Architecture inside | The six steps of the cleaning in 11.1 | after each step the same moves; speed after steps 1 and 2 and at the end; no test for the combat autopilot left in the agent; one import left between topics of `modules/`; the README describes what is there | any game | 3 |
| 4 Shared target choice | `Engagement` out of `MilitaryModule` | same moves, or few and explained (D-35); speed (N-04) | strength of any level | 3 |
| 5 Orders | `OrderRules`, `until`, briefs, two conditions, `AiDirective`, `UnitLock`, the session as the only door (D-31), `DirectedTurn`, `OrderExecutor`, `March`, `fieldArmy`, `SeatRole.directed` (Medium by default, no head start, no economy), `Campaign.isOutdated`; `Land` goes. No mission uses them. The combat autopilot switches to the directive. | expectation tests, parity test, order table test, lock test | strength of any level | 4, 0 |
| 6 Pilot | Three missions: The Persian Gates (`alexander_05`, fog, fortress with a city), Prague (`frederick_06`, sallies), Vimy Ridge (`foch_05`, fog, trenches) | model solutions win with the same stars; idle player never wins; all of `packages/game_scenarios/test` green, every changed test named in the pull request; texts read against the play (6.4); the table with its limits (below); N-03. Two of the three have fog: look at scouts and lookouts of a side that sees everything (`fogOfWar` stays on in the state). If a pilot cannot be saved, the ladder below decides | free game, other missions | 5 |
| 7 Chapters | Two pull requests with five chapters each, at the same time; one commit per chapter, each with a short report of what became harder and what was adapted | as stage 6 for each mission; the 12 missions with an early attack (6.3) are looked at one by one; finales by N-03 | free game, finished chapters | 6 |
| 8 Clean up | Delete `ScriptedAgent`, `SeatRole.assault/guard` as playable roles, what only they used. (`sally` stays, 6.2.5) | no reference left; old saves get the message; the **overall acceptance** of everything (17) before it goes into `main` | any game | 7 |

"Any game" under "must not change" is the aim; single moves that change are weighed by D-35.

Stage 3 follows stage 2 at once: until then every AI pull request has to edit the table of file names.

**Everything goes into `main` as soon as it is finished (D-43)**, each time by a branch and a pull request of its own; nobody pushes to `main`. Every
push to `main` publishes the web version (`deploy-pages.yml`), so players see the chapters as they are
converted, and a running game of a converted mission ends with the message of D-18. That is accepted. `ci-ok` stays the gate: what is merged builds and
passes its tests, even where the game is half-way. And CI on `main` then sees at once when a change of the AI moves a converted mission (K-13).

**What the pilots need.** In the trial, without any adaptation and with enemies that still shoot during the quiet start (D-23 came later), the
model solution ends like this:

| Pilot | Today | Guards free | Guards with a leash of 3 | Guards on their posts |
|---|---|---|---|---|
| The Persian Gates (`alexander_05`) | 3 stars | lost | 2 stars | 3 stars |
| Prague (`frederick_06`) | 3 stars | 1 star | 1 star | 1 star |
| Vimy Ridge (`foch_05`) | 3 stars | lost | 2 stars | 3 stars |

**Why the package comes first (Q-02).** Technically both orders work: the missions need nothing of the package but the shared target choice, and the
package needs nothing of the missions.

| | Missions first | Package first (chosen) |
|---|---|---|
| The player notices something after | the shared target choice and the orders | the package as well |
| Work done twice | the turn of the computer players, the session, the autopilot's runner and the start of a scenario are changed for the orders and rebuilt again for the port | none: orders are built in their final place |
| Proof that nothing broke | harder: the AI has just changed | easy: a move of code should not change a game, CI compares |
| Parallel work on the AI | the move comes later, among other work | good moment: 5 changes in the last 3 days, 85 on the busiest |
| If the work stops half-way | worst place: three ways to fight side by side (K-07) | clean place: the package stands on its own |
| If the missions do not play well | little is lost | package and orders came first (K-16) |

The reviewers had asked for missions first because of the first and the last row.

**Approval gate.** One: the explicit "Go" of the owner for stages 1 to 8, given on 2026-12-29. Since then nobody waits for the owner (D-39).
Stage 0 is done (PR 895).

**Decisions on the way (D-39).** Every decision that this document does not make goes into section 9 as a new row, with its reason, marked "coordinator".
The hard ones are first put to an independent strong reviewer. At the end the owner gets one short list of them. What can be foreseen is settled here:

| If ... | then |
|---|---|
| a mission becomes too hard | more units on their posts, then more pieces for the player, then a new model solution, if the reviewer agrees that the old plan makes no sense any more |
| two of the three pilots cannot be saved like that | the rule for guards turns round: on their posts everywhere, free only where a mission says so (Q-08, (c)) |
| a single mission still cannot be saved | it keeps its old definition and the script AI stays for it; it stands first on the owner's list. More than five of them mean that the rule for guards was wrong: turn it round |
| the comparison of moves differs and nobody finds the reason | after two attempts the smaller solution; for stage 4 a parameter `mayStand` in `MilitaryModule._engage` instead of a class of its own |
| the speed check is red | repaired in that step, never carried on |
| a step has no green commit for a day | a stronger session takes over; after two days the smaller solution |
| the UX expert does not answer within a day | the screen or the text stays as it is, the mission is adapted so that the text stays true, and the point goes on the owner's list |
| no test player can earn a bonus star for few losses any more | up to 6 more units or a new model solution, then the number in the star rises to the best measured value plus 1 (D-57) |
| the historian does not answer within a day | the research in the repository decides; what it leaves open stays as the mission has it today, and the point goes on the owner's list |
| another change on `main` breaks more than three converted missions | it waits until the last chapter is converted |
| the acceptance finds a level clearly weaker or slower than allowed | the steps with a changed move are measured one by one and repaired; the package is not taken back |
| something is not worth its price | the smaller solution, noted as a decision |

Questions of section 15 that have a recommendation count as decided with the Go.

Not part of the task, whatever happens: a release to the stores (version tags), new costs or services, and changes to the network's weights.

**Eight pull requests (D-38).** Stages say what is built, pull requests how it is delivered.

| Pull request | Stages | Session A | Session B | Status |
| --- | --- | --- | --- | --- |
| 1 Preparation | 1 | comparison of moves: Hard, Very hard, missions, both autopilots | check of the speed, the tool for the table per chapter | **done** ([898](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/898)) |
| 2 Untangling (**delicate**) | 2, 3a | 2a rules, then 2c port, 2e session | 2b levels and styles, then 2d inside of the AI; 3a screens last | **done** ([899](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/899)) |
| 3 The move | 3b, 3c | all | – | **done** ([902](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/902)) |
| 3B Architecture inside | 3d | the six steps of the cleaning (11.1, D-52) | 5a order rules, on the branch of 4 | **done** ([903](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/903)) |
| 4 Orders (**delicate**) | 4, 5 | 4 target choice (after 3B), then 5b lock, then `fieldArmy` and `directed(...)`, then the executor | 5a order rules, then `March`, then 5c directive and autopilot | **done** ([901](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/901)) |
| 5 Pilots | 6 | The Persian Gates, then Prague | the 32 missions with allies, tests over all missions; Vimy Ridge, once The Persian Gates stands | **done** ([905](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/905)) |
| 6 Chapters, first half | 7 | foundations, hannibal, genghis, frederick, napoleon | – | **done** ([906](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/906)) |
| 7 Chapters, second half | 7 | – | alexander, caesar, foch, ike, varga | **done** ([908](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/908)) |
| 8 The end | 8 | overall acceptance (17), then the script AI is deleted | – | **done** ([910](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/910)) |

- **Order inside 2 and 4.** The steps build on one another, so side by side only goes in waves. In 2: 2a with 2b, then 2c with 2d, then 3a and the
  removal of the old names (`aiProfileOf` stays until then, seven files of the diplomacy window call it). In 4: 4 with 5a, then 5b with `March`,
  then 5c with `fieldArmy` and `directed(...)`, then the executor. In each wave one session owns the files both would touch: the lists of
  `import_closure_test.dart`, `tool/arch/lib/rules.dart` and the public libraries.
- **Step 4 comes first in its pull request** and is compared and timed alone: it is the one step that is likely to change a move.
- **The two halves of the campaign** share `mission_kit.dart`, `army_kit.dart`, the test support and `translations.json`. The kits and the test support
  are frozen after the pilots; a change goes through the coordinator and both halves run again. frederick and napoleon are in one hand because both use
  `powder_kit.dart`.
- **Not joined any further.** The move stays alone: it touches about 400 files and only moves them, so a tool can check it as long as nothing else is in
  it. The pilots stay before the chapters: they show whether the idea works before 100 missions are converted.
- **Large pull requests, small steps.** Each step is a commit of its own; tests, the comparison of moves and, where the list in 11.4 says so, the
  check of the speed run after each, not only at the end. The label `game-change` waives the comparison for the whole pull request, so the text
  names the step and the reason for every difference.
- **Who does what.** One coordinator writes the tasks, accepts every pull request, merges, and does the overall acceptance. Two builder sessions
  work at a time; new ones start with each pull request, because this document is the memory they share. Each may use up to three small helpers for
  searching, evaluating and reading, not for the AI's code or the orders of a mission, and only one of them runs heavy tests at a time.
- **Review.** Every pull request gets an independent reviewer who has not written it; 2 and 4 are reviewed step by step, with a second pass over 2c, 4, 5b
  and 5d. A step that comes back twice goes to a stronger session.
- **Side by side.** Before each pull request the coordinator checks in the code that the two areas do not overlap. The two sessions push to one
  shared branch; whoever comes second takes over the first.
- **Screens and texts of missions.** They go to the UX expert first; of the screens so far only Q-05.
- **History of missions (D-44).** The historian who researched the campaign (`../campaign_lives/research/`) is asked before a converted mission changes
  what happened: who attacks, holds or flees, when and where help comes, which troops stand there, and every text about it. Pure numbers and posts that
  leave the course of the battle alone need no question.
  The historian's table ([`history_of_missions.md`](analysis/history_of_missions.md)) is the start of every conversion: who holds, attacks or comes later
  in all 100 missions, what must stay true and which texts depend on it. Its rules: a side that held in history gets `Hold` for the whole mission, not
  only for the quiet start; announced arrivals get `Assault` when they appear; an ally who opened the battle has an order from round 1; arrivals before
  round 9 fall into the quiet start and need an order, or they stand where they appear.
- **After the pilots** pull request 5 ends with a short cookbook in this document: the three missions before and after, and the patterns that worked
  (garrison, field army, ally, early attack). The reviewer signs it and the start of the chapters: it is the last cheap moment to turn a default round.
- **A table for each chapter**, made by a tool from the three test players, before and after: stars, rounds and losses of the model solution, result of the
  blunt player, first round in which the idle player is hurt, turns with an enemy within 2 tiles and no attack, units that never did anything,
  errors of the agent, refused commands, tests changed or deleted, pieces and orders added. The reviewer reads the table, not only the diff. Limits: no
  test is deleted without a named replacement; the wins of the blunt player stay within two of today per chapter, or the report says why.
- **The state is written down with every merge (owner).** Each pull request, before it is merged, sets its status in the table above, notes in
  `progress.md` what is done and what comes next, and corrects this document where the code came out differently.
- **Nobody is watching, so the work watches itself.** A log beside this document (`progress.md`: pull request, step, last green commit, who holds it,
  open decision) is updated with every step, so that a new coordinator can take over from the two files. A scheduled task wakes the coordinator
  several times a day; it reads the log and the checks and acts by the table above.
- **No other work on the AI** runs from the start of 2 to the merge of 3B (5a may start after 3: it changes the engine and the script AI only), and
  none on the missions of a chapter while it is being converted.
- **Steps stay in the repository (D-43).** The pull requests with several steps are merged with a merge commit, not squashed, so each step is a commit on
  `main` that can be read, compared and taken back alone.
- **After the last merge** work goes on as usual (D-42).

**The steps** (each small and, until the first behaviour change, behaviour-preserving):

1. Stage 1: the turn of the combat autopilot as one function, the new determinism sets, the new label, the check of the speed, the
   state to compare with (D-46), the tool for the table per chapter.
2. Stage 2a: unit strength, `MapScan`, floods, points, statistics and the end of a round down to the rules, with the first rule in `tool/arch`. 2b:
   level, style, handicap and `AiSetting` to the engine; the old files re-export the names, so that nothing under `neural/` has to be touched. 2c:
   port, `ComputerRound`, `default_players.dart`, settings only in the state, override for hand-made dials, `computerPlayers`; a test that
   `playSide` gives the same commands as before. 2e: the engine opens the session (D-51). 2d: the six cuts, layer table (carried over from
   `layers.py`) and static state in `tool/arch`. 2a
   and 2d shorten the lists of `import_closure_test.dart`. The riskiest step is 2c: it touches the most callers; it only adds the new names beside
   the old ones, which go after 3a.
3. Stage 3a: `AiInsight` and `services/computer_players.dart`, screens ask it (still inside the engine, so the move stays mechanical). 3b: the move,
   only `git mv`, imports, the one renamed class, `pubspec`, `ai_support.dart`, install lines, CI and the rules in `tool/arch`. Tests and tools stay
   where they are and change only their import, about 400 files are touched all the same; nothing else, so that a reviewer can check it by tool. 3c:
   the tests that are about the AI move to `packages/game_ai/test` (those whose worlds engine tests share follow after 3B, with a test library of the engine,
   `game_core/lib/testing/`: one library per world, because their names repeat, and `tool/arch` keeps it for `test/` and `tool/`). 3d, in a pull request of its own: the six steps of the cleaning (D-52).
4. Stage 4: `Engagement`, with the check of the speed (N-04).
5. Stage 5a: `Land` goes, `Stand`, `Free` and the leash come, `OrderRules` (the script AI uses it at once), `until`, briefs, conditions, tests over
   all missions. 5b: `UnitLock` and the session as the only door, several upgrades included (with the check of the speed, N-04). 5c: directive,
   `DirectedTurn`, autopilot. 5d, in three commits: `March`; `fieldArmy` and `directed(...)`; the executor with expectation and parity tests,
   `Campaign.isOutdated`.
6. Stage 6: one commit per pilot mission, label `mission-change`.
7. Stage 7: one commit per chapter, label `mission-change`. Stage 8: one step.

A pull request is merged only when the reviewer has no open point and `ci-ok` is green.

Feature flags and compatibility: none needed. `SeatRole.directed` is the switch, per side and per mission: both AIs can live side by side
in one release.

Rollback: all stages but 6 and 7 are reverted as pull requests without effect on saves. A converted mission is reverted by restoring its
old definition; its id and stars never changed, and a game started in between shows the message of D-18.
The old campaign can still be brought back later, with several reverts (D-42).

## 17. Test and validation plan

**Overall acceptance (D-35).** Once, at the very end: when the AI is rebuilt **and** all missions are converted (first step of stage 8). Until then
the comparison in CI, the one measurement of a step with a changed move and the tests watch over the free game. What does not fit is repaired, not
taken back. It runs before the script AI is deleted, so that a mission can still go back; after the deletion all tests and the test players run once
more. It proves that the game is right, not that it is fun or fair: no test player stands for a person, that is what the owner's playing is for. "It
roughly fits" means:

| What | How | Fits when | Result (2026-12-29) |
|---|---|---|---|
| Strength | the state before the rebuild (`8e4f6945`, D-46) and the new state each play the same 40 maps, level against level, on the same day (`dart compile exe tool/acceptance_sim.dart`, then `--games 1 --seed 8200..8239 --turns 1000 --modes on --radius 22 --levels` with each pair of neighbouring levels on two seats each, seats swapped) | the order of the levels is the same, and no gap has moved by more than the error of the measurement. If it has, the steps with a changed move are looked at first, then other changes of the AI merged in between | 40 maps (seeds 8200 to 8239, seats mirrored, 640 games, none failed), `8e4f6945` against `07ae7d48`. Share of the cities held by the higher level at the end, before → now, paired: Easy against Very easy 77.7 → 77.6 % (-0.1 ± 2.1), Medium against Easy 75.9 → 76.3 % (+0.4 ± 1.7), Hard against Medium 71.9 → 73.3 % (+1.4 ± 1.6), Very hard against Hard 59.0 → 62.3 % (+3.2 ± 1.5). The order of the levels is the same. The last gap has grown by a little more than twice the error; the only wanted change of moves in the free game is D-56, and measured by itself it made Very hard no stronger (50.9 ± 2.0 %). One of four comparisons this far out is not unusual by chance, and the gap grew where it was smallest. Accepted (coordinator) |
| Manner of play | the same games: cities, technologies and wars at rounds 50, 100 and 200; one game each with Rusher, Turtle and Raider, Europe and the autopilot "Full" | no figure stands out; each noticeable one is explained | 32 maps (seeds 8300 to 8331, 200 rounds, fog, four styles on Very hard), `8e4f6945` against `07ae7d48`: round 50 the same; round 200, paired, cities rusher +0.5 ± 0.6, turtle +0.5 ± 0.7, raider -0.4 ± 0.8, no style +0.1 ± 0.9; army and income within the error too; first war in rounds 46 to 53, the same. Cities that changed hands 138 → 168 (D-56). Europe (seed 1, Medium, fog, 36 computers): identical up to round 76, no error of an agent, the same time per round. Autopilot "Full" in the free game, 24 games, `8e4f6945` against `3cf8bf33`: won 17 → 15, lost 1 → 1, open 6 → 8, within the noise |
| Speed | N-04 against `8e4f6945` | at most 15 % slower | -1.1 % and -1.9 % |
| Missions | all 100: model solutions, blunt and idle players, the tables of all chapters; one save and load in the middle with the same directives after it; no error of an agent; finales by N-03 in the release web build; the message for an outdated save seen once in the real app | as stage 7 demands; the idle player never wins | all 100: every model solution has at least the stars it had (`caesar_02`, `_05`, `_08`, `frederick_05`, `_08` one more), the idle player never wins, no error of an agent; longest computer turn of the finales 267 ms with the CPU slowed four times (limit 3000 ms, without drawing); the message for an outdated save seen in the real app (Austerlitz, saved with `8e4f6945`). Last run, script AI deleted (`b08ff317`): the same for all 100; only `varga_09` and `varga_10` change against the state before the deletion (D-59), with the same stars, rounds and losses |
| Texts | briefing, hints and notices of every mission read against its play, in both languages | none says something that does not happen | 100 missions, both languages: 16 places corrected |
| Look and feel | the coordinator lets converted missions of every chapter play in the real app and looks at the course round by round | enemies strike what stands beside them, nobody stands around without a reason, no error in the log | 300 games searched for units that stand around; three missions put right (`foch_09`, `napoleon_05`, `napoleon_10`, D-59); one mission of every chapter played in the web app with the player idle: no error in the log, attacks, losses and reinforcements are reported right; then one mission of all ten chapters and a free game with "Full" (72 rounds): no message in the log. Units that could strike and do not: 122 → 118 |
| README of the package | every folder, class, command and rule it names is looked up in the code; its example runs as a test | nothing in it is out of date (D-49) | read against the code, two sentences corrected (8c); all 120 names, folders and links looked up, one name corrected |

- Unit tests:
  - `OrderRules`: first match, groups, `when`, `until` before and after the latch (no AI needed).
  - Over all missions: ids of orders are unique; no implied trigger holds in the first state; every `Fired` names an existing trigger;
    a directed side has a level of its own and, with an economy, a stock of its own; no ship of it is told to go where there is no water, and no
    missile of it is under an order. A directed mission saved in any round of its model solution and loaded tells every side the same.
  - Level changed in a running mission (D-37): it holds from the next turn on, and after loading. A directed side without a city plays a turn on the
    Adaptive AI without an error of the agent (errors are caught per player, so nobody would notice).
  - `SideStruck`, `EnemyNear`: own and foreign allies, stealth unit, damaged wall, own march into the enemy.
  - `OrderExecutor`: a table test, one small map per row of 6.2.2 and per special case of 21.3.
  - `UnitLock`: every command type with a locked unit, a locked passenger, a locked aircraft on a carrier; through `PlayerSession`,
    `CombatSession`, the settler session and `moveAlike`. Every command with an actor is refused for a locked unit. A stack of three equal units that
    the combat autopilot moves in a game without fog arrives in the state of the `GameStateNotifier`.
  - `Campaign.isOutdated`: old roles under a new definition and the other way round; an automatic save of a converted mission is not cleaned up.
  - `Engagement`: siege unit under an order next to a breached tower and an own melee unit; best target not to be hit
    from a permitted tile, second best is; the same case without `mayStand` strikes nothing.
  - A side whose units all stand and whose economy is on builds and trains.
  - `DirectedTurn` with all units reserved (autopilot): the brain still runs and its memory goes on; the same commands as today.
  - **Expectations** (the owner's sentence, D-02): "enemy beside me", "enemy one step out of reach", "enemy walks past", each for all five
    rule levels, with a city, with a tower only and with no building at all: the unit attacks. On the two lowest levels the case without a
    building fails today (6.5) and is corrected with stage 0. A test over all missions refuses the Adaptive AI for directed sides.
  - A directed side with an economy trains no settler and founds no city.
  - **Parity** (R-02): about 20 situations (enemy beside me, enemy one tile out of reach, wounded, tower ahead, outnumbered, ship, aircraft).
    Each is set up as a free game and as a directed side without orders (`quietRounds: 0`), with the same level, style and memory; the lists
    of commands must be equal. What differs on purpose is switched to the same value in both: no fog, no economy, no diplomacy, no
    technologies, the same `fieldArmy`. One more pair has technologies but no library and writes down the difference the engine makes (R-02). Both
    arms run the same code, so this test does not prove that the behaviour is right (the expectations do). It stops a later special case for missions.
  - Engine data: every offered level has dials; `allowsPlaystyle` and handicap agree with the profile.
- Determinism and replay checks: three sets of today plus Hard with Very hard, missions and the combat autopilot; the same game twice; loading in
  the middle of a mission gives the same directives; network golden tests (`features_golden_test.dart`, `tool/neural_golden.dart`); no unseeded
  randomness (it would show in "the same game twice").
- Architecture (`tool/arch`, each rule of 11.1 with a test that breaks it on purpose): the layers of the engine, the AI's one library, the files of the
  app that may know the AI, the layers inside the AI. A test in the app draws the diplomacy window with made-up answers, without `game_ai`.
- Balance and AI tournaments: stage 0 (done) and the overall acceptance above. Missions: the three test players of the trial (model solution, blunt,
  idle) before and after each conversion, and the whole suite of `packages/game_scenarios/test`.
- UI checks (screenshots, devices): none, no screen changes. The app tests run in CI.
- Acceptance criteria (how we know the concept works in play):
  - The owner plays the finished campaign after the last merge and finds the enemies react as on the free map.
  - No enemy opens the battle in the first 8 rounds while the player keeps away, unless an order says so.
  - After stage 8 there is one place that chooses targets and tiles, and one place each for free marching and marching under an order.

## 18. Review log

Raw reports: [`reviews/`](reviews/). Stage numbers in the rows of reviewers 1 and 2 are those of their drafts; the
final review changed the order, and D-26 changed it again.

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
| 2026-12-28 | AI reviewer 1 | wording, glossary | About ten small points | Accepted. The stale sentence on app tests in `docs/ai/README.md` is corrected with the package |
| 2026-12-28 | AI reviewer 2, architect ([report, round 1](reviews/2026-12-28-architect-2-round-1.md)) | trial | The old roles had no mapping, and 79 storming sides ran the old script in the row "as proposed" | Accepted: table 6.2.5, trial repeated with it. Rework rises from 49 to 61 missions (21.1) |
| 2026-12-28 | AI reviewer 2 | quiet start | The condition was not written out and partly impossible (distance at the start, allies, walls) | Accepted: `SideStruck`, `EnemyNear`, `near`, test over all missions (6.2.3) |
| 2026-12-28 | AI reviewer 2 | `Engagement` | "Moved, not rewritten" does not fit limited tiles | Accepted: signature, two paths, speed check (11.1) |
| 2026-12-28 | AI reviewer 2 | turn | Leaving out step 4 would stop the economy | Accepted (6.1) |
| 2026-12-28 | AI reviewer 2 | dials | No way for hand-made dials; the setting has two sources | Accepted: override in `CentralPlayers`; the setting chooses the agent, the agent does not read it (6.1, 11.3) |
| 2026-12-28 | AI reviewer 2 | session type | Which field replaces which of the 24 questions? | Accepted: table in 6.1 |
| 2026-12-28 | AI reviewer 2 | seats | Default Medium and "no head start" were not implemented by anything; two engine rules for mission sides | Accepted (6.2.4, R-02, 17) |
| 2026-12-28 | AI reviewer 2 | lock | Three ways past it | Accepted: one door, table of commands (11.3) |
| 2026-12-28 | AI reviewer 2 | determinism | `game-change` on every converted mission would leave the free game unguarded | Accepted: label `mission-change` (11.4) |
| 2026-12-28 | AI reviewer 2 | plan | Port costs more than stated; the package before the pilot puts the risk last | Accepted: `default_players.dart`, D-19, stages renumbered |
| 2026-12-28 | AI reviewer 2 | `March` | Two things in one; would change the free game | Accepted: only for ordered units, in `orders/` (11.1) |
| 2026-12-28 | AI reviewer 2 | mission ids | A new id costs more than stated | Accepted, further than proposed: the id stays (D-18) |
| 2026-12-28 | AI reviewer 2 | orders | `Stand` and `Guard` are `Hold` with a leash; `defendOnly` does not belong in `Free` | `Guard` and `defendOnly`: accepted. `Stand` stays: it has no area, every unit has its own tile |
| 2026-12-28 | AI reviewer 2 | rest | View shared by executor and plan, settler pilot, side without a city before its first city, language model concept, `until` true at once | Accepted (11.4, 11.3, 6.5, 13, 6.6) |
| 2026-12-28 | AI reviewer 2 ([report, round 2](reviews/2026-12-28-architect-2-round-2.md)) | lock | Three commands of units were listed as moving none; behaviour of `issue` and of carriers not carried over | Accepted: table, one `actorOf` for engine and lock (11.3) |
| 2026-12-28 | AI reviewer 2, round 2 | mission ids | The clean-up of automatic saves would delete outdated saves | Accepted: `Campaign.isOutdated`, asked in both places (6.6) |
| 2026-12-28 | AI reviewer 2, round 2 | stage 2 | Not possible without touching `neural/`; exit criterion could not be met | Accepted: the two methods stay until stage 6; criterion reworded (11.3, 16) |
| 2026-12-28 | AI reviewer 2, round 2 | `Engagement` | Lost the caller's scan; siege units and breached towers | Accepted; the tile searches need no change, they already take a filter (11.1) |
| 2026-12-28 | AI reviewer 2, round 2 | mapping | `sally` was not measured as written; guard row unclear | Accepted: `sally` stays 1:1 first (6.2.5) |
| 2026-12-28 | AI reviewer 2 ([report, round 3](reviews/2026-12-28-architect-2-round-3.md)) | whole concept | `actorOf` cannot serve the lock alone; the renamed class would touch `neural/` in stage 2 | Accepted (11.1, 11.3, 16). With these two the reviewer signs off |
| 2026-12-28 | AI reviewer 3, final review of the whole ([report](reviews/2026-12-28-final-1.md)) | after the conversion | Finished missions will depend on every later change of the AI (M1) | Accepted and measured: K-13 with a rule |
| 2026-12-28 | AI reviewer 3 | side without a city | Its defence is tied to buildings; lower levels ignore an enemy beside them (M2) | Accepted and measured: D-21, expectation tests. The proposed home area was tried and not taken (A-17) |
| 2026-12-28 | AI reviewer 3 | promise | Marching, ships and aircraft still exist twice at the end (M3) | Accepted: goals, 1.1, 11.1 and acceptance say so now, with the reason |
| 2026-12-28 | AI reviewer 3 | plan | The riskiest rebuild still came before the proof; two projects under one Go; nobody has played it (M4) | Accepted: two tracks, D-25, "Before any Go: try it", K-07 |
| 2026-12-28 | AI reviewer 3 | mission tests | The existing suite was missing from trial, cost and exit criteria (M5) | Accepted and measured: 146 of 1,410 tests fail (13, 16, 17, 21.1) |
| 2026-12-28 | AI reviewer 3 | economy | The default would let sides found cities, on 99,999 food (M6) | Accepted: D-22 |
| 2026-12-28 | AI reviewer 3 | app | Three autopilots use AI files below `src/` (M7) | Accepted: D-24 |
| 2026-12-28 | AI reviewer 3 | recommendations | Directive outside the brain (R2), free game untouched (R3), no setting in the directive (R4), order of play (R5), training out of `lib/` (R6) | All accepted (6.1, D-20, K-14, 11.1) |
| 2026-12-28 | AI reviewer 3 | minor points | First shot in the quiet start, performance limit, driver of the check, static coupling, table of file names, history | Accepted (D-23, N-03, 11.4, 16) |
| 2026-12-28 | AI reviewer 4, last check of the revision ([report](reviews/2026-12-28-final-2.md)) | evidence and numbers | K-13 rested on commits that were not meant to change play; pilot results and the price of garrisons on their posts were not stated; some figures wrong | Accepted: K-13, 1.1, 6.3, 13, 16, 21.1, Q-08 |
| 2026-12-28 | AI reviewer 4 | stage 3 | Sharing `March` with the script AI **and** with the central AI's steps would move missions; skipping the brain would change the autopilot; one window for remembered routes would change moves | Accepted: `March` moves unchanged (11.1), the shortcuts apply to orders only (6.1), two windows (11.4), one more test (17) |
| 2026-12-28 | AI reviewer 4 | lock, style, decisions | Passengers of the boat, `supports` and `defendOnly` missing; style is always Balanced without a city; the owner's decisions are scattered | Accepted: 11.3, 6.2.4, table in 15 |
| 2026-12-28 | Owner, first reading (questions and suggestions, no decisions) | order | Package first? The other way round is confusing | Weighed at the end of section 16; open, Q-02 |
| 2026-12-28 | Owner | sides without a city, low levels | Useful in the free game too? A bug to correct? | Looked into and measured; open, Q-09 and Q-10 |
| 2026-12-28 | Owner | overview | The picture led the player's way through the AI package | Corrected: 12.1 drawn anew, table in 11.1 |
| 2026-12-28 | Owner, second reading | order, sides without a city, low levels, harder missions | Package first; the free game keeps its rule; correct the fault; adapt missions with orders or pieces | D-26, D-20, D-30, D-28; sections 15 and 16 rewritten to one line of work |
| 2026-12-28 | Owner | architecture | The way of the human player and the separation of the layers are missing | Added: layers of the whole game with today's breaks and the rules CI checks (11.1), one door from the screens to the AI (11.3, ADR-006), rules without upward imports (D-29), new pictures with a text each (12.1, 12.3) |
| 2026-12-28 | Owner | inside the AI | Why two ways to carry out orders and not one? | There is one: the session. The old picture showed two arrows into the engine; picture 3 and its text in 12.1 show what is double (deciding) and what is not (carrying out) |
| 2026-12-28 | AI reviewer 5, layers and ways into the engine ([report](reviews/2026-12-28-layers.md)) | 11.1, 12.1 | "Nobody else changes a running game" and "one way out" were not true: upgrades of several buildings, start and end of a turn, undo of giving up | Accepted: exceptions named, D-31, ADR-005 |
| 2026-12-28 | AI reviewer 5 | engine data | The head start cannot lie in `scenario/`, because the level names it | Accepted: `models/ai/` (11.1) |
| 2026-12-28 | AI reviewer 5 | picture 3 | Units without an order can be bound too (quiet start, `otherwise`) | Accepted: question and text |
| 2026-12-28 | AI reviewer 5 | release | Every push to `main` publishes the web version, so a pilot would be public at once | Accepted: a branch for stages 6 to 8 (16) |
| 2026-12-28 | AI reviewer 5 | numbers, rules, stage 0 | 11 screens instead of 8; files instead of a folder in the check; whole side and one mission touched by stage 0; pull request counts; unseeded randomness is not found by `tool/arch` | Accepted (6.5, 11.1, 11.3, 11.4, 16, 17) |
| 2026-12-28 | Owner | UML diagrams | They should show that the AI and the human player use the same interface | Class diagram of the shared interface, both moves side by side as sequences, `executeCommand (shared)` in every sequence (12.2, 12.3) |
| 2026-12-29 | AI reviewer 6, whole concept against the whole repository ([report](reviews/2026-12-29-whole.md)) | verdict | Ready after fixes, no blocker; 37 of 42 sampled claims right, two wrong, three loosely worded | All checked in the code and worked in |
| 2026-12-29 | AI reviewer 6 | safety net | Hard, Very hard, fixed styles, Europe and "Full" are in no determinism set; `speedup-guard` does not test "not slower" | Accepted; made smaller the same day by the owner (D-35, D-36) |
| 2026-12-29 | AI reviewer 6 | port | The order of the players and the start of a turn are rules, not thinking; two methods with the same body | Accepted: D-32, 11.3, pictures in 12.2 and 12.3. The catching of errors stays inside the AI, or the part of the turn already played would be lost |
| 2026-12-29 | AI reviewer 6 | missions | "AI difficulty" would change mission sides in a running game; `main` is blind for converted missions | Accepted: D-33, Q-11; rules for the branch in 16. Both definitions on `main` rejected for now (A-21) |
| 2026-12-29 | AI reviewer 6 | package | Existing test of the engine's folders not named; a script as a gate; slice 3b too large; list of exports incomplete; no home for the training environment | Accepted: 11.1, 11.3, slices 2d, 3b and 3c, Q-01. The training stays in `lib/`, as the one named exception |
| 2026-12-29 | AI reviewer 6 | stage 5 | Partial shortcut contradicts "no brain knows orders"; `Land` in a sealed switch; sight bonus on autopilot | Accepted: 6.1, 6.2.1, 16 |
| 2026-12-29 | AI reviewer 6 | minor points | Backend without tests, install lines, `issue` as a door nobody can override, constant directive, folder of the port, fog flag, `EnemyNear`, `rival` sides, sixth app file | Accepted (6.1, 6.2.5, 11.3, 11.4, 13, 16) |
| 2026-12-29 | AI reviewer 6, second look | revision | Ready for the Go; five wordings: who may change a level, `EnemyNear` against ADR-004, `ComputerRound` missing in the sequences, "never throws" | Accepted (6.2.4, 11.3, 11.4, 12.1, 12.3) |
| 2026-12-29 | Owner | level in missions | It should stay possible to change it, so that a mission can be made easier when one is stuck; does anything speak against it? | Nothing serious. D-34 replaces D-33; looked up in the trial that the level alone hardly helps, so lower levels keep to their posts |
| 2026-12-29 | Owner | proof that nothing broke | Small changes of moves are fine, an overall acceptance at the end is enough; 15 % for the speed, because the machines vary | D-35, D-36; stage 1 smaller, one acceptance at the very end, when the AI and all missions are converted (17) |
| 2026-12-29 | Owner | level in missions | The switch stays as it is today, nothing special for it | D-37 replaces D-34; Q-11 dropped; the idea with the posts is kept as A-23 |
| 2026-12-29 | AI reviewer 6, third look | the owner's last decisions | Approved with four wordings: two sentences still forbade changed moves, the label `mission-change` had lost its definition, the comparison old against new was not possible as written, consequences of "as today" | All accepted (6.2.4, 6.5, 11.4, 14, 17) |
| 2026-12-29 | Owner | delivery | Fewer pull requests; two builder sessions, one coordinator | D-38, table in 16 |
| 2026-12-29 | Owner | way of working | After the Go everything is finished without approvals or questions in between; the owner sees it at the very end | D-39; ladder for foreseeable decisions in 16; playing moved behind the last merge |
| 2026-12-29 | AI reviewer 7, whole concept from the start, without the earlier reviews ([report](reviews/2026-12-29-final.md)) | verdict | Ready after fixes, no blocker, no clearly simpler way | All important points checked in the code and worked in |
| 2026-12-29 | AI reviewer 7 | code | Stacks on combat autopilot would move in the session only; the determinism check could not see either autopilot; marching sees stealth units | Accepted (11.1, 11.3, 11.4, 17, stage 1) |
| 2026-12-29 | AI reviewer 7 | missions | Sides allied with the player never mentioned; nobody checks that the texts stay true; missions could change on `main` beside their converted twin | Accepted: D-40, 6.2.5, 6.4, 16 |
| 2026-12-29 | AI reviewer 7 | simpler | Economy "from the release on", `visionBonus` as a field, `Engagement` as a class | First two accepted (D-41, 11.4); the third is the fallback of stage 4 |
| 2026-12-29 | AI reviewer 7 | plan of the work | The pairs in 2 and 4 would have rewritten the same files; stage 4 is delicate; the halves of the campaign share kits | Accepted: waves, new halves (16). Stage 4 as a ninth pull request rejected (D-38); it goes first and is judged alone |
| 2026-12-29 | AI reviewer 7 | nobody watching | Rule that ends at the owner, nothing that wakes the work, exit criteria that a weaker mission meets too, gaps in the ladder, the revert | Accepted: ladder, log and wake-up, table per chapter, K-17, "After the last merge" (16) |
| 2026-12-29 | AI reviewer 7, confirmation | the revised document | Approved for the Go in this form; all fourteen points solved; two parameters of `directed(...)` missing, one old sentence on the point of no return | Both corrected (21.5, 16) |
| 2026-12-29 | Owner | after the last merge | No freeze until they have played; several reverts are fine | D-42; the freeze and the trial revert are gone (14, 16, 17) |
| 2026-12-29 | Owner | where it is merged | Intermediate stages may go into `main` too, even if the game online is broken for a while | D-43; the branch for the missions and its rules are gone (16), K-14, A-21 |
| 2026-12-29 | Owner | changes of missions | Ask the historian who did the research | D-44, section 16 |
| 2026-12-29 | Owner | architecture of the package | Folders alone are no architecture; kinds of building blocks, as usual for such packages; look for good practice first | D-48, ADR-007 |
| 2026-12-29 | AI reviewer 8, architecture of the package and the port, on the code of 2c ([report](reviews/2026-12-29-architecture.md)) | verdict | Go with changes: kinds and port are right, order of the layers and the folders of the modules are not | Counts done again by the coordinator (0 imports upwards, 14 between topics); D-50 to D-52, one table of layers instead of two, picture 4, a pull request for the cleaning |
| 2026-12-29 | AI reviewer 8 | port | The session belongs to the engine, a turn never waits, `install` gives back what it replaces | Accepted: D-51, step 2e |
| 2026-12-29 | AI reviewer 8 | rules that would not hold | One owner for every field of the memory; a planner that writes nothing; one `run()` for all; a second list of steps for the autopilot | Dropped or put honestly (11.1) |

## 19. History

| Date | Change |
|---|---|
| 2026-12-29 | Stage 8 built: the script AI is deleted, the concept is implemented. |
| 2026-12-29 | Pull request 2 done (stages 2 and 3a): the engine no longer asks the AI. |
| 2026-12-29 | Architecture review worked in: one table of layers and kinds, the session opened by the engine, a step for the cleaning (D-50 to D-52). |
| 2026-12-29 | What the README of the package has to say (D-49). |
| 2026-12-29 | Kinds of building blocks inside the package, with their rules, what breaks them today and where the idea comes from (D-48, ADR-007). |
| 2026-12-29 | Folders of the package, and an architecture review before the move (D-47). |
| 2026-12-29 | The historian is asked when a mission changes what happened (D-44). |
| 2026-12-29 | Everything goes into `main` as soon as it is finished, no branch for the missions (D-43). |
| 2026-12-29 | Last review from the start worked in: allies, texts, autopilot, waves for the two sessions, a plan that watches itself. |
| 2026-12-29 | After the Go nothing waits for the owner (D-39). |
| 2026-12-29 | Eight pull requests, and who builds what (D-38). |
| 2026-12-29 | "AI difficulty" in missions stays exactly as it is (D-37). |
| 2026-12-29 | Overall acceptance instead of "not one move may change"; 15 % for the speed (D-35, D-36). |
| 2026-12-29 | The level of the enemies stays changeable in a running mission, and a lower one really helps (D-34). |
| 2026-12-29 | Review of the whole concept against the whole repository worked in: the port plays one turn, a wider safety net, a number for the speed, fixed levels in missions, rules for the branch, smaller slices for the package. |
| 2026-12-28 | Stage 0 merged (PR 895) with its numbers; the shared interface of the human player and the AI in every UML diagram. |
| 2026-12-28 | Review of the layers worked in: the AI writes nothing into the state by itself, a branch for the converted missions, corrected lists and numbers. |
| 2026-12-28 | Second reading by the owner: layers of the whole game, the way of the human player, package first (stages renumbered), fault of the low levels as stage 0. |
| 2026-12-28 | First reading by the owner: overview drawn anew, three suggestions weighed as open questions (Q-02, Q-09, Q-10). |
| 2026-12-28 | Last check worked in: what the owner decides (15), results of the pilots in the trial (16), stage 3 without any change of moves. |
| 2026-12-28 | Final review worked in, with new measurements: two tracks with a Go of their own, free game untouched, directed sides from Medium up, no economy by default, quiet units hold their fire, mission tests as an exit criterion. |
| 2026-12-28 | Review 2, rounds 2 and 3 worked in: lock table, outdated saves, untangling without a change under `neural/`. |
| 2026-12-28 | Review 2, round 1 worked in: mapping of today's roles and a repeated trial, conditions of the quiet start, `Guard` merged into `Hold`, missions keep their id, package after the pilot. |
| 2026-12-28 | Review 1 worked in: smaller port, one owner for level and style, lock after the executor. |
| 2026-12-28 | Document created from the talks with the owner on 2026-12-28 and the trials of the same day. |

## 20. References

- Code: `packages/game_core/lib/src/agents/`, `packages/game_core/lib/src/rules/objectives/`,
  `packages/game_core/lib/src/services/game/turn_service.dart`, `packages/game_scenarios/lib/src/campaign/mission_kit.dart`,
  `flutter_app/lib/services/autopilot/`, `tool/arch/lib/rules.dart`
- Related docs: see the header; also [`docs/ai/levels-and-styles.md`](../../ai/levels-and-styles.md),
  [`docs/ai/measuring.md`](../../ai/measuring.md), [`docs/backlog.md`](../../backlog.md) (three missions with passive guards)
- External, for the structure of the package (ADR-007):
  - Flutter: [guide to app architecture](https://docs.flutter.dev/app-architecture/guide),
    [package structure of the case study](https://docs.flutter.dev/app-architecture/case-study#package-structure)
  - Dart: [creating packages](https://dart.dev/tools/pub/create-packages), [package layout](https://dart.dev/tools/pub/package-layout)
  - Wesnoth: [AI framework](https://wiki.wesnoth.org/Wesnoth_AI), [Lua API of the AI](https://wiki.wesnoth.org/LuaAPI/ai)
    (read-only evaluation, read-write execution)
  - 0 A.D.: [Petra bot](https://trac.wildfiregames.com/wiki/PetraBot?version=12)

## 21. Appendix

### 21.1 The trial

On 2026-12-28 a throw-away change let the central AI play the script sides: [`analysis/trial.patch`](analysis/trial.patch) on `5c712ebb`, driver
[`analysis/trial.dart`](analysis/trial.dart). All 100 missions, unchanged, with three test players each: the model solution, a blunt attacker, an
idle player. No agent error in any game. Raw results in [`analysis/trial_results.csv`](analysis/trial_results.csv), figures from
[`analysis/summary.py`](analysis/summary.py), which also shows the variants without an earliest round for an attack (A-06).

| Variant | Solution wins | Same or better | Fewer stars | Loses | Blunt wins | Idle first hurt by round 8 / 9–15 / 16+ / never |
|---|---|---|---|---|---|---|
| Today | 100 | 100 | 0 | 0 | 27 | 23 / 16 / 12 / 49 |
| **As proposed** (6.2.5: quiet 8, orders kept, `assault` sides storm after it, `guard` sides free on Medium, central target choice for all) | 60 | 39 | 21 | 40 | 17 | 12 / 33 / 26 / 29 |
| … and `guard` sides never go free: they stand on their posts and strike what they reach | 76 | 54 | 22 | 24 | 23 | 12 / 26 / 13 / 49 |
| … the same, but with a leash of 3 tiles | 70 | 41 | 29 | 30 | 21 | 14 / 26 / 13 / 47 |
| As proposed, but ordered and storming units fight with the old code | 66 | 44 | 22 | 34 | 21 | 12 / 34 / 24 / 30 |
| … and `assault` sides storm from round 1, also with the old code | 68 | 51 | 17 | 32 | 23 | 27 / 19 / 24 / 30 |
| All sides free after the quiet start | 63 | 45 | 18 | 37 | 22 | 16 / 12 / 31 / 41 |
| … Rusher | 60 | 43 | 17 | 40 | 21 | 16 / 12 / 40 / 32 |
| … Turtle | 63 | 45 | 18 | 37 | 22 | 16 / 12 / 22 / 50 |
| … Raider | 60 | 44 | 16 | 40 | 22 | 16 / 12 / 40 / 32 |
| … Very easy | 66 | 54 | 12 | 34 | 25 | 14 / 10 / 25 / 51 |
| … Hard | 50 | 40 | 10 | 50 | 20 | 17 / 44 / 12 / 27 |

What follows from it:

- With the test players, 39 of 100 missions keep their result before anybody has adapted a single order. The mission tests are stricter: 146 of
  1,410 fail, in at least 68 missions (99 tests with all `guard` sides on their posts).
- Free guards are the most expensive single choice: 16 more missions are lost than with all `guard` sides on their posts (Q-08).
- The quiet start works: idle players are hurt early half as often as today.
- Consistent target choice makes the enemies stronger: against the old code in the same set-up 10 more missions are lost and 4 more won. This is the
  wanted effect (D-02) and has to be paid back in the missions.
- In one mission (`foundations_03`) the idle player won in round 17: waiting must never win (C-03), so it needs an order.
- Style shifts when a free side strikes by itself, hardly what happens before. Level matters from Medium to Hard, not below.

The two rows with `guard` sides on a post or a leash are full runs of the proposal with that one difference. The rows from "All sides free"
down are earlier runs: ordered units with the old code, storming sides free as well. They show the influence of style and level, not the final
numbers.

Rework by chapter as proposed (loses / fewer stars / same): foundations 2/0/8, alexander 4/1/5, hannibal 1/3/6, caesar 7/1/2, genghis 4/4/2,
frederick 4/3/3, napoleon 7/1/2, foch 5/3/2, ike 4/2/4, varga 2/3/5.

How sensitive finished missions are to the AI (K-13), each compared with "as proposed": of eight constants moved by a small step four change
nothing, two only the course of a few games, and two (weight of the distance in the target choice, share of health at risk) one win and two or
three star results each. Three commits of the last week, taken back one at a time, change nothing; that says little, because one says itself
that games do not change, one only enlarges a cache, and one is a set of small repairs. The one large change (air force) could not be taken back.
Another seed changes no result of a model solution (three seeds). Level Hard loses 9 more missions than Medium. Details:
[`trial_notes.md`](analysis/trial_notes.md).

Limits: the ten fog missions were played **with** fog for the central AI, so the full view of a directed side (`ignoresFog`) has never run; two of
the three pilots are fog missions; units of the quiet start still struck what they reached in the trial (holding fire, D-23, came later); the trial
calls the target search of `MilitaryModule` as it is, without permitted tiles, and holds ordered units back with a leash of its own; the model
solutions are written against the script AI and break easily, so a lost one does not always mean an unfair mission; nobody has played it.

#### The same with the finished code

Run again on 2026-12-29 with the executor, the lock, the full view of a directed side and `fieldArmy` as built: a throw-away change (never
committed) turns every `scripted(...)` side into `directed(...)`, `quietRounds: 8`, `near: 5`, `guard` → `otherwise: Free()`, `assault` →
`otherwise: Assault()`, orders unchanged. The second column does the same with `guard` → `otherwise: Stand()`. Tool:
`packages/game_scenarios/tool/mission_report.dart`. Results: [`trial2_free.csv`](analysis/trial2_free.csv),
[`trial2_stand.csv`](analysis/trial2_stand.csv), by chapter [`trial2_chapters.csv`](analysis/trial2_chapters.csv); the script AI on the same code,
[`trial2_today.csv`](analysis/trial2_today.csv), differs from `missions_before.csv` in four lines of `foundations_07` and `_10` only. That is no fault: since step 2c the
round reads level **and** style from the state; before, the bot of the tool passed over the style of these two missions (the only ones with `style:`),
which the game itself never did.

| | Script AI | `guard` free | `guard` stands |
|---|---|---|---|
| Model solution wins / same or better / fewer stars / loses | 100 / 100 / 0 / 0 | 59 / 33 / 26 / 41 | 70 / 47 / 23 / 30 |
| Blunt attacker wins | 27 | 18 | 20 |
| Idle first hurt by round 8 / 9–15 / 16+ / never | 26 / 12 / 10 / 52 | 20 / 26 / 24 / 30 | 15 / 24 / 11 / 50 |
| Turns beside an enemy without any attack | 182 of 4,788 | 91 of 4,852 | 180 of 4,707 |
| Units of enemy sides never given a command | 2,623 of 10,355 | 1,069 of 10,254 | 2,673 of 10,309 |

- No agent error in any game; two runs give the same files (but for the time column).
- A game saved and loaded in the middle gives the same directives: 2,054 loads in all 300 games, no difference.
- Time of one turn of one side, on one machine: 0.47 ms with the script AI, 0.69 ms directed (longest 77 and 67 ms).
- The ten fog missions, the full view for the first time, model solution with `guard` free: same stars in `hannibal_08` and `varga_08`; 2 of 3 in
  `alexander_05`, `varga_03`, `_05`, `_06`; lost in `foch_05`, `ike_09`, `varga_01b`, `_04`. With `guard` standing, `alexander_05` and `foch_05` keep
  3 stars too.
- The idle player wins only in `foundations_03` (round 17), as in the first trial: it needs an order.
- A free side without a city on Medium does not attack of its own accord before round 25 (6.3). In 9 missions the model solution ends before that
  round with an enemy side that never moved or struck (script AI: 7). In 60 rounds against the idle player, 54 missions have a side that never does
  (script AI: 69).
- Found by the trial and repaired before these figures: a ranged unit under an order left a building in breach to a melee unit that never came.
- Found by the trial and repaired after these figures (D-56), the same in the free game: a unit of the central AI took the best target it knew first
  and then a tile for it; with no tile it did not strike at all, although a weaker enemy stood beside it, and its stack copied that. At the end of a
  side's turn a free unit could still have struck 607 times (script AI: 26, all in the rival of `foundations_10`); ordered units 2 times. With D-56, counted
  over all units (buildings as targets too), the missions went from 704 to 239.

**Right without any adaptation** (model solution with the same or more stars, the idle player does not win, the blunt one only where it already did):

- Both variants (27), where pull requests 6 and 7 start: `foundations_01`, `foundations_02`, `foundations_04`, `foundations_05`, `foundations_07`, `foundations_09`, `foundations_10`, `alexander_08`, `alexander_10`, `hannibal_02`, `hannibal_03`, `hannibal_07`, `hannibal_08`, `hannibal_09`, `caesar_19`, `genghis_02`, `genghis_10`, `frederick_05`, `frederick_07`, `frederick_10`, `foch_04`, `ike_07`, `ike_10`, `varga_02`, `varga_07`, `varga_08`, `varga_09`.
- `guard` free only (5): `alexander_06`, `caesar_05`, `caesar_07`, `caesar_10`, `foch_10`.
- `guard` standing only (19): `foundations_06`, `foundations_08`, `alexander_04`, `alexander_05`, `alexander_07`, `alexander_09`, `hannibal_01`, `hannibal_05`, `caesar_03`, `caesar_06`, `caesar_09`, `genghis_01`, `genghis_06`, `napoleon_07`, `napoleon_08`, `foch_05`, `foch_06`, `ike_05`, `varga_10`.

### 21.2 Checked and not checked

- Checked by script: all counts in 2.1, layers and cuts (11.1), trial figures (21.1). Single figures of earlier runs are in
  [`analysis/trial_notes.md`](analysis/trial_notes.md); their raw logs are not kept.
- Read in the code: the way of a turn, the lock of `CombatSession`, rules that ask `seats`.
- **Not** checked: how many of the 112 engine test files really move; the effect of the head start on a directed side; how the diplomacy
  window looks in a mission (Q-05); time per round on a phone or in the browser (N-03); how it feels to play.

### 21.3 What the script AI could do that must not get lost

| Special case | In the script AI | Kept by |
|---|---|---|
| Unarmed units (carts) march, never charge | `_storm` returns without a combat capability | executor table |
| Each unit finds its own wall to breach | `findBreach` per unit | `March` |
| Ships ordered onto land take water they can fire from | `_firingWater` | `March` |
| Aircraft: one patrol per base, strike under Assault, rest when badly damaged | `_fly`, `_strikeByAir` | executor |
| Protect without a living ward falls back | to the role of the side | on a side with a brief the order no longer applies, so the next one or `otherwise` counts (a wanted change) |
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

### 21.5 Notes for the builders

What the text above leaves open for a step, so that nobody has to guess.

| Step | Note |
|---|---|
| 1 | `CombatRunner.startTurn` (`flutter_app/lib/services/autopilot/combat_runner.dart:100`) is the function to move: held units, `CombatSession`, agent on Hard, `playTurn`. The tally and the texts stay in the app |
| 2c | The default for seats without a level stays in `TurnService` (`aiProfile` today), as an `AiSetting`; it is not saved (N-02). `ComputerRound` hands it on. An agent is renewed only when level or style really differ (`sameDials` and `fixedDoctrine` in `playPlayer` today). `verbose` and `agentErrors` move to `CentralPlayers`, tools read them there. A person's side gets no `BeginTurn` |
| 2d | The six cuts are in 11.1; `visionBonus` is none of them |
| 4 | Free units run today's lines, ordered ones one extra branch (11.1). If a move differs: table "Decisions on the way" |
| 5b | `CombatSession` overrides `issue` **and** `moveAlike` today (`combat_session.dart:96`, `:105`); its list of allowed commands ends with "nothing else" and keeps that in `permits` |
| 5d `fieldArmy` | The tried form is in [`trial.patch`](analysis/trial.patch): `ai_view.dart` (`fieldArmy`, `trialField`, `trialWeigh`) and `ai_plan.dart` (the condition `cities == 0`). Without the trial switches |
| 5d `directed(...)` | `Side directed(String id, String name, List<Piece> pieces, {String level = 'medium', String? style, int quietRounds = 8, int near = 5, Behaviour otherwise = const Free(), bool economy = false, Set<String> techs = const {}, Map<ResourceType, int>? stock})`; `SideBrief` holds `quietRounds`, `near`, `otherwise` and `economy` and is stored in `Objectives`. `techs` as in `scripted(...)`, `stock` as in `rival(...)`; without an economy and a stock the side gets 99,999 food, as `scripted(...)` gives it today. The implied triggers are made once, when the mission is registered |
| 5d parity | Enemy beside me, one tile out of reach, walking past; two enemies, weak and strong; tower ahead; wall between us; wounded; outnumbered; siege unit; archer; ship against ship; ship against the coast; aircraft against a unit; unit with cargo; stealth unit; own building threatened; empty building to take; ally beside me; neutral beside me; mine ahead |
| 6, 7 | Start from the cookbook at the end of pull request 5, not from the mission that happens to be next |
| 5 to 7 | `history_of_missions.md` ends with a list of places where missions of today contradict history or their own text. A text that says something the side does not do (first group) is settled when that mission is converted: give the order that makes it true, or change the text with the UX expert and the historian. The other groups stay as they are and go on the owner's list |
