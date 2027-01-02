# Concept: Scenario Engine

> **IMPLEMENTED** (stages 0 to 6 and Phase M, not the campaign): the owner gave the "Go" on 2026-12-20 (section 16). What was done, and what was deferred on purpose, is in the field "Implementation" and in the History.
> **The plan changes only by new decision rows** (section 9): an implementation finding that contradicts the text is recorded as a new row, never by editing an old one. Numbers marked *(proposal)* are starting points.
> The architecture was reviewed by two senior-architect reviewers on 2026-12-20 (section 18): both signed off **with conditions**, and a final review on clean code, DRY, modularity and extensibility (section 18) found the layering statement too optimistic and several gaps for historical maps; all of it is written into this concept.

| | |
|---|---|
| **Status** | Implemented (stages 0 to 6 and Phase M; the campaign is not part of it) |
| **Created** | 2026-12-19 |
| **Last updated** | 2026-12-20 |
| **Implementation** | In progress. Go: 2026-12-20. **Stage 0 (PR 1, tests and CI): done** (PR #242: the differential oracle, profile, stale-container, world-fingerprint, round-trip, option, fixture, import-closure and `map.scenario` tests; the CI jobs `flutter test`, base-versus-head `determinism_check` and the `backend_service` compile). **Stage 1 (PR 2) is done (D-72, D-73): PR #243 the seam (the package `game_world`, `TileMap` identity, the barrel split) and PR #244 the map files (codec, `RasterWorld`, `RegionLayer`, the catalog, `GameState.regionLayer`). Stage 2 (PR 3a #245, PR 3b #246) and stage 3: PR 4 (D-76), the free game through the kit, is done (#247); PR 4b (D-77), the screens listen to the game generation and the oracle is gone, is done (#248); PR 5 (D-78), the providers, `FactionView` and `WorldPicture`, is done (#249); PR 6 (D-79), `GameOptionsPanel` and `SetupOption`, is done (#250); PR 7 (D-80), the one `GameSetupScreen`, `SetupPolicy` and the end of the hot-seat dialog, is done (#251); PR 8 (D-81), the start profile, the presets, the research seed, the start relations and the alliance limit, is done (#252); PR 9 (D-82), the proof scenario "Europe, Middle Ages", is done (#253); Phase M (D-83), the map files, is done (#254); stage 6 (D-84), the maximum-scale items, is done (#255). The whole plan is merged (PR #242 to #255). Played in a web browser (Chromium, release web build) on 2026-12-20: a free game, "Europe 2020" and "Europe, Middle Ages" each start, show their map, take a tap on a unit, a move, zoom and pan, the world overview and an end of turn, with no error in the console; the free game also founds its first city in round 2. Deferred on purpose (D-83, K-34): the Python map pipeline `tool/scenario_maps/`, the removal of the interim Europe Dart data, the layer previews, and the five reactions of the game screen that still guess a new game (K-34).** Stages and pull requests are in section 16. |
| **Scope** | `packages/game_core` (world seam, start, state, kit), `flutter_app` (start screens, providers, display), `tool/` (map pipeline), CI. **Not** `packages/game_core/lib/src/agents/`. |
| **Related** | [`docs/scenario-europe-plan.md`](../../scenario-europe-plan.md) (the Europe scenario that exists today), [Territory and borders](../borders/ConceptBorder.md), [`docs/city-fall.md`](../../city-fall.md), [`docs/era-research.md`](../../era-research.md), [`concept_template.md`](../concept_template.md) |

> **Update 2026-12-24:** the "Classic" world style was removed (no `WorldStyle`, no `TileMap.style`, no `SetupOption.worldStyle`, no `setWorldStyle`). Where the text of this concept names them, it records what was decided or built at the time.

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

The endless free game is the central gameplay and it works. This concept adds many **scenarios** (Europe 2020 exists; later medieval
Europe, American Civil War, WW2 worldwide, WW1 Europe, Vietnam, Rome under Caesar, 20+ in total, each with a map of its own) and a
**campaign** without copying that gameplay. A scenario reuses every rule, unit, building, computer player and screen of the free game and
differs only in **data**: the map, the factions, the start state (research and era, buildings, cities, armies), the start diplomacy and which
setup options are fixed. All of it is **one immutable Dart value in one file per scenario**; its heavy data (borders, start sites) is a
binary asset made by one generic map pipeline.

The work is a **refactoring of how a game starts and how a map is held**, not new gameplay. A world seam below `TileMap` (maps are data,
loaded by id) and a scenario kit above the engine meet in one start function, `ScenarioStart.build`. **The free game starts through the same
function as `Scenario.free`** (owner decision), so there is one start, not two. The engine gains two optional state fields
(`ScenarioState`, and `aiStyles` for saved AI play styles; both are absent when unused, so a free game without a play style keeps its checksums). The computer player code (`agents/`) is not touched.
The existing start API (`InitGameForGuiService` and its four entry points, used by the AI trainer, the tools and 39 files in all) stays as a thin façade.

The cost is 9 small pull requests behind a tests-first PR (differential tests against a frozen copy of today's starts, plus CI that actually runs
the app tests and the determinism check), then a map phase. After that a new scenario is **one file plus one catalog line** (plus data).

### 1.2 In plain words

Today the Europe scenario is a guest in the game: its settings are spread over about seven files, its start is a second copy of the free game's
start, and the engine contains a few places that ask "is this Europe?". Adding a second scenario would mean copying all of that again.

The idea: make "what is a game's starting situation" a **piece of data**. The free game is one such piece of data (a random world, a few
settlers on a circle, the rivals you picked). Europe 2020 is another (a real map, 36 nations with built-up cities). "Medieval Europe" is a third one
on the *same* map with other borders, other research and other buildings. One central start function turns any such data plus the player's
choices into a ready game; everything after that is the normal game. The map is not code but a **file loaded by name**, so twenty maps do not make
the program heavier, and one pipeline script makes every map file. The setup screen is one screen that adapts to the data (some options are
locked in a scenario). The picture of both paths is in section 12.1.

## 2. Background and motivation

### 2.1 Current state

Facts checked in the code on 2026-12-20 (paths relative to `packages/game_core/lib/src/` unless stated; the numbers come from
[`analysis/count_code.sh`](analysis/count_code.sh)). "Read" means read, not run.

| Piece | Where | What it does today |
|---|---|---|
| Code base | whole repository | `game_core` lib 47,189 lines (agents 16,449), `game_core` test+tool 23,671, `flutter_app` lib 58,686, test 25,016. The Europe-only files (data 1,152, start 306, raster 105, world 33, nation 41, setup screen 263, generator 632, their tests) are about 1 % of the code. |
| Free start | `services/controlService/init_game_for_gui_service.dart` | **Four** public entry points: `initSinglePlayerGame` (line 27), `initMultiPlayerGame` (95, no caller except README text), `initAITestGame` (151), `initCustomGame` (197). One mutable field `_spawnRadius` (line 23) steers the circle placement (`_generateStartPositions`). AI profile per rival from the level and an optional play style (`fixedDoctrine`). |
| Who calls the start | `agents/neural/game_env.dart:72`, `agents/neural/episode.dart:114`; `tool/determinism_check.dart:40`; app: `screens/start/start_flow.dart:25,42`, `screens/game_screen.dart:497` and `:2223` (`initCustomGame`, in the hot-seat dialog `_MultiplayerSetupDialog`), `ui3d/widgets/game_3d_screen.dart:95` | `initSinglePlayerGame`: 22 files; `initAITestGame`: 39 files (46 lines); `initCustomGame`: 5 files; the regression proof `determinism_check` uses **`initAITestGame`**, not `initSinglePlayerGame`. The AI trainer (frozen) imports the start service and `GameSetup`. |
| Europe start | `services/controlService/europe_start_service.dart` (306 lines) | A second start: players per nation, cities per nation at fixed sites, build-up, resource scaling, iron, handicap, fog and the other options, then `notifier.startNewGame()` and writes the state. It duplicates the player, handicap and option steps of the free start. |
| Europe data | `models/map/europe_data.dart` (1,152 lines, generated), `europe_raster.dart`, `europe_world.dart`, `europe_nation.dart`; generator `tool/europe_map/build_europe.py` (632 lines) | The raster (592 x 517 tiles, 8 km per tile) and nation table as **Dart source**; the generator hard-codes the frame, the nation list, the start policy (GDP tiers) and the sites. `models.dart` exports the `europe_*` files. |
| The map | `models/map/tile_map.dart` | `TileMap` holds a `WorldSource`; the Europe case is a type test (`_world is EuropeWorld`) and a `fromJson` mapping of the id `'europe'`. `isValidPosition` caps at +-1,000 (line 104-106); the integer key range is +-16,383 (`_keyLimit = 16384`, line 84). `TileMap.toJson` holds only seed, style, scenario id and overrides (line 519-527). |
| Real city names | `rules/city_area.dart` (`_realNames`, line 505; gated by `map.scenario == TileMap.europeScenario`, line 535) | Greedy matching of the city centres to the nation sites of `europe_data` (engine code reads scenario data). |
| Map rebuild | `rules/terrain_events.dart:197-200` | Rebuilds a `TileMap(seed, style, scenario)` from its fields (map identity is assembled in more than one place). |
| Setup value | `models/game/game_setup.dart` (205 lines) | `GameSetup` with `scenario`, `nation` (line 109-114), `_fit` truncating to `maxOpponents` (8); `copyWith` cannot clear `scenario` (line 151). Imported by the AI trainer. |
| AI profiles | `services/game/game_state_notifier.dart:94-97`, `agents/turn_orchestrator.dart:57-67,100,118-124` | `setAiPlayerProfile` stores only the level **name** in `state.aiLevels`; the orchestrator applies `aiLevels` by name in each round. `reset()` clears only the agents (line 100), so per-player profiles and applied levels survive `startNewGame` and `loadGameState`. A play style (`fixedDoctrine`) exists only in the in-memory profile, not in any state or save. |
| Faction identity | display code (`NationView`, `world_overview.dart`, `mini_map*.dart`) | Never stored: the display matches nations by display name; "my country" is found by the first city's position. |
| Setup screens | `flutter_app/lib/screens/start/new_game_screen.dart` (609), `.../widgets/new_game_dialog.dart` (280), `.../europe_setup_screen.dart` (263) | Three screens that each rebuild the same options (`_Seg`, `_panel`, `_label`). The start screen has two buttons (New free game, Scenario Game); `scenario_menu_screen.dart` (96) holds a hard-coded `ScenarioInfo`. |
| Other starts and setup UIs | `flutter_app/lib/screens/game_screen.dart:2184-2330`, `backend_service/`, tools | A **fourth setup UI**: the hot-seat `_MultiplayerSetupDialog` builds its own player list (`PlayerConfig`) and starts through `initCustomGame` (`:2223`). **Decided (D-70): the dialog and its menu entry are removed.** It is reachable: the HUD's More menu has "Setup multiplayer" (`hud_nav.dart:527`, handled at `game_screen.dart:1292`); "Switch player" (`hud_nav.dart:529`, `_switchToNextPlayer`) is a different function that only cycles the current player. `backend_service/` (a path dependency on `game_core`, 9 files import it) starts games through `GameController.startNewGame` + `addHumanPlayer` / `addAIPlayer` (`game_api_service.dart:30`, `api_router.dart:112-128`) with no settlers and no options. About 15 tools rebuild levels, handicap and options after `initAITestGame` themselves (for example `tool/determinism_check.dart:41-53`). |
| Terrain kinds | `models/map/tile.dart:6-11`, `tile_map.dart:340-362`, `europe_world.dart:18-19`, `rules/city_area.dart` (name pool) | `TileType` has four kinds: grass, water, mountain, forest (49 files in `lib`, 8 under the frozen `agents/`). A raster world supplies only water kinds and mountains; grass, forest and resources come from the seeded generator. Outside the raster everything is sea. Cities founded later draw from an English name pool ("Riverford", "Kingsbury"). |
| New-game detection in the app | `flutter_app/lib/screens/game_screen.dart:452-470` (`_trackExplored`), `ui3d/widgets/game_3d_screen.dart:~79` | The screens decide "this is a new game" from the **state sequence**: the turn goes down, the player count changes, or static hand-over flags are set (`SaveGameService.pendingExplored`, `RecordingSave.pending`). Today `startNewGame()` first emits `GameState.empty()` (0 players), so the heuristic fires. A start that replaced the state in one step would not fire when the old and the new game have the same player count and the new turn is not lower. |
| Layering | `models/buildings/barracks.dart:2`, `services/controlService/{init_game_for_gui_service,game_action_service,europe_start_service}.dart` | Four files under `lib/src` import the public barrel `package:game_core/game_core.dart`, which exports services, agents, rules and commands: every model can therefore reach everything, and no layering test could prove anything. Beyond the barrel the engine is already **one strongly connected import block** (checked 2026-12-20): `commands/game_recorder.dart:9` imports `services/game/turn_service.dart`, which imports the notifier; `agents/agent_session.dart:1` imports `commands/commands.dart`; `rules/{build_rules,city_fall,combat_rules,training_rules}.dart` and `models/combat/combat_system.dart` import `services/score_service.dart`, which reaches `stats_service.dart`, which imports `agents/rule_based/ai_view.dart`; `agents/neural/features.dart:18` imports `services/stats_service.dart`; `models/game/game_state.dart` imports `rules/`. |
| CI | `.github/workflows/tests.yml`, `speedup-guard.yml`, `deploy-pages.yml` | `tests.yml` triggers on `packages/game_core/**` and runs only `dart test`. No workflow runs `flutter test`. `determinism_check` runs only in the label-gated `speedup-guard.yml`. |
| Assets | `flutter_app/pubspec.yaml`, `assets/images/` | `../assets/images/` at the repository root holds only a `.gitkeep`: there is no working precedent for assets outside `flutter_app/`. |
| Packaging | `pubspec.yaml` files | No pub workspace; `game_core` is a path dependency with `sdk: '>=3.0.0 <4.0.0'`, `flutter_app` has `>=3.10.0`. |
| Research rule | `rules/research_rules.dart` (read) | `ResearchRules.advance` forgets all research of a player without a library at the end of each round; a player's era is derived from its completed technologies (`EraRules.eraOf`). |
| Diplomacy | `rules/diplomacy_rules.dart:181,287` (read) | `Diplomacy.maxAlliance = 3` (AI training) is enforced only when a pact is **proposed**, not by data; `allianceRounds = 15`. |

### 2.2 Problem

- **A scenario is scattered.** Everything that makes Europe a scenario sits in about seven places (start service, data, menu entry, setup screen, settings, `TileMap`, `CityArea`, plus the display). A second scenario means editing all of them again.
- **Two starts that duplicate each other.** The free start and the Europe start repeat the player, handicap, option and camera steps. A start feature (a start era, a quick start with built cities) would have to be written twice.
- **The engine knows Europe.** `TileMap`, `CityArea`, the overview, the mini map and the settings contain Europe type tests and constants.
- **Faction identity is not stored**, so the display guesses it from names and positions.
- **Maps are code.** The generator is Europe-specific and its output is Dart source, so 20 maps would be 20 generated Dart files in every build.
- **Three setup screens** duplicate the option widgets (a fourth, the hot-seat dialog, builds its own player list).
- **The tests cannot protect a refactoring of the start**: the pinned hashes of the plan would move with every AI change (the AI is developed in parallel), the map's raster is not part of any checksum, and CI runs neither the app tests nor the determinism check.

### 2.3 Why now

The owner expects 20+ scenarios, each with its own map ("very many"), and a campaign. The central gameplay "finally works", so the moment before
the second scenario is the cheapest time for the large refactoring: with one scenario the coupling is still small and the goldens are fresh.
The AI is under active development by the owner and another agent, which is why the plan is built so that it **never touches `agents/`** and its
proofs do not depend on AI behaviour.

## 3. Goals, non-goals, constraints and principles

**Goals**

- A new scenario is **one file** (plus generated map data) and **one line in the catalog**: no engine change, no app code, no `pubspec.yaml` change.
- Scenarios reuse the free game's gameplay completely and differ in data only: map, factions, start research and era per faction, start buildings per scenario, start armies, start diplomacy, fixed/default/hidden setup options, presentation.
- **One start** for the free game and all scenarios, and **one setup screen**.
- Many maps without growing the program: maps are binary assets loaded by id, produced by one generic pipeline; the format has no size limit of its own (the engine's coordinate ceiling is the limit).
- Clean modularity: maps below the engine, scenarios above it, one-way imports enforced by tests; the central gameplay and the scenarios cleanly separated.
- Protect the free game: its behaviour, ids and checksums stay identical through the whole refactoring.

**Non-goals** (explicitly out of scope, so nobody has to ask)

- No bans (technologies, units, buildings), no scenario objectives, no time limits, no per-player defeat rules, no scoring change: victory, defeat and scoring are exactly those of the free game, permanently.
- No scripted events or timeline. No per-scenario units, buildings, tech tree or era table: they are central.
- No validation layer for scenario authors ("if I define it badly, so be it") and no limits on alliance size in the file.
- No change to the computer players (`agents/`) and no AI tuning. No change to `tool/train_es.dart` and `tool/saves/*`.
- No migration or compatibility for old saves and replays of the test phase.
- No work on the flat 2D map (`widgets/game_map.dart`, a relic that goes before release) and none on `ui_scene` (another developer's work; only its use of `TileMap` and `ExploredArea` is a contract).
- No performance work as a design criterion (slow, local AI play on a huge map is accepted), except the five engine items of 6.8 that a maximum-size map needs.
- The campaign itself, a central alliance-size setting, and multiplayer/backend are later (6.8).

**Hard constraints** (things that must stay true; each with its source)

| ID | Constraint | Source |
|---|---|---|
| C-01 | `packages/game_core/lib/src/agents/`, `tool/train_es.dart` and `tool/saves/*` are not changed. A scenario reaches the AI only through `GameState`. | Owner, 2026-12-19 |
| C-02 | The free game's behaviour is unchanged: `dart run tool/determinism_check.dart` (in `packages/game_core`) gives identical results before and after each pull request. | Owner, 2026-12-19 |
| C-03 | Nothing is implemented before the owner's explicit "Go". Plan, question, report; do not build blindly. | Owner, 2026-12-19 |
| C-04 | `GameState` gains optional fields only: `scenario` (D-20) and `aiStyles` (D-62); both are absent from the JSON when unset, so a game without them keeps its checksum. | This concept (D-20) |
| C-05 | The start is deterministic but **not pure**: ids come from the global `GameRng` stream, which the AI's code also draws from. The start must never run in an isolate or `compute` (the static `GameRng` state is per isolate). | Code (`models/game_rng.dart`), 2026-12-20 |
| C-06 | Coordinates per axis stay inside **[-16,383, 16,383]**: the AI packs positions as `(x + 16384) * 32768 + (y + 16384)` and is not changed. | Code (`TileMap._keyLimit`), C-01 |
| C-07 | `dart:io` must not be reachable from `package:game_core/game_core.dart` (the web build). File access for maps sits behind its own entry point. | Platform (web) |
| C-08 | Flutter asset folders are not recursive: each asset directory needs its own `pubspec.yaml` line, so map assets live in **one flat folder**. | Platform (Flutter) |
| C-09 | `game_core` declares Dart `>=3.0.0`: no extension types, no features above 3.0 in `game_core`. | Code (`pubspec.yaml`) |
| C-10 | Every pull request leaves the app compiling and its tests green; temporary shims bridge the renames (16). | Review (Fable), D-33 |
| C-11 | Git: development on branch `claude/vibrant-curie-9t4q7w`; pull requests through the REST API; the concept PR is not merged by the assistant. | Owner / repository rules |
| C-12 | Everything new is tested; DRY; small modules; one-way dependencies. | Owner (coding practice) |
| C-13 | `TileType` has four kinds (grass, water, mountain, forest) and is read in 49 files of `lib`, 8 of them under the frozen `agents/`. A scenario never adds a terrain kind and this concept adds none; if the owner introduces a new kind it is introduced centrally for the whole game (D-61), and what that means for the AI and the trained network is then the owner's call. | Code (`models/map/tile.dart:6-11`), C-01 |
| C-14 | The engine (models, rules, commands, agents and the engine-side services) is already one connected import block (2.1). This concept does not remove that; it keeps the world layer, the kit and the scenarios out of it. | Code, 2026-12-20 |

**Guiding principles** (the few rules that keep the design coherent when details change)

1. **The variation ladder.** A scenario uses the cheapest mechanism that works: (1) the *initial state* (map, players, diplomacy, researched technologies and with them the era, cities, buildings, units, resources): no engine change; (2) the existing *setup options*; (3) only if neither is enough, a small additive mechanism, decided with the owner. No field without an existing mechanism behind it (no god config).
2. **One file per scenario.** One immutable value (a top-level `final`, not `const`), const-constructible `Equatable` sections, one top-level `copyWith`; strings are plain strings.
3. **The AI invariant.** No file under `agents/` changes. Hooks that read `GameState.scenario` are one null check.
4. **A Riverpod-free, deterministic start**, with the id stream pinned by tests (`GameRng.idCalls`, plus a probe of `GameRng.misc`), and order that is load-bearing (so the start is not a generic step pipeline).
5. **Layering.** world (imports nothing of the engine) -> maps -> the **engine block** (models, rules, commands, agents and the engine-side services; one connected block today) -> kit -> adapter (the façade) -> scenarios -> app; maps are a layer **below** `TileMap`, scenarios a layer **above** the engine; the engine block never reaches the kit except through one recorded, frozen edge (`agents/neural` -> the façade).
6. **One vocabulary.** *Region* (an area on the raster), *Faction* (a playable side, a string id), *Player* (the runtime entity). `Nation*` is retired.
7. **Generic UI.** Setup, menu and briefing are driven by the scenario value; a scenario ships data, not widgets.
8. **Differential proof over pinned numbers.** A refactoring of the start is proven against a frozen copy of the old start in the same commit, not against hashes that the next AI change moves.
9. **Do not over-engineer.** Simple first; extension points only where a second user exists or is certain (20+ scenarios make the start abstractions pay).

## 4. Requirements

| ID | Requirement | Priority | Source / decision |
|---|---|---|---|
| R-01 | A scenario is defined by one file (one immutable value) and registered by one line in a catalog. | MUST | D-10 |
| R-02 | The free game starts through the same `ScenarioStart` as `Scenario.free`; behaviour, unit/building/city ids, `GameRng` streams and checksums are identical to today's. | MUST | D-16, C-02 |
| R-03 | A scenario can set, per faction: start research (and so the era), start buildings and cities, start armies and fleets, resources; and per scenario: start diplomacy (alliances and wars of any size), fixed/default/hidden setup options. | MUST | D-01, D-11, D-07 |
| R-04 | No bans, objectives, time limits, per-player defeat rules or scripted events exist; victory, defeat and scoring are the free game's. | MUST | D-03, D-08 |
| R-05 | The `ScenarioState` (id, region layer id, faction of each player) is stored in the save; the scenario definition is never saved. | MUST | D-20 |
| R-06 | The display identifies factions by id (`factionOf`), not by name or position. | MUST | Problem 2.2 |
| R-07 | Maps (terrain) and region layers (borders, start sites) are binary, self-describing assets loaded by id on demand; no map is Dart source. | MUST | D-25 |
| R-08 | One generic pipeline makes every map file from one small config per terrain map and per region layer; Europe is config no. 1 and its decoded rasters and site lists are identical to today's. | MUST | D-25 |
| R-09 | `InitGameForGuiService`, its four methods' signatures and its provider keep working for the AI trainer, tests and tools. | MUST | C-01, D-26 |
| R-10 | `ScenarioStart.build` returns the game state **and the AI profile table and a camera focus**; `notifier.adoptGame` installs them exactly and clears stale profiles. | MUST | D-28 |
| R-11 | One setup screen serves the free game, scenarios and the must-answer variant; fixed options are read-only, hidden ones not shown, not-applicable ones derived. | MUST | D-17, D-29 |
| R-12 | Real city names come from the region layer the game was started with, not from a Europe constant. | MUST | D-30 |
| R-13 | Import rules are enforced by a transitive-closure test with the frozen façade edge cut and an allowlist of today's internal edges that can only shrink; no file under `lib/src` imports the public barrel. | MUST | D-31, D-49 |
| R-14 | The format has no size limit of its own; the engine ceiling (C-06) is the only one. The catalog smoke test checks that each map's frame is inside it. | SHOULD | D-09 |
| R-15 | A scenario can reuse another scenario's terrain with its own region layer (medieval Europe on the Europe map). | MUST | D-25 |
| R-16 | Every play style and level chosen at the start reaches the orchestrator (the profile table), including for the free game. | MUST | D-28 |
| R-17 | The start screen keeps its two buttons (New free game, Scenario Game); the scenario menu is built from the catalog and grouped. | SHOULD | D-17 |
| R-18 | A campaign is one file (`Campaign(id, nodes)`), progress stored by the app. | MAY (later) | 6.8 |
| R-19 | A faction is a value with id, name, colour, regions (possibly none), a profile, an optional AI level and a `playable` flag; peoples, tribes and dynasties need no modern country. | MUST | D-42 |
| R-20 | A faction's start is a list of what it holds: cities from explicit sites (0..n) with a city preset (a village preset included), settlers, units or fleets at sites or coordinates. No capital is required. | MUST | D-42 |
| R-21 | The map pipeline reads several kinds of source (Natural Earth, hand-made GeoJSON, a hand-painted region image with a colour table, explicit hand-placed sites); geographic fields (projection, lon/lat) and `strength` are optional. | SHOULD | D-43 |
| R-22 | A region layer may carry a name pool for cities founded later; the scenario names the noun the UI uses for a faction ("nation", "people", "dynasty"); the faction list follows the scenario file's order. | SHOULD | D-44 |
| R-23 | A scenario file may set the alliance limit (`allianceLimit`, default 3); the free game keeps 3. | MUST | D-63 |
| R-24 | The AI play styles chosen at the start are saved in the game (optional `aiStyles`) and restored on load. | SHOULD | D-62 |

Non-functional requirements:

| ID | Requirement | Priority |
|---|---|---|
| N-01 | **Determinism**: the same `(scenario, setup, worldSeed)` gives the same state; the id stream and the `GameRng.misc` stream after the start equal the legacy start's for the free game and Europe. | MUST |
| N-02 | **Saves**: old saves may break; free-game saves and `tool/saves/*` still load because the new field is optional. No version bookkeeping. | MUST |
| N-03 | **Web**: no `dart:io` in `game_core.dart`; maps are fetched on demand; the start shows progress before its synchronous build; asset paths proven on the web release build. | MUST |
| N-04 | **Mobile**: Android and iOS bundle every asset; the bundle budget has a decision point (6.3). | SHOULD |
| N-05 | **Performance**: not a design criterion; the free game's start time must not get noticeably worse (measured in PR 4). | SHOULD |
| N-06 | **Testability**: every central table, step, codec and screen has tests; scenarios are tested by one parametrised catalog smoke test. | MUST |
| N-07 | **Accessibility / phones**: the setup screen and menu work on phone widths (as the existing screens do). | SHOULD |
| N-08 | **New-game detection**: an explicit game generation (`gameGenerationProvider`, raised by `adoptGame`, D-66) replaces the screens' state-sequence heuristic (done in PR 4b, D-77); `adoptGame` still emits the empty state first for a start (the autopilot hub needs it). | MUST |

## 5. Glossary

| Term | Meaning in this concept |
|---|---|
| **Free game** | The endless game with a random world and no scenario. Starts as `Scenario.free`. |
| **Scenario** | One immutable value in one file: map ids, factions, start profile, setup policy, start diplomacy, presentation. |
| **`Scenario.free`** | The free game as data (generated world, circle start, rivals from the setup). Never in the catalog and never stored in `ScenarioState`. |
| **Catalog** | `ScenarioCatalog`: an immutable list of scenarios (the order is the menu order), exposed through a Riverpod provider. |
| **Faction** | A side of a scenario: a value with a string id (`'DEU'`, `'HRE'`), name, colour, regions (none, one or many), a start profile, an optional AI level and a `playable` flag. Stored per player in `ScenarioState.factionOf`. |
| **Region** | An area on the region layer's raster, with an explicit id (16-bit capable). Replaces "nation" for the map data. |
| **Terrain map** | Geography: terrain raster, relief, frame, km per tile, optional gazetteer. Shared by every scenario on the same land. Id such as `europe`. |
| **Region layer** | Politics on a terrain map: border raster, region table, start sites, optional name overrides. Same frame and resolution as its terrain, bound to one terrain id. Id such as `europe_modern`. |
| **Start data (bulk)** | Hundreds of historical armies, fleets, cities with coordinates: a data file next to the region layer, never Dart. |
| **`WorldSource`** | Base class in `world/` that a `TileMap` reads: `kindAt(x, y)` plus nullable capabilities (`frame`, `relief`). |
| **`WorldCatalog`** | Process-wide registry of loaded terrain maps and region layers: `layer`, `ensureLoaded` (async, before a start or a load); the built-in maps are reached through `Maps.worldOf`. |
| **`StartKind`** | Sealed type of how a game starts: `CircleStart` (generated world, settlers on a circle) or `SiteStart` (fixed map, cities and buildings at sites). |
| **`StartPlan`** | A resolved, UI-free description of one start: seats (human/AI, level, play style), kind, options, world seed. Built by `Scenario.resolve(setup)` or directly by a façade method. |
| **`StartedGame`** | The result of a start: `GameState` + AI profile table + camera focus; lives in `models/game/` so the engine (the notifier) can name it. |
| **`Seat`** | One player of a `StartPlan` (human or AI, level, play style); the one representation behind today's `PlayerConfig`, `GameSetup.levels/styles` and the façade parameters. |
| **`ScenarioStart`** | The central, Riverpod-free start function `build(scenario, setup, {worldSeed})`. |
| **`StartSteps`** | The small ordered steps shared by all starts (players, handicap, options, current player, camera). |
| **Façade** | `InitGameForGuiService`: keeps its provider and the four synchronous methods; each builds a `StartPlan` and delegates. |
| **`SetupPolicy`** | `preset: GameSetup` + `fixed` and `hidden` option sets + `enforce(GameSetup)`. The free game's policy fixes nothing. |
| **`StartProfile`** | Era, city preset, resource scaling, ... for a scenario's default and for a faction override; `over(base)` merges. |
| **Era preset** | A central table: "start in era III" = a set of researched technologies closed under `requires`. |
| **City preset** | A central table of which buildings a start city of a level and role gets (today's `buildUp` is `CityPreset.modern`). |
| **`ScenarioState`** | The new `GameState` field for scenarios: scenario id, region layer id, `factionOf` (player id to faction id), optional `allianceLimit`. |
| **`FactionTerritory`** | One region-to-faction lookup built once; used by the start and by `FactionView`. |
| **`FactionView`** | The display's view of a scenario's factions (colours, label anchors, counts); replaces `NationView`. |
| **`GameStarter`** | The single owner of "start a game", **in `game_core`** (it runs in a backend too): ensure the maps are loaded through the injected loader, build, adopt (which raises the game generation), typed outcome with the focus; in-flight guard. The UI-side reactions stay in the app. |
| **Game generation** | `gameGenerationProvider`: an int in `game_core` (not in `GameState`) that `adoptGame` raises; the screens listen to it to reset the explored area, autosaver, recording session and zoom. |
| **`adoptGame`** | The one way a game enters the notifier (start, load, replay): resets the orchestrator, installs profiles, sets the state. |
| **Legacy oracle** | A test-only frozen copy of today's free start and Europe start, kept until PR 4 is merged; new starts are compared against it. Deleted in PR 4b (D-77). |
| **World fingerprint** | A hash over `kindAt`, region index, relief and `getTileAt` over a map's frame for two seeds: the proof that a raster decode did not change. |
| **Phase M** | The map phase: binary codec, assets folder, generic pipeline, Europe as config no. 1. |
| **Go** | The owner's explicit approval to implement; recorded in section 16. |

## 6. The concept

### 6.1 Overview

**Two paths, one start.** The player chooses either *New free game* or *Scenario Game*. Both open the same setup screen, both end in the
same function, `ScenarioStart.build(scenario, setup, worldSeed)`, and both hand the result to the same `adoptGame`. What differs is the **data**
that is passed in (diagram in 12.1):

| | a) Scenario (for example Europe 2020) | b) Free game (endless) |
|---|---|---|
| World | a fixed map, loaded by id (`mapId`, `regions`) | generated from the random world seed |
| Players | one per faction; the player picks a faction, the rest are AI | the human plus n rivals from the setup (level and play style per rival) |
| Placement | cities and buildings at the region layer's start sites (`SiteStart`) | one settler per player on a circle (`CircleStart`) |
| Setup screen | fixed options read-only, hidden ones not shown | nothing fixed or hidden (`SetupPolicy.free`) |
| `GameState.scenario` | set (`ScenarioState`) | `null` (so the free game's checksums do not move) |
| After the start | the central gameplay: rules, AI, combat, research, economy, scoring, victory | identical |

**What a scenario file looks like** (illustrative; the exact shape is fixed in PR 3b and 8):

```dart
// scenarios/europe_medieval/europe_medieval.dart  -- the ONLY file that says what this scenario is
final europeMedieval = Scenario(
  id: 'europe_medieval', title: 'Europe, Middle Ages', blurb: '...', group: 'Middle Ages',
  start: SiteStart(                                  // a StartKind: fixed map, cities at sites
    mapId: 'europe',                                 // the terrain map (an asset, loaded on demand)
    regions: 'europe_modern',                        // the region layer (an asset): borders, region ids, start sites
    factions: [                                      // a Faction is a value: id, name, colour, regions, profile ...
      Faction('HRE', name: 'Holy Roman Empire', colour: 0xFFC9A96A, regions: ['DEU', 'AUT', 'CZE']),
      Faction('FRA', name: 'France', colour: 0xFF4A6FA5, regions: ['FRA']),
      Faction('TUR', name: 'Ottomans', colour: 0xFF8A3B3B, regions: ['TUR'], profile: StartProfile(era: 3)),
    ],                                               // ... Factions.perRegion(layer) derives one per region; a faction may have no region
    defaultFaction: 'FRA',
  ),
  setup: SetupPolicy(                                // GameSetup stays THE value carrier; the file only constrains it
    preset: GameSetup(citySpacing: CitySpacing.normal, events: EventFrequency.low),
    fixed: {SetupOption.fog, SetupOption.diplomacy}, // value is set, shown read-only
  ),                                                 // opponents / distance are hidden by the SiteStart itself
  profile: StartProfile(era: 2, cities: CityPreset.medieval, resourcesPerExtraCity: 0.5),  // defaults; a faction's profile merges over it
  alliances: [Alliance(['FRA', 'ESP', 'PRT'])],      // any number of members
  wars: [],
);
// variants are copyWith:  gaul58 = romeBase.copyWith(profile: ...)
```

The free game is the same type: `Scenario.free = Scenario(id: 'free', start: CircleStart(), setup: SetupPolicy.free)`.

**What a scenario is not.** It does not add units, buildings or technologies, ban anything, change victory or scoring, or run scripts. If something
cannot be expressed as an initial state or an existing setup option, it is a central change decided with the owner (the variation ladder, principle 1).

### 6.2 Rules

**6.2.1 Start research and era (per faction).** A player's era is **derived** from its completed technologies (`EraRules.eraOf`: the highest era whose
unlocking is met, 60 % of the era plus its key technology). So a seeded set of technologies *is* the era, and everything that depends on the era works as in
the free game (cost factors, catch-up, the defence of the one behind, technology trade, the AI's reading of the research).

- `ScenarioStart` builds once per faction `PlayerResearch(completed: preset, giftEra: startEra)` (not a `grant` per technology: it copies the sets every call). `giftEra` must be the start era, else `MasteryRules.settleGifts` gives a faction seeded into era IV three free mastery levels at the end of round 1.
- Start units are created **after the seed through `ResearchRules.shapeNewUnit`** (`grant` only upgrades units that already exist).
- **Era presets** are a central table (DRY): "start in era III" = all technologies of the lower eras (the unlock test counts all technologies of the previous era, unimplemented ones too: same denominator) plus the start era's share in tree order, closed under `requires`, the key technology always included. The free game has no such option (everyone starts in era I); the presets change nothing there.
- Existing rules a scenario simply inherits: catch-up (30 % faster on what a visible rival knows, 50 % on what an ally knows), the defence of the one behind (up to +3 in its own city area per era behind), the AI buys technologies from those ahead, the AI turns to sea and air from 40 technologies, the score counts research (15 per technology + 50 per era). Everyone is scored the same, so no scoring change.
- **No validation layer for scenario authors.** Tests exist only for **our own central tables**: every era preset is closed under `requires` and `EraRules.eraOf` of a preset equals its era.

**6.2.2 Start buildings and cities (per faction).** Which buildings a start city has differs per scenario: a medieval start has, say, three libraries (and a university) among
its cities, so a faction is in the Middle Ages by its research *and* by its buildings. The kit has a central table of **city presets** (which buildings a start city of a given level
and role gets; today's `buildUp` becomes its first row, `CityPreset.modern`) and a scenario or a faction picks another preset. **The existing library rule is kept on purpose**:
`ResearchRules.advance` forgets all completed research of a player without a library at the end of every round (`canTrain` / `canBuild` read `completed` only). A seeded faction lives with
its libraries; if the last one is destroyed it falls back in research ("c'est la vie", owner). A scenario that seeds research should give the faction its libraries (and a university if it should
go on researching), else the seed is forgotten at the end of round 1: that is the author's business, nothing checks it.

**6.2.3 Start diplomacy.** `Alliance([...])` with **any number of members** and `War([...])`, written into the start state for **all pairs** (`Diplomacy.groupOf` is a player plus its direct
allies, not transitive). `Diplomacy.maxAlliance = 3` is enforced only when a pact is *proposed* (`diplomacy_rules.dart:181`, `:287`), not by data, so a larger start alliance is representable today.
The **alliance limit** defaults to 3 (`Diplomacy.maxAlliance`, read only by the two proposal checks and one HUD text; the AI never reads it) and each scenario file can set its own (`allianceLimit`, stored in `ScenarioState`, D-63); the free game keeps 3. Nothing else is validated or limited (6.6 lists the two caveats the author should know).

**6.2.4 Fixed, default and hidden setup options.** `SetupPolicy` = `preset` (a `GameSetup`) + `fixed` (value set, shown read-only) + `hidden` (not shown) sets over the setup options (fog of war, city
spacing, diplomacy mode, events, sky, AI level, start zoom, opponents, distance). **Not-applicable options are derived** from the start kind: a `SiteStart` hides opponents,
distance and world style by itself, so a scenario author never repeats them. `SetupOption` is an enhanced enum that carries the function that copies the option from one `GameSetup` to another,
so the `SetupOption` side of a new option is one enum line and one panel row. (The full cost today is about nine places: the `GameSetup` field, constructor, `copyWith`, `toJson`, `fromJson` and `props` in `game_setup.dart`, the `GameState` field, the notifier setter, the apply step and the panel row; the concept removes the duplicated apply code, see 6.11.) **`Scenario.resolve(setup)`, which every scenario start goes through, calls `policy.enforce(setup)` as its first line** (tools, tests and a stale remembered setup bypass the screen).
Two remappings of today's `GameSetup` stay: the AI level of a scenario is `levels[0]` for all computer players, and "start zoom" is the relabelled `mapSize`.

**6.2.5 Presentation.** Title, blurb, group, briefing, colours: plain strings (no localisation exists). Units are not renamed.

**6.2.6 Unchanged central rules.** Victory (last player or alliance standing, `allianceEndsGame`), defeat, eliminations, scoring, research, economy, combat, diplomacy, events and the AI
levels are those of the free game for every scenario, permanently. Neutral land stays free land (as in Europe 2020 today).

**6.2.7 What a faction starts with (a list of holdings).** Europe 2020 starts with cities at sites, a settler at the capital and a build-up. Historical starts differ (a people with villages only, colonists arriving by ship, nomads), so a faction's start is **a list of what it holds**, built from the existing start steps and not from a new mechanism:
- **cities from explicit, ordered sites** (0..n) with a city preset; a **village preset** (level 1-2, no build-up) is one more row of the central `CityPreset` table; the capital is only the first site, **no capital is required**;
- **settlers, units or fleets at named sites or coordinates** (the bulk start data already holds units and fleets with coordinates); a faction with no region (colonists landing from the sea) starts only from these;
- an optional **per-faction AI level** and a **`playable` flag** (an AI-only empire is not offered to the player).
Two peoples on one land is not representable on one raster (one region id per tile): give them separate regions or a shared free region.

### 6.3 Numbers and tuning values

| Quantity | Value | Source |
|---|---|---|
| Coordinate range per axis (engine ceiling) | [-16,383, 16,383] = 32,767 tiles | `TileMap._keyLimit`; AI key packing ([`analysis/scale_numbers.py`](analysis/scale_numbers.py)) |
| Whole Earth at that width | about 1.22 km per tile; 32,767 x 16,383 = 536,821,761 tiles | `scale_numbers.py` |
| Whole Earth at Europe's 8 km per tile | about 5,009 x 2,500 tiles; 23.9 MiB as a dense two-byte raster | `scale_numbers.py` |
| Dense raster at the ceiling (32,767 squared) | 2,047.9 MiB: why the format is chunked | `scale_numbers.py` |
| Europe today | 592 x 517 tiles (`europeWidth`, `europeHeight`), 8 km per tile | `models/map/europe_data.dart:8-9` |
| `TileMap.isValidPosition` | +-1,000 today; must come from the world's frame (6.8) | `tile_map.dart:104-106` |
| Raster chunk size | 256 x 256, RLE-compressed (proposal) | this concept |
| Decoded chunk cache | 64 chunks = 8 MiB (proposal) | this concept |
| Map asset budget | about 5 MB per map compressed (proposal) | this concept |
| Decision point for downloads / Git LFS | total assets above 50 MB (proposal) | this concept |
| Start cities per Europe nation **besides the capital** (GDP tiers; the start founds 1 + this many, `europe_nation.dart:22-24`, `europe_start_service.dart:94`) | 8 / 7 / 6 / 5 by strength: `CityCount.byStrength(tiers: [(1000000, 8), (250000, 7), (50000, 6)], otherwise: 5)` must reproduce today's counts; the differential test proves it | `europe_start_service.dart`, PR 3b |
| Start-up cost of a Europe start | about 0.2-0.6 s synchronous on the web | measured earlier in the Europe work; re-measure in PR 3b (not re-verified for this concept) |
| Alliance limit | `Diplomacy.maxAlliance = 3` (AI training), `allianceRounds = 15` | `rules/diplomacy_rules.dart` |

### 6.4 User interface and interaction

- **The start screen keeps its two buttons** (New free game, Scenario Game); both open the **one `GameSetupScreen`**. Scenarios are listed in a menu built from the catalog, grouped by `group` (an era or theme); the order of the catalog list is the order of the menu; the thumbnail is the region layer's `preview.png`.
- **`GameSetupScreen`** (StatefulWidget holding the draft as local state, no provider) has: a **"who plays" slot** (an exhaustive `switch` over the start kind: for `CircleStart` the rivals list with level and play style per rival plus start distance; for `SiteStart` the faction list in the scenario file's order, grouped by `group` or alliance, without the factions marked `playable: false`, plus one AI level or the per-faction AI level the file gives), the shared stateless **`GameOptionsPanel`** (driven by the derived option list; `fixed` read-only, `hidden` not shown), one summary and one Start button. Parameters: `scenario` (policy), `cancellable` (false = the must-answer variant, a page with `PopScope(canPop: false)`, not a third dialog layout) and `runningRound` (the "running game ends" warning). It replaces `NewGameScreen` (609 lines), `NewGameDialog` (280) and `EuropeSetupScreen` (263) and removes their duplicated `_Seg`, `_panel`, `_label` and every option twice. Remembered setups stay per scenario id (`'free'` keeps today's key); `SettingsService.loadSetup(Scenario)` = `scenario.setup.preset` + `defaultFaction`, with `enforce` applied to what was stored; an unknown remembered faction falls back to the default.
- **`GameStarter`** (in `game_core`, D-65) is the single owner of "start a game": ensure the maps are loaded (`await WorldCatalog.ensureLoaded` through the injected `MapBytesLoader`), report the phase through an optional async hook so that the app can paint progress **before** the synchronous build (the web start blocks for 0.2-0.6 s), build, `adoptGame` (which raises the game generation) and return a typed outcome with the camera focus and the start zoom. **The app reacts to the game generation** (D-66): it resets the explored area, the autosaver, the `RecordingSession` and the zoom; that UI-side code stays in the app. It has an in-flight guard (a double tap starts one game) and a typed outcome instead of `bool`. It folds the start call sites of `start_flow.dart`, `game_screen.dart` (two) and `game_3d_screen.dart`, which today each repeat "find the first unit, jump, `setZoom`" (that is why "start zoom" has no effect from the start screen today).
- **`GameStarter.load(json)`** (the app's `SaveGameService` reads the storage and hands over the JSON) is the same owner for loading: peek the map and layer ids, `ensureLoaded`, `adoptGame` with profiles derived from `aiLevels`, the post-load steps (`firstSteps.loadedGame()`), and the loaded recording and explored area, which come back in the result instead of the static fields (`SaveGameService.pendingExplored`, `RecordingSave.pending`) and in three separate load sites (`start_flow.dart:55-57`, `ui3d/hud/save_load_3d.dart:131-138` and the in-game one).
- **Wording**: the scenario names the noun the UI uses for a faction (`factionNoun`: "nation", "people", "dynasty"); today's strings say "country / countries" (`europe_setup_screen.dart:79-80,132`).
- **Display modules** (`world_overview`, `mini_map_3d`, `world_image`, `game_map_3d`) receive a `FactionView?` / region layer as a parameter and know no scenario. `activeScenarioProvider` watches `gameStateProvider.select((s) => s.scenario?.id)`; `factionViewProvider` is a `Provider.family` by scenario id for the static tables (colours, label anchors, region to faction) with only the counts depending on the state. `ExploredArea.showWorld` reads `state.map.frame` (signature unchanged for `ui_scene`).
- Mockups are in section 7. The Europe display (country colours, labels, far zoom) is already merged and is not redesigned here.

### 6.5 Computer players and AI behaviour

- **The AI code does not change** (C-01). The scenario reaches it only through `GameState`: players, `aiLevels`, the world and the diplomacy.
- **Profiles are installed exactly** (R-10, R-16): the start returns a profile table (`playerId -> AiProfile`, including a play style `fixedDoctrine` and the handicap) and `adoptGame` installs it in the orchestrator through the **turn service** (`_turnService.setAiProfile(<current default>)`, which clears the per-player profiles, the applied levels and the agents and keeps the default, then `_turnService.setAiPlayerProfile` per seat). It must **not** use the notifier's `setAiProfile`: that one also rewrites `aiLevels` for every AI player and records them (`game_state_notifier.dart:82-90`), which would change the JSON of AI-test games. `aiLevels` is already part of the started state. The `StartPlan` carries the **default profile** (`defaultProfile`, read once by the adapter from `aiProfile`), because today's free start reads the handicap through `aiProfileOf`, which falls back to the orchestrator's mutable default (`init_game_for_gui_service.dart:~258`; `game_screen.dart:671` changes it between games). No `agents/` change. The UI reads `aiProfileOf` before round 1 (level label in `game_screen.dart`, the diplomacy memory in `diplomacy_3d.dart`), so profiles are applied eagerly, not lazily by the orchestrator in round 1.
- **Level resolution is one function** (`AiSeat.resolve(level, style)`, in the kit's `scenario/start/`, not in `agents/`) replacing six copies. Today's differing fallback is preserved: an unknown or unavailable level in the free game keeps the orchestrator default (no `aiLevels` entry); Europe falls back to Easy (`europe_start_service.dart:79-80`). Re-baselining that would be a deliberate, separate decision (Q-08).
- **Handicap**: `AiHandicap.applyAtStart` runs inside the start from the profile table, not from `notifier.aiProfileOf`.
- **No bans** means a Caesar-start faction or AI can still research an air force; the AI turns to sea and air from 40 technologies as in the free game.
- **Large maps**: AI searches are capped (the path finder searches a 256-tile window with a node cap `_packedLimit = 32000`), so on a huge map the AI acts locally. Accepted (D-09).

### 6.6 Special cases and edge cases

- **A start alliance must not contain all players**: the game would end at round 2 (`allianceEndsGame`). A start bloc can be left from round 16 (`allianceRounds = 15`). Not validated; the author's business.
- **A seeded faction without a library** forgets its research at the end of round 1 (6.2.2).
- **Scenario id vs map id.** The real city names no longer depend on `map.scenario == 'europe'`; they come from the region layer id in `ScenarioState.regions`. If a scenario's map id and layer id differ from today's constants, names still resolve.
- **Medieval Europe on terrain `europe`** uses its own region layer, so it must show its own names (a test with a fixture layer proves it, 17), not modern names.
- **A loaded game** needs its map **and** its region layer: `SaveGameService.loadGame` peeks the ids and `ensureLoaded` both before `GameState.fromJson`; replays call it too (`GameRecorder` replay is synchronous).
- **`GameRng` order is load-bearing**: any reordering inside a start shifts unit ids and the `misc` stream (the circle placement draws from `GameRng.misc`). Pinned per kind (as read by the final reviewer; the legacy oracle is authoritative): free = world style, players with their profiles interleaved, current player, settlers on the circle, handicap, options; Europe = per nation cities, settler, resources; then iron for all; build-up; handicap; camera; options. A probe of `GameRng.misc` after the start is part of the differential test.
- **Starting twice in one container** must equal a fresh start (stale orchestrator state, B1); a test starts B after A and compares to a fresh B.
- **Play styles are not saved** today (no `fixedDoctrine` in any JSON), so a loaded game loses them. Decided (D-62): an optional `GameState.aiStyles`, written only when a style was chosen; `adoptGame` on load rebuilds the profile from `aiLevels` + `aiStyles`.
- **Grouped factions** (`Factions.grouped`) need "region belongs to faction" instead of region equality (today in seven places of the Europe start and in the display): one `FactionTerritory` lookup serves both.
- **New-game detection.** The screens used to recognise a new game from the state sequence (turn goes down, player count changes, static hand-over flags; 2.1). **An explicit game generation replaces that now (D-66):** `adoptGame` raises `gameGenerationProvider` (an int in `game_core`, not part of `GameState`) and both screens listen to it. Both screens listen to it since PR 4b (D-77); a start still emits `GameState.empty()` first because the autopilot hub tells a restart of the same players by the number of players.
- **Terrain kinds.** A scenario cannot add a terrain kind (C-13): jungle, desert, steppe and ice are shown as grass or forest. The raster may later carry an optional vegetation layer (forest / open land) that uses the existing kinds (6.8); `world_image.dart` packs the tile type into two bits (`WorldImage.colors[TileType.values[(k >> 1) & 3]]`, line 159), another reason a fifth kind is a central change.
- **Overlapping regions** are not representable (one region id per tile); **a faction without a region** needs a label anchor from its first city or unit.
- **`Scenario.free` is never in the catalog and never in `ScenarioState`**; the free game's `GameState.scenario` stays `null`.
- **Neutral land** (a region not owned by any faction) stays free land; cities may be founded there as in the free game.
- **Territory and borders concept.** The [borders concept](../borders/ConceptBorder.md) derives territory from buildings; this concept's region layer is *start and display data* (colours, labels, start sites, names). They do not conflict: no rule reads the region layer during play. The rename (`nationIndexAt` to `RegionLayer.regionIndexAt`, `NationView` to `FactionView`) touches that concept's text (Q-12).

### 6.7 Comparison matrix

| | Today | With this concept |
|---|---|---|
| Add a scenario on an existing land | edit about 7 places in the engine and the app | one scenario file + one catalog line (+ a region layer config if the borders differ) |
| Add a scenario on a new land | as above + a new Europe-like generator | additionally one terrain config; no engine code |
| Starts | two implementations (free, Europe) plus 3 more free variants | one `ScenarioStart` (two kinds: circle, sites); one engine-level circle placement; the façade keeps the four methods |
| Faction identity | guessed from display name / position | stored: `ScenarioState.factionOf`; `FactionView` by id |
| Maps | generated Dart source, Europe-specific generator | binary self-describing assets by id, one generic pipeline |
| Region/border data | `europe_data.dart`, read by engine code | `RegionLayer` in `world/`, reached by id |
| Setup screens | three | one `GameSetupScreen` (+ one stateless `GameOptionsPanel`) |
| AI profile at start | free: set per rival; Europe: set; neither tested; stale profiles survive a new game | `StartedGame.profiles`, installed exactly by `adoptGame`, tested |
| Proof of the free start | `determinism_check` (uses `initAITestGame` only) | + differential oracle tests for every start variant, world fingerprint, a CI job that runs `flutter test` and the determinism check |
| `GameState` | no scenario info | one optional field `ScenarioState` (`null` in the free game) |

**Variation matrix** (what differs between scenarios; legend: **=** exists today and is enough, **+** a field of the scenario file, **!** a central engine change not specific to a scenario):

| Variation point | Europe 2020 | Medieval Europe | American Civil War | WW2 worldwide | WW1 Europe | Vietnam | Rome (Caesar) |
|---|---|---|---|---|---|---|---|
| Map and borders | = real raster, 8 km | + other borders | + states, rivers | + world map (maximum size, 6.8) | = other borders | + rivers (jungle is shown as forest: `TileType` has four kinds) | + Mediterranean |
| Factions (count, names, colours) | = 36 nations | + ~25 realms | + 2 sides, states | + ~20 powers | + 2 blocs | + 2 sides | + tribes, provinces |
| Start research and era, per faction | = none (era I) | + era II | + era IV | + era IV/V, per power | + era IV | + era V, per side | + era I/II |
| Start buildings and cities, per faction | = built up (`buildUp`) | + libraries, ... | + | + | + | + | + |
| Start armies, fleets | none | + | + | + | + | + | + |
| Start diplomacy | = peace | + | + war from turn 1 | + Axis / Allies | + Entente / Central | + war | + |
| Alliances of any size | - | + | + | ! | ! | + | + |
| Fixed / default / hidden options | = | + | + | + | + | + | + |
| Victory, defeat, scoring | = as free game | = | = | = | = | = | = |
| Units, buildings, tech tree | = central | = | = | = | = | = | = |
| Presentation | = | + | + | + | + | + | + |
| Campaign role | none | later | later | later | later | later | later |

### 6.8 Future scope (named, not forgotten)

1. **Alliance size**: part of the plan (6.2.3, D-63): configurable per scenario file, default 3, no global setting.
2. **Maximum-scale work items**: part of the plan, specified in 6.14 (stage 6, D-69). Summary (the engine can hold a 32,767-tile world only after these; checked against the code on 2026-12-20): (a) the map format becomes a **chunked, lazily decoded raster** (the dense two-byte grid would be 2 GiB); (b) *`TileMap.isValidPosition` takes its bound from the world's frame: moved into the world seam (6.10, PR 2) because any map wider than 2,001 tiles breaks the +-1,000 check and the Americas at 8 km per tile reach it; the generated world keeps +-1,000, so the free game does not change*; (c) the **world picture** (`WorldImage`, mini map, overview) is built straight from the raster at reduced resolution, never through `TileMap.getTile` whose cache has no limit (the 4,096 cap goes); (d) `ExploredArea` (key `(x + 5000) * 10001`) gets a 32,768-wide key and bit sets per chunk; (e) the camera's zoom floor (`IsoCamera.farMinZoom = 0.01`; a 32,767-tile world needs about 0.0005) is derived from the world size. Accepted as slow but working: the `TileMap` fast grid covers +-1,024 (beyond it an integer-keyed path, beyond +-16,383 a string path), the path finder searches a 256-tile window.
3. **Campaign**: far future (D-68), not part of the Go. Campaigns do not depend directly on each other; a carry-over is expressed like a scenario's start research (start profile data); progress would be stored by the app next to the settings.
4. **Neutral / passive factions**: free land stays (no passive AI level exists; war needs known players).
5. **A different tech tree or era table per scenario**: `TechTree.standard` and `EraRules.eras` are static and read in 3 places by the AI: not needed (start era and seeded research cover the ages).
6. **Scripted events (a timeline)**: do not exist and are not planned (owner).
7. **Save the AI play styles**: part of the plan (D-62, PR 3a).
8. **`SettingsService` as a `SetupStore` provider** keyed by scenario id (testable; campaign progress fits next to it).
9. **One `WorldPicture`** for `WorldOverview` and `MiniMap3D` (they duplicate the cache key, the 4,096 cap, the per-colour point batching, the nation tint and two terrain colour tables, `world_image.dart:60-185`, `mini_map_3d.dart:100-145`): done together with the `FactionView` migration in PR 5 (section 16). `ExploredArea` moves out of `widgets/mini_map.dart` into its own file with the relic clean-up (a contract of `ui_scene` and `ui3d`).
10. **Download on first use / Git LFS** once the assets pass the decision point (6.3).
11. **`ScenarioMeta` split** (id, title, blurb, group, preview separate from the start sections) if deferred loading of scenario bodies is ever needed: not now.
12. **Remove `Game3DScreen` or `GameScreen` duplication** once the role of the two screens is decided (Q-06).
13. **An optional vegetation layer in the terrain raster (not needed now, D-61)** (forest / open land from land-cover data, using the existing tile kinds) so that real maps need not take grass and forest from the seeded Earth generator; **no new terrain kinds** (C-13).
14. **An optional fixed `worldSeed` on a scenario** and an "outside the frame" kind (today everything outside the raster is sea) and a palette id per terrain map: only needed for invented worlds; parked (the owner will not build an invented world; Mars was a thought experiment).
15. **Clean up `GameSetup`**: `levels` means the rivals in the free game but `levels[0]` is the AI level of a scenario; `mapSize` is a UI zoom inside an engine value; `faction` has the same `copyWith`-cannot-clear flaw as `scenario`. A clear `aiLevel` field or a draft made of `Seat`s, and a sentinel in `copyWith`.

### 6.9 How to extend it later

- **A scenario on an existing land** (for example 1914 Europe on the `europe` terrain): a region layer config (if the borders differ) -> run the generator -> `scenarios/<id>/<id>.dart` -> one line in `scenarios/scenarios.dart`. No engine, app or `pubspec.yaml` change.
- **A scenario on a new land**: additionally a terrain config. A different resolution or a sub-frame is a **new terrain map id** (`"extends": "europe"` plus a frame or km override in its config). Never crop at runtime: tile coordinates are baked into saves, the AI's keys and `TileMap._cellSeed`.
- **A new unit, building or technology**: added centrally; it then exists in the free game and in every scenario. A scenario never adds one.
- **A new setup option**: the `GameSetup` field set (field, `copyWith`, JSON, `props`), one **pure apply function** for the option (the notifier setter delegates to it and `applySetupOptions` composes them), one `SetupOption` enum line (with its copy function) and one `GameOptionsPanel` row; `SetupPolicy` needs no change.
- **A people, tribe or dynasty**: a `Faction` value with its own name and colour, regions or none, and a list of what it holds at the start (6.2.7); no modern country is needed.
- **A new start step** (for example a new kind of start unit): a small file under `scenario/start/` called from `ScenarioStart` in its fixed order; its position in the id stream is pinned by the differential test.
- **A new city preset or era preset**: a row in the central table, with the table test (closed under `requires`, `eraOf` equals the era).
- **A campaign node**: `Campaign` nodes reference scenarios and may `copyWith` a variant.

### 6.10 Maps at scale (the owner expects 20+ scenarios, most with a map of their own)

**Three kinds of data, three owners.**

| Kind | What | Lives in | Shared? |
|---|---|---|---|
| **Terrain map** (geography) | terrain raster (sea / river / lake / ford / land), relief (mountains), frame, km per tile, the **gazetteer** (real places: name, position, population, capital flag) | `<mapId>.terrain.bin` | by every scenario on the same land (Europe 2020, medieval, WW1 share `europe`) |
| **Region layer** (politics) | border raster (region ids, 16-bit capable), region table (id, name, label anchor, colour hint, `strength`), the **start sites** (per region: capital, ordered sites, spares, the minimum gap; snapped onto the region's own land), optional per-scenario **name overrides** (Constantinople / Istanbul) and an optional **name pool** for cities founded later (instead of the English fallback pool of `city_area.dart`) | `<mapId>.<layerId>.regions.bin` | per scenario or date (modern borders, 1914, 1250) |
| **Start data** (bulk) | historical armies, fleets, start cities with coordinates | a **data file (binary or JSON) next to the region layer**, referenced by id, **never Dart** | per scenario |

A region layer has **exactly the terrain's frame and resolution** and is bound to one terrain map (its header holds the terrain id and hash). "One map per scenario" therefore costs one new region layer when the land exists and a terrain map only for a new land.
**`RegionLayer` lives in `world/`** (below the engine), because engine code that must run during play (`CityArea` names) reads it; the scenario only names it.

**Only ids are Dart; all bulk data is binary and self-describing.** A scenario names its map and layer by id (`mapId: 'europe'`, `regions: 'europe_1914'`). There is **no Dart `MapDef` and no separate manifest**: the binary header holds the schema version, frame, km per tile, content hash, the bound terrain id (layers), the config hash, the input hashes and the tool versions, so there is one source of truth. The catalog stays a handful of small values, so 20+ scenarios do not grow the bundle. Bytes come through `typedef MapBytesLoader = Future<Uint8List> Function(String assetKey)` (the app passes `rootBundle`; tools and tests a `FileMapLoader`, which resolves the folder through `Isolate.resolvePackageUri` and an environment override instead of walking up from `Directory.current`; it sits behind its own entry point `package:game_world/io.dart`, because a `dart:io` import reachable from the main entries breaks the web build).

**Asset location (open, Q-01).** One **flat** folder (`europe.terrain.bin`, `europe.europe_modern.regions.bin`, `europe.europe_modern.preview.png`) declared once in `pubspec.yaml`. The default is `flutter_app/assets/maps/` (package-local; the repository-root `../assets/images/` precedent is an empty folder and proves nothing). A **spike** on the web release build with a base href, on Android and on iOS decides before Phase M. The artefact version belongs in the **file name** (no cache busting is planned otherwise; the header hash covers integrity).

**One generic pipeline, configured by data.** `tool/scenario_maps/` replaces `tool/europe_map/build_europe.py` (which hard-codes the frame, projection centre, km per tile, the nation list, free land, straits, the start policy `GDP_TIERS` and the capital overrides). It stays **Python** (numpy and Pillow do the real work); Python emits raw arrays plus JSON and **one Dart packer** (the codec, encode and decode, with a round-trip test) writes the binary behind one wrapper command.
- `maps/<mapId>.json`: projection and centre, frame (lon/lat bounds) or `extends`, km per tile, which Natural Earth layers, elevation zoom, switches (relief, rivers, lakes), minimum land patch, straits to carve, free-land areas.
- `regions/<layerId>.json`: the border source (modern Natural Earth, a historical dataset for a year, or hand-made GeoJSON for what no dataset has: Roman provinces, the 1861 states), which polygons become which region, the merge rules (micro-states join the neighbour, Kosovo + Montenegro + North Macedonia, Russia out), free land, capital overrides and the site rules (`RESERVE`, `MIN_GAP`), a `strength` per region (for example GDP). The number of start sites per region is **region-config data** (for Europe what today's GDP tiers produce), so the site selection stays identical.
- **Start policy leaves the generator**: the scenario decides how many start cities a faction gets from `strength`; the region data carries enough ordered sites for any count.
- **Pinned and recorded**: the Natural Earth source is pinned to a commit (today `BASE` fetches `.../master/`, so the input hash check fails once upstream moves); Pillow and numpy in a `requirements.txt` (polygon rasterisation is not guaranteed stable across Pillow versions); the header records `schema: 1`.
- **Europe is config no. 1**, and the proof is "the decoded rasters and the site lists are identical to today's", not "the same file". Assets are **committed**; the pipeline is **not** run in CI (network, 11 MB of elevation tiles, pinning).

**Loading seams (contracts, all fixed in PR 2).** `WorldCatalog` is process-wide and holds only the **loaded asset maps**. The **built-in maps** (Europe's interim Dart data) are a plain table in `maps/` (above `world/`, imports it, below the engine), and the engine reaches both through one plain function, `Maps.worldOf(mapId)`: the built-in table first, then the catalog. So `world/` never imports a map, and there is **no registration order** for built-in maps (a registry that someone must fill before the first `TileMap.fromJson` would be an implicit init-order dependency in the app, about 40 tools, the tests and `backend_service`). One accessor, `GameState.regionLayer`, serves `CityArea`, the start and `FactionView` instead of three global lookups. `Maps.worldOf` on an unloaded asset map throws a typed `MapNotLoadedError` (never a silent fallback); `ensureLoaded(mapId, layerId)` is async and **memoised** (two callers share one load). Who calls it: the start adapter (`GameStarter`), `SaveGameService.loadGame` before `GameState.fromJson` (it peeks the map and layer ids), tools and tests (`FileMapLoader`), and any replay caller. `TileMap.fromJson` stays synchronous.
**A tiny binary fixture** (64 x 64 map and layer in `test/fixtures`) runs through the real codec and loader from PR 2 on, so the binary and async path is exercised before Phase M.

**Input adapters, not only Natural Earth.** The pipeline's steps (rasterise, relief, sites, preview, hashes) are shared; the **inputs** are adapters that emit the same raw arrays to the one Dart packer: Natural Earth, hand-made GeoJSON, a **hand-painted region image** (a PNG of region colours over the same frame plus a colour-to-region table; the natural tool for tribes and fuzzy historical borders), **explicit, ordered, named sites per region** (Tenochtitlan, Chang'an) as a first-class input next to the generated ones, and a baked procedural seed. Longitude/latitude, the projection and `strength` (GDP) become optional config fields, not header requirements; today's `build_europe.py` is Earth-bound at every step (`LON0, LAT0` line 73, `FRAME` line 76, `laea()` lines 150-191, `GDP_TIERS` line 82, `NATIONS` line 88).

**Map frame and size.** `TileMap.isValidPosition` takes its bound from the world's frame in the world seam (PR 2); the generated world keeps +-1,000.

**The menu and the catalog with 20+ entries.** `Scenario.group` is the only addition for the menu; the list order in `scenarios.dart` is the order (no `order` field). One **catalog smoke test**, parametrised over the catalog: every referenced map and layer exists and decodes, the layer's bound terrain id matches the scenario's map, the header hash verifies, the frame is inside the engine ceiling. It tests our own build, not authors. **CI:** `tests.yml` triggers only on `packages/game_core/**`; add `flutter_app/assets/maps/**` (or the chosen folder) and `tool/scenario_maps/**`, and make `deploy-pages.yml` trigger on map assets too.

### 6.11 The start in detail

**Why the free start must be modelled too.** The first plan modelled only `initSinglePlayerGame`. The free start has four public entry points; the AI trainer, the tools and tests (39 files in all) call `initAITestGame`, and the regression proof `determinism_check` uses it. A start that replaces only `initSinglePlayerGame` would leave the regression proof guarding the old path.

**Types** (illustrative):

```dart
sealed class StartKind { }                 // how a game starts
final class CircleStart extends StartKind { }                          // generated world, one settler per player on a circle
final class SiteStart  extends StartKind { mapId, regions, factions, defaultFaction }   // fixed map, cities and buildings at sites

final class StartPlan {                    // resolved, UI-free; built by Scenario.resolve(setup) or by a StartPlan.circle(...) factory in a façade method
  final StartKind kind; final List<Seat> seats; final StartOptions options; final AiProfile defaultProfile; final int distanceRadius; ...
}
final class StartedGame { final GameState state; final Map<String, AiProfile> profiles; final Position? focus; }   // lives in models/game/

abstract final class ScenarioStart {
  static StartedGame build(StartPlan plan, {required int worldSeed});   // the ONE entry; plan = scenario.resolve(setup) or a StartPlan.circle(...) from a façade method
}
```

**The façade stays.** `InitGameForGuiService` keeps its provider, its file path (the frozen AI trainer imports it) and the signatures of `initSinglePlayerGame`, `initAITestGame`, `initCustomGame` (and returns `bool`); each builds a `StartPlan`, calls `ScenarioStart.build(plan)` and `adoptGame`. `initMultiPlayerGame` has no caller (README text only) and goes. The mutable `_spawnRadius` field disappears (the radius is part of the plan). `StartDistance` stays in `models/game/game_setup.dart` (imported by the AI trainer). **One engine-level function** `placeSettlerCircle(state, ids, radius, rng)` (in `rules/start/`, below the kit) is the circle placement for all circle variants; the walkable-region key `(x+100000)*200001`, today triplicated in the init service, is merged into it. The façade is **synchronous**; the async variant is a **new** method used by `GameStarter`.

**Where each side effect of today's `EuropeStartService.start` belongs:**

| Side effect | Where |
|---|---|
| `policy.enforce(setup)` (inside `Scenario.resolve`, first line), the map (`TileMap(seed, mapId)`), players (`PlayerManager.addHumanPlayer/addAIPlayer` directly), ids and names | core (`ScenarioStart`) |
| `aiLevels`; the handicap via `AiDifficulty.byName(...).profile.handicap` + `AiHandicap.applyAtStart`, from the profile table | core |
| `currentPlayerId`; city founding, build-up, iron overrides (`map.withTiles`); the camera focus; research seed, units, relations | core |
| fog, city gap, deep diplomacy, events, sky as plain fields: **one mandatory `applySetupOptions(GameState, GameSetup)`** (today duplicated at `init_game_for_gui_service.dart:77-81` and `europe_start_service.dart:124-128`, and again as six notifier setters used by the tools: each setter delegates to **one pure apply function per option**, and `applySetupOptions` is the composition of those functions); `ScenarioState` | core |
| `GameRng.nextWorldSeed()`; `notifier.adoptGame(StartedGame)`; `await WorldCatalog.ensureLoaded` for fixed maps; try/catch to a typed outcome | adapter (`GameStarter`) |

**`adoptGame(StartedGame)`**: `_turnService.reset()`; `_turnService.setAiProfile(<current default>)` (the turn service's, not the notifier's: it clears per-player profiles, applied levels and agents and keeps the default, 6.5); `profiles.forEach(_turnService.setAiPlayerProfile)`; drop the selection (`Selection.none`, K-33); emit `GameState.empty()` exactly as `startNewGame()` does today (6.6, N-08; starts only, a load never does); then `state = started.state` and raise `gameGenerationProvider` (D-66, D-77). The screens start the recording on the generation (not `GameStarter`). Load uses the same entry with profiles **derived from `aiLevels`**. Characterisation: profile table per AI equals the legacy start's (level, `fixedDoctrine`, handicap; checked against the oracle while it existed, D-77), and start B after A equals a fresh B.

**Order is code, not a generic pipeline.** `ScenarioStart` is the shared `StartSteps` with each start kind's own order (the id stream is pinned per kind, 6.6). The free game keeps its circle order; Europe keeps cities per faction, settler, resources, iron, build-up, handicap.

### 6.12 Extensibility check: historical maps and an invented world

The final review walked an author through scenarios the owner plans (historical China, the settlement of the Americas with the indigenous peoples, Maya wars) and through an invented world (Mars, only a thought experiment, **not planned**), file by file against the real code. Verdict: **easy with changes**; with the changes a historical scenario is **one scenario file + a terrain config + a region image + a site table + a catalog line, no engine code.**

| Question | Result | Change |
|---|---|---|
| Projection and frame | `build_europe.py` is Europe-fixed (`LON0, LAT0` line 73, `FRAME` line 76, `laea()` 150-191); a config per map covers China (about 625 tiles at 8 km) and Central America. The whole Americas are about 1,800-1,900 tiles tall at 8 km and only just fit `isValidPosition` (+-1,000). | Config (planned); `isValidPosition` from the frame in PR 2 (D-43) |
| Hand-made historical borders | GeoJSON works but is clumsy; a painted region image is the natural tool for tribes and fuzzy borders and had no input path | Region-image adapter, explicit named sites (D-43) |
| Peoples as factions | Grouped regions work; overlapping regions are not representable; a faction without a region or capital could not start; no faction type carried a name or colour | `Faction` value and holdings (D-42, 6.2.7) |
| Names | Come from the region layer; the fallback pool is English ("Riverford") | Name pool per layer (D-44) |
| Terrain kinds | Four kinds only; a raster supplies water and mountains; jungle, desert, steppe, ice become grass or forest; new kinds are central and out of scope while `agents/` is frozen | C-13; optional vegetation layer (6.8, Q-16) |
| Few or no cities at the start | Not stated | Holdings, village preset (6.2.7) |
| Colours, labels and wording in the app | Europe- and nation-shaped today | `FactionView` from `Faction`; UI noun (D-44) |
| "Who plays" slot | A-Z and one AI level | File order, `playable`, per-faction AI level (D-44) |
| An invented world (Mars) | Needs an optional projection, an "outside the frame" kind (today outside the raster is sea), an optional fixed `worldSeed`, a palette id | Parked (6.8 item 14) |

### 6.13 If the AI could be changed: what would get simpler (the owner's question)

The AI is tuned and can still change, and the trained neural network took weeks and cannot be retrained, so the freeze stays (D-02, D-53, A-36). For the record, what the freeze costs and what an AI change would buy:

| Piece of this concept | Exists because of | What an AI change would allow | Verdict |
|---|---|---|---|
| `StartedGame.profiles`, `StartPlan.defaultProfile`, the turn-service rule, the profile tests, the open "save the play styles" question (Q-03) | The orchestrator keeps profiles in memory (`_playerProfiles`, `_appliedLevels`), `reset()` clears only the agents, `aiLevels` holds only the level name | `reset()` clears the profiles and the profile (level + style) is read from the game state (`aiLevels` plus an optional `aiStyles`, written only when set) | The one real saving. Small and neutral for play. Dropped (D-53). |
| The score/stats/round-end shims and part of the internal-edge allowlist | The frozen `features.dart` and `agent_session.dart` import them at their old paths | Move them to `rules/` without shims | Small; optional hygiene (D-49). |
| The façade at its path | `agents/neural/{game_env,episode}.dart` import it, but 39 files (tests, tools) call it too | The trainer calls `ScenarioStart.build(StartPlan.circle(...))` | Little saved: tests and tools still need the façade or a mass edit. |
| The legacy oracle instead of pinned goldens | The AI is developed in parallel, so hashes over AI rounds would move | If the AI is final, pinned goldens recorded from today's code are enough and simpler | Decided: the AI can still change, so the differential oracle stays (D-53). |
| No new terrain kinds (C-13), the coordinate ceiling +-16,383, the global `GameRng` id stream | The AI reads `TileType`, packs coordinates and draws from `GameRng`, and very likely the trained network's inputs depend on them too (the feature code was not read in full for this concept) | Would need retraining the network | **Ruled out.** |

### 6.14 Maximum-scale items (specification for stage 6)

The format has no size limit of its own; the engine ceiling is [-16,383, 16,383] per axis (C-06). These items make a world up to that size work. They are specified here so that the Go covers them (D-69). **None of them touches `agents/`**; the free game's generated world keeps its +-1,000 and `determinism_check` stays identical. Checked against the code on 2026-12-20. Performance is not a criterion (D-09): slow but working is accepted, in particular the `TileMap` fast grid (+-1,024, beyond it an integer-keyed path, beyond +-16,383 a string path), the unbounded `_generated` tile cache and the path finder's 256-tile window (`path_finder.dart:34`).

| # | Item | Today | Change | Acceptance test |
|---|---|---|---|---|
| 1 | **Chunked, lazy raster** (arrives with PR 2 and Phase M) | `EuropeRaster` unpacks the whole grid into two `Uint8List` of width x height (306,064 cells for Europe; about 2 GiB at the ceiling) | `RasterWorld` reads 256 x 256 chunks, RLE-compressed in the binary asset; `kindAt` decodes a chunk on first use into a bounded cache (64 chunks, proposal); the asset is loaded async before the start | Europe decoded equals today's (world fingerprint); a synthetic 4,096 x 4,096 fixture reads with the cache size asserted; evicting and re-reading a chunk gives the same tiles |
| 2 | **`isValidPosition` from the frame** (arrives with PR 2) | fixed +-1,000 (`tile_map.dart:104-106`) | the bound comes from `WorldFrame`; the generated world keeps +-1,000 | a fixture world wider than 2,001 tiles accepts its own tiles; the generated world still rejects beyond +-1,000 |
| 3 | **The world picture from the raster** | `WorldImage.ensure` caps at `maxSide = 4096` (`world_image.dart:23,71`) and the mini map the same (`mini_map_3d.dart:115`); both read through `TileMap.getTile`, whose cache has no limit (12.5 million `Tile` objects at 5,000 x 2,500) | `WorldPicture` (D-50) reads the raster and the region layer directly at reduced resolution (N tiles per pixel, N from the world size and the target size), never through `TileMap.getTile`; the 4,096 cap goes; the cache key includes the layer id | for Europe the picture at N = 1 equals today's; for a large fixture the build makes no `TileMap.getTile` call (counter) and its memory stays bounded |
| 4 | **`ExploredArea` keys and bit sets** | key `(x + 5000) * 10001 + (y + 5000)` and one `Set<int>` entry per explored tile (`mini_map.dart:94-95`); breaks beyond +-5,000 | the key uses the engine's range (`(x + 16384) * 32768 + (y + 16384)`) and explored tiles are bit sets per 32 x 32 block in `Uint32List`s (32-bit words, because dart2js has no 64-bit integers); `ExploredArea` moves into its own file (6.8 item 9) | positions across the whole +-16,383 range round-trip; the saved form of the explored area is read or regenerated (saves may break, D-05); `showWorld` box on Europe unchanged |
| 5 | **The zoom floor from the world size** | `IsoCamera.farMinZoom = 0.01` (`iso_camera.dart:71`); a 32,767-tile world needs about 0.0005 | `zoomFloor` is derived from the world frame and the viewport (so the camera can frame the whole world); `fitZoom` and the flatten matrix keep their behaviour | for Europe the floor equals today's; for a 32,767-wide fixture the camera fits the whole world; `camera_test` and `far_view_test` are extended |

Fine as they are (no change planned): `Position.hashKey`, `tile_area`, `terrain_events`, the fog cells (`Vision._cell`, about +-65,000), `FogMemory`, the map JSON (seed plus overrides).

## 7. Visuals: mockups and screenshots

All images below are **mockups** drawn for this concept (HTML rendered with Playwright, see the Appendix), **not screenshots of an implemented screen**. They show the intended structure of the unified setup screen and the scenario menu; colours and wording are placeholders. The diagrams of the architecture and the flows are code in section 12.

| # | Image | What it shows | Based on |
|---|---|---|---|
| 1 | `images/01-scenario-menu.png` | The scenario menu built from the catalog: entries grouped by era or theme, each with the region layer's preview, title and one-line blurb. | mockup (based on `scenario_menu_screen.dart`, 96 lines, and the Europe 2020 entry) |
| 2 | `images/02-setup-free-game.png` | The one `GameSetupScreen` for the free game: the rivals list with level and play style per rival, start distance, the shared options panel with nothing fixed, one summary and Start. | mockup (based on `new_game_screen.dart`) |
| 3 | `images/03-setup-scenario.png` | The same screen for a scenario: a faction list instead of rivals, one AI level, `fixed` options read-only with a lock, hidden options absent, the same panel and Start. | mockup (based on `europe_setup_screen.dart`) |

![Scenario menu](images/01-scenario-menu.png)
*Image 1: the menu is generated from `ScenarioCatalog`; adding a scenario adds a card.*

![Setup, free game](images/02-setup-free-game.png)
*Image 2: the free game uses `Scenario.free.setup` (nothing fixed or hidden).*

![Setup, scenario](images/03-setup-scenario.png)
*Image 3: the same screen and panel; the policy decides what is locked or hidden.*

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

Decisions are in the order they were made. **Decided** = explicitly confirmed by the owner. **Proposed** = suggested (by me or a reviewer) and not yet confirmed; the owner's "Go" (section 16) confirms all Proposed rows that are not rejected. A decision is never edited: a changed decision is a new row that supersedes the old one.

| ID | Date | Decision | Rationale | Status |
|---|---|---|---|---|
| D-01 | 2026-12-19 | Scenarios and the campaign **reuse the free game's gameplay as completely as possible** and never copy its code. They differ only in map, factions, start state (research and era, buildings, cities, armies per faction), start diplomacy and which setup options are fixed. | The central gameplay works; scenarios are data. (The first wording "must not copy that gameplay" was misread and corrected by the owner.) | Decided |
| D-02 | 2026-12-19 | `packages/game_core/lib/src/agents/`, `tool/train_es.dart`, `tool/saves/*` are **never changed** by this work. | The owner and another agent work on the AI. | Decided |
| D-03 | 2026-12-19 | **No bans** of any kind (a Caesar-start faction or AI can still research an air force). **Victory, defeat and scoring exactly as in the free game, permanently** ("the campaign's goal is always to defeat the others"). No objectives, no time limit, no per-player defeat rule, no "score gained since start". | Removes the AI stall risk and a whole rule layer. | Decided |
| D-04 | 2026-12-19 | **Units and buildings are central.** A new unit is added centrally and also exists in the free game; scenarios never invent them. | One rule set. | Decided |
| D-05 | 2026-12-19 | **Saves and replays may break**; no migration, no version bookkeeping, no checksum compatibility with old files. | Nothing is published ("forget the old saves", owner). | Decided |
| D-06 | 2026-12-19 | **Neutral land stays free land.** | As in Europe 2020 today. | Decided |
| D-07 | 2026-12-19 | **Alliances of any size** in the scenario file; **no validation and no limits**. A central alliance-size setting comes later (the limit `Diplomacy.maxAlliance = 3` exists for AI training). "Locked blocs" were dropped. | "If I define it badly, so be it"; do not over-engineer. | Decided |
| D-08 | 2026-12-19 | **No timeline and no scripted events.** | Not wanted. | Decided |
| D-09 | 2026-12-19 | **Maximum scale**: the format has no size limit of its own; only the engine ceiling (coordinates [-16,383, 16,383]) limits. Slow or local AI play and long crossing times are acceptable; performance is not a design criterion. | The owner wants "the maximum the map engine can do". | Decided |
| D-10 | 2026-12-19 | **One scenario file per scenario** (the owner asked whether a single file is sensible; answer: yes, with the map and bulk start data as separate modules). | Easiest to review; a new scenario is one file and one catalog line. | Decided |
| D-11 | 2026-12-19 | Start research and era differ **per faction**; start buildings differ **per scenario** (for example 3 libraries at a medieval start). The existing library rule (research is forgotten without a library) is **kept on purpose**. | "C'est la vie." | Decided |
| D-12 | 2026-12-19 | The first proof scenario is **"Europe, Middle Ages" on the Europe map** (a mechanism test). | Proves the mechanism without a second map. | Decided |
| D-13 | 2026-12-19 | The flat 2D map (`widgets/game_map.dart`) is a relic to be deleted before release: **ignored**. `ui_scene` belongs to another developer (only its use of `TileMap` and `ExploredArea` is a contract). | Scope. | Decided |
| D-14 | 2026-12-19 | **Plan only; implement only on explicit "Go".** Question everything and say whether it makes sense; **do not over-engineer**; no validation for authors. | Owner's working rules. | Decided |
| D-15 | 2026-12-19 | The owner expects **20+ scenarios, most with a map of their own**, after the big refactoring; the design must cater for it (6.10). | Scale of content. | Decided |
| D-16 | 2026-12-20 | **Consolidation A**: one shared `StartSteps` module for all starts. **Consolidation B**: **the free game also starts through the same `ScenarioStart` as `Scenario.free`**. | Less duplication, one place for every start feature, cleaner architecture; many scenarios pay for the two small abstractions. | Decided |
| D-17 | 2026-12-20 | **One `GameSetupScreen`** replaces the three setup UIs; the start screen keeps its two buttons (New free game, Scenario Game). | "From the UI we can practically make it the same." | Decided |
| D-18 | 2026-12-20 | Concept and diagrams are written in **English**, and the concept is entered in `docs/concept/` after the repository's template. | Repository convention. | Decided |
| D-19 | 2026-12-19 | **Maps below `TileMap`, scenarios above the engine**; no registry that `TileMap` must reach. | The earlier shape created the cycle `tile_map -> registry -> scenario files -> kit -> GameSetup/GameState -> tile_map`. | Decided (owner: "yes, fine" on this plan) |
| D-20 | 2026-12-19 | `ScenarioState` (the only new `GameState` field, optional, JSON only when set) lives in `models/game/scenario_state.dart`. | The engine must be able to hold it. | Decided (same) |
| D-21 | 2026-12-19 | `SetupPolicy` = `preset: GameSetup` + `fixed` / `hidden` + `enforce`, **called by the start**; one `StartProfile` type for the scenario default and a faction override; explicit faction-to-region link (`Factions.perRegion` / `grouped`). | `GameSetup` stays the value carrier; no field-by-field mirror. | Decided (same) |
| D-22 | 2026-12-19 | `ScenarioStart.build` is **Riverpod-free and deterministic, not pure**; ids are drawn from the global `GameRng` and **pinned by tests** (`GameRng.idCalls`); no `IdGenerator`; eager AI profiles through `adoptGame`. | An `IdGenerator` would fork central code. | Decided (same) |
| D-23 | 2026-12-19 | `WorldSource` becomes a **base class with nullable capabilities** (`frame`, `relief`); `RasterWorld` replaces the Europe-only raster; `WorldCatalog.ensureLoaded` and `MapBytesLoader` for async loading. | No `is` checks; works under decorators. | Decided (same) |
| D-24 | 2026-12-19 | The PR order is tests -> world seam -> port with a minimal kit; one vocabulary (Region, Faction, Player). | Safety. | Decided (same) |
| D-25 | 2026-12-19 | Maps are **binary, self-describing assets** loaded by id, in **one flat folder**; **three kinds of data** (terrain map, region layer, bulk start data); **one generic Python pipeline** with one config per map and per layer; Europe is config no. 1 with the decoded-equality proof. | 20+ maps must not grow the bundle or the code. | Proposed |
| D-26 | 2026-12-20 | **The façade stays**: `InitGameForGuiService`, its provider, its file path and the signatures of `initSinglePlayerGame`, `initAITestGame`, `initCustomGame`; they build a `StartPlan` and delegate. `initMultiPlayerGame` (no caller) is deleted. | The frozen AI trainer, the tools and tests (39 files for `initAITestGame` alone) depend on it; `determinism_check` uses `initAITestGame`. | Proposed |
| D-27 | 2026-12-20 | **One engine-level circle placement** (`placeSettlerCircle`, in `rules/start/`, below the kit) serves all circle variants; the mutable `_spawnRadius` goes. | One implementation; `determinism_check` then guards the new path. | Proposed |
| D-28 | 2026-12-20 | `ScenarioStart.build` returns **`StartedGame {state, profiles, focus}`**; `notifier.adoptGame(StartedGame)` installs exactly these profiles, clears stale ones, and is the one way a game enters the notifier (start, load, replay). | AI play styles are not in `GameState`; stale orchestrator state survives a new game. | Proposed; the adopt mechanics are amended by D-45 |
| D-29 | 2026-12-20 | The start kind is a **sealed `StartKind`** (`CircleStart` \| `SiteStart`) plus a resolved `StartPlan`; not-applicable options are **derived** from the kind; `SetupOption` is an enhanced enum carrying its copy function. | Three independent axes allowed 8 combinations, 2 valid; authors would repeat `hidden`. | Proposed |
| D-30 | 2026-12-20 | **`RegionLayer` lives in `world/`**; `ScenarioState` carries `{id, regions, factionOf}`; `CityArea` resolves real names through `WorldCatalog.layer(state.scenario?.regions)`; one `FactionTerritory` lookup serves the start and `FactionView`; `ensureLoaded(map, layer)`; the picture cache key includes the layer id. | Engine code that runs during play must reach region data without importing `scenario/`. | Proposed |
| D-31 | 2026-12-20 | **Two library entry points plus `maps_io.dart`**: `game_core.dart` (engine, kit, services/adapter) and `scenarios.dart` (catalog and scenarios; imported by one app file). **No self-barrel imports under `lib/src`.** The layering test checks the **transitive import closure** with one allowlisted frozen edge (`agents/neural -> services`). | Today four files import the barrel, so a layering test proved nothing. | Proposed; the exception list is amended by D-49, and the `maps_io` entry point moves into the package `game_world` (D-56), and `scenarios.dart` becomes the package `game_scenarios` (D-67) |
| D-32 | 2026-12-20 | **Differential tests** against a frozen legacy copy of today's starts (`test/support/legacy_start.dart`, deleted after PR 4), a **world fingerprint** in `game_core`, and **CI** that runs `flutter test` and a base-versus-head `determinism_check` before PR 2. No pinned hash over AI rounds. | The AI changes in parallel; `toJson` holds only seed and overrides; CI runs neither. | Proposed |
| D-33 | 2026-12-20 | **PR slicing**: the free start moves once (PR 4); PR 3 splits into 3a (leaf helpers, `ScenarioState`, `adoptGame`) and 3b (Europe port, kit, `GameStarter`); renames keep **shims** until the PR that migrates their last user; every PR compiles. | Each slice small, behaviour-preserving. | Proposed |
| D-34 | 2026-12-20 | **Drop `GameSetup.scenario`** (pass `(Scenario, GameSetup)`; keep `faction`); add **`TileMap.mapId`** (the old `scenario` getter stays as an alias for `ui_scene`) and `TileMap.pristine()` so map identity is built in one place (also `terrain_events.dart:197-200`). | `GameSetup.scenario` is a second source of truth and cannot be cleared by `copyWith`. | Proposed |
| D-35 | 2026-12-20 | **Bulk start data is a binary or JSON file next to the region layer, not a Dart module.** | "Only ids are Dart"; a Dart module grows the web bundle through the catalog. | Proposed |
| D-36 | 2026-12-20 | **`AiSeat.resolve(level, style)`** (in the kit's `scenario/start/`) is the single level+style-to-profile function (six copies today) with each start's fallback preserved; `applySetupOptions` is mandatory. | DRY; removes subtle differences. | Proposed |
| D-37 | 2026-12-20 | The start **never runs in an isolate or `compute`**; the web start shows progress before the synchronous build. | `GameRng` is static state per isolate. | Proposed |
| D-38 | 2026-12-20 | **`GameStarter` (app side)** owns start, adopt, camera, first steps and recording start; async method beside the synchronous façade; in-flight guard and typed outcome. Introduced in PR 3b. | Four new-game sites and three load sites repeat these steps. | Proposed; the app-side location is superseded by D-65 |
| D-39 | 2026-12-20 | A **tiny binary fixture map** (64 x 64) runs through the real codec and loader from PR 2; the proof scenario uses `Factions.grouped`; a fixture second region layer on `europe` proves layer-specific names. | The Europe-only proof would exercise almost nothing new. | Proposed |
| D-40 | 2026-12-20 | Scenario values are top-level `final` (not `const`) with const, closure-free sections; the era is a plain `int`; ids are plain strings (no extension types, C-09). | `copyWith` variants are not const; equality must stay meaningful. | Proposed |
| D-41 | 2026-12-20 | `Scenario.free` is never in the catalog and never in `ScenarioState`. | Keeps the free game's state unchanged. | Proposed |
| D-42 | 2026-12-20 | **`Faction` is a first-class value** (id, name, colour, regions possibly none, profile, optional AI level, `playable` flag) and a faction's start is a **list of holdings**: cities from explicit sites (0..n) with a city preset (a village preset included), settlers, units or fleets at sites or coordinates. No capital is required. | Grouped and historical factions (peoples, dynasties, colonists arriving by ship) have no name, colour or capital in a region-only model; today the name comes from `europeNations[i].name`, and the start fails without a capital site. | Proposed |
| D-43 | 2026-12-20 | The map pipeline gets **input adapters** (Natural Earth, GeoJSON, a hand-painted region image with a colour table, explicit named sites, a baked procedural seed); projection, lon/lat and `strength` are optional; `TileMap.isValidPosition` takes its bound from the world's frame **in the world seam**. | Historical maps need hand-made borders and hand-placed sites; `build_europe.py` is Earth-bound at every step; the Americas at 8 km per tile reach the +-1,000 bound. | Proposed |
| D-44 | 2026-12-20 | A region layer may carry a **name pool**; the scenario names the **UI noun** for factions; the faction list follows the **scenario file's order**; a faction may have its own AI level and a `playable` flag. | The English fallback pool and "country" wording are wrong for a Maya or Chinese game; A-Z is wrong for blocs. | Proposed |
| D-45 | 2026-12-20 | `adoptGame` installs the AI profiles through the **turn service** (not the notifier's `setAiProfile`), the `StartPlan` carries the **default profile**, and `adoptGame` **emits the empty state first** (as `startNewGame()` does) so the screens' new-game detection fires. An explicit game generation is the follow-up (Q-15). | Verified: the notifier's `setAiProfile` rewrites `aiLevels` and records; the default profile is mutable between games; both screens detect a new game from the state sequence. | Proposed; the empty-state emission is amended by D-66 |
| D-46 | 2026-12-20 | `StartedGame` lives in `models/game/`; `ScenarioStart` has **one** entry `build(StartPlan, worldSeed)`; `StartPlan.circle(...)` factories serve the façade; the "style only if the level allows it" rule lives in `AiSeat`. | No duplicated entry points; the rule exists three times today (`init_game_for_gui_service.dart:65`, `new_game_screen.dart:64`, `rival_sheet.dart:62`). | Proposed |
| D-47 | 2026-12-20 | **Map identity is built in one place**: named constructors `TileMap.generated(seed, style)` and `TileMap.fixed(mapId)` and `TileMap.pristine()`; every production site (`setWorldStyle`, `GameState.initial/empty`, `terrain_events.dart:197-200`, the start) uses them. The classic style has no world source. | `style` is ignored on fixed maps and `setWorldStyle` silently drops the map id (`game_state_notifier.dart:118`). | Proposed |
| D-48 | 2026-12-20 | **One pure apply function per setup option**; the notifier setters delegate to it and `applySetupOptions` composes them. | Today a new option touches about nine places and the apply code exists twice plus six setters. | Proposed |
| D-49 | 2026-12-20 | **Layering stated honestly**: the engine block is one connected import block today; the tested invariants are: world and maps import no engine; the engine block reaches the kit only through the frozen façade edge (cut in the closure); no self-barrel imports; an allowlist of today's internal edges, recorded in PR 1, can only shrink. Moving round-end logic and score/stats into `rules/` (with export shims for the frozen `features.dart`) is an optional hygiene step, not a prerequisite. | The final review found at least seven upward edges besides the frozen one. | Proposed |
| D-50 | 2026-12-20 | `GameStarter` also owns **load** (`GameStarter.load`); the two picture classes merge into one **`WorldPicture`** together with the `FactionView` migration (PR 5). | Three load sites and static hand-over fields; two copies of the same picture code that PR 5 edits anyway. | Proposed |
| D-51 | 2026-12-20 | Built-in maps are reached through a **plain lookup function** in `maps/` (`Maps.worldOf`), not through registration; `GameState.regionLayer` is the single accessor for region data. | A registry that must be filled before the first `TileMap.fromJson` is an implicit init-order dependency (app, about 40 tools, tests, `backend_service`). | Proposed |
| D-52 | 2026-12-20 | The **hot-seat dialog** and `backend_service` are recorded as start paths: `Seat` replaces `PlayerConfig` inside the plan (the façade maps it); the hot-seat dialog is folded into `GameSetupScreen` or removed; `backend_service` is routed through the façade or recorded as out of scope (Q-14). | The first inventory listed three setup UIs; there are four, and `backend_service` starts games itself. | Proposed; the hot-seat dialog and the backend are decided by D-70 |
| D-53 | 2026-12-20 | **The AI stays frozen and can still change** (owner: "the AI can still change, so leave it"). No AI change is made for this concept; the differential tests with the legacy oracle stay (no pinned hashes over AI rounds); the two optional neutral AI changes of 6.13 are dropped. | The reviewers asked repeatedly whether `agents/` could be changed. The saving is small (the AI-profile handling and some shims) because the façade and the many call sites (39 files) stay anyway, and the AI is still developed in parallel. | Decided |
| D-54 | 2026-12-20 | **The Go covers the whole planned concept**: stages 0 to 5 and Phase M of section 16 with all decisions of this document. After the Go the assistant works through it autonomously and cleanly, pull request by pull request. (The campaign and the maximum-scale items of 6.8 are named but not specified; they need their own concept first.) | Owner: "when I give the Go, work through everything cleanly and autonomously". | Decided; the exclusion of the maximum-scale items is amended by D-69, the campaign by D-68 |
| D-55 | 2026-12-20 | **CI before PR 2**: a `flutter test` job for the app and a base-versus-head `determinism_check` job. | Owner delegated the decision ("if you think it makes sense, yes"); they are the proof of every later PR (K-08). | Decided |
| D-56 | 2026-12-20 | **`world/` and `maps/` become a real path package `packages/game_world`** (pure Dart, no dependency on `game_core`); the direction is more packages in the long term. Contents and boundary: 11.1. | Owner: likes packages for a clear separation. The compiler then enforces the independence of the world layer. | Decided |
| D-57 | 2026-12-20 | **One `AiSeat.resolve`; scenarios behave like the free game**: a level that does not resolve leaves the orchestrator's default (no `aiLevels` entry); no extra fallback is built, Europe's Easy fallback goes. | Owner: "no fallback, otherwise the same as the free game". | Decided |
| D-58 | 2026-12-20 | **`GameStarter` serves both `GameScreen` and `Game3DScreen`.** | Owner. (Where it lives, Q-07, is still open.) | Decided |
| D-59 | 2026-12-20 | **Map assets live in `flutter_app/assets/maps/`**; the spike on the web release build, Android and iOS still verifies it. | Owner. | Decided |
| D-60 | 2026-12-20 | The borders concept gets **a one-line terminology note** with the rename (PR 5), no rewrite. | Owner: only if it is little effort, it ages quickly. | Decided |
| D-61 | 2026-12-20 | **New terrain kinds are introduced centrally for the whole game** if the owner wants them, never by a scenario; no scenario-side work on terrain kinds is planned; the optional vegetation layer is not needed now. | Owner ("new terrain kinds will be central for the whole game, do not worry"). | Decided |
| D-62 | 2026-12-20 | **The AI play styles are saved**: an optional `GameState.aiStyles` (player id to style), written only when a style was chosen; `adoptGame` on load rebuilds the profile from `aiLevels` + `aiStyles`. Amends C-04 (two optional fields instead of one). | Owner ("yes"): loaded games keep their play styles. | Decided |
| D-63 | 2026-12-20 | **The alliance limit is configurable per scenario in the scenario file, default 3; there is no global setting or UI.** Mechanism (proposal): an optional `ScenarioState.allianceLimit`, read by the two proposal checks (`diplomacy_rules.dart:181,287`) and the diplomacy HUD text (`diplomacy_3d.dart:208`) as `state.scenario?.allianceLimit ?? Diplomacy.maxAlliance`. The AI never reads the constant (verified by grep), so it is unaffected. | Owner: "default 3, individually configurable in the scenario file". | Decided (feature); mechanism Proposed |
| D-64 | 2026-12-20 | **Deferred by the owner**: the app size and delivery of many maps (decide when the second map arrives); the licence and sourcing of historical border data (decide when that scenario is built). | Owner. | Decided |
| D-65 | 2026-12-20 | **`GameStarter` lives in `game_core`** (everything without Flutter UI that a backend could run, map loading included): a Riverpod service in the adapter layer with an injected `MapBytesLoader` provider (the app passes `rootBundle`, a backend or tool `FileMapLoader`) and an optional async phase hook the app uses to paint progress before the synchronous build. The UI-side reactions to a new game (explored area, autosaver, `RecordingSession`, zoom) stay in the app. Supersedes the location in D-38. | Owner: "game_core holds everything that needs no Flutter UI and could run in a backend; loading the map belongs there". | Decided |
| D-66 | 2026-12-20 | **An explicit game generation now**: `gameGenerationProvider` (an int in `game_core`, not part of `GameState`, so no checksum effect), raised by `adoptGame`; both screens listen to it to reset the explored area, the autosaver, the `RecordingSession` and the zoom. The state-sequence heuristic and the static hand-over fields (`SaveGameService.pendingExplored`, `RecordingSave.pending`) are replaced in PR 3b; a loaded recording and explored area come back in the `GameStarter.load` result. The empty-state emission of D-45 is dropped once both screens listen to the counter, unless another listener turns out to need it. Amends D-45. | Owner ("yes, now"). It is about resetting the screens at a new game, not about old saves. | Decided |
| D-67 | 2026-12-20 | **`packages/game_scenarios`** holds the scenario files, the catalog and the bulk start data; it depends on `game_core` by path (the kit stays in `game_core`, because the façade starts the free game through it); entry `package:game_scenarios/game_scenarios.dart`; the app, the tools and the tests depend on it. Replaces the entry point `package:game_core/scenarios.dart` of D-31. | Owner: "a package of its own"; one-way and compiler-enforced. | Decided |
| D-68 | 2026-12-20 | **The campaign is far future and not part of the Go.** Campaigns do not depend directly on each other; a carry-over is expressed like a scenario's start research (start profile data). | Owner. | Decided |
| D-69 | 2026-12-20 | **The Go also covers the maximum-scale items**, which the assistant specifies in 6.14 (stage 6). Amends D-54. | Owner: the Go should consider everything; nothing more is needed from the owner for them. | Decided |
| D-70 | 2026-12-20 | **The hot-seat dialog is removed**: the HUD entry "Setup multiplayer", `_MultiplayerSetupDialog` and the `multiplayer_setup` case; "Manage players" and "Switch player" stay unchanged. **`backend_service` stays out of scope** and is only compiled in CI (it does not use maps). | Owner: "throw the hot-seat dialog out, with Setup multiplayer"; "backend_service has nothing to do with the map, yes". | Decided |
| D-71 | 2026-12-20 | **PR 1 deviations, found while building the tests.** (a) The 64 x 64 fixture is committed as raw cells (`test/fixtures/fixture64.*.raw`, made by `test/support/fixture_world.dart`, with two region layers); the encoded binary form needs the codec, so it is produced by PR 2's codec and the raw cells are its round-trip input. (b) The tests that start a game after another one in the same container are written as the invariant; those that fail today because of the stale profiles (B1: per-player profiles and the default profile survive a new game) are `skip`ped with the reason and switched on in PR 3a. (c) Europe's unresolvable-level fallback (Easy) is pinned as today's behaviour and changes by D-57 in PR 3b. (d) The Europe multi-round replay test is `skip`ped: a loaded Europe game does not play exactly like the live one (K-31). | The plan said these tests exist in PR 1; the code did not allow all of them to be green on the old behaviour. | Decided |
| D-72 | 2026-12-20 | **PR 2 is built in two pull requests.** **2a** (the seam): the package `game_world` with `WorldSource` (a base class with the capabilities `frame`, `relief` and, interim, `nationIndexAt`), `WorldFrame`, `ReliefLayer`, `WorldGen` / `WorldKind`, the interim Europe data, `Maps.worldOf` over the built-in table, `MapNotLoadedError`; `TileMap.generated` / `fixed` / `pristine()` and `mapId` (the `scenario` getter stays as the alias); the type tests on `EuropeWorld` replaced by capabilities; `isValidPosition` = the 1,000 box **or** the frame (the frame widens, never narrows: Europe's frame lies inside the box, so Europe is unchanged); the four self-barrel imports removed and the closure test enforcing; `game_core` re-exports `game_world` as the shim. **2b**: the codec (`RasterWorld.fromBytes`), `RegionLayer`, `WorldCatalog` with `ensureLoaded`, `GameState.regionLayer`, `CityArea` names through the layer, and the fixture round trip; 2b also gives the frame branch of `isValidPosition` its test (a fixture world wider than 2,001 tiles loaded through the catalog) and makes the older `TileMap(scenario:)` shim ask "built in or loaded" so that a loaded asset map never silently becomes a generated world (both found by the review of 2a). The JSON key of the map id stays `scenario` (`mapId` is also read) until `ScenarioState` exists: two renames would buy nothing. | Size: one pull request that moves a package and builds a binary codec cannot be reviewed; the seam alone is behaviour-preserving and provable by the PR 1 tests. | Decided |
| D-73 | 2026-12-20 | **PR 2b: the encoder ships with the decoder, and the binary format is fixed as schema 1** (`MapCodec`, documented in its class comment; Appendix C stays the proposal it was). Chunks of 256 x 256, planes of run-length encoded values (a byte per tile for the terrain, a varint for region ids), a header with the frame, a content hash (FNV-1a), the bound terrain id and hash for a layer, and a free-form JSON `meta` for what the pipeline records; the region table (regions with sites, name overrides, name pool) is JSON after the chunks. `RasterWorld` and `RegionLayer` decode a chunk when a tile in it is first asked for. The older `TileMap(scenario:)` shim asks `Maps.has` (built in or loaded). The interim Europe layer `europe_modern` is built from `europeNations` and `EuropeRaster`; `GameState.regionLayer` derives the layer from the map until `GameState.scenario` carries its id (PR 3a). **Found by the reviews and done in 2b**: the content hash multiplies in two parts so that no product reaches 2^53 (the web gives the same hash as the VM, checked with dart2js in node); chunks are read through one `ChunkedPlane` with a bounded least-recently-used cache of 64 per plane (6.14 item 1; a 4,096 x 4,096 test world proves the bound and the re-read); every damaged-body case is a `MapFormatError`; a region id the table does not have is refused when its chunk is read and by the writer; a layer id is unique in the catalog; the format description in `MapCodec` is complete enough for the Phase M writer. **Left for Phase M** (the format may still grow before the first asset ships): the gazetteer, a per-region minimum site gap and the structured config and input hashes (today the free-form `meta`). | The fixture needs a writer, and the format must be locked by committed files before Phase M builds a pipeline on it. | Decided |
| D-74 | 2026-12-20 | **PR 3a: what is built, and where it differs from the amendments.** Built: `ScenarioState` (+ `GameState.scenario`, JSON only when set), the saved play styles (`GameState.aiStyles`, written only when a style was chosen: the notifier notes the `fixedDoctrine` of a profile whenever it sets one), `AiSeat` (`resolve`, `allowsPlaystyle`, `tableOf`) used by both starts, one pure function per setup option (`SetupOptions`; the notifier's setters delegate and `applySetupOptions` composes them), `adoptGame` with `gameGenerationProvider`, and `loadGameState` through `adoptGame` (a loaded game clears the profiles of the game before and installs its levels and styles). **Differences**: (a) `StartedGame` and the other kit files live in the kit folder `lib/src/scenario/`, not in `models/game/`: it holds an `AiProfile`, so a models file would add the edge `models -> agents`; the kit sits above the engine and below the services (the structure test enforces both directions: the engine never imports the kit, the kit never imports the services); (b) `StartPlan`, `Seat` and `StartPlan.defaultProfile` come with their first user, `ScenarioStart` in PR 3b (the kit grows with its first user); (c) `adoptGame` has the parameter `emitEmpty` (default false): the screens still guess a new game from the sequence of states and a load has never emitted the empty state, so a load must not start to (the pending hand-over of a loaded recording and explored area would be consumed by the empty state); the starts of 3b and 4 pass true until the screens listen to the generation; (d) the tests of "start B after A" that fail on the stale profiles stay skipped until the starts themselves go through `adoptGame` (3b, 4), not 3a: only a loaded game clears them now; (e) the recorder writes the play styles into its `levels` line (only when there are or were any) and a replay restores them, so that a recording of a game with styles replays exactly after a level was changed in the middle (found by the review); the oracle runs on the same notifier, so it saves the styles exactly as the new start does and the fingerprint keeps `aiStyles` (K-30); the setter for all computer players drops every style, since no player has a profile of its own after it; `adoptGame` asserts that the profile table and the state say the same. | Found while building: the layering rule, the screens' load path, the owner's rule to build no kit-only code. | Decided |
| D-75 | 2026-12-20 | **PR 3b is built in two pull requests; the start is ported first.** **3b** (this one): the kit (`Scenario`, `SiteStart` as the one `StartKind` so far, `StartPlan`, `Faction`, `Factions.perRegion`, `FactionTerritory`, `CityCount.byStrength`, `ScenarioStart.build`, and the start steps `CityFounder`, `CityBuilder`, `StartIron` moved out of the Europe start unchanged), `GameStarter` in `game_core` (`start`, `startNow`, `load`; the injected `mapBytesLoaderProvider`; in-flight guard; typed outcome), the package `game_scenarios` (the Europe 2020 file and the catalog; its smoke test), `EuropeStartService` deleted, the scenario menu's start through `GameStarter`; `GameState.scenario` set by the Europe start. Europe's Easy fallback goes (D-57). **3c** (next): the screens listen to `gameGenerationProvider` instead of the state-sequence heuristic and the static hand-over fields (D-66), and the three load sites become one `GameStarter.load` with the async `ensureLoaded`; until then `adoptGame` still emits the empty state first for a start. Other differences: (a) the scenario's id is `europe_2020` while a `GameSetup` of today still names the MAP in its `scenario` field (`ScenarioCatalog.forSetup` bridges it until `GameSetup.scenario` goes in PR 4 and 7); (b) the façade `initSinglePlayerGame` refuses a set-up that names a scenario (scenario games do not start through it); (c) `game_core` has `game_scenarios` as a dev dependency (its tests start the scenarios); (d) the app imports `game_scenarios` in `start_flow.dart`, `settings_service.dart` and the Europe set-up screen until the providers of PR 5; (e) the differential fingerprint leaves the `scenario` key out of the hash (the legacy Europe start never set it) and `scenario_start_test.dart` pins it; (f) a scenario on the 64 x 64 fixture world with two grouped factions starts and is played by the computer players: the second map needs only data; (g) **holdings** (6.2.7: units and fleets at named places, a village preset, a faction with no region or no capital) and a faction's own AI level and `playable` flag are NOT in 3b (the review found the two fields dead and they were removed: no field without a mechanism, K-15); they come with the start profile and the presets in PR 8 and the first scenario that needs them in PR 9; until then a faction needs a region with a site on buildable land and a start without one fails with a clear message; (h) `GameStarter.startNow` does nothing while an asynchronous start or load runs; `loadText` and `load` report a damaged save as a failed outcome; the kit's barrel is `scenario/kit.dart` and the `Scenario` class `scenario/scenario.dart`; (i) D-66's switch of the screens to the generation counter moves **after PR 4** (as its own pull request): the free game's façade start becomes one adopt only then, and until it does the screens must keep guessing a free start from the state sequence. | The size of the change, found while building. | Decided |
| D-76 | 2026-12-20 | **PR 4: the free game starts through the kit.** `Scenario.free` (`CircleStart`), the sealed `StartPlan` (`SitePlan`, `CirclePlan` with `CirclePlan.free`, `aiOnly`, `custom`), `Seat`, `StartOptions`, `placeSettlerCircle` in `rules/start/settler_circle.dart` (moved unchanged; the walkable-region key that was written three times is one function), and `ScenarioStart.build` for both kinds. The façade `InitGameForGuiService` keeps its path, provider and signatures and is thin: it builds a plan, builds the game and adopts it (with the empty state first, until the screens listen to the generation); `_spawnRadius`, `initMultiPlayerGame` (no caller; its README mentions and its differential test went with it) and the `print`s of the start are gone; `giveStartingUnitsToAllPlayers` stays for the backend. Every differential test of the free game, the computer-only game and the custom game is green against the frozen oracle on the first run, so the free start is identical (also its ids and its `GameRng.misc` stream); `determinism_check` is identical. **Because every start now goes through `adoptGame`, the stale-profile leak B1 is fixed for all starts** (the two skipped tests are switched on); the default profile of the game (`setAiDifficulty`) stays across games by design (`StartPlan.defaultProfile` carries it). **Differences from the amendments**: (a) `GameSetup.scenario` and `nation` are NOT removed here: the screens still read them; they go with the unified setup screen (PR 7), `ScenarioCatalog.forSetup` bridges until then; (b) the screens' switch to the game generation (D-66, D-75 (i)) is the next pull request (4b), now that the free start is one adopt; the oracle is deleted there, after this one is merged and verified. **What changed on the way (all from the two reviews)**: (c) the start no longer reads a radius left behind by an earlier call: the façade builds the plan with an explicit radius (`initCustomGame` takes `distance` and `radius`, `giveStartingUnitsToAllPlayers` takes `distance`), so the tools (`play`, `overseas_sim`) and the backend say what they want and the old hot-seat dialog gets the near radius it always got; (d) a start that fails leaves the running game untouched (the build happens before the adopt; `StartFailed` carries the error); (e) the recording starts from the complete state, no longer from a half-built one, and no `levels` line is written while a start is built; (f) per-player profiles are cleared by every start (`adoptGame` calls `setAiProfile` with the current default), so a game never inherits the profile of the one before; (g) the plans are sealed so that a scenario start cannot be built from a circle and the reverse (the type hole was closed: `SitePlan` checks its `SiteStart`), and the ids `human`/`ai_N` live in one helper (`PlayerIds`). (h) `determinism_base_vs_head.sh` compares the result lines (`players N seed S: ...`) only: the old start printed German log lines and the new one prints fewer, which is noise, not behaviour. | The size and the order of the work. | Decided |
| D-77 | 2026-12-20 | **PR 4b: the screens listen to the game generation; the legacy oracle is deleted.** `GameScreen` and `Game3DScreen` no longer guess a new game from the state sequence (the round goes down, the number of players changes): `ref.listen(gameGenerationProvider)` calls `_onNewGame`, which begins the explored picture (a loaded game brings what it had seen), the recording (a loaded game brings its saved recording) and the autosaver again; the state listener only restarts the picture when the current player changes. A game that exists before the screen opens gets the same call after the first frame. **Differences from D-66**: (a) the static hand-over fields `SaveGameService.pendingExplored` and `RecordingSave.pending` STAY as carriers of what a save brings to the screen (the screen consumes them at the generation), because moving them into a `GameStarter.load` result would change the three load paths and the save format for no gain; (b) `adoptGame(emitEmpty: true)` STAYS for starts: the autopilot hub still tells a restart by the number of players and a restart with the same seed and players needs the empty state (D-66 allowed this: "unless another listener turns out to need it"); (c) the zoom jump after a start stays in `_newGame` (it has the setup and the focus at hand); (d) no site loads a map through `GameStarter.load` yet: every built-in map is in memory until Phase M. **Fixed on the way**: `adoptGame` drops the selection of the game before (K-33), a game started while a screen is open is recorded from its complete state (it used to begin at the half-built one), and a state replaced in one step by a game with the same players is a new game (the "known gap" test of PR 1 is turned around). **The oracle** (`test/support/legacy_start.dart`, `start_differential_test.dart`, `StartVia`) is deleted as planned (ADR, section 16): the free start stays guarded by `determinism_check` (CI, base versus head), `start_fingerprint_test`, `start_profiles_test`, `start_roundtrip_test` and `circle_start_test`; the Europe start by `europe_start_test` and `scenario_start_test`. | The size and the order of the work. | Decided |
| D-78 | 2026-12-20 | **PR 5: providers, `FactionView`, `WorldPicture`, the menu from the catalog.** `NationView` is gone: `FactionView` (app, `ui3d/hud/faction_view.dart`) shows a scenario's factions by id; its static part (`FactionTables`: the faction list, the `FactionTerritory`, the colour of each faction, where its name is written and its tiles) is made once per scenario, the counts (`own`, `players`, `cities`, `out`) come from the state through `ScenarioState.factionOf`, and it compares by value so that a round that changes no count tells nobody. The providers are in `providers/scenario_providers.dart`: `scenarioCatalogProvider` (a list, overridable in a test), `activeScenarioProvider` (selects the scenario id), `factionTablesProvider` (a family by scenario id) and `factionViewProvider`. The display modules (`WorldOverview`, `GameMap3D` with its far labels, `MiniMap3D`, the picture) get a `FactionView?` and know no scenario: the Europe tests of the display no longer need `europeNations` or `EuropeRaster`. `WorldImage` and the mini map's own picture code are one class, `WorldPicture` (`ui3d/render/world_picture.dart`), with two options the mini map uses to stay as it was (`borders: false`, `markOwn: false`); `ExploredArea` has its own file (`widgets/explored_area.dart`; `mini_map.dart` re-exports it, so `ui_scene` imports still work) and `showWorld` frames a fixed map by `TileMap.frame` instead of the Europe raster. The scenario menu lists the catalog by group. **Differences from the plan**: (a) `ui_scene` gets one additive optional field (`MapRenderInput.factions`, passed by `ClassicMapRenderer`): there is no other way to hand the view to the classic map, and the realistic renderer ignores it; (b) the interim Europe data (`TileMap.nationIndexAt`, `WorldSource.nationIndexAt`, `EuropeRaster`, `europeNations`) STAYS for the engine tests until the map comes from a file (Phase M): no display reads it any more; (c) the `world-nation-<id>` keys of the overview are `world-faction-<id>`; (d) the 4,096 cap of the picture stays until stage 6 (the picture from the raster, 6.14); (e) the tables are keyed by the scenario id AND the region layer id of the game (a save names its own layer), and a layer that is not loaded gives no tables instead of an error in the HUD; (f) the old Europe saves from before the scenario was kept in the state show no factions (D-05: old saves are not the aim). | The size and the order of the work. | Decided |
| D-79 | 2026-12-20 | **PR 6: `GameOptionsPanel` and `SetupOption`.** `SetupOption` is an enhanced enum in the kit (`scenario/setup_option.dart`): rivals, distance, citySpacing, startZoom, fogOfWar, worldStyle, diplomacy, events, sky; each carries `copy(from, to)`, the function that takes that one option from a set-up (the const constructor takes a top-level function, a lambda is not allowed there). A test over every value says each copies exactly its own part and nothing of `scenario`/`nation`, and that all of them together make the set-up. `GameOptionsPanel` (`screens/start/game_options_panel.dart`) is the stateless panel of the options every kind of game has (city spacing, starting zoom, fog of war, world, diplomacy, random events, sky events): it shows a set-up, tells `onChanged` the set-up with the choice made, has no row for an option in `hidden`, and shows an option in `fixed` read-only. The rows of the rivals and of the start distance stay in the free game's screen. `NewGameScreen` and `EuropeSetupScreen` both use it (the Europe screen hides the world style and now has the same help texts as the free game's, with its "rivals" wording); `OptionSeg`, `OptionLabel` and `optionHelp` are the shared pieces. The dialog `NewGameDialog` (the must-answer variant, another look and other keys) stays as it is until the unified setup screen replaces it (PR 7); it is not touched. The panel takes the words for the other players (`rival`/`rivals`; the Europe screen says country/countries, as before), and a hidden option keeps the value the set-up has: what it must be is the business of the policy that hides it (PR 7). The Europe screen gains the help lines of zoom, diplomacy and events that the free game has. | The size and the order of the work. | Decided |
| D-80 | 2026-12-20 | **PR 7: one `GameSetupScreen`, `SetupPolicy`, no hot-seat dialog, no `GameSetup.scenario`/`nation`.** **Kit**: `SetupPolicy` (`preset`, `fixed`, `hidden`, `enforce`; `SetupPolicy.free`), `Scenario.setup`, `Scenario.hiddenOptions` (a start at sites hides rivals, distance and world style by itself, plus what the policy hides), `Scenario.factionNoun` (+ plural: Europe 2020 says "country"), `SiteStart.citiesBesideCapital`; `Scenario.resolve(setup, {faction})` applies `enforce` first; `GameStarter.start/startNow(scenario, setup, {faction})`. `GameSetup.scenario` and `nation` are removed (an old stored set-up that has them reads as before: the keys are ignored), `ScenarioCatalog.forSetup` and the façade's refusal of a scenario set-up go with them. **App**: `GameSetupScreen(scenario, initial, initialFaction, runningRound, cancellable)` is the `NewGameScreen` grown up: for `CircleStart` it is the screen it was (rivals, distance, the rows of the panel), for `SiteStart` the middle is the list of the scenario's factions with their city counts, the options column has the one difficulty for all computer players and the panel with `hiddenOptions` and `fixed`; it pops a `SetupChoice(setup, faction)`; `cancellable: false` is the must-answer variant (`PopScope`, no Back). `GameSetupScreen.ask` is the one place that loads what was chosen last time, shows the screen and remembers the answer; the start screen, the game screen's "New game" and the 3D screen's all use it. `SettingsService.loadSetup/saveSetup(Scenario)` replace the four old methods (the free game keeps its key, a scenario its own by id; what it fixes is enforced on what was stored). `NewGameDialog` and `EuropeSetupScreen` are deleted; the scenario menu hands the screen a loaded map (`Maps.ensureLoaded` first, a snackbar when that fails). **The hot-seat dialog is removed** (D-70): `_MultiplayerSetupDialog`, the "Setup multiplayer" entry of the More window and its action; `initCustomGame` stays for the tools, the backend and the tests. **Differences from the plan**: (a) test keys: the factions are `faction-<id>` / `faction-list` (were `nation-…`), the dialog's own keys (`fewer-opponents`, `map-size`, `diplomacy-mode`, `events-mode`, `sky-mode`) are the screen's (`fewer`, `zoom-…`, `diplomacy-…`, `events-…`, `sky-…`); (b) the remembered set-up of Europe is kept under the scenario id (`europe_2020`), so the choice of the old key is not read once; (c) `SetupPolicy` has no `aiLevel` option yet: the level of a scenario's computer players is `levels[0]`, and it follows `rivals`: when a policy fixes `rivals` the difficulty chips are read-only; (d) every change of the draft goes through `normalize`, so the screen never shows a value that the start then overwrites (found by the review). | The size and the order of the work. | Decided |
| D-81 | 2026-12-20 | **PR 8: the start profile, the presets, the research seed, the start relations and the alliance limit.** `StartProfile` (`era`, `cities`, `resourcesPerExtraCity`, every field optional; `over(base)` merges field by field; `StartProfile.standard` = today's Europe 2020) on the scenario (`Scenario.profile`) and on a faction (`Faction.profile`: the faction's over the scenario's over the standard); `SiteStart.resourcesPerExtraCity` moved into it. `CityPreset` (`modern` = today's start values, `medieval` = the same towns with a library and a university on the capital's core and a library on the next two cities' (three libraries: the most a player may have), `village` = level-2 villages without housing) is the table `CityBuilder` and `StartIron` read; the housing comes first on the core and decides, as before, whether a city stays a village; what stands beside it is placed as far as the core has room, so a city is never made a village for lack of room for a university (found by the Opus review). `EraPresets.techsFor(era)` is the central table of what a start in an era knows: every technology of the lower eras (the not implemented ones too, the unlock test counts them) and a part of the start era in tree order, the key technology first, closed under `requires` and one short of the share that opens the next era, so `EraRules.eraOf` of a preset is its era (tested for every era of the tree); `ScenarioStart` writes it as `PlayerResearch(completed, giftEra)` (the settlers have no fight value, so there is nothing to shape; `giftEra` is the era it stands in so the free mastery levels are not given again after round 1). `Alliance` and `War` (`Scenario.alliances/wars`, by faction id, any number of members, every pair) are written into the start diplomacy. `Scenario.allianceLimit` is stored in `ScenarioState.allianceLimit` and read by `DiplomacyRules.allianceLimit(state)` (the two proposal checks and the diplomacy window's two texts; the AI never reads it; `Diplomacy.maxAlliance` stays the default). A start alliance is not checked (the author gives whole groups that do not hold every player; a pair in an alliance and a war is allied), and a start in a later era without a library forgets its research at the end of round 1 (tested, as the rule says). Europe 2020 and the free game are unchanged (all their tests, `determinism_check`). **Deferred (no planned scenario needs it)**: the other holdings of 6.2.7 (settlers, units and fleets at named sites, a faction without a region, a faction's own AI level, a `playable` flag): the village preset is the one row of them that the table had room for. | The size and the order of the work. | Decided |
| D-82 | 2026-12-20 | **PR 9: the proof scenario "Europe, Middle Ages".** `packages/game_scenarios/lib/src/europe_medieval/europe_medieval.dart` is one file and one line in the catalog (`ScenarioCatalog.all`); it needs no change in the engine, the kit or the app (the menu lists it under its own heading, the set-up screen lists its realms with the noun "realm", the far view and the overview colour them by the faction's colour). It uses the whole kit on the map of Europe: twelve realms that group the 36 regions of the layer (the Holy Roman Empire has seven, Byzantium six, the Northern Kingdoms five), a start in era II with the medieval city preset (a library and a university in the capital, a library in two more cities), the Ottomans in era III by their own profile, an alliance of France, Castile and Portugal, wars between France and England and between the Ottomans and Byzantium, and an alliance limit of four. The borders are those of today (the only layer there is): a layer with the borders of 1300 is a second layer file on the same terrain, and this scenario would name it (a test with the two layers of the fixture world proves that a second layer gives its own factions and its own city names on the same terrain). **Measured** (the Dart VM, seed 7, twelve factions, one human, easy computer players): the start takes 50 to 80 ms, ten rounds 0.3 to 0.6 s, the same game twice is the same game (the whole state without the map is compared), every one of the twelve realms starts (the catalog test) and the default realm's game plays the first rounds with eleven computer players. **What it shows is missing, not hidden**: the borders of the Middle Ages are not drawn (no layer for them), a Byzantium without land in Anatolia and a Russia without Russia are what today's layer gives. | The size and the order of the work. | Decided |
| D-83 | 2026-12-20 | **Phase M: the map files, in the size the work needs.** Built: `MapPacker` (`game_world`, pure Dart: reads every tile of a world and its region layer and writes the terrain file and the region layer file bound to it, so every source of map data ends in one packer), `FileMapLoader` behind `package:game_world/io.dart` (the folder `flutter_app/assets/maps` found from where the package lives or from `GAME_MAP_DIR`; `dart:io` stays out of the main entry), the CLI `packages/game_world/tool/pack_maps.dart`, the committed files of Europe (`europe.terrain.bin` 21 KB, `europe.europe_modern.regions.bin` 24 KB), the asset folder declared once in `flutter_app/pubspec.yaml`, `loadMapAsset` (the bundle) and the app's `appOverrides` (the `mapBytesLoaderProvider` of every entry point). **Proofs**: the committed files are what the packer writes today (a change of the data that was not packed fails a test), they decode to the built-in world and layer (every tile kind and mountain, every region id of every tile, the table, the sites in order, the names), the bundle gives the same bytes as the folder, and a smoke test over the catalog says that every map and layer a scenario names is a file that decodes, bound to its terrain by hash, inside the frame the engine holds (or still built in). CI needs no new filter: the files live under `flutter_app/**`, which every workflow already watches. **Deferred, on purpose**: (a) the generic Python pipeline `tool/scenario_maps/` with its configs, input adapters and the `requirements.txt`: it has no consumer yet (both scenarios use the terrain of Europe, a new terrain comes with a new land), and it cannot be run here against its pinned inputs; `tool/europe_map/` stays the source of Europe's data until then, and what a pipeline must hand to the Dart packer is exactly `MapPacker.pack`'s input (a `WorldSource` and a `RegionLayer`); (b) the interim Dart data of Europe (`europe_data.dart`, `europeNations`) stays beside the files: the engine tests use it and the files are proven equal to it, it goes when its last consumer moves to the files; (c) the previews of the layers. **What runs today**: the running game still reads Europe from the built-in data (`Maps` asks the built-in table first, as D-23 fixed): the files are bundled and proven equal to it, the loader of the app is wired and tested, but no game reads them yet. A file-loaded Europe would also lack `WorldSource.nationIndexAt`, the interim index of the countries that the region layer replaces. Switching the running app to the files is the step that removes the interim Dart data; the spike of D-59 (that the web build serves the files) is checked in the browser test at the end. | The size and the order of the work. | Decided |
| D-84 | 2026-12-20 | **Stage 6: the maximum-scale items of 6.14 that were still open** (items 1 and 2 came with PR 2 and Phase M). **3, the world picture**: `WorldPicture` no longer refuses a world wider than 4,096 tiles: it is made of at most 4,096 pixels a side with `tilesPerPixel` tiles to a pixel, each pixel read from the map of the world alone (`TileMap.mapTypeAt`: water where the map has the sea, a river or a lake, a mountain where its relief has one, else grass; no forest, which the generator makes, and none of the changes of the game), the region of its middle tile for the colour of the faction and the neighbour block for the border; the picture covers the whole frame (`tiles`), a world that fits is read tile by tile as ever (the picture of Europe is the same). A generated world, which has no map to read, still leaves a box that is too wide out. Acceptance: a 4,100-tile world is a 2,050-pixel picture with its sea, land and mountains where they belong and `TileMap.madeTileCount` stays 0 (no tile was made). The mini map draws the picture over `tilesPerPixel` tiles to a pixel (the Haiku review found it drawn at one pixel to a tile: a quarter of the world; a widget test over a half-sea half-land world of 4,100 tiles now pins it). Not done, and said: in a game with fog of war the explored tiles are still listed one by one for a picture of a world wider than 4,096 (only the drawing is coarse), and a pixel of the fog picture shows only when the middle tile of its block is explored. **4, `ExploredArea`**: the key of a place is `(x + 16384) * 32768 + (y + 16384)` over the whole range of the engine, what was seen is a bit per tile in blocks of 32 x 32 (a `Uint32List` of 32 words each, made when a tile in it is first seen), tiles outside the range are not kept; the saved form (the places seen from) is the same kind of list with the new keys (an old save's explored area reads as other places: saves may break, D-05). Acceptance: all four corners of the range, `5001, -7000` and the origin are seen from themselves, round-trip through `toJson`/`restore`, and the extents are the corners. **5, the zoom floor**: `IsoCamera.fitZoom` goes down to `worldMinZoom = 0.0002` (was `farMinZoom = 0.01`): the camera frames a world of 32,767 tiles across (tested) and Europe's floor is unchanged. | The size and the order of the work. | Decided |
| D-85 | 2026-12-20 | **K-31 found and fixed: a mine on iron lost its yield in a save.** The cause is not the `CityArea` cache that K-31 suspected: a mine built on a tile with iron pays 3 stone (a mine on stone 8), that depends on where it was built, and the save wrote only the id, type, position, level, owner and health; the loader built every mine as a mine on stone (`Mine.create(position, ownerID)`) and replayed the upgrades. After a load the 37 mines on iron of the Europe start paid 8 stone instead of 3 (the human 73 stone in round 1 instead of 67), and the replay of a Europe game drifted from round 1. Not caused by the scenario engine (the old start did the same), and not only Europe: a mine built on iron in a free game was affected too (the eight-round free-game replay tests did not happen to build one; the long AI games of `determinism_check` do). **The fix**: `Mine.ironMine` (set by `Mine.create(isIronMine: true)`, kept by `copyWith`, part of `props`), `Mine.toJson` writes `"ironMine": true` only for such a mine (the JSON of every other mine is as it was), and the loader reads it. **The checksum does not see the key** (`GameRecorder` leaves it out of the buildings and of the buildings a player remembers under fog of war): the AI games of `determinism_check` build mines on iron, and with the key in the hashed text every checksum line of them moved although the play was bit-identical (the review showed it by taking the key out of `toJson` only); leaving it out keeps every checksum, and every recording made before the key existed, as it was, and the key stays in the save and in the recording's start state. A save from before the fix has no key and loads as a mine on stone, as it always did (D-05: saves may break). The skipped Europe replay test is switched on (now eight rounds), `mine_save_test.dart` pins the rest. K-31 is resolved by this row. | The cause K-31 gave was a guess; found by comparing the yield of every building of a started game before and after a save. | Decided |
| D-86 | 2026-12-22 | **Europe 2020 starts built up: more per city, a ring of walls, harbours, by the strength of the country.** Owner decisions in chat: the economy of Europe 2020 may be strong (so **no yield factor**: the yields are the normal ones, which also avoids a start yield that a save would not keep, D-85), more farms, lumber camps, mines and housing per city, a ring of walls round every city, harbours at the coast, oriented at the countries; the land of the countries (whole countries owned from round 1) is **not part of this** and stays open (see `europe_borders/ConceptEuropeBorders.md`). **What**: `CityPreset` gets `wallRing` and `harbours` (off for `modern`, `medieval` and `village`, so every existing start is as it was); `CityPresets.byStrength` (the tiers of `CityCount`, for presets) and `StartProfile.citiesByStrength` pick the preset by the strength of a faction, the nearest profile that says how cities are built deciding (a faction's own `cities`, else the scenario's, else the table, else the standard; `StartProfile.over` does not hand a table the single preset of its base). `CityBuilder` places the harbours on the core or right next to it on a tile that touches open water and where `BuildRules.zoneError` lets a harbour stand (at most `harbours` a city, three tiles apart), and the ring of walls on the tiles one step beyond the farthest tile of the core: on any land a unit can walk on that is free, in the country of the city, outside the core of every city and **not a place for a mine** (stone and iron are left to the mines: the review found that the ring first covered the iron that `StartIron` lays at the same distance, 22 countries then had no iron mine against 6 on main; a mine in the ring is a gate, as a harbour is), water and bare mountain leave a gap; the ring tiles of every city are kept free of farms first. **Europe 2020** has four tiers (from 1,000,000 / 250,000 / 50,000 million US dollars, else): 8 / 6 / 5 / 4 farms, 5 / 4 / 3 / 3 lumber camps, 3 / 2 / 2 / 1 mines, 3 to 4 / 3 to 4 / 3 / 2 to 3 housing, walls everywhere, 2 / 2 / 1 / 1 harbours a coastal city. First values, not tuned. **Measured** (seed 5, Dart VM): 1,921 buildings became 6,663 (3,108 walls, 392 mines, 124 harbours, 1,414 farms, 576 lumber camps), 268 cities of which 2 villages; every free tile of a ring holds a wall (or a harbour or mine as a gate), the walls stand on 67 % of the tiles of the full rings (the rest is water, bare mountain, the core of a neighbour, a border, a place for a mine); 4 countries without an iron mine (6 on main); the start takes 0.5 to 0.8 s, the save 0.6 to 2 MB, a round 15 % (easy) to 50 % (medium) longer (the mean of rounds 7 to 15: easy 270 to 308 ms, medium 671 to 991 ms; noisy, other work ran on the machine); 15 rounds with the easy and the medium computer players without errors, all 35 survive, the cities of the computer players about as many as before (301 against 299, 335 against 332), the food of the human after 15 rounds 12,985 against 3,985. The claimed land hardly changes (22,364 to 22,838 tiles of about 100,000): the new buildings stand inside the claims of their cities. Europe, Middle Ages and the free game are unchanged (`determinism_check` identical). | The owner asked for it after seeing that the start looked thin; the handover note on the borders says what the buildings claim. | Decided |
| D-87 | 2026-12-22 | **The wall ring runs over wood, fields and stone; only iron is left to the mines (it changes the ring rule of D-86).** The owner saw holes in the rings in the game and pointed out that an architect can build a wall on a wood, a field and stone: the rule of the game (`Tile.canBuildDefenceOn`) is any land a unit can walk on that holds no building, only water and bare mountain are out. D-86 had left every place for a mine (stone and iron) out of the ring, so that a mine in the ring was a gate; now the stone is walled and **only iron** is left to the mines (it is rare and a country must keep iron it can mine). **A first try of this decision walled the iron too** and laid the iron of `StartIron` beyond the ring; the review showed over seeds 1 to 40 that 22 of them left a country (Belgium 18 times) without iron it can mine: no tile was left in a small dense country, and natural iron under the ring does not count. So `StartIron` is as on main (it guarantees iron within 12 tiles of the capital) and the ring spares iron. **Changes**: (1) `CityBuilder._ringTile` leaves out the tiles with iron only. (2) With a ring (`CityPreset.wallRing`) the fields, camps and mines of a city may stand up to three tiles farther out than its claim, because the ring takes the inner band of the countryside: 12 % of them (327 of 2,688 on average over seeds 1 to 40) stand beyond the claim radius and so have no countryside bonus; they claim a little land of their own there. **Measured** (Dart VM; seeds 1 to 40 for the first three numbers, seed 5 for the rest): no country without iron it can mine (0 of 40 seeds; 22 of 40 for the first try); on average 5.7 of 36 countries without a mine on iron near the capital at the start; 1,497 farms, 749 lumber camps, 442 mines, 3,297 walls a start; seed 5: 7,163 buildings (3,310 walls, 1,506 farms, 724 lumber camps, 450 mines, 124 harbours), walls on 71 % of the tiles of the full rings, the rest is where no wall can stand: the other country or the sea 20.5 %, water 3.6 %, the core of another city 1.8 %, a mine in the ring as a gate 1 %, bare mountain 0.8 %, a harbour as a gate 0.6 %, free iron 0.3 %; 15 rounds with the easy and the medium computer players without errors, all 35 survive, 298 and 332 cities against 301 and 335 on the old start, a round about 20 % (easy) to 50 % (medium) longer (mean of rounds 7 to 15: 336 against 278 ms, 1,034 against 684 ms; noisy). Pinned by tests that fail without the rules (the ring runs over wood, a field and stone and covers no iron; no country is left without iron to mine, over 11 seeds that failed in the first try; every ring tile holds a wall or a harbour; the reach beyond the claim). | The owner's observation, the rule of the game, the measured holes in the rings, and the review of the first try. | Decided |
| D-88 | 2026-12-22 | **The ring is closed everywhere a wall can stand: the mines go elsewhere, and a wall runs along the border (it changes the ring rules of D-86 and D-87).** The owner saw in the game that a mine and a harbour stood in the ring and kept it open, and that the ring of a town at the border (Saarbrücken) was open on the side of the neighbour: the ring comes first, what stands in it goes elsewhere. **Changes (all in `CityBuilder`)**: (1) the ring is walled over iron too, no mine stands in it (49 mines stood in the ring before). (2) A country keeps iron it can mine where it can (D-87 showed a country can be left without in 22 of 40 seeds): if no free iron lies within `StartIron.ironReach` of its capital that no wall covers and where the rule of the game lets a mine stand (`BuildRules.zoneError`), the builder lays a deposit (mountain with iron, as `StartIron` does) on the nearest free grass tile outside every core and wall where a mine may stand; this is the norm, not the exception (22 of 36 countries on seed 5, 22.5 a start on average); only where there is no such tile, the wall tile with iron nearest to the capital stays open for a mine (this never happened in 120 starts). Some countries have no iron at all on some seeds, as before (Denmark; no site). (3) Where the ring would cross the border of the country, a wall runs along the border on the own side: the free tiles inside the ring that touch land of another country, a core tile of the city itself too (the cores of border towns reach to the border: of 74 cities with ring tiles in another country only 7 had a free tile outside the core there, but a core tile at the border is on average 2.8 per city); the housing has the core first, a core tile at the border is walled after it if it is still free; the tiles outside the cores are kept free of farms and camps first as before. **The price**: about 188 walls a start stand in cores, so the cities with no free core site rise from 3.8 to 7.1 a start (of 268) and the free core sites fall about 4 %; this touches the growth of a border town later, not the start. (4) A harbour takes a tile of the ring last and only as the first of its city (a gate in the wall): 17 of 115 harbours stand in the ring on seed 5 (26 of 124 before; the 9 second harbours that had only ring tiles are not built). **What stays open**: where no wall can stand: the other country or the sea (20 % of the tiles of the full rings), water 3.6 %, the core of another city 1.7 %, bare mountain 0.8 %. **Measured** (Dart VM; seeds 1 to 40 for the averages, seed 5 for the rest): no country without iron it can mine by the rule of the game over seeds 1 to 70 except Denmark on 2 (the old start: Slovenia 2, Denmark 2); 6.7 of 36 countries without a mine on iron near the capital at the start; per start 1,497 farms, 748 lumber camps, 437 mines, 3,583 walls; seed 5: 7,422 buildings (3,582 walls, 1,506 farms, 723 lumber camps, 447 mines, 115 harbours, 781 housing); every free tile of a ring outside the cores is a wall or a gate harbour; 15 rounds with the easy and the medium computer players without errors, all 35 survive, 300 and 334 cities against 301 and 335 on the old start, a round as long as the old start's (easy, mean of rounds 7 to 15: 299 against 305 ms) to 36 % longer (medium: 1,019 against 750 ms; noisy). Pinned by tests that fail without the rules (ring tiles are walls, no mine in the ring, few harbours in it; a wall along the border; no country is left without iron over twelve seeds, checked with the rule of the game; the iron deposits stay within the bound; walls over wood, fields, stone and iron). The legality condition of the iron check is not pinned by a seed. | The owner's observation in two screenshots, the rule of the game, the measured gaps, and the review of this change (no blocker; the border walls, the legality of the iron and the harbours were its findings). | Decided |
| D-89 | 2026-12-22 | **Europe, Middle Ages starts built up too: the build-up of Europe 2020 (D-86 to D-88) for the realms.** The owner asked for the walls and the rest in the second Europe scenario as well. **What**: `europe_medieval.dart` has four tiers by the strength of a realm (the sum over its lands; from 3,000,000 / 1,000,000 / 400,000, else: the thresholds of its city counts) with the numbers of Europe 2020 (farms 8 / 6 / 5 / 4, lumber camps 5 / 4 / 3 / 3, mines 3 / 2 / 2 / 1, housing 3 / 3 / 3 / 2, harbours 2 / 2 / 1 / 1, a ring of walls everywhere) **except the housing of a capital, which is 3 in every tier** (the review found that a fourth house, placed before the library and the university, pushed the capital's library out in 9 of 200 seeds and a university in one: a level 5 capital needs 18 people and three houses give 19) and the libraries of the Middle Ages on the cores (the capital a library and a university, the next two cities a library each: `CityPreset.medieval`'s `capitalCore`, `cityCore`, `cityCoreCities`); `StartProfile(era: 2, citiesByStrength: ...)` replaces `cities: CityPreset.medieval` (a profile with a table does not take the single preset of its base, D-86). The Ottomans' own profile (era 3) still wins for its era and inherits the table. No code of the kit changed: it is scenario data, as the concept says it should be. **Measured** (Dart VM, seeds 1 to 30, the human plays France): 89 cities, 2,628 buildings on seed 5 against 700 before; per start 251 housing (190 before), 511 farms, 259 lumber camps, 159 mines, 1,265 walls, 39 harbours; libraries (36.0) and universities (12.0) exactly as before over the 30 seeds, no realm over three libraries; 0.2 of 89 cities a village; every realm has iron it can mine near its capital by the rule of the game in all 30 seeds, 2.9 of 12 without a mine on iron at the start; 15 rounds with the easy and the medium computer players without errors, all 11 survive, 100 and 111 cities as before, a round of about the same length in absolute terms (easy, mean of rounds 7 to 15: 53 against 51 ms; medium: 102 against 60 ms; noisy). Pinned by tests: walls, harbours and the tiers (`europe_medieval_test.dart`), the iron over twelve seeds, the libraries as before, and that no wall runs along a border between two lands of the same realm (a mutation of the builder to the region index fails it); a mutation back to the old profile fails them. | The owner asked for it; the scenario is a file and the build-up needed no new code. | Decided |
| D-90 | 2026-12-22 | **Europe 2020: the land of the countries is built up with buildings: a wall along the border and outposts that fill the inside (`LandPreset`, `LandFiller`).** Owner decisions in chat: **no land apart from the buildings** (a base land for the scenario would be inconsistent with the free game: land is what buildings claim, as in every game), the border of a country must be clear, the inside is filled too, single holes are fine, a very strong economy is fine. **What**: `StartProfile.land` (a `LandPreset`: `borderWall`, `fillLevel`; null for every profile that says nothing, so every other scenario is as it was) and a start step `LandFiller` after the `CityBuilder`. **The border wall**: a wall on every free tile of a country that touches land of another country (not on water, bare mountain, iron or the core of a city); a wall holds its own tile, so the line marks the border and closes it to the units of the others at peace. **The fill**: outposts (a farm on grass, a lumber camp in forest, a mine on stone or iron) of level 5 (claim radius 2) on a grid whose diamonds tile the plane (`(x + 5 y) mod 13 = 0`; the tile next to the grid point where the point does not fit); an outpost stands inside the country (every tile of its diamond is land of the same country: no claim reaches over a border, into the sea or into free land), outside every core, where `BuildRules.zoneError` lets it stand, and only where the cities do not hold the land already (at least two fifths of its diamond are not held). Nothing is random. Europe 2020 switches it on (`land: LandPreset()`). The rules, the territory, the AI, the display, the saves and the free game are untouched. **Measured** (Dart VM, seed 5 unless said): 7,422 buildings became 16,525 (6,644 walls, 5,439 farms, 2,377 lumber camps, 901 mines); the land the countries hold through their buildings 18.4 % became **89.1 %** (a neighbour holds 1.4 %, nobody 9.4 %; every country over 60 %, the least Greece with 68 %: islands and coast); the save 2.1 MB became 4.8 MB; the start takes 1.1 s; every country has iron it can mine (60 seeds: 1 seed without, Denmark, which has none on some seeds as before, as on `main` with the rings; before the build-up of the cities 3); 15 rounds with the easy and the medium computer players without errors, all 35 survive, 302 and 337 cities against 300 and 334 without the land, the economy about ten times as strong (the human: 156,340 food and 73,795 wood after 15 rounds against 12,985 and 7,555; the computer players the same). **What the review found and how it stands**: (1) about 11 % of the new border walls (440 of 3,062 on seed 5, 410 to 490 a start) stand inside a claim of a neighbour's city or outpost that reaches over the border: each is a one-tile enclave of its own country (the territory allows it; `main` has 10 on seed 5 from the rings); this is wanted, it closes the line and lowers the share a neighbour holds (1.9 % to 1.4 %), and `BuildRules.zoneError` is not asked for a wall (it would open about 440 of 3,900 border tiles); (2) 306 of the 3,906 walkable border tiles hold no building: 216 lie in the core of a neighbour (held anyway), about 90 are bare iron (65 to 101 a start): real holes, kept so that a country keeps iron it can mine; (3) the outposts are checked against the land before the fill, as the finished game cannot show it (every building tile is its owner's). **The price in time** (a round, mean of rounds 5 to 10 on the VM): 239 ms with the rings only, 329 ms with the border wall (+38 %), 336 ms with the fill (+41 %), 434 ms with both (+82 %); the filler itself takes 80 to 130 ms, the peak memory 107 against 88 MB, medium computer players +71 % a round (1,061 against 621 ms); in the browser (headless Chromium, software rendering) the start takes 3.0 s against 2.2 s and a change of rounds 5.3 to 6.2 s against 3.4 to 4.3 s (+55 %): see the PR. A saving that was measured and not taken: a wall on one side of each border only (about 1,550 fewer walls, 3 to 17 % of the time), which leaves one country of each pair without a wall of its own. Pinned by tests that fail without the rules (the claim stays inside the country, a wall along the border, the fill, the legality of the outposts and the land the cities hold already, each checked by a mutation). | The owner's decision in chat; the numbers show what it costs. | Decided |
| D-91 | 2026-12-22 | **Europe, Middle Ages: the land of the realms is built up with buildings too (the land preset of D-90).** The owner asked for it. **What**: `europe_medieval.dart` has `land: LandPreset()` in its profile, as Europe 2020 has (a wall along the border of every realm, outposts of level 5 inside it); no code of the kit changed. The border of a **realm** is the border of its faction, not the borders between its lands (the Holy Roman Empire is Germany, Austria, Czechia, Switzerland, the Netherlands, Belgium and Slovenia: no wall runs along a border inside it). **Measured** (Dart VM): seed 5: 2,628 buildings became 11,221 (2,942 walls, 5,050 farms, 2,120 lumber camps, 681 mines, 39 harbours); the land the realms hold through their buildings 6.9 % became **90.0 %** (a neighbour holds 0.1 %, nobody 10.0 %; the least England with 79 %); over 40 seeds per start 2,958 walls, 5,039 farms, 2,147 lumber camps, 656 mines, libraries and universities as before (the fill does not touch the cores), every realm has iron it can mine near its capital (0 of 40 seeds without; 2.3 of 12 realms without a mine on iron near the capital at the start, 2.9 without the land; 0.1 without one anywhere); 15 rounds with the easy and the medium computer players without errors, all 11 survive, 100 and 111 cities as before; the economy far stronger (the human: 256,665 food and 132,465 wood after 15 rounds against 9,615 and 7,425; the computer players the same: the cap is 999,999,999); a round (mean of rounds 5 to 10) 64 to 112 ms (easy) and 94 to 227 ms (medium), small in absolute terms; in the browser (headless Chromium, software rendering) the start takes 2.6 s against 2.0 s and a change of rounds 1.7 to 2.3 s against 1.2 to 1.5 s. **What the review found and how it stands**: a wall keeps out the units of an ally too (the pathfinder lets every foreign building block, whoever it belongs to), so the border wall would have cut Portugal off from its allies (0 of 122 crossings free); **`LandFiller.fill` therefore takes `allied` and builds no wall between the factions of a start alliance** (the scenario's `alliances`; Spain, Portugal and France here, nothing in Europe 2020, which has none); every other border is walled (100 % of the tiles in the 20 pairs of realms); the walls of a war border (the Ottomans and Byzantium) stay: they can be breached, and a siege of a wall is a war. About 14 to 24 border walls stand in a claim of a neighbour (as in D-90). Pinned by tests (`europe_medieval_test.dart`): the realms hold their land (over 85 % in all, over 60 % each, neighbours under 2 %), the outposts stand inside the realm with their whole claim, the border of a realm is closed, the outposts are legal against the land before the fill; the tests of the build-up of the cities (walls, harbours, tiers, libraries, iron over twelve seeds) still hold. | The owner asked for it; the scenario is a file and the filler is the one of D-90. | Decided |
| D-92 | 2026-12-22 | **The map zoomed far out is the same in every game and shows the live land; its detail fades smoothly.** The owner asked for it: the special far map of the scenarios (the picture tinted by the static tables of the factions, their names at the middle of the raster country, a mark for every city) was made when no land belonged to the countries; now the land is what the buildings claim, so the picture shows that, and what was made for the size of Europe goes (a mark for each of 300 cities, names that are there at any size). **What**: (1) `WorldPicture` (the one picture of the far view, the mini map and the overview) is laid over with the **live territory** as the player knows it (`TerritoryView.ownerAt`, new: one question on the territory that the view was made from, masked by what the player has explored, no list): the colour of the owner (in a scenario the colour of the owner's faction, there are too many countries for the palette of the map; else the colour the map gives the player's opponents), the own land in gold, a darker pixel on a border between two owners; the picture is made again, in the background, when the land changes (the key holds the view); (2) the names of the far view are the **name signs of the map close up** (`LandSign`, the pieces of land and their owners' names; no table of countries); (3) **the detail fades with the zoom, each piece by its own size, with no step**: the mark of a city of the others by the pixels a tile has on the screen and the city's level (`FarWorldPainter.cityVisibility`: nothing with all of Europe on the screen for the smallest cities, all of it from about 3 pixels a tile; the own cities stay), the name of a land by the room the land has on the screen (`labelVisibility`: a small land is named when the map has come near enough, a large one from far out; the own land counts three times as large; a name that would lie over another fades out by how much of it is covered, so that none appears or goes at one zoom); the picture itself fades in over the terrain as before. **Generic**: nothing of the display knows Europe or a scenario: the land is the territory of the game, the names are the names of the players (a scenario's factions give them: `ScenarioStart` names each player after its faction), the colours are the factions' own (`Faction.colour`, else a palette) in a scenario and the map's colours in any other game; the second scenario (Europe, Middle Ages) shows its realms' names with no code of its own (tested). The factions stay the source of the overview's names and city counts and of the colours only. **The review** (Opus) found no blocker; it found and had fixed: the key of the picture held the ids of the opponents and not their colours (a picture kept stale colours when an opponent seen later moved the palette), the wiring of the far view, the mini map and the overview was untested (seven mutations survived; they are caught now, among them the overview ignoring what the player has explored), and the names went at one zoom when they overlapped. Not done, on purpose: `Game3DScreen` (the developer entry `lib/main_3d.dart`, which has no borders layer at all) gets no land. The switches of the borders and of the names under the globe button now also control the far view (defaults on; the overview ignores them). **Not changed**: the rules, the territory, the AI, the saves, the free game's rules; the factions of a scenario stay the source of the overview's names and city counts and of the colours; the colours of the map close up (the palette of eight for the opponents) are as they were (a scenario with 35 countries shows them in the colours of the factions on the far view only). **Measured** (browser, Europe 2020, Middle Ages, free game; headless Chromium): no error in the console zooming out step by step (18 steps), the far view, the mini map and the overview show the land, with all of Europe on the screen almost no city marks (a few of the large ones) and the names of the large countries, the small ones come in as the camera comes near. | The owner's decision in chat; the smoothness is the point. | Decided |
| D-93 | 2026-12-22 | **The way from the far view to the terrain is seen, not cut.** The owner sent a video (phone, Europe 2020): a tap on the far view froze the screen for about half a second and then the flat, north-up world picture was a tilted terrain with dark green patches that filled in from a corner. That is not a bug of the turn of the world (it turns upright below zoom 0.12 and is flat at 0.06, `IsoCamera.flatten`; the far picture fades out between 0.22 and 0.15, and a flight between the two zooms goes through both): the first frame with the terrain is expensive (the terrain is not made while the far view hides it: a profile of the web build after a tap shows most of the time in making the images of the terrain chunks, `createImageBitmap`, and half a second in the outlines of the tint of the land), and the flight was an `AnimationController` of 450 ms that follows the clock, so the frame that took half a second used up the whole flight and the next frame was the end of it. **What**: (1) the flight (`_flight`) is a ticker with its own clock that takes **a step of 50 ms at most** between two frames: a long frame no longer uses the flight up, the turn and the fade are seen frame by frame (it lasts longer on a device that needs long frames, and it is never cut; a person who asked for no motion gets the view at once, a far jump stops a flight that is on); (2) a terrain chunk that is **not made yet shows the picture of the world** (`TerrainBackdrop`: the picture of the far view, in the colours of the owners, in the projection of the map) instead of a plain patch, so that the far view turns into the terrain without dark patches; the picture is used only below the zoom where it is kept up to date (`_farPrefetch`), and a frame leaves the canvas as it found it also when the picture is gone. **Tried and not kept**: asking `TerritoryView.ownerAt` per tile in `ScenePainter._wholeLand` instead of the index over `TerritoryView.land` (96,000 tiles in Europe 2020, built in 11 to 14 ms): no gain (the cost is in the outlines), and empty chunks then count against the cache of 1,500 chunks, which thrashes on screens of 3,400 pixels and more. **Not done**: the half second itself (the chunks are made after the far view hides the terrain; making them ahead while the far view shows would cost the far view its smoothness and memory: open). **Measured** (headless Chromium with software rendering, about five times slower than a phone): the first frame after the tap takes 2.4 to 3.7 s, the sequence of pictures after the tap shows the land of the picture in place of the dark patches. Pinned by tests (each by a mutation that is caught): the flight does not end with a frame of two seconds and rises step by step, no flight for a person who asked for no motion, a chunk that is not made shows the picture (also of several tiles to a pixel) and a made one the terrain, the canvas is left as it was, the terrain is given the picture below `_farPrefetch` and not above. | The owner's video; the cut is a consequence of D-90 (more land to make) and of a flight that follows the clock. | Decided |
| D-94 | 2026-12-23 | **One map at every zoom: the separate far view is gone.** The owner, after two videos: the map zoomed out must be the same map with less on it, in every game and for much larger maps to come; a picture of the world laid over the map (D-92, D-93), with its own marks, names and an upright turn, is another map. **What**: (1) `FarWorldPainter` and its pictures are removed from the map, and with them the turn upright (the projection is the same at every zoom: `IsoCamera` has no `flatten`); (2) below the zoom a small world ever reaches (`IsoCamera.detailStart` 0.25, fully from 0.2) the same land is drawn at **far levels** (`TerrainCoarse`): squares of 16 x 16 cells of 1, 2, 4 ... tiles, so that a cell is 6 pixels wide or more (the work on the screen does not grow with the world), in the projection and the ground colours of the terrain (meadows, forest, rock and snow, water, beaches, light on the slopes), the land of the owners tinted as close up and the borders as coloured cells, unexplored land dark; a square not made yet shows a quick, flat form at once and is made in full in the next frames; looking keeps no tiles (`TileMap.terrainAt`: the whole of Europe on a phone would otherwise add about 1.5 million tiles to the map), and a square is made again only when the kind of a tile or the land of an owner changes; the same far level stands in for a chunk of the near terrain that is not made yet (replaces the picture backdrop of D-93); (3) the layer of things and signs is the same one at every zoom and only shows less (`SceneDetail`: outposts from 0.55 down, then walls and the other buildings, units and the city centres when a few pixels wide, the selected unit and building always; each thing by a threshold of its own tile, so a field thins out bit by bit); the signs of the lands show by the size of the piece, the large and own ones first, never over one another, and smaller (down to two thirds); (4) a tap below a zoom of 0.15 zooms in. The mini map and the world overview (their own windows) keep the picture of the world (`WorldPicture`). **Not measured on a phone**: the numbers are from a headless browser with software rendering. | The owner's decision in chat: the same map, not a second component. | Decided |
| D-95 | 2026-12-23 | **Countries that can be told apart, and signs one can see through.** The owner: the opponents' colours must show which country is where, and the signs covered so much of the map that it could not be read. **What**: (1) in a scenario every country gets a colour of its own from `FactionColors` (42 colours, none blue like the sea), chosen so that countries lying beside each other (across a border or a strait) differ as much as possible; measured for Europe 2020 the closest pair of neighbours is 0.22 apart in OKLab, for the Middle Ages 0.32. The same colours are used on the map, the mini map, the overview and in the menus (`OwnerColors.assigned`); the player's own land stays blue on the map. `Faction.colour` of the scenario data is **no longer used** for this; a free game keeps the eight opponent colours (olive, lost on grass, is now white); (2) far out the whole land is coloured by its owner (0.34, 0.48 with the switch that colours the land), with stronger borders, whatever the switch says; (3) the signs are see-through (55 %), and far out small: the colour dot, the name and only a status that is worth a sign. | The owner's decision in chat. | Decided |
| D-96 | 2026-12-26 | **Europe 2020 starts in the modern age (era V), every start building three levels higher.** Owner decision: cities at level 6, capitals at 8, everything else by `StartProfile.extraLevels` (up to a type's maximum: housing 3, library and university 1), with the libraries that keep the research. Research costs and incomes unchanged, a rebalancing comes later: the first research is affordable late (about round 48 for Germany without building more). A city without room for its housing stays a village of level 2. | The scenario and the store said "today". | Decided |
| D-97 | 2027-01-02 | **Missions may lay an airfield for a side** (`Lay(x, y, level:)`): finished and at full health when a trigger acts, on the nearest free land tile if that one is taken, nowhere if there is none. The player has no duty to build it. | Owner: in the last chapters the airfields were so far back that aircraft reached next to nothing. An enemy airfield cannot be the answer: it is taken only once shot down to a quarter, and may be destroyed on the way. | Decided (owner) |

## 10. Alternatives considered

| ID | Alternative | Why it was considered | Why it was not chosen |
|---|---|---|---|
| A-01 | A **registry** that maps scenario ids to files, reachable from `TileMap` | One lookup place | Closes the cycle `tile_map -> registry -> scenario files -> kit -> GameState -> tile_map`; first "sanctioned" as an exempt import, then rejected (D-19). |
| A-02 | **Separate pub packages** for world, kit and scenarios | Hard layering | Packaging the whole engine does not help, it is one connected import block (2.1), and packaging does not fix web tree-shaking (a catalog that references every scenario keeps every scenario in the bundle; assets or deferred imports do); tests and tools need kit, scenarios and engine together. Two entry points instead (D-31). **Corrected 2026-12-20:** the earlier reason "no pub workspace exists" was wrong, a path package needs no workspace (`flutter_app` and `backend_service` already path-depend on `game_core`). For the **world layer alone**, which imports nothing of the engine (`world_gen.dart` and `world_source.dart` import only `dart:` libraries), a real path package `packages/game_world` is proposed, Q-13. |
| A-03 | A **generic step pipeline** for the start | Looks clean | Order is load-bearing for the id stream; the start is shared small steps in a per-kind fixed order. |
| A-04 | **Inject an `IdGenerator`** into the start | A pure start | Forks central code and the AI draws from the same `GameRng`; pinning the stream with tests is enough. |
| A-05 | **`const` scenario values** | Compile-time values | `copyWith` variants are not const; top-level `final` with const sections instead. |
| A-06 | **Bans, objectives, time limit, per-player defeat, ranking by score gained, a game-over text change** (planned in v4) | Variety for scenarios | Dropped by the owner (D-03). Also removes the AI pre-check audit that existed for bans. |
| A-07 | **Locked blocs** (a bloc whose members the AI diplomacy may not break up) | Stable WW2 alliances | Dropped: alliances will be reworked centrally (D-07). |
| A-08 | **Migration of old saves** (checksum-neutral `withView` gating, `contentHash`, versions) | Keep test saves | Dropped by the owner (D-05). |
| A-09 | **A scenario timeline / scripted events** | Historic events | Dropped (D-08); nothing in the concept needs a hook in the turn loop. |
| A-10 | **A validation layer** for scenario authors (era presets, alliances, libraries) | Catch mistakes | Owner: "if I define it badly, so be it" (D-14). Tests exist only for our own central tables. |
| A-11 | **`SetupPolicy` mirroring `GameSetup` field by field** | Typed per field | A new option would need edits in three places; `preset: GameSetup` + `fixed`/`hidden` sets instead. |
| A-12 | **Optional capability interfaces on `WorldSource`** with `is` checks | Small types | Nothing breaks under decorators with nullable capability getters on a base class (D-23). |
| A-13 | A free **`TileAdjuster` hook** for relief | Flexibility | Relief is one generic behaviour (`world.relief`); the 0.3-iron rule stays in `TileMap`. |
| A-14 | **One dense raster** at any size | Simple | 2 GiB at the engine ceiling; a chunked, RLE, lazily decoded binary format instead. |
| A-15 | **Maps as generated Dart source** (today) | No async loading | Every map in the catalog lands in the web bundle and compile time; 20+ maps do not scale (D-25). |
| A-16 | **One pipeline script per map** | Quick | 20 near-duplicates; one generic pipeline with a small config per map and per layer. |
| A-17 | **Free game as a separate start** (variant A, share only `StartSteps`) | Smaller change, no risk to the free start | Two start implementations to keep in step, a second place for every start feature; the owner chose B (D-16): "less duplication and a cleaner architecture". The risk is contained by differential tests and its own PR. |
| A-18 | **A new `GameStarter` replacing `InitGameForGuiService`** | One start API | The frozen AI trainer, the tools and tests (39 files call `initAITestGame` alone) use it with its current signatures; it stays as a thin façade (D-26). |
| A-19 | **Three orthogonal axes** (world spec x placement x player source) | Flexible | 8 combinations, 2 valid; a sealed `StartKind` makes the invalid ones unrepresentable (D-29). |
| A-20 | **Hard-coded hashes** "after about 10 AI rounds" as goldens | Simple | Move with every AI change; the earlier plan already rejected pinned free-start checksums for that reason. Differential tests instead (D-32). |
| A-21 | **`ScenarioMeta` as a separate type now** | Deferred loading of scenario bodies | Not needed yet (YAGNI); recorded in 6.8. |
| A-22 | **Dart extension types** for `FactionId` / `MapId` | Type safety | Needs SDK >= 3.3; `game_core` declares `>=3.0.0` (C-09). |
| A-23 | **Nested asset folders** per map | Tidy | Flutter asset folders are not recursive: one `pubspec.yaml` line per map (C-08). |
| A-24 | **Assets at the repository root** (`assets/maps/`) | Shared by tools | The existing `../assets/images/` is an empty folder; a spike decides, default `flutter_app/assets/maps/` (Q-01). |
| A-25 | **Run the start in an isolate / `compute`** to keep the web UI responsive | Smooth UI | `GameRng` static state is per isolate; the id stream would diverge (D-37). Progress is shown before the synchronous build. |
| A-26 | **Run the map pipeline in CI** | Always fresh | Network, 11 MB of elevation tiles and pinning issues; assets are committed, the catalog smoke test checks them. |
| A-27 | **`SiteNames` as a terrain capability** (names from the terrain map) | One place | Medieval Europe on terrain `europe` would show modern names; start sites are region-layer data (they snap onto a region's own land and depend on the start policy). Names come from the region layer; the gazetteer is a later terrain-level addition. |
| A-28 | **Bulk start data as a Dart module** next to the scenario file | Typed | Contradicts "only ids are Dart"; grows the web bundle (D-35). |
| A-29 | **Three library entry points** (`game_core`, `scenario`, `scenarios`) | Visible layers | The kit must be reachable by the services that start the free game; `game_core.dart` exports engine + kit + services (D-31). |
| A-30 | **A third dialog layout** for the must-answer setup | Reuse the old dialog | A page with `PopScope(canPop: false)` over the same screen avoids a third layout (D-17). |
| A-31 | **Questions asked back to the owner and answers.** "Is one file per scenario sensible?" Yes, with bulk data separate and no field without an existing mechanism. "What is a locked bloc?" Dropped. "Why does the draft say a campaign must not copy that gameplay?" Misread, corrected (D-01). "Can WorldGen and RasterWorld be consolidated, as one world with two modes?" In this concept they share the `WorldSource` base class (generated world and raster world are its two implementations, `WorldGen` and `WorldKind` move into `world/`); the consolidation that was decided is the start (A and B), where it removes duplicated code. | Owner asked to question everything. | Recorded for memory. |
| A-32 | **An atomic `adoptGame`** (replace the state in one step) | No intermediate empty state | Breaks the screens' new-game detection (`game_screen.dart:452-470`): the old recording keeps running, the explored area is not cleared, the autosaver is not reset. Two-step emission kept until an explicit game generation exists (D-45). |
| A-33 | **Make the engine block's internal cycle a prerequisite** (move round-end, score and stats into `rules/` first) | A clean layering | A large change with no benefit for the start; a recorded allowlist that can only shrink instead (D-49). It stays an optional hygiene step. |
| A-34 | **Register the built-in maps in `WorldCatalog` at startup** | One lookup place | An implicit init-order dependency for the app, tools, tests and `backend_service`; a plain lookup function instead (D-51). |
| A-35 | **New terrain kinds per scenario** (desert, jungle, steppe, ice) | Historical maps look better | `TileType` is read in 49 files, 8 under the frozen `agents/`, and very likely forms part of the trained network's inputs (the feature code was not read in full for this concept). A central change outside this concept (C-13); an optional vegetation layer uses the existing kinds (6.8). |
| A-36 | **Change the AI to simplify the concept** (owner's question, 2026-12-20): profiles and play styles read from the game state and a `reset()` that clears them; score/stats and round-end in `rules/` without shims; the trainer calling the start directly; pinned goldens instead of the legacy oracle | Fewer moving parts in the start (`StartedGame.profiles`, `defaultProfile`, the turn-service rule, the profile tests), no shims, no frozen-edge exception | **Not chosen (confirmed by the owner, D-53).** The AI is tuned and still changes, and the trained network (weeks of training) cannot be retrained; any AI change would have to be provably neutral (`determinism_check` identical), and the saving is small and concentrated in the AI-profile handling (6.13). Two neutral changes were recorded as an option and are **dropped** by D-53 (the many call sites make the saving small). Changes to what the network sees (tile kinds, coordinate scaling, unit and building kinds, feature code) are ruled out. |

## 11. Software architecture

### 11.1 Components and responsibilities

Layer order (imports go left to right only): **world -> engine (models, rules, commands, agents) -> kit -> services (adapter) -> scenarios -> app**.

| Module (under `packages/game_core/lib/src/` unless stated; `world/` and `maps/` are folders of the new package `packages/game_world/lib/src/`, D-56) | Layer | New / changed | Responsibility |
|---|---|---|---|
| `world/` | world | new | `WorldSource` (base class: `kindAt(x, y)` + nullable `frame`, `relief`), `WorldFrame`, `ReliefLayer`, `RasterWorld` (chunked, `fromBytes`, codec encode+decode), `RegionLayer` (border raster, region table, start sites, name overrides), `WorldGen` / `WorldKind` (moved here), `WorldCatalog` (`layer`, `ensureLoaded`; the loaded asset maps), `MapBytesLoader`, `MapNotLoadedError`. Imports nothing of the engine. |
| `maps/` | above world | new (interim) | The table of **built-in maps** and the plain lookup `Maps.worldOf(mapId)` (built-in table first, then the loaded asset maps of `WorldCatalog`; no registration order), and Europe's current Dart data until Phase M moves all maps to binary assets. Imports `world/` only. |
| `models/map/tile_map.dart` | engine | changed | `TileMap(seed, style, mapId)` holds a `WorldSource` from `Maps.worldOf(mapId)` (none for the classic style, whose generator is inside `TileMap`); `mapId`; `scenario` stays as an alias getter (the `ui_scene` contract); named constructors `generated(seed, style)` / `fixed(mapId)` and `pristine()`, so map identity is built in one place (also `setWorldStyle` in `game_state_notifier.dart:118`, `GameState.initial/empty`, `terrain_events.dart:197-200`, the start); `isValidPosition` from the world's frame; real mountains from `world.relief` (the 0.3-iron rule stays here); `isValidPosition` later from the frame. The `_world is EuropeWorld` test and `europeScenario` / `nationIndexAt` go. |
| `models/game/scenario_state.dart` | engine | new | `ScenarioState {id, regions, factionOf, allianceLimit?}`; the new `GameState` field for scenarios (`GameState.scenario`, optional; D-20) next to the optional `aiStyles` (D-62). |
| `models/game/started_game.dart` | engine | new | `StartedGame {state, profiles, focus}` (so the notifier can name it without importing the kit) and the accessor `GameState.regionLayer`. |
| `rules/city_area.dart` | engine | changed | Real names through `WorldCatalog.layer(state.scenario?.regions)` (no Europe constant, no import of `europe_data`). |
| `rules/start/settler_circle.dart` | engine | new | `placeSettlerCircle(state, ids, radius, rng)`: the one circle placement (moved from `init_game_for_gui_service.dart`, unchanged algorithm). |
| `models/game/game_setup.dart` | engine | changed | `scenario` field removed; `nation` renamed `faction`; `StartDistance` stays (imported by the frozen AI trainer). |
| `scenario/` (the kit) | kit | new | `Scenario` (+ `Scenario.free`), `StartKind` (`CircleStart`, `SiteStart`), `StartPlan` (+ `Seat`), `Faction`, `SetupPolicy` + `SetupOption`, `StartProfile`, `Factions` + `FactionTerritory`, `Alliance` / `War`, `CityCount`, `presets/{era,city}.dart`, `ScenarioStart`, and the small ordered steps `start/{players,ai_seat,options,city_founder,city_builder,iron,research_seed,relations}.dart`. |
| `services/controlService/init_game_for_gui_service.dart` | adapter | changed (thin) | The **façade**: provider and the signatures of `initSinglePlayerGame`, `initAITestGame`, `initCustomGame` kept; each builds a `StartPlan`, calls `ScenarioStart.build(plan)`, `adoptGame`. |
| `services/game/game_state_notifier.dart` | adapter | changed | `adoptGame(StartedGame)`; load goes through it with profiles derived from `aiLevels`. |
| `services/controlService/game_starter.dart` | adapter | new | `GameStarter` (D-65): `start(scenario, setup)`, `load(json)`, the injected `mapBytesLoaderProvider`, the optional async phase hook, in-flight guard, typed outcome; and `gameGenerationProvider` (D-66). |
| `packages/game_scenarios/lib/<id>/<id>.dart` | scenarios (own package) | new | One scenario value each; Europe 2020 first, "Europe, Middle Ages" as the proof. |
| `packages/game_scenarios/lib/game_scenarios.dart` | scenarios (own package) | new | `ScenarioCatalog`: **the only composition root**; imports every scenario. |
| `flutter_app/lib/providers/...` | app | new | `scenarioCatalogProvider`, `activeScenarioProvider`, `factionViewProvider`: the only importer of `scenarios.dart`. |
| `flutter_app/lib/screens/start/` | app | changed | `ScenarioMenu` (from the catalog), `GameSetupScreen`, `GameOptionsPanel`; the reaction to a new game (explored area, autosaver, recording session, zoom) listens to the game generation. |
| `tool/scenario_maps/` | tooling | new (Phase M) | The generic Python pipeline (input adapters: Natural Earth, GeoJSON, region image, explicit sites) and its configs; `tool/europe_map/build_europe.py` retires. |

**Packages and entry points.** Three packages: the existing `packages/game_core`, the new **`packages/game_world`** (D-56) and the new **`packages/game_scenarios`** (D-67). `package:game_core/game_core.dart` (engine, kit, services; **without** today's `europe_*` exports in `models.dart`) is the entry point of `game_core`; `package:game_scenarios/game_scenarios.dart` (catalog and scenarios; imported by one app file) is the entry point of the scenarios package, which depends on `game_core` by path and holds the scenario files, the catalog and the bulk start data (the kit stays in `game_core`, because the façade starts the free game through it); `package:game_world/game_world.dart` is the world package's entry and `package:game_world/io.dart` holds `FileMapLoader` (`dart:io` stays out of the main entries).

**What `game_world` contains:** `WorldSource`, `WorldKind`, `WorldFrame`, `ReliefLayer`, `RasterWorld` (chunked, `fromBytes`), the binary codec (encode and decode), `RegionLayer`, `WorldGen` (it imports only `dart:` libraries), the interim Europe data (raster, nations, `EuropeWorld`), `WorldCatalog`, `Maps.worldOf`, `MapBytesLoader`, `MapNotLoadedError` and `io.dart`. **What stays out:** `TileMap`, `Tile`, `TileType`, `Position` and every rule (they are engine models). `game_core` depends on `game_world` by path; the app, the tools and the tests depend on all three. Longer term the owner wants more packages; the engine block (models, rules, commands, agents, engine-side services) cannot be split further until its internal import edges are gone (2.1, D-49).

### 11.2 Data model and persistence

- **`GameState.scenario`**: `ScenarioState`, optional, `null` for the free game, JSON written only when set: `{'id': ..., 'regions': ..., 'factions': {playerId: factionId}}`, keys sorted, so the same game gives the same JSON. `copyWith` cannot clear it (a new game starts from `GameState.empty()`). The scenario **definition is never saved**; the catalog supplies it by id.
- **`TileMap.toJson`**: keeps `seed`, `style`, `overrides`; the map id is written when set (under `mapId`; `fromJson` also reads the old `scenario` key; the free game never writes it, so its JSON does not move). `TileMap.toJson` does **not** contain the raster: a change of the raster decode is invisible to any `toJson` golden (hence the world fingerprint test, 17).
- **`GameState.aiStyles`** (D-62): optional map player id to play style, written only when a style was chosen; the differential tests compare the profile table (not the JSON hash) for such games (K-30). `ScenarioState` also carries the optional `allianceLimit` (D-63).
- **Not stored**: the scenario definition, the region layer, `FactionTerritory`, the faction display, AI play styles (Q-03), the catalog. **Derived**: era from completed technologies, city areas, real names (from the layer by id), faction colours.
- **Saves**: free-game saves and `tool/saves/*` keep loading (the field is optional). Europe saves of the test phase may break (D-05). `SaveGameService.loadGame` peeks the map and layer ids and `await`s `ensureLoaded` for both before `GameState.fromJson`.
- **Remembered setups** (SharedPreferences) are per scenario id; the old `nation` key is not migrated (an unknown faction falls back to the default).

### 11.3 Interfaces and commands

Every entry point that must change (checked 2026-12-20; 4 free-start entry points, 3 load sites, 4 new-game sites):

| Entry point | Today | After |
|---|---|---|
| `initSinglePlayerGame(setup:)` | free start, mutates the notifier | façade: `Scenario.free.resolve(setup)` -> `StartPlan` -> `ScenarioStart.build(plan)` -> `adoptGame`; returns `bool` |
| `initAITestGame(...)` (AI trainer, tools, tests: 39 files) | circle start for AI-only games | façade over the same circle placement; fingerprint unchanged (guarded by `determinism_check`) |
| `initCustomGame(...)` (its only app caller, the hot-seat dialog at `game_screen.dart:2223`, is removed by D-70; 4 files, tests and tools, remain) | circle start with explicit players | façade, same |
| `initMultiPlayerGame` | no caller | deleted |
| Hot-seat dialog `_MultiplayerSetupDialog` (`game_screen.dart:2184-2330`) | its own player list (`PlayerConfig`), starts through `initCustomGame` | removed with its menu entry (D-70) |
| `backend_service/` (`game_api_service.dart:30`, `api_router.dart:112-128`) | `GameController.startNewGame` + `addHumanPlayer` / `addAIPlayer`, no settlers, no options | out of scope; compiled in CI (D-70) |
| About 15 tools (`determinism_check.dart:41-53`, `tournament.dart`, `acceptance_sim.dart`, `bench/sim.dart`, ...) | rebuild levels, handicap and options after `initAITestGame` | keep working through the façade; offered `StartPlan.circle(...)` helpers in the shared fixtures (not `train_es`) |
| `EuropeStartService.start` | second start | deleted; `ScenarioStart.build(europe2020, ...)` |
| `StartFlow` / `GameScreen._newGame` / `Game3DScreen._newGame` | each repeat the start and the camera steps | `GameStarter.start(scenario, setup)` |
| `SaveGameService.loadGame`, `GameRecorder` replay, tools | `GameState.fromJson`, `notifier.loadGameState` | `GameStarter.load` (the three load sites become one): `ensureLoaded(map, layer)` first; `adoptGame` with profiles derived from `aiLevels` |
| `TileMap(...)`, `TileMap.fromJson`, `terrain_events.dart:197-200` | map identity assembled in more than one place | `TileMap.generated` / `TileMap.fixed` / `pristine()`; also `setWorldStyle` (which today silently drops the map id), `GameState.initial/empty` and the start use them |
| `CityArea._nameAll` | gated by `map.scenario == europe`, reads `europeNations` | reads `WorldCatalog.layer(state.scenario?.regions)` |
| `ExploredArea.showWorld`, `WorldImage` (cache key line 66) | Europe knowledge | reads `state.map.frame`; key includes the layer id |
| `SettingsService.loadScenarioSetup` (`settings_service.dart:59`) | `GameSetup(scenario:, nation: EuropeStartService.defaultNation)` | `loadSetup(Scenario)` |
| Engine hook **H4 (later)** | `Diplomacy.maxAlliance` static | a game setting `allianceLimit` (6.8) |

There are no new game **commands** (nothing in play changes); the recorded game's first states come from `adoptGame` as today.

### 11.4 Determinism, performance and platform constraints

- **Id stream.** Unit, building and city ids come from the global `GameRng` (also drawn by the AI's code). The differential tests compare, for the free game and Europe, the full `toJson` hash, `GameRng.idCalls` **and a probe of the `GameRng.misc` stream** after the start (the circle placement draws from it).
- **Never in an isolate** (C-05). The web start blocks for roughly 0.2-0.6 s (not re-measured): progress is painted before the synchronous build, after the `await ensureLoaded`.
- **Raster decode**: invisible to `toJson`; the world fingerprint (hash of `kindAt`, region index, relief and `getTileAt(x, y).type`/resource over the whole Europe frame for two seeds) protects PR 2 and Phase M.
- **Memory**: loaded worlds stay process-wide; only chunks are evicted (an optional `release(mapId)` when a game ends); the world picture is built from the raster, never through `TileMap.getTile`'s unbounded cache (6.8).
- **Web**: `rootBundle` keys for the asset folder must be verified in the deployed web build (a smoke test that loads one map in the PR web build); `dart:io` stays behind `maps_io.dart`.
- **Mobile**: every asset is bundled (decision point 6.3).

### 11.5 Architecture decision records (ADR)

#### ADR-001: Maps below the engine, scenarios above it

- **Status:** Proposed (the direction is owner-accepted, D-19)
- **Date:** 2026-12-19
- **Context:** A registry from scenario id to scenario file that `TileMap` had to reach closes a cycle (`tile_map -> registry -> scenario files -> kit -> GameSetup/GameState -> tile_map`).
- **Decision:** `TileMap` holds a `WorldSource` by map id from `WorldCatalog` (world layer, imports nothing of the engine); the kit and the scenarios import the engine, never the other way round.
- **Consequences:** Positive: no cycle, no exempt import. Negative: `tile_map.dart`, `city_area.dart` and the barrel are touched early (PR 2), protected by differential tests. This reverses the earlier statement that the engine is touched in two places only.
- **Alternatives:** A-01, A-02.

#### ADR-002: One scenario is one immutable value in one file

- **Status:** Proposed (owner request D-10)
- **Date:** 2026-12-19
- **Context:** Europe's configuration is spread over about seven places.
- **Decision:** A scenario is a top-level `final` `Scenario` value with const sections and one top-level `copyWith`; bulk data stays in a data file by id.
- **Consequences:** A new scenario is one file and one catalog line; variants are `copyWith`; the file is the easiest thing to review. Limit: no field without an existing mechanism behind it.
- **Alternatives:** A-05, A-28.

#### ADR-003: The free game starts through the same `ScenarioStart`, behind a façade

- **Status:** Proposed (owner decision D-16; façade D-26)
- **Date:** 2026-12-20
- **Context:** Two starts duplicate each other; the free start has four public entry points used by the frozen AI trainer, the tools and tests (39 files call `initAITestGame`); `determinism_check` uses `initAITestGame`.
- **Decision:** `Scenario.free` is `CircleStart`; all circle variants share `placeSettlerCircle`; `InitGameForGuiService` stays as a thin synchronous façade (same path, provider, signatures) that builds a `StartPlan` and delegates.
- **Consequences:** One start implementation; `determinism_check` guards the new path; the move happens once, in PR 4, under a differential oracle.
- **Alternatives:** A-17, A-18.

#### ADR-004: `StartKind` (sealed) + `StartPlan` + `StartedGame`

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** World spec, placement and player source are three axes with 2 valid combinations of 8; a start must return the AI profiles because play styles are not in `GameState`.
- **Decision:** `sealed StartKind` (`CircleStart | SiteStart`), a resolved UI-free `StartPlan` (seats, kind, options, world seed), `ScenarioStart.build(plan)` returning `StartedGame {state, profiles, focus}`; not-applicable options derive from the kind.
- **Consequences:** Invalid combinations are unrepresentable; the façade methods and the setup screen both produce plans; exhaustive `switch` in the UI.
- **Alternatives:** A-19.

#### ADR-005: `adoptGame` is the one way a game enters the notifier

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** `TurnOrchestrator.reset()` clears only the agents (`turn_orchestrator.dart:100`), so per-player profiles and applied levels survive `startNewGame` and `loadGameState`; the orchestrator applies `aiLevels` by level **name** only, so a play style is lost.
- **Decision:** `adoptGame(StartedGame)`: reset; clear per-player profiles through the **turn service's** `setAiProfile(<current default>)` (not the notifier's, which also rewrites `aiLevels`); install the table with the turn service's `setAiPlayerProfile`; emit the empty state, then set the state (the screens detect a new game from that sequence). Load uses it with profiles derived from `aiLevels`. *Amended 2026-12-20 after the final review (D-45).*
- **Consequences:** Stale profiles cannot leak; styles chosen at the start reach the orchestrator; no change to `agents/`. Test: profile table equals the legacy start's; start B after A equals fresh B.
- **Alternatives:** applying profiles lazily from `aiLevels` (loses styles; the UI reads `aiProfileOf` before round 1).

#### ADR-006: `ScenarioState {id, regions, factionOf}` and `RegionLayer` in `world/`

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** Engine code that runs during play (`CityArea` names) needs region data; `rules/` must not import `scenario/`; grouped factions need a region-to-faction test.
- **Decision:** `RegionLayer` is a world-layer type reached by `WorldCatalog.layer(id)`; `ScenarioState` carries the layer id; `FactionTerritory` is built once and shared by the start and `FactionView`.
- **Consequences:** No cycle; medieval Europe on terrain `europe` shows its own names; `ensureLoaded(map, layer)`; picture caches key on the layer.
- **Alternatives:** A-27.

#### ADR-007: Binary self-describing map assets and one generic pipeline

- **Status:** Proposed
- **Date:** 2026-12-19
- **Context:** 20+ maps, most with a map of their own; Dart-source maps do not scale; one huge dense raster is 2 GiB at the engine ceiling.
- **Decision:** Terrain maps and region layers are binary assets in one flat folder, chunked and RLE-compressed, with a header that carries frame, km per tile, versions and hashes; one Python pipeline with one config per map/layer; one Dart codec; Europe is config no. 1.
- **Consequences:** A new scenario is data, not code; assets are committed; mobile bundles all assets (decision point); an asset-location spike precedes Phase M.
- **Alternatives:** A-14, A-15, A-16, A-23, A-24.

#### ADR-008: Layering is a tested import closure with one frozen exception

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** Four files under `lib/src` import `package:game_core/game_core.dart`; the barrel exports services, agents, rules and commands, so every model transitively imports everything; `agents/neural` imports the start service (frozen).
- **Decision:** No self-barrel imports under `lib/src`; a test computes the transitive import closure of each layer and fails on a violation; the frozen façade edge (`agents/neural/{game_env,episode}.dart` -> the façade) is cut in the closure and is the only way from the engine block into the kit; **today's internal edges of the engine block** (2.1) are recorded in an allowlist in PR 1 (measuring mode) that can only shrink. *Amended 2026-12-20 (D-49): the first version claimed one frozen edge; the code has more.*
- **Consequences:** The layering is provable; `game_core.dart` exports engine, kit and services; the catalog (`scenarios.dart`) is a separate entry point.
- **Alternatives:** A-02, A-29.

#### ADR-009: Differential tests and a CI that runs them

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** The AI changes in parallel (pinned hashes break); `toJson` is blind to the raster and to play styles; CI runs neither `flutter test` nor `determinism_check` on pull requests.
- **Decision:** Keep a frozen legacy copy of the free start and the Europe start as a test-only oracle until PR 4 is merged and compare the new start against it in the same commit; add the world fingerprint; add CI jobs: `flutter test`, base-versus-head `determinism_check`.
- **Consequences:** Proof independent of AI behaviour; some CI minutes; the oracle files are deleted after PR 4.
- **Alternatives:** A-20.

#### ADR-010: One setup screen and one `GameStarter` in `game_core`

- **Status:** Proposed (owner D-17)
- **Date:** 2026-12-20
- **Context:** Three setup UIs duplicate the options; four new-game sites and three load sites repeat start steps.
- **Decision:** One `GameSetupScreen` (local draft state, exhaustive `switch` on the start kind, `PopScope` for the must-answer variant) and one stateless `GameOptionsPanel` driven by a derived option list; `GameStarter` owns start, adopt, camera and recording, async, in-flight guard, typed outcome.
- **Consequences:** `new_game_screen.dart` shrinks; `europe_setup_screen.dart`, `NewGameDialog`'s layout and `ScenarioInfo` go; the screens' tests are ported with one set of keys (the screen's).
- **Alternatives:** A-30.

### 11.6 Layering and the import rules

```
world/           WorldSource, WorldFrame, ReliefLayer, RasterWorld, RegionLayer, WorldGen, WorldCatalog, MapBytesLoader   imports nothing of the engine   (the package `packages/game_world`, D-56)
maps/            built-in table + Maps.worldOf; INTERIM Dart data of Europe until Phase M                                  imports world/ only
engine block     models, rules, commands, agents and the engine-side services (notifier, turn_service, score, stats)       ONE connected import block today (2.1); not changed by this concept
scenario/        the kit                                                                                                    imports the engine block, world/ and maps/
services/controlService/   the adapter: the façade and GameStarter                                                                          imports the engine block and the kit
scenarios/       the package game_scenarios (D-67): <id>/<id>.dart, scenarios.dart (the ONLY composition root)                                                 imports the kit (and, interim, maps/europe)
flutter_app      providers (the only importer of scenarios.dart), screens, ui3d, widgets
```

**What is tested** (transitive import closure, computed on the real import graph): (1) nothing under `world/` imports `maps/` or the engine, `maps/` imports `world/` only (the package boundary of `game_world` makes the compiler enforce the engine part); (2) **no file of the engine block imports `scenario/` or `scenarios/`**, with the frozen façade edge (`agents/neural/game_env.dart`, `episode.dart` -> `services/controlService/init_game_for_gui_service.dart`) cut, because `agents/` is not changed (C-01); (3) no file under `lib/src` imports the public barrel; (4) the **internal edges of the engine block** listed in 2.1 are recorded in an allowlist file in PR 1 (measuring mode) that **can only shrink**; (5) in the app, `lib/ui3d/**` and `lib/widgets/**` import the kit's types only (never `scenarios.dart` or maps).

**Optional hygiene (not a prerequisite, D-49).** Six of those edges disappear if the pure `TurnService.finishRound`, `withRoundStats` and the tower attacks move to `rules/round_end.dart` and `score_service` / `stats_service` move to `rules/`, with export shims at the old paths so that the frozen `agents/neural/features.dart` still compiles. `adoptGame` needs only `StartedGame` in `models/game/`, which holds a `GameState`, `AiProfile`s and a `Position`, so the kit never enters the engine block.

### 11.7 The app layer

- **Providers** (one file, the only importer of `scenarios.dart`): `scenarioCatalogProvider` (an immutable `ScenarioCatalog` value, overridable in tests with a fixture scenario), `activeScenarioProvider` (watches `gameStateProvider.select((s) => s.scenario?.id)` and returns the catalog entry), `factionViewProvider` (static tables by `Provider.family`, counts from the state).
- **`GameStarter`**: `start(scenario, setup)`: guard -> `await ensureLoaded` -> progress -> `ScenarioStart.build` -> `adoptGame` -> camera -> first steps -> recording start -> typed outcome (`started`, `failed(error)`); also the path for the free game; `load(key)` is the same owner for loading (6.4).
- **Screens**: see 6.4. Test keys: the dialog's and the screen's keys differ; the screen's are kept and `new_game_dialog_test.dart` is ported.
- **Open screen question**: `Game3DScreen` (`main_3d.dart`) is a second game screen with its own start code; `GameStarter` serves both (Q-06).

### 11.8 CI and tooling

| Workflow | Today | Planned (before PR 2) |
|---|---|---|
| `tests.yml` | `dart test` for `game_core`, triggered by `packages/game_core/**` and workflows | + a `flutter test` job for `flutter_app` (`--concurrency=2`), + triggers on the asset folder and `tool/scenario_maps/**` |
| `speedup-guard.yml` | `determinism_check`, only when a label is set | + a base-versus-head `determinism_check` job on pull requests that touch `packages/game_core/**` |
| `deploy-pages.yml` | web deploy | + trigger on map assets; + a smoke test that loads one map in the PR web build (Phase M) |

The map pipeline is **not** run in CI (network, pinning); the catalog smoke test checks the committed assets.

### 11.9 Dead code and hygiene (a separate hygiene PR, any time)

Delete or fix: `europe_start_service.dart`, `europe_setup_screen.dart`, `ScenarioInfo`; the `europe_*` exports in `models.dart`; the empty `providers/providers.dart` (exported at `game_core.dart`); the empty `example_game_screen_integration.dart`; the `print` in `GameState.empty()` and the ~15 `print`s on the start path (German); the undeclared `package:collection` import in `init_game_for_gui_service.dart`; the triplicated walkable-region key `(x+100000)*200001` in the init service; `initMultiPlayerGame`; **the hot-seat dialog** `_MultiplayerSetupDialog` with its HUD entry "Setup multiplayer" (`hud_nav.dart:527`, the comment at `:392`) and the `multiplayer_setup` case (`game_screen.dart:1292`); the test list in `more_window_test.dart:148,234` loses the entry (D-70); "Manage players" and "Switch player" stay. Candidates to verify first: `game_screen_migration_helper.dart`, `terminal_game_example.dart`. The legacy `controlService/` layer (`GameController` -> `GameStateService` -> notifier, `PlayerControlService`, the 818-line `TerminalGameInterface`) is a second API over the notifier that `backend_service` uses (it stays out of scope, D-70). The root `pubspec.yaml` (`flutter_sim_city`, no `lib/`) is stale. `GameSetup` clean-up: 6.8 item 15. Separate clean-up track (not part of the engine): the far-view labels out of `GameMap3DState` (about 1,400 lines), `MiniMap3D` onto `WorldImage`.

## 12. UML and other diagrams

### 12.1 Overview (block diagram)

The two paths and the shared centre.

```mermaid
flowchart TB
    subgraph APP["App (flutter_app)"]
        MENU["Start screen<br/>New free game / Scenario Game"]
        SETUP["GameSetupScreen<br/>(one screen)"]
        REACT["Reacts to the game generation:<br/>explored area, autosave, recording, zoom"]
    end
    subgraph SCEN["package game_scenarios"]
        CAT[("Scenario catalog<br/>Europe 2020, ...")]
        SCENFILE["Scenario file<br/>SiteStart"]
    end
    subgraph CORE["package game_core"]
        STARTER["GameStarter"]
        FREE["Scenario.free<br/>CircleStart"]
        START["ScenarioStart.build"]
        OUT["StartedGame<br/>state + AI profiles + focus"]
        PLAY["Central gameplay<br/>GameState, rules, AI, scoring<br/>(identical for both paths)"]
        FREE --> START
        STARTER --> START
        START --> OUT
        OUT -->|"adoptGame"| PLAY
    end
    subgraph WORLD["package game_world (below the engine)"]
        WC[("WorldCatalog<br/>terrain maps + region layers")]
        GEN["WorldGen<br/>(random seed)"]
        ASSET[/"assets: *.terrain.bin<br/>*.regions.bin"/]
        ASSET --> WC
    end
    MENU -->|"b) free game"| SETUP
    MENU -->|"a) scenario"| CAT
    CAT --> SETUP
    SCENFILE --> START
    SETUP --> STARTER
    STARTER -->|"a) ensureLoaded(map, layer)"| WC
    START -->|"a) fixed map"| WC
    START -->|"b) generated world"| GEN
    PLAY -.->|"generation + 1"| REACT
```

*Caption: both paths end in the same start function and the same central gameplay. The façade `InitGameForGuiService` (not drawn) enters at `ScenarioStart.build(plan)` for the AI trainer, tools and tests.*

### 12.2 Structure (class diagram)

The kit and the types it touches.

```mermaid
classDiagram
    class Scenario {
        +String id
        +String title
        +String blurb
        +String group
        +StartKind start
        +SetupPolicy setup
        +StartProfile profile
        +List~Alliance~ alliances
        +List~War~ wars
        +copyWith()
        +resolve(GameSetup) StartPlan
    }
    class StartKind {
        <<sealed>>
    }
    class CircleStart
    class SiteStart {
        +String mapId
        +String regions
        +Factions factions
        +String defaultFaction
    }
    class SetupPolicy {
        +GameSetup preset
        +Set~SetupOption~ fixed
        +Set~SetupOption~ hidden
        +enforce(GameSetup) GameSetup
    }
    class StartProfile {
        +int era
        +CityPreset cities
        +double resourcesPerExtraCity
        +over(StartProfile base) StartProfile
    }
    class StartPlan {
        +StartKind kind
        +List~Seat~ seats
        +StartOptions options
    }
    class StartedGame {
        +GameState state
        +Map profiles
        +Position focus
    }
    class ScenarioState {
        +String id
        +String regions
        +Map factionOf
    }
    class GameState {
        +ScenarioState scenario
    }
    class TileMap {
        +String mapId
        +WorldSource world
    }
    class WorldSource {
        <<abstract>>
        +kindAt(x, y) int
        +WorldFrame frame
        +ReliefLayer relief
    }
    class RasterWorld
    class WorldGen
    class Faction {
        +String id
        +String name
        +int colour
        +List regions
        +StartProfile profile
        +bool playable
    }
    class RegionLayer {
        +regionIndexAt(x, y) int
        +sites
        +names
    }
    Scenario --> StartKind
    StartKind <|-- CircleStart
    StartKind <|-- SiteStart
    Scenario --> SetupPolicy
    Scenario --> StartProfile
    Scenario ..> StartPlan : resolve
    StartPlan ..> StartedGame : ScenarioStart.build(plan)
    StartedGame --> GameState
    GameState --> ScenarioState
    GameState --> TileMap
    TileMap --> WorldSource
    WorldSource <|-- RasterWorld
    WorldSource <|-- WorldGen
    SiteStart ..> RegionLayer : names by id
    SiteStart --> Faction
    note for TileMap "world is null for the classic style"
```

### 12.3 Behaviour (sequence diagram)

Two flows: a) a scenario start, b) a free-game start.

**a) Scenario start**

```mermaid
sequenceDiagram
    actor P as Player
    participant S as GameSetupScreen
    participant G as GameStarter
    participant W as WorldCatalog
    participant K as ScenarioStart
    participant N as GameStateNotifier
    P->>S: pick Europe 2020, a faction, an AI level
    S->>G: start(scenario, setup)
    G->>G: in-flight guard, show progress
    G->>W: ensureLoaded(mapId, regions)
    W-->>G: loaded (memoised)
    G->>G: scenario.resolve(setup): enforce fixed options
    G->>K: build(plan, worldSeed)
    K->>K: world, players, AI levels, handicap
    K->>K: cities per faction, build-up, iron, research, relations
    K-->>G: StartedGame (state, profiles, focus)
    G->>N: adoptGame(started)
    N->>N: reset orchestrator, install profiles, set state, raise the game generation
    G->>G: typed outcome with the focus and the start zoom
    G-->>S: outcome: started
```

**b) Free game (random seed, no fixed map)**

```mermaid
sequenceDiagram
    actor P as Player
    participant S as GameSetupScreen
    participant G as GameStarter
    participant K as ScenarioStart
    participant R as placeSettlerCircle
    participant N as GameStateNotifier
    P->>S: rivals with level and play style, distance, options
    S->>G: start(Scenario.free, setup)
    G->>G: world seed from GameRng.nextWorldSeed()
    G->>G: Scenario.free.resolve(setup) (nothing fixed)
    G->>K: build(plan, worldSeed)
    K->>K: generated world, players, AI levels
    K->>R: settlers on a circle (radius from distance)
    R-->>K: state with settlers
    K->>K: handicap, options (fog, gap, diplomacy, events, sky)
    K-->>G: StartedGame (state, profiles, focus), scenario = null
    G->>N: adoptGame(started)
    G-->>S: outcome: started
```

*Caption: the AI trainer, tools and tests call the synchronous façade instead of `GameStarter`; it builds a `StartPlan` and calls `ScenarioStart.build(plan)` and `adoptGame` the same way.*

### 12.4 Life cycle (state diagram)

A map asset in memory.

```mermaid
stateDiagram-v2
    [*] --> Unloaded
    Unloaded --> Loading: ensureLoaded(id)
    Loading --> Loaded: bytes read, header checked, tables decoded
    Loading --> Failed: missing asset / hash or bound-terrain mismatch
    Failed --> Loading: ensureLoaded again
    Loaded --> Loaded: chunk decoded on first read
    Loaded --> Loaded: chunk evicted (bounded cache)
    Loaded --> Unloaded: release(id) when a game ends (optional)
    Unloaded --> [*]
```

*Caption: `Maps.worldOf` on an `Unloaded` asset map throws `MapNotLoadedError`; `ensureLoaded` is memoised, so two callers share one load.*

### 12.5 Logic (flowchart)

Where does a scenario difference go?

```mermaid
flowchart TD
    Q["A scenario needs something different"] --> A{"Can it be an initial state?<br/>map, players, diplomacy, research,<br/>cities, buildings, units, resources"}
    A -->|yes| F["Data in the scenario file.<br/>No engine change."]
    A -->|no| B{"Can it be an existing<br/>setup option?<br/>fog, gap, events, level, ..."}
    B -->|yes| P["SetupPolicy: preset or fixed or hidden"]
    B -->|no| C{"Is it a unit, building,<br/>technology or rule?"}
    C -->|yes| M["Add it centrally.<br/>It exists in the free game too."]
    C -->|no| X["A small additive mechanism,<br/>decided with the owner first"]
```

### 12.6 Layering (flowchart)

```mermaid
flowchart LR
    W["package game_world<br/>world/ maps/"] --> E["engine block<br/>models, rules, commands, agents,<br/>engine-side services"]
    E --> K["kit<br/>scenario/"]
    K --> AD["adapter<br/>façade, GameStarter"]
    AD --> SC["package game_scenarios<br/>(catalog, scenarios)"]
    SC --> APP["flutter_app"]
    E -. "frozen edge:<br/>agents/neural -> façade" .-> AD
```

### 12.7 Pull request dependencies (flowchart)

```mermaid
flowchart LR
    PR1["PR 1<br/>tests + CI"] --> PR2["PR 2<br/>world seam"]
    PR2 --> PR3a["PR 3a<br/>state + adoptGame"]
    PR3a --> PR3b["PR 3b<br/>Europe port + kit + GameStarter"]
    PR3b --> PR4["PR 4<br/>free game = Scenario.free"]
    PR4 --> PR5["PR 5<br/>providers + FactionView"]
    PR5 --> PR6["PR 6<br/>GameOptionsPanel"]
    PR6 --> PR7["PR 7<br/>GameSetupScreen"]
    PR4 --> PR8["PR 8<br/>presets + research seed"]
    PR8 --> PR9["PR 9<br/>proof scenario"]
    PR7 --> PR9
    PR3b --> M["Phase M<br/>map assets + pipeline"]
    PR9 --> LATER["later<br/>scale items, alliance setting, campaign"]
    M --> LATER
```

## 13. Impact analysis

| Area | Impact | Action needed |
|---|---|---|
| Game rules (`packages/game_core`) | **No rule changes.** Engine touches are structural: `GameState.scenario` (H1), `TileMap(mapId)` + `pristine()`, `CityArea` names, `terrain_events.dart:197-200`, `GameSetup` (`scenario` removed, `nation` -> `faction`), the barrel split, `rules/start/settler_circle.dart`. | Differential tests and `determinism_check` per PR; import-closure test. |
| Computer players / AI | **None.** `agents/` untouched. Profiles are installed through the existing notifier calls; the façade keeps the path and signatures the AI trainer imports. | `determinism_check` uses `initAITestGame` and so guards the new circle placement; the frozen edge `agents/neural -> services` is allowlisted. |
| Saves and migration | Free-game saves and `tool/saves/*` load (field optional). Europe saves and replays of the test phase may break (D-05). The `TileMap` JSON key for the map id changes (reader accepts both). Remembered setups: the old `nation` key is ignored. | A test that a free-game save loads; no migration code. |
| Replays, commands, determinism | No new commands. The recorder's first state comes from `adoptGame`. Replay callers must `await ensureLoaded(map, layer)` first (`GameRecorder` replay is synchronous). `GameRecorder.checksum` uses `withMap: false`: raster decode is not in any checksum. | World fingerprint test; replay test for Europe through the async load path. |
| Backend / multiplayer | No new commands and no change to a running game. A scenario game's replay needs the same map and layer assets by id. **`backend_service/` exists** (a path dependency on `game_core`, 9 files import it) and starts games itself through `GameController.startNewGame` + `addHumanPlayer` / `addAIPlayer`; it is affected by the removed `europe_*` exports and the barrel changes. | None. |
| UI and rendering | Three setup screens become one; the menu comes from the catalog; `NationView` -> `FactionView` by faction id; the overview, mini map, picture caches and `ExploredArea.showWorld` lose their Europe knowledge; progress UI before a synchronous start. `ui_scene` keeps its `TileMap`/`ExploredArea` contract (`TileMap.scenario` alias stays). | Widget tests ported with the screen's keys; shims until PR 5/7; screenshots of the setup screen on phone and desktop widths. |
| Balance | None. | None. |
| Performance | The free start must not get slower (measured in PR 4). Maps load asynchronously and chunk-wise; mobile bundles all assets (decision point 6.3). | Measure start time in PR 4 and PR 3b; asset budget (proposal). |
| Documentation and tests | New: this concept, the analysis scripts. Update: `docs/scenario-europe-plan.md` (what moved), the [borders concept](../borders/ConceptBorder.md) text on `nationIndexAt` / `NationView` when the rename lands, `services/controlService/README.md` (mentions the removed `initMultiPlayerGame`). | Part of the respective PRs. |
| CI and tooling | `flutter test` job, base-versus-head `determinism_check`, path filters for assets, a web smoke test (Phase M). | Q-04; before PR 2. |
| Repository | Asset folder and possibly Git LFS later; the old `tool/europe_map/` retires in Phase M. | Q-01, Q-02. |

## 14. Risks and mitigations

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| K-01 | Variant B changes the free start in a subtle way (ids, `misc` stream, handicap, fallback) | Medium | High | Own PR (4) right after the Europe port; differential oracle across seeds x opponents x distance x handicap level x both world styles x fog; `determinism_check`; probe of `GameRng.misc`; the façade methods' fingerprints. |
| K-02 | The AI changes in parallel and moves pinned hashes | High | Medium | No pinned hash over AI rounds; differential comparison old-versus-new start in the same commit (D-32). |
| K-03 | A play style or level is lost, or a stale profile leaks into the next game | High (today) | Medium | `StartedGame.profiles` + `adoptGame`; profile-table characterisation per AI; "start B after A equals fresh B" test. |
| K-04 | The façade's four methods diverge after the refactor (AI trainer and tools break) | Medium | High | Keep path and signatures; fingerprint tests for `initAITestGame` and `initCustomGame`; `determinism_check` (it guards only player creation and the circle placement: levels, handicap and options are tool-local, `determinism_check.dart:41-53`, so the profile, handicap and option steps need their own differential tests); the frozen edge allowlisted. |
| K-05 | Barrel imports make the layering unprovable and the new kit unreachable from services | High (today) | High | Ban self-barrel imports; transitive-closure test; the kit sits below services (D-31). |
| K-06 | Region data needed during play cannot be reached without a cycle | Medium | High | `RegionLayer` in `world/`; `ScenarioState.regions`; names via `WorldCatalog.layer` (D-30). |
| K-07 | A raster decode change is invisible to every golden (`toJson` has only seed and overrides) | Medium | High | World fingerprint over the whole frame for two seeds; decoded-equality proof in Phase M. |
| K-08 | CI does not run the app tests or the determinism check, so a regression merges unnoticed | High (today) | High | CI jobs before PR 2 (Q-04). |
| K-09 | The asset path does not resolve on a web release build, Android or iOS | Medium | High | Spike before Phase M; a smoke test that loads one map in the PR web build. |
| K-10 | Mobile app size explodes with 20+ maps | Medium | Medium | Budget about 5 MB per map (proposal); decision point at 50 MB total (proposal): download on first use or coarser maps. |
| K-11 | `GameRng` order changes in a refactor | Medium | High | Order pinned per kind; the start never runs in an isolate; differential id and `misc` probes. |
| K-12 | The start blocks the web UI for 0.2-0.6 s | High | Low | Show progress before the synchronous build, after the `await`. |
| K-13 | The maximum-scale work items are mistaken for done (the format has no limit, the engine still caps at +-1,000 in `isValidPosition`, 4,096 in the world picture, etc.) | Medium | Medium | Items listed in 6.8; the catalog smoke test checks the frame against the ceiling; scenarios stay within what the engine supports until the items are built. |
| K-14 | The app does not compile between pull requests | Medium | Medium | Shims for renames (`EuropeRaster`, `europeNations`, `nationIndexAt`, `NationView`, `map.scenario`), removed in the PR that migrates their last user (C-10). |
| K-15 | "God config": a field for every wish | Medium | Medium | The variation ladder; no field without an existing mechanism; the owner reviews each new field. |
| K-16 | `GameScreen` and `Game3DScreen` keep duplicating start code | Medium | Low | `GameStarter` serves both; Q-06. |
| K-17 | The concept grows into more than the owner wants | Medium | Medium | Staged; every PR behaviour-preserving until the proof scenario; the owner's veto on any stage. |
| K-18 | Historical border data is unlicensed or inaccurate | Medium | Medium | Licensing and accuracy gate the content, not the code (Q-05). |
| K-19 | Hidden upward edges come back inside the engine block | Medium | Medium | The closure test in enforcing mode with an allowlist that can only shrink; the optional hygiene step (D-49). |
| K-20 | Global static state multiplies (`GameRng`, `GameRecorder.active`, `RecordingSession`, `SaveGameService` statics, `GameEventLog`, `TurnOrchestrator.verbose`, the static caches in `terrain_events.dart`, now `WorldCatalog`) | High | Medium | One `resetGlobals()` test helper; "start twice equals a fresh start" test; no new global without an owner. |
| K-21 | The screens' new-game detection depends on the state sequence: a one-step state replacement leaves the old recording running, the explored area uncleared and the autosaver unreset | Medium | High | N-08 and D-66: the explicit game generation; a widget test (start, start again with the same players). **Done in PR 4b (D-77).** |
| K-22 | The mutable default AI profile leaks across games (`setAiDifficulty`) | Medium | Medium | `StartPlan.defaultProfile`; a characterisation test after `setAiDifficulty`. |
| K-23 | Name collision: `state.map.scenario` (a map id, kept as an alias for `ui_scene`) versus `state.scenario` (`ScenarioState`) | Medium | Low | A grep test that bans `map.scenario` outside `ui_scene`; `mapId` everywhere else. |
| K-24 | The legacy oracle is not frozen: it runs on the current engine, so it proves start-code equivalence, never engine changes in the same PR | Medium | High | Rule: no engine change in a PR that relies on the oracle alone. |
| K-25 | Two ways to install AI profiles (`adoptGame` versus the setters the frozen trainer uses) | Medium | Medium | A test that both give the same orchestrator table. |
| K-26 | The cost of a new setup option is spread over about nine places | High | Low | A round-trip test over all `SetupOption` values (JSON, apply, enforce); the one-pure-function rule (D-48). |
| K-27 | Async map loading is required before any `fromJson` (tools, backend, replay) once all maps are assets | High | Medium | Typed `MapNotLoadedError`; a test that loads every catalog save in a fresh process; a loader helper for tools and tests. |
| K-28 | A scenario cannot add terrain kinds: jungle, desert, steppe and ice look like grass or forest | High | Medium | C-13 stated in the authoring notes; the optional vegetation layer (6.8); no new kinds while `agents/` is frozen. |
| K-29 | The inventory of start paths and setup UIs is still incomplete (hot-seat dialog, `backend_service`, tool preambles, `Game3DScreen`) | Medium | Medium | D-52, D-70; the closure and compile checks in CI include `backend_service`. |
| K-30 | Saving the play styles changes the JSON (and so the checksum) of a game that was started with a style | High | Low | `aiStyles` is written only when a style was chosen; the differential tests compare the profile table for such games and the JSON hash for games without styles; `determinism_check` uses no styles. |
| K-31 | **A saved and loaded Europe game does not play exactly like the live one** (found by PR 1): the same start state, saved and loaded, gives the human 73 stone instead of 67 after the first round; units, buildings, map and players are identical at the start, so the cause is state that is not in the JSON, most likely a cache of `CityArea.of` / the countryside bonus (`collectResourcesForPlayer`). A replay of a recorded Europe game drifts from round 1. The free game replays exactly. | Present today | Medium | The multi-round Europe replay test is `skip`ped with this text (D-71). Not caused by the scenario engine and not fixed by PR 1 (tests only); fix it where it is found (rules, `CityArea`), then switch the test on. It matters for the async load path (K-27) and for saves. **Resolved by D-85: the cause was a mine on iron losing its yield in a save, not the cache; the test is on.** |
| K-32 | The import graph is better than the concept's honest statement: **without the four barrel imports the engine block is two strongly connected components** (about 81 files: `models` and `rules`; about 40 files: `services/game`, the AI modules and `commands`), connected one way only (measured by PR 1's import-closure test, `test/structure/`). The four barrel imports (above all `models/buildings/barracks.dart`) fuse them. | Present today | Low | Removing them (a rule of the plan anyway) gives a real two-layer split; the closure test records the folder edges (17) and can only shrink. It is not enforced beyond that (D-49 stays). The frozen `agents/neural/*` also import `services/controlService/game_controller.dart`, besides the start service; PR 3b decides whether it counts as part of the façade edge. |
| K-33 | **A one-step state replacement leaves the selection of the old game** (found by PR 1's new-game detection test): `selectionProvider` lives apart from `GameState` and is pruned only after commands, not by `loadGameState`; with a unit of the old game selected, `ActionPanel._getActionPanelTitle` throws a null-check error (`unified_action_panel.dart:121`). Today's start does not hit it because the façade selects the new settler before a frame is drawn. A game started while a screen is open is also recorded from its half-built state (players, no units, no current player) because the recorder restarts at every emission that changes the player count. | Medium (after PR 3a) | Medium | `adoptGame` resets the selection (and, with D-66, the generation counter restarts the recording from the complete state); the new-game detection test (`flutter_app/test/start/new_game_detection_test.dart`, 16 tests, one "known gap" test that documented the missed one-step replacement and was turned around in PR 4b). **Done in PR 4b (D-77): `adoptGame` drops the selection, the recording starts from the complete state.** |
| K-34 | **Five reactions of the game screen still guess a new game from the state sequence** (found by the PR 4b reviews): wall plans (now also cleared on the generation), auto-harvest, auto-upgrade, the autopilot hub and the autopilot areas test "the round goes down, the seed or the number of players changes" (`*OnGameChanged`), and take over a load's hand-over fields (`AutoHarvestSave.pending*`) at the next state change. Starts are safe (the empty state comes first); a load in ONE step of the same seed, the same players and a round that does not go down leaves their orders in place. A hand-over field of a load that is abandoned half-way (the load route is popped) stays set until the next game. `adoptGame` does not look at a round that is being played in steps (`nextTurnAsync`): a load in the 16 ms between two steps is overwritten by the last step. All three predate PR 4b. | Low | Low | The generation is available; moving the five runners and their hand-over fields onto it is a follow-up that needs no concept change. Not part of the scenario engine's scope (D-77). |

## 15. Open questions

| ID | Question | Options | Recommendation | Needed by | Status |
|---|---|---|---|---|---|
| Q-01 | Where do map assets live? | `assets/maps/` at the repository root; `flutter_app/assets/maps/` | `flutter_app/assets/maps/`, decided by a spike on the web release build with base href, Android and iOS | Before Phase M | Closed (D-59): `flutter_app/assets/maps/`; the spike still verifies it |
| Q-02 | Mobile bundle size: how to handle 20+ maps? | Bundle all; download on first use; fewer or coarser maps; Git LFS for the repository | Decide when total assets pass about 50 MB (proposal); keep each map about 5 MB (proposal) | When the second map lands | Closed (D-64): decide when the second map arrives |
| Q-03 | Save the AI play styles? | No (loaded games lose them); optional `aiStyles` field written only when set | Yes, optional field: games without styles keep their checksums | Owner decision, later | Closed (D-62): yes |
| Q-04 | Add the CI jobs (`flutter test`, base-versus-head `determinism_check`)? | Yes before PR 2; later; never | Yes, before PR 2 (they are the proof of every later PR) | Before PR 2 | Closed (D-55): yes |
| Q-05 | Licence and accuracy of historical border data (1914, 1861, Roman provinces) | Natural Earth modern only; a historical dataset; hand-made GeoJSON | Gate each scenario's content on it; not a code decision | Per scenario | Deferred (D-64): when that scenario is built |
| Q-06 | What is the role of `Game3DScreen` (`main_3d.dart`) versus `GameScreen`? Both have start code. | Keep both; one replaces the other | `GameStarter` serves both for now; decide when the flat 2D map goes | Before PR 7 | Closed (D-58): `GameStarter` serves both |
| Q-07 | Should `GameStarter` live in `game_core` or the app? | game_core (testable without Flutter); app (needs `rootBundle`, camera) | App side; the loader is injected | PR 3b | Closed (D-65): `game_core` |
| Q-08 | Free game: preserve the differing level fallbacks (free keeps the orchestrator default, Europe uses Easy) or re-baseline once? | Preserve both; unify | Preserve both in the refactoring; unifying is a separate, deliberate change | PR 3a | Closed (D-57): like the free game, no extra fallback |
| Q-09 | The central alliance-size setting: shape and moment | Game setting `allianceLimit` (default 3); free number | Setting with default 3, built at the end of the central gameplay | Later | Closed (D-63): per scenario file, default 3 |
| Q-10 | The campaign design (nodes, carry-over, progress) | One `Campaign` file | Later, after 2-3 scenarios exist | Later | Closed (D-68): far future, not part of the Go |
| Q-11 | Who gets the "go" for which scope? | PR 1-9 only; PR 1-9 + Phase M | PR 1 first (tests + CI, no behaviour change), then continue per PR | Now | Closed (D-54): the whole planned concept |
| Q-12 | The borders concept uses `nationIndexAt` / `NationView`; update its text with the rename? | Update in PR 5; leave | Update in PR 5 | PR 5 | Closed (D-60): a one-line note |
| Q-13 | Should `world/` (with the codec and `maps_io`) be a real path package `packages/game_world` instead of a folder? | A folder with the import test; a path package | A path package: the only cut the compiler enforces, and `world_gen.dart` / `world_source.dart` already import only `dart:` libraries. The engine, kit and scenarios stay one package (the engine is one connected block). | PR 2 | Closed (D-56): a package |
| Q-14 | What happens to the hot-seat dialog (a fourth setup UI) and to `backend_service` (its own start)? | Fold the dialog into `GameSetupScreen` or delete it; route the backend through the façade or call it out of scope | Keep the dialog as it is: it is reachable from the HUD's More menu ("Setup multiplayer"), builds only a player list (no options) and starts through the façade's `initCustomGame`, which stays anyway; folding it into `GameSetupScreen` gains little. `backend_service` stays out of scope and is compiled in CI | PR 7 | Closed (D-70): the hot-seat dialog is removed; `backend_service` stays out of scope |
| Q-15 | Explicit game generation now or later? | Now (a counter in the notifier that both screens listen to); later | Two-step emission now (N-08), the generation with the removal of the static hand-over flags | PR 3a | Closed (D-66): now |
| Q-16 | An optional vegetation layer (forest / open land) in the terrain raster: build with Phase M or later? | With Phase M; later; never | Later, only when a historical map needs it; no new terrain kinds either way | After Phase M | Closed (D-61): not needed now; new terrain kinds only centrally |
| Q-17 | Is the AI final? | Yes: pinned goldens recorded from today's code replace the legacy oracle (simpler); no: keep the differential oracle. Optional neutral AI changes (profiles read from the state, `reset()` clearing them, score/stats and round-end into `rules/` without shims) | Treat the AI as frozen; pinned goldens if the owner confirms it is final; the optional neutral changes only with the AI maintainers' agreement and an identical `determinism_check` | Before PR 1 | Closed (owner, D-53): the AI can still change, so it stays frozen and the differential oracle stays |
| Q-18 | Should the scenarios and the catalog also be a package `packages/game_scenarios` (the kit stays in `game_core`, because the façade starts the free game through it)? | A folder in `game_core` with the `scenarios.dart` entry; a package depending on `game_core` | A package: one-way and compiler-enforced, tools and tests depend on both. | PR 3b | Closed (D-67): a package |

## 16. Implementation plan

**Approval gate.** `Go: 2026-12-20, the whole planned concept (D-54, D-69): stages 0 to 6 including Phase M; the assistant works through it autonomously, one pull request at a time, and may merge its own pull requests when the tests are green, `determinism_check` is identical and the review findings are resolved. The campaign is not part of it (D-68).` Given in chat after a last check of the plan. Subagent models for the work: Haiku where sensible, Sonnet and Opus for reviews; no Fable agents (owner).

The earliest start is whenever the owner gives the Go; the stages depend on each other as drawn in 12.7. **Until the proof scenario (PR 9), every pull request is behaviour-preserving**: the free game and Europe 2020 play exactly as today, and the free game's `determinism_check` is identical.

| Stage | Scope | Exit criteria | Must not change | Depends on |
|---|---|---|---|---|
| 0 (PR 1) | Tests only, plus CI jobs | Green on `main`; the differential oracle, world fingerprint, profile table, stale-container, import-closure (measuring mode) and fixture tests exist | Any production code; AI behaviour | Go |
| 1 (PR 2) | The world seam | Differential and fingerprint tests identical; `determinism_check` identical; app compiles through shims | The free game; checksums; `agents/` | PR 1 |
| 2 (PR 3a, 3b) | State, `adoptGame`, the kit with Europe ported, `GameStarter` | Europe start differential-identical to the legacy oracle (`toJson` hash, `idCalls`, `misc` probe, profile table); `EuropeStartService` deleted | The free start; the AI | PR 2 |
| 3 (PR 4) | The free game as `Scenario.free` through `ScenarioStart`; the façade | Free-start differential identical across the matrix; `initAITestGame` / `initCustomGame` fingerprints identical; `determinism_check` identical; start time not worse | `determinism_check` results; the AI | PR 3b |
| 4 (PR 5-7) | Providers + `FactionView`; `GameOptionsPanel`; `GameSetupScreen` + `SetupPolicy` | Widget tests (ported with the screen's keys) green; shims removed | Game behaviour | PR 4 |
| 5 (PR 8, 9) | `StartProfile`, era and city presets, research seed; the proof scenario "Europe, Middle Ages" | Table tests; Europe 2020 and the free game unchanged; the AI plays the proof scenario N rounds without errors | Europe 2020 and the free game | PR 4 (+ PR 7 for the UI) |
| M | The map phase | Codec round-trip; decoded Europe equals today's; asset spike done; pipeline with Europe as config no. 1; catalog smoke test; CI path filters | Goldens | PR 3b; spike (Q-01) |
| 6 | The maximum-scale items (6.14, D-69) | Each item's acceptance test; the free game identical | The free game; the generated world's +-1,000; the AI | M |
| later (far future) | The campaign (D-68) | | | |

**Slicing into pull requests** (each small; each compiles; shims until the PR that migrates the last user):

1. **PR 1: tests and CI.** `test/support/games.dart` fixtures (`startFree`, `startAiOnly`, `startScenario`); `test/support/legacy_start.dart` (verbatim copies of today's free start variants and `EuropeStartService`, with a Riverpod container); the differential tests; the world fingerprint; the profile-table test; "start B after A equals fresh B"; the import-closure test in measuring mode; a 64 x 64 binary fixture; a Europe save -> load and replay test; `flutter test` and the base-versus-head `determinism_check` CI jobs.
2. **PR 2: the world seam (H2).** `world/` with the capabilities, `RasterWorld.fromBytes` (+ codec), `RegionLayer`, `WorldCatalog` with `ensureLoaded` memoised and `MapNotLoadedError`, the built-in table in `maps/`; `maps/europe/` stays Dart (interim); `TileMap(mapId:)`, `pristine()`, `mapId`, the `scenario` alias; `CityArea` names through the layer id for map `europe` (interim, until `ScenarioState`); the barrel split (four files); the closure test enforcing; shims for `EuropeRaster`, `europeNations`, `nationIndexAt`; the `europe_*` exports leave `models.dart` once shims cover their users.
3. **PR 3a: state and leaf helpers.** `ScenarioState` + `GameState.scenario` (H1); `StartedGame`; `notifier.adoptGame` (used by the load path first); `AiSeat.resolve` and the mandatory `applySetupOptions`, both used by the two existing starts (trivially identical code, no behaviour change); profile-table tests.
4. **PR 3b: the Europe port.** `Scenario`, `StartKind`, a minimal `ScenarioCatalog`, `StartSteps`, `SiteStart`, `FactionTerritory`, `ScenarioStart.build`, the kit's start files, the city count moved from the data to the scenario file (`CityCount.byStrength`), `scenarios/europe_2020/europe_2020.dart`, `GameStarter` (async, in-flight guard, typed outcome), names via `ScenarioState.regions`, `SaveGameService.loadGame` with `ensureLoaded`; **delete `EuropeStartService`**. No kit-only PR: the kit grows with its first user.
5. **PR 4: variant B.** `placeSettlerCircle` in `rules/start/`; `CircleStart`, `Rivals`; the façade methods become thin; `_spawnRadius`, `initMultiPlayerGame`, the `print`s and the triplicated walkable key go; `GameSetup.scenario` removed; **delete the legacy oracle after merge**. The riskiest PR; own review.
6. **PR 5: providers and `FactionView`.** `scenarioCatalogProvider`, `activeScenarioProvider` (select), `factionViewProvider` on `factionOf`; the menu from the catalog; remove the shims.
7. **PR 6: `GameOptionsPanel`** extracted out of `NewGameScreen` (a pure refactor; `SetupOption` as an enhanced enum).
8. **PR 7: `GameSetupScreen` + `SetupPolicy`.** The free-game screen, the in-game dialog and the Europe screen become one; `PopScope` variant; the three screens' tests ported with one set of keys; `SettingsService.loadSetup(Scenario)`; delete `europe_setup_screen.dart`, `ScenarioInfo`.
9. **PR 8: presets.** `StartProfile`, era presets, city presets, research seed, relations; table tests; goldens for Europe 2020 and the free game unchanged.
10. **PR 9: the proof scenario** "Europe, Middle Ages" on the Europe map with `Factions.grouped`, another era, libraries, a start alliance; a fixture second region layer proves layer-specific names; the AI plays it without errors; measurements.
11. **Phase M.** The Dart packer and codec round-trip test (the decoder shipped in PR 2), `FileMapLoader` (`package:game_world/io.dart`), the asset folder (after the spike), the generic pipeline with Europe as config no. 1, pinned inputs and `requirements.txt`, per-layer previews, the catalog smoke test, CI path filters, the web smoke test. Phase M only swaps the byte source and the generator because PR 2 and 3 are already shaped for it.
12. **Stage 6: the maximum-scale items** (6.14): the world picture from the raster, the `ExploredArea` keys and bit sets, the zoom floor from the world size; each its own small PR with its acceptance test. (The chunked raster and `isValidPosition` from the frame already arrive with PR 2 and Phase M.)

**Amendments from the final review (2026-12-20)**: content added to the slices above; the order is unchanged.
- **PR 1:** also tests for: a start after `setAiDifficulty` (the default profile), `adoptGame` versus the setters giving the same orchestrator table, a round-trip over all `SetupOption` values, the new-game detection (a widget test: start, start again with the same players), a grep test that bans `map.scenario` outside `ui_scene`, a `resetGlobals()` test helper; the closure test records the engine block's internal edges; CI also compiles `backend_service`. The AI can still change (D-53), so the legacy oracle stays and no pinned hashes over AI rounds are used.
- **PR 2:** also `Maps.worldOf`, `TileMap.generated` / `fixed` / `pristine()`, `isValidPosition` from the frame, `GameState.regionLayer`; `world/` and `maps/` created as the package `packages/game_world` (D-56); the classic style (no world source) documented.
- **PR 3a:** also `StartedGame` in `models/game/`; `adoptGame` as in 6.11 (turn service, two-step emission); `StartPlan.defaultProfile`; one pure apply function per option with the notifier setters delegating; `Seat` replacing `PlayerConfig` inside plans (the façade maps it); `AiSeat` hosts the `allowsPlaystyle` rule; the optional `GameState.aiStyles` (D-62) and `ScenarioState.allianceLimit` (D-63); `gameGenerationProvider` raised by `adoptGame` (D-66).
- **PR 3b:** also the `Faction` value with holdings; `GameStarter` in `game_core` with `start` and `load` and the injected `MapBytesLoader` provider (D-65); both screens switch from the state-sequence heuristic and the static hand-over fields to the game generation (D-66); the package `packages/game_scenarios` is created (D-67); the one entry `ScenarioStart.build(plan, worldSeed)`.
- **PR 5:** also the merge of the two picture classes into `WorldPicture`, and a one-line terminology note in the borders concept (D-60).
- **PR 7:** also the removal of the hot-seat dialog and its menu entry (D-70).
- **PR 8:** also the two proposal checks (`diplomacy_rules.dart:181,287`) and the diplomacy HUD text (`diplomacy_3d.dart:208`) read `state.scenario?.allianceLimit ?? Diplomacy.maxAlliance` (D-63); the AI never reads the constant, so it is unaffected.
- **Phase M:** also the pipeline input adapters (6.10).

**Feature flags and compatibility.** No feature flags: nothing user-visible changes before PR 9. The old and new starts coexist only inside tests (the legacy oracle). Saves: see 11.2.

**Rollback.** Each PR reverts alone. PR 4 is the riskiest; the old free start stays in git history and in the legacy oracle until PR 4 is merged and verified. PR 1 is tests only and cannot affect behaviour.

### Working in parallel during the implementation

What stays free and what is a conflict zone while the plan is implemented (derived from sections 11, 13 and 16; checked on 2026-12-20). New files in a free zone are always safe. In a conflict zone keep changes small and tell the assistant first, because the plan rewrites or moves these files.

**Free: work here without coordination**

| Area | Paths | Note |
|---|---|---|
| The AI | `packages/game_core/lib/src/agents/**`, `tool/train_es.dart`, `tool/saves/*` | Not touched by the plan (C-01, D-53). Keep stable what the start uses: the `AiDifficulty`, `AiProfile` (`fixedDoctrine`) and `AiHandicap` APIs (`AiHandicap.applyAtStart`, `AiDifficulty.byName/of`), and what `agents/neural/{game_env,episode}.dart` import (the façade `InitGameForGuiService`, `GameSetup`, `StartDistance`). If one of these must change, tell the assistant. |
| Gameplay rules | `rules/**` for combat, economy, research and eras, diplomacy, healing, building, training, upkeep, events, air, fog of war, mastery, scoring | Free, with three small exceptions: `rules/city_area.dart` (the names part, `_realNames` / `_nameAll`), `rules/terrain_events.dart:197-200` (how the map is rebuilt) and `rules/diplomacy_rules.dart:181,287` (the alliance limit, PR 8). |
| Units, buildings, technologies, resources | `models/units`, `models/buildings`, `models/research`, `models/resource`, `models/combat`, `models/game/diplomacy.dart` | A new unit, building or technology is central and free. A **new terrain kind** (`TileType`) is not free: it touches 49 files and the world picture's 2-bit packing; tell the assistant. |
| 3D game view | `flutter_app/lib/ui3d/**` for rendering, camera, far zoom, HUD, unit and building drawing, city zones, diplomacy 3D, statistics, research | Free, except the files named in the conflict table below. |
| Other | `flutter_app/lib/ui_scene/**` (another developer; only the `TileMap.scenario` alias and the `ExploredArea` API are a contract), balance tools and simulations (they keep calling the façade), `backend_service/` (not changed, only compiled in CI), other concepts under `docs/concept/` | The borders concept will also touch `rules/city_area.dart`; agree on the timing with the names change (PR 2 and 3b). |

**Conflict zones: coordinate before changing**

| Zone | Paths | Planned by |
|---|---|---|
| Start and setup | `services/controlService/init_game_for_gui_service.dart`, `europe_start_service.dart`, `models/game/game_setup.dart`; app `screens/start/*`, `widgets/new_game_dialog.dart`, `services/settings_service.dart`, `screens/game_screen.dart` (start, load, new-game detection, the hot-seat dialog), `ui3d/widgets/game_3d_screen.dart`, `ui3d/hud/save_load_3d.dart`, `ui3d/hud/hud_nav.dart` (the "Setup multiplayer" entry), `services/save_game_service.dart`, `services/recording/*` | PR 1 to 7 |
| Map and world | `models/map/tile_map.dart`, `world_gen.dart`, `world_source.dart`, `europe_*`, `models/models.dart` exports, `tool/europe_map/`, `assets/` | PR 2, Phase M |
| Game state and notifier | `models/game/game_state.dart` (JSON, `initial` / `empty`), `services/game/game_state_notifier.dart` (`setAiProfile`, `setWorldStyle`, `loadGameState`), `services/game/turn_service.dart` (only if the optional hygiene step is done) | PR 2, 3a |
| Faction display | `NationView`, `ui3d/render/world_image.dart`, `ui3d/widgets/{world_overview,mini_map_3d,game_map_3d}.dart` (the far-view faction parts), `widgets/mini_map.dart` (`ExploredArea`), `ui3d/camera/iso_camera.dart` (zoom floor) | PR 5, stage 6 |
| Tests and CI | `test/support/**`, `europe_start_test`, `europe_world_test`, `europe_data_test`, `scenario_flow_test`, `new_game_dialog_test`, `more_window_test`, `.github/workflows/**`, the `pubspec.yaml` files (new packages) | PR 1 to 7 |

**Rules while working in parallel**
- Add no self-barrel import (`package:game_core/game_core.dart`) under `packages/game_core/lib/src` (banned by the import test).
- Add no new callers of `EuropeStartService`, `NationView`, `nationIndexAt`, `europeNations` / `europe_*` or `TileMap.scenario`: they are removed or renamed.
- Add no new direct `TileMap(...)` constructions and no new `GameSetup` fields without telling the assistant (map identity and option handling are being unified).
- Do not change what the start draws from `GameRng` (order and count of draws in the start path): the id stream is pinned by the differential tests. Draws during play are covered by `determinism_check`.
- Changing the default start units or ids of the free game changes the start fingerprint: tell the assistant.
- New tests that use `initAITestGame` and a `ProviderContainer` are fine (the façade stays).
- Work on branches off `main`; the assistant merges `main` regularly into its branch.

## 17. Test and validation plan

- **Unit tests** (new, each with the module): era presets are closed under `requires` and `EraRules.eraOf` of a preset equals its era; city presets; `StartSteps`; `FactionTerritory` (per-region and grouped); `SetupPolicy.enforce` and `SetupOption` copy functions; `AiSeat.resolve` with each start's fallback; `RasterWorld` codec round-trip (64 x 64 fixture and Europe); `WorldCatalog` (typed `MapNotLoadedError`, memoised `ensureLoaded`, bound-terrain mismatch); `placeSettlerCircle`; a second region layer on the `europe` terrain yields its own city names.
- **Differential tests** (the proof of PR 2, 3, 4): the legacy oracle (frozen copies of the old starts) versus the new start in the same commit: full `state.toJson()` hash, `GameRng.idCalls`, a probe of `GameRng.misc` after the start. Matrix for the free game: several seeds x 1-3 opponents x start distances x a level with a handicap x both world styles x fog on/off, plus the settler positions; for Europe: seeds 5 and 7 x DEU/FRA x one level with a non-empty handicap. Also the **profile table per AI** (level name, `fixedDoctrine`, handicap): free game with play styles, and Europe.
- **Determinism and replay checks:** `dart run tool/determinism_check.dart` (in `packages/game_core`) base-versus-head in CI; fingerprints of `initAITestGame` and `initCustomGame`; the world fingerprint over the whole Europe frame for two seeds; Europe save -> load -> identical JSON; a Europe replay through the async load path; `aiProfileOf` and the level label before round 1; the `ExploredArea.showWorld` box on Europe; "start B after A in the same container equals a fresh start B".
- **Structural tests:** the import-closure test (no self-barrel imports under `lib/src`; layers; one allowlisted frozen edge); the catalog smoke test parametrised over the catalog (every referenced map and layer exists and decodes, header hash verifies, bound terrain id matches, frame inside the engine ceiling); in the app, `ui3d/**` and `widgets/**` import no scenario file.
- **Balance and AI tournaments:** none required (no rule or AI change). One smoke run: the AI plays the proof scenario for N rounds without errors, with measurements (PR 9).
- **UI checks:** widget tests of the three screens ported to `GameSetupScreen` with one set of keys (`new_game_dialog_test.dart`, `scenario_flow_test.dart` with the exact `GameSetup` the Europe screen pops, start tests); the provider tests (`activeScenarioProvider` only rebuilds on a scenario id change; a fixture catalog override); screenshots of the setup screen and the menu on phone and desktop widths; a web smoke test that loads one map from the deployed bundle (Phase M).
- **Added by the final review:** the new-game detection widget test (start, start again with the same players: recording, explored area and autosaver restart); a start after `setAiDifficulty` equals a fresh start; `adoptGame` and the setters install the same orchestrator table; a round-trip over all `SetupOption` values (JSON, apply, enforce); a grep test banning `map.scenario` outside `ui_scene`; "start twice in one process equals a fresh start" with a `resetGlobals()` helper; every catalog save loads in a fresh process (typed `MapNotLoadedError` otherwise); the closure test with the internal-edge allowlist that can only shrink; the rule "no engine change in a PR that relies on the oracle alone".
- **Flutter test command:** `flutter test --concurrency=2` for the app; CI runs it.
- **Acceptance criteria (how we know the concept works in play):**
  1. The free game plays exactly as before (identical start, `determinism_check`).
  2. Europe 2020 plays exactly as before, from the unified screen, with real city names and country colours.
  3. A new scenario on the Europe map ("Europe, Middle Ages") is **one file and one catalog line** and starts with another era, other buildings, a start alliance and its own names, with no engine, app or `pubspec.yaml` change.
  4. A scenario on a second map is added by config files and one scenario file only (Phase M).
  5. The AI plays every catalog scenario without errors.

## 18. Review log

Findings stay here; accepted ones also changed the concept and are in the History. "Verified" means checked against the code on the date given; reviewer claims that could not be checked are marked.

| Date | Reviewer | Scope | Finding | Resolution |
|---|---|---|---|---|
| 2026-12-19 | Opus (rounds 1-4) | The first drafts of the concept against the code | Verified the start and the engine facts; kept: a start with a thin adapter; faction identity stored; start research as a once-built `PlayerResearch` with `giftEra`; start units through `shapeNewUnit`; era presets in tree order closed under `requires`; the library rule; coordinate and scale limits. | Accepted (D-11, 6.2). Bans, objectives, per-player defeat, ranking by score gained, migration of old saves and locked blocs were later **dropped on the owner's decisions** (D-03, D-05, D-07). |
| 2026-12-19 | Opus (round 5, "question everything, also the one-file idea") | The owner's decisions and the one-file shape | The decisions hold. Caveats: a start alliance must not contain all players (game ends at round 2) and a bloc can be left from round 16; the coordinate ceiling is +-16,384; `ExploredArea` fits 5,000 x 2,500 but `WorldImage` (4,096) binds; AI searches are capped; the one-file shape is right **but not `const`** (copyWith variants); `SetupPolicy` needs a third state for not-applicable options; two remappings (AI level = `levels[0]`, start zoom = `mapSize`); nine start side effects. | Accepted: 6.6, D-40, 6.2.4 (not-applicable options now derived, D-29). |
| 2026-12-19 | Opus (round 6) | Scale | The real ceiling is +-16,383 per axis (AI key packing); five work items: chunked lazy raster, `isValidPosition` from the world's frame, the world picture from the raster, `ExploredArea` keys and bit sets, the zoom floor from the world size. Verdict on the one-file structure: yes, with the data modules separate. | Accepted: 6.3, 6.8, D-09, D-10. |
| 2026-12-19 | Fable (architecture, software design only) | The whole plan | Direction right; will carry 6+ scenarios and a campaign **but not as drawn**; the biggest flaw: map and scenario were conflated and resolved through one registry that `TileMap` had to reach (a cycle, then "sanctioned" as an exempt import). Further: `ScenarioState` into the engine's model folder; borders as scenario data; `SetupPolicy` over `GameSetup`; one `StartProfile`; explicit faction-region grouping; `build(scenario, setup, {worldSeed})`; "Riverpod-free and deterministic" not "pure"; pin ids; eager profiles via `adoptGame`; `WorldSource` as a base class with capabilities; PR order tests -> world seam -> port; one vocabulary; three entry points; the catalog through Riverpod. Verified against the code: no pub workspace; `models.dart` exports `europe_*`; `aiProfileOf` read by the UI before round 1; the empty `providers.dart`; the undeclared `collection` import. | Accepted: D-19 to D-24. |
| 2026-12-19 | Fable (maps at scale) | Section 6.10 | Right shape; five corrections: start sites belong to the **region layer** (only the gazetteer is terrain-level, plus optional name overrides); a **flat** asset folder (Flutter folders are not recursive) and mobile bundles every asset; CI path filters; **self-describing binaries** (no Dart `MapDef`, no manifest duplicate); pinned Natural Earth commit and Python dependencies, and Europe's proof redefined as decoded equality; the async seams (`fromBytes`, `ensureLoaded`, `maps_io.dart`) pulled into PR 2 and 3; `order` field and "build the assets in CI" cut. | Accepted: D-25, A-26, A-27, 6.10. |
| 2026-12-20 | Opus (sign-off: senior architect and Flutter expert) | The whole concept against the code | **APPROVE WITH CONDITIONS.** B1: AI play styles are not in `GameState`; a start plus `adoptGame(state)` loses them and stale profiles survive (`reset()` clears only agents). *Verified: `turn_orchestrator.dart:100`, `:57-67`, `game_state_notifier.dart:94-97`, `init_game_for_gui_service.dart:62-67`.* | Accepted: D-28, ADR-005, K-03, 6.11. |
| 2026-12-20 | Opus | | B2: the AI and almost every tool depend on the free-start internals (`initAITestGame` 46 call lines in 39 files; `determinism_check.dart:40` uses it, not `initSinglePlayerGame`); keep the façade and put the circle placement in the engine. *Verified by `analysis/count_code.sh`.* | Accepted: D-26, D-27, ADR-003. |
| 2026-12-20 | Opus | | B3: the layering test as specified proves nothing (four files import the public barrel; `game_core.dart` exports services, agents, rules, commands); "no exemption" contradicts the frozen edge `agents/neural -> services`; define where the adapter lives. *Verified: `barracks.dart:2`, `init_game_for_gui_service.dart:11`, `game_action_service.dart:3`, `europe_start_service.dart:1`; `services.dart` exports.* | Accepted: D-31, ADR-008, 11.6. |
| 2026-12-20 | Opus | | B4: region data that the engine needs at runtime (`CityArea._realNames` reads the nation sites, which are region-layer data) has no reachable home; grouped factions need a territory lookup. *Verified: `city_area.dart:505-509,535`.* | Accepted: D-30, ADR-006, A-27. |
| 2026-12-20 | Opus | | B5: pinned hashes after about 10 AI rounds move with every AI change; `TileMap.toJson` holds only seed and overrides and the recorder checksum uses `withMap: false`, so a raster decode change is invisible; CI runs no `flutter test`. *Verified: `tile_map.dart:519-527`, `game_state.dart:1290`, `tests.yml`.* | Accepted: D-32, ADR-009, A-20. |
| 2026-12-20 | Opus | Non-blocking | `WorldCatalog` registration unspecified (who maps `'europe'` to the Dart constant; fail loudly when unloaded); `WorldGen`/`WorldKind` into `world/`. | Accepted: 6.10 (built-in table in `maps/`, `MapNotLoadedError`), 11.1. |
| 2026-12-20 | Opus | | The three axes allow 8 combinations, 2 valid; derive not-applicable options; `SetupOption` as an enhanced enum with a copy function. | Accepted: D-29, 6.2.4. |
| 2026-12-20 | Opus | | PR 3 too big; the free start migrates twice; introduce `GameStarter` in PR 3, not PR 7. | Accepted: D-33, D-38, 16. |
| 2026-12-20 | Opus | | `GameSetup.scenario` is a second source of truth and `copyWith` cannot clear it; `scenario` means three things; add `TileMap.mapId` + `pristine()`; `terrain_events.dart:197-200` missing from H2. *Verified: `game_setup.dart:151`, `terrain_events.dart:197-200`.* | Accepted: D-34. (`@Deprecated` on the alias is **not** added: it would raise analyzer notices in `ui_scene`, another developer's code.) |
| 2026-12-20 | Opus | | The proof scenario would exercise almost nothing new (no second layer, no `grouped`, no binary path). | Accepted: D-39 (grouped factions + fixture layer + binary fixture). |
| 2026-12-20 | Opus | | Bulk start data as a Dart module contradicts "only ids are Dart" and grows the bundle. | Accepted: D-35, A-28. |
| 2026-12-20 | Opus | | The document contradicts itself (dangling sentences in sections 7, 11, 13; the start-path count; "not adopted now" against "decided"). | Accepted: this document is written fresh in the template's structure; each statement lives in one place. |
| 2026-12-20 | Opus | | Error and fallback semantics differ per kind (free keeps the orchestrator default for an unknown level, Europe uses Easy); return a result type rather than throw-then-bool. | Accepted: 6.5, Q-08 (preserve both), `GameStarter` returns a typed outcome. |
| 2026-12-20 | Opus | | The post-start camera/zoom is duplicated in the callers (`game_screen.dart:498-500`, `game_3d_screen.dart` ~95-99); "start zoom" has no effect from the start screen. | Accepted: `StartedGame.focus`, `GameStarter` (D-38). |
| 2026-12-20 | Opus | | `FileMapLoader` walks up from `Directory.current`; prefer `Isolate.resolvePackageUri`. | Accepted: 6.10. |
| 2026-12-20 | Opus | DRY / Flutter | One `AiSeat.resolve` (six copies); `adoptGame` as the one entry; `applySetupOptions` mandatory; one façade over one placement; `GameStarter`; `ScenarioMeta` separate; later: `SetupStore`, play styles saved, shared test helpers, `ExploredArea` out of `mini_map.dart`. Flutter: never `compute`/isolate the start; verify web asset keys; `activeScenarioProvider` with `select`; split `factionViewProvider` static/dynamic; local draft state; sealed types and exhaustive `switch`; extension types need SDK 3.3 (game_core is `>=3.0.0`). | Accepted: D-36, D-37, D-40, 6.4. **Deferred:** `ScenarioMeta` (A-21), `SetupStore`, saved play styles (Q-03), shared test helper beyond PR 1 fixtures. Opus's separate form-plus-two-presenters widget structure was merged into one screen with a `PopScope` variant (A-30). |
| 2026-12-20 | Fable (sign-off) | The whole concept against the code | **APPROVE WITH CONDITIONS** (conditions: start API covers all four entry points and the façade keeps provider and signatures; the start returns AI profiles; every PR compiles; CI before PR 2; differential characterisation; written world-seam contracts; prove the asset location by a spike; synchronous starts stay synchronous). B1: the plan modelled only `initSinglePlayerGame`; introduce a resolved `StartPlan` with a sealed kind. | Accepted: D-26, D-29, ADR-003, ADR-004. |
| 2026-12-20 | Fable | | B2: `StartedGame` with profiles (`aiLevels` stores only the level name; `fixedDoctrine` would be lost). B3: PR 2/3 as sliced break `nation_view.dart`, `world_overview.dart`, `world_image.dart`, `mini_map_3d.dart`, `game_map_3d.dart`, `mini_map.dart`, `europe_setup_screen.dart`, `scenario_menu_screen.dart`, `settings_service.dart:59`: keep shims in PR 2, move removals to PR 5/7. B4: async `GameStarter.start` as a new method beside the synchronous façade. B5: CI enforcement + differential tests. | Accepted: D-28, D-33, D-38, D-32, C-10. |
| 2026-12-20 | Fable | Non-blocking | Collapse WorldSpec / placement / player source into one sealed `StartKind`; `RegionLayer` into `world/`; decide city-name ownership; specify `WorldCatalog` (built-in table in `maps/`); drop `GameSetup.scenario`; two entry points instead of three (+ `maps_io.dart`); record the neural-to-services cycle as a frozen exception; `TileMap.mapId` alias; `terrain_events.dart:200` missing; "`Scenario.free` is never in the catalog"; determinism wording (`GameRng.misc` is also drawn); bulk start data binary; version in the asset file name. | Accepted: D-29 to D-35, D-41, 11.6. (The version in the file name: 6.10.) |
| 2026-12-20 | Fable | DRY / Flutter | Test fixtures `startFree/startAiOnly/startScenario` in `test/support/games.dart` in PR 1; one `resolveLevel`; `PlayerIds.human/ai(i)`; shared grid helpers; `GameStarter` owning start and load and the post-start steps (four new-game sites, three load sites, the static `SaveGameService.pendingExplored`); `SettingsService.loadSetup(Scenario)`; a `SetupOptionInfo` table; later: shared picture module, `ExploredArea` to its own file, split `GameSetup`, remove German `print`s. `activeScenarioProvider` with `select`; split `factionViewProvider`; `GameSetupScreen` as a StatefulWidget with `RivalsSlot` / `FactionSlot`; the dialog's and the screen's test keys differ (choose the screen's, port the dialog test); `GameStarter` in-flight guard and typed outcome. | Accepted: D-36, D-38, 6.4, 16. **Deferred:** the shared picture module, `ExploredArea` move, the `GameSetup` split (6.8). |
| 2026-12-20 | Assistant | Verification of the reviewers' key claims | Checked in the code: `reset()` clears only agents; `setProfile` clears the per-player maps; four barrel importers; `agents/neural` imports the start service and `GameSetup`; `initAITestGame` in `determinism_check.dart:40`; `initMultiPlayerGame` has no caller; the CI workflows; `ExploredArea`/`TileMap` limits; the empty `assets/images/`. **Not verified:** the web release asset path, the 0.2-0.6 s web start time (earlier measurement), `FileMapLoader` via `resolvePackageUri` on every platform. | Recorded; the unverified items are Q-01 and the PR 3b measurement. |
| 2026-12-20 | Opus (final review: clean code, DRY, modularity, extensibility) | The whole concept and the repository | **WORKS WITH CONDITIONS.** F1 (blocker): "one frozen upward edge" is false; models, rules, commands, agents and part of services form one connected block (`commands/game_recorder.dart:9` -> `turn_service`; `agents/agent_session.dart:1` -> `commands`; `rules`/`models` -> `score_service` -> `stats_service` -> `agents/rule_based/ai_view.dart`; `agents/neural/features.dart:18` -> `stats_service`; `game_state.dart` -> `rules/`). *Verified, all of these edges.* | Accepted in a modified form: D-49, C-14, ADR-008, 11.6. `StartedGame` into `models/game/` accepted; moving round-end/score/stats into `rules/` is an optional hygiene step (A-33), not a prerequisite. |
| 2026-12-20 | Opus (final) | | F2 (blocker): an atomic `adoptGame` breaks the app's new-game detection (`game_screen.dart:452-470`, `game_3d_screen.dart:~79`: turn goes down, player count changes, static hand-over flags). *Verified for `game_screen.dart`; the 3D screen has the same `next.turn < before.turn` check.* | Accepted in a modified form: two-step emission now (N-08, D-45, A-32); the explicit game generation as follow-up (Q-15). |
| 2026-12-20 | Opus (final) | | F3: the notifier's `setAiProfile` rewrites `aiLevels` and records, the default profile is mutable (`setAiDifficulty`, `game_screen.dart:671`), today's free start reads the handicap through `aiProfileOf`. *Verified: `game_state_notifier.dart:82-90`, `init_game_for_gui_service.dart:~258`.* | Accepted: D-45, 6.5, K-22. |
| 2026-12-20 | Opus (final) | | F4: the inventory misses a fourth setup UI (hot-seat dialog), `backend_service` and about 15 tool preambles; `determinism_check` guards less than claimed; `Seat` instead of three seat representations. *Verified: `game_screen.dart:2184-2330,2223`; `backend_service` 9 files import `game_core`; `determinism_check.dart:41-53`.* | Accepted: 2.1, 13, D-52, Q-14, K-04, K-29. |
| 2026-12-20 | Opus (final) | | F5: a new option costs about nine places, so "one enum line" was false; two ways to apply options remain. | Accepted: D-48; 6.2.4 and 6.9 corrected. |
| 2026-12-20 | Opus (final) | | F6: map identity is an unvalidated triple (`style` ignored on fixed maps; the classic style has no `WorldSource`; `setWorldStyle` drops the map id). *Verified: `tile_map.dart:70-76`, `game_state_notifier.dart:114-122`; `GameState.initial/empty` build a default `TileMap()`.* | Accepted: D-47. (`game_state.dart:161,180` and `europe_start_service.dart:65` as reported: not individually verified.) |
| 2026-12-20 | Opus (final) | | F7: region data reached by global lookups; nobody is named to register the built-in maps (init order). | Accepted in a modified form: D-51 (`Maps.worldOf`, `GameState.regionLayer`; the catalog holds only loaded asset maps). |
| 2026-12-20 | Opus (final) | | F8: three load sites are not folded (`start_flow.dart:57` misses `firstSteps.loadedGame()`), static hand-over fields. | Accepted: D-50. *Verified two sites (`start_flow.dart:55-57`, `save_load_3d.dart:131-138`); the third (`game_screen.dart:1274`) not verified.* |
| 2026-12-20 | Opus (final) | | F9: a faction has no type (name, colour). F10: `world_image.dart` and `mini_map_3d.dart` duplicate the picture code and PR 5 edits both. *Verified: both have the 4,096 cap.* | Accepted: D-42, D-50 (the merge moves from "later" into PR 5). |
| 2026-12-20 | Opus (final) | | F11-F13: duplicate `build` / `buildPlan`, plans built in two places, the `allowsPlaystyle` rule three times; `GameSetup` overloaded (`levels[0]`, `mapSize`, `faction` `copyWith`); legacy layers (`controlService/`, stale root `pubspec.yaml`). *Verified: the root `pubspec.yaml` is `flutter_sim_city`.* | Accepted as hygiene and API cleanups: D-46, 6.8 item 15, 11.9. |
| 2026-12-20 | Opus (final) | Disagreement with earlier reviews | A-02's reason "no pub workspace exists" is wrong: path packages need no workspace; the world layer is the one layer that is truly independent. *Verified: `world_gen.dart` and `world_source.dart` import only `dart:` libraries.* | Accepted in part: A-02 corrected; Q-13 (the whole engine stays one package, it is one connected block). |
| 2026-12-20 | Opus (final) | Extensibility acid test (Mars) and its addendum for historical maps (China, the Americas, the Maya) | **EASY WITH CHANGES**: `Faction` value, holdings, pipeline input adapters, explicit sites, name pool, `isValidPosition` in the core, `playable` / per-faction AI level / file order / UI noun, an optional vegetation layer, no new terrain kinds. *Verified: `TileType` has four kinds (`tile.dart:6-11`, 49 files, 8 in `agents/`); a raster supplies only water and mountains (`tile_map.dart:340-362`); outside is sea (`europe_world.dart:18-19`); the English name pool (`city_area.dart`); the 2-bit packing (`world_image.dart:159`).* | Accepted: D-42 to D-44, C-13, 6.2.7, 6.10, 6.12. Parked: a fixed `worldSeed`, an "outside" kind and a palette id for invented worlds (6.8 item 14); the vegetation layer (Q-16). |
| 2026-12-20 | Opus (final) | Errors in this document | "8 / 7 / 6 / 5" are cities **besides** the capital (`europe_nation.dart:22-24`, `europe_start_service.dart:94`); the pinned start orders were incomplete; `isValidPosition` is not only a maximum-scale item; the `determinism_check` claim; "three setup UIs"; "backend: not applicable"; the reason in A-02. | All corrected in this change. |
| 2026-12-20 | Assistant (owner's question) | What would get simpler if the AI could be changed | The saving is real but small and concentrated in AI-profile handling; the trained network cannot be retrained, so changes to what it sees are ruled out. | Recorded: 6.13, A-36. Closed by the owner: the AI stays frozen (D-53, Q-17). No AI change is proposed. |

## 19. History

Newest entry first.

| Date | Change |
|---|---|
| 2026-12-20 | **PR 4: the free game through the kit** (D-76): `Scenario.free`, `CirclePlan`, `placeSettlerCircle`, the thin façade over `ScenarioStart` and `adoptGame`; every differential test of the free start green on the first run, `determinism_check` identical; the stale-profile leak fixed for every start. |
| 2026-12-20 | **PR 4b: the screens listen to the game generation** (D-77): `_onNewGame` in both screens, the selection dropped by `adoptGame`, the recording from the complete state, the legacy oracle deleted; the new-game detection test (16 tests) turned its known gap around. |
| 2026-12-20 | **PR 5: providers, `FactionView`, `WorldPicture`** (D-78): `NationView` replaced by `FactionView` by faction id, the scenario providers, the picture classes merged, `ExploredArea` in its own file, the scenario menu from the catalog, the terminology note in the borders concept (D-60). |
| 2026-12-20 | **PR 6: `GameOptionsPanel` and `SetupOption`** (D-79): the enum with its copy functions and a test over every value, the stateless panel used by the free game's and the Europe set-up screens. |
| 2026-12-20 | **PR 7: the one set-up screen** (D-80): `GameSetupScreen` for the free game and every scenario, `SetupPolicy` and the derived hidden options, `SettingsService.loadSetup(Scenario)`, `GameSetup.scenario`/`nation` removed, `NewGameDialog`, `EuropeSetupScreen` and the hot-seat dialog deleted; the tests of the three screens ported. |
| 2026-12-20 | **PR 8: the start profile and the presets** (D-81): `StartProfile`, `CityPreset`, `EraPresets` (a table test for every era), the research seed, `Alliance`/`War`, the alliance limit per scenario; Europe 2020 and the free game unchanged. |
| 2026-12-20 | **PR 9: the proof scenario "Europe, Middle Ages"** (D-82): one file and one catalog line, twelve realms of grouped regions, era II with libraries, the Ottomans in era III, a start alliance, two wars, the alliance limit four; the second region layer of the fixture world gives its own names; measured and played. |
| 2026-12-20 | **Phase M: the map files** (D-83): `MapPacker`, `FileMapLoader` (`package:game_world/io.dart`), `pack_maps.dart`, the committed files of Europe in `flutter_app/assets/maps`, the bundle loader of the app, the round-trip and catalog smoke tests; the Python pipeline and the removal of the interim Dart data deferred. |
| 2026-12-23 | **Country colours and see-through signs** (D-95): neighbours never look alike, the land is coloured far out, the signs let the map show. |
| 2026-12-23 | **One map at every zoom** (D-94): the separate far view is removed; the terrain has far levels in the same projection and colours, the things and signs thin out, nothing turns upright. Replaces the far view of D-92 and D-93. |
| 2026-12-22 | **The way from the far view to the terrain is seen, not cut** (D-93): the flight takes steps of 50 ms at most, a chunk of terrain that is not made yet shows the picture of the world. |
| 2026-12-22 | **The far map is the same in every game and shows the live land** (D-92): the picture of the world, the mini map and the overview are laid over with what the buildings claim; the names are those of the map close up; the marks of the cities and the names fade out smoothly with the zoom, each by its own size. |
| 2026-12-22 | **The land of Europe, Middle Ages built up with buildings** (D-91): `land: LandPreset()` in the profile; the realms hold 90 % of their land through their buildings (7 % before); no code of the kit changed. |
| 2026-12-22 | **The land of Europe 2020 built up with buildings** (D-90): a wall along every border and outposts of level 5 that fill the inside (`LandPreset`, `LandFiller`); no land apart from the buildings; the countries hold 89 % of their land through their buildings (18 % before). |
| 2026-12-22 | **Europe, Middle Ages built up** (D-89): the four tiers of Europe 2020 with the libraries of the Middle Ages, walls, harbours and more round every city; scenario data only. |
| 2026-12-22 | **The ring closed everywhere a wall can stand** (D-88): iron walled too and the mines go elsewhere (a deposit outside the walls for a country that would lose its iron), a wall along the border on the own side where the ring would cross it, a harbour takes a tile of the ring last and only as the first of its city. |
| 2026-12-22 | **The wall ring over wood, fields and stone** (D-87): iron alone is left to the mines (`StartIron` unchanged: a first try that walled the iron left a country without iron in 22 of 40 seeds), the fields, camps and mines of a city with a ring reach three tiles farther. |
| 2026-12-22 | **Europe 2020 built up** (D-86): walls, harbours and more farms, lumber camps, mines and housing round every city, by the strength of the country (`CityPreset.wallRing` / `harbours`, `CityPresets.byStrength`, `StartProfile.citiesByStrength`); normal yields; the land of the countries is a separate, open topic. |
| 2026-12-20 | **K-31 fixed** (D-85): a mine on iron keeps its yield through a save (`Mine.ironMine`, written only when true and not part of the checksum), the skipped Europe replay test is on, `mine_save_test.dart`. |
| 2026-12-20 | **Played in a web browser**: the release web build (`flutter build web`) in Chromium: a free game, "Europe 2020" and "Europe, Middle Ages" start and are controllable (select, move, zoom, pan, world overview, end turn; the free game founds a city in round 2); the committed map files are served by the web build (HTTP 200); no console error. The status of the concept is now "Implemented". |
| 2026-12-20 | **Stage 6: the maximum-scale items** (D-84): the world picture from the map of the world at several tiles to a pixel, `ExploredArea` over the whole range with bit blocks, the camera floor for a 32,767-tile world. |
| 2026-12-20 | **PR 3b: the Europe port** (D-75): `Scenario`, `SiteStart`, `Faction`, `FactionTerritory`, `CityCount`, `ScenarioStart.build`, `GameStarter`, the package `game_scenarios`; `EuropeStartService` deleted; every differential test of the Europe start green against the oracle; a scenario on the fixture world with grouped factions starts and plays. |
| 2026-12-20 | **PR 3a: the first parts of the kit** (D-74): `ScenarioState`, the saved play styles, `StartedGame`, `adoptGame` with the game generation (a load goes through it), `AiSeat`, the option functions. Behaviour-preserving for the free game and Europe; a loaded game now keeps its play styles and clears the profiles of the game before. |
| 2026-12-20 | **PR 2b: the map files** (D-73): the codec (schema 1), `RasterWorld`, `RegionLayer`, `WorldCatalog.ensureLoaded` (memoised), `Maps.worldOf` / `layerOf` over built-in and loaded maps, `GameState.regionLayer`, city names through the region layer, the 64 x 64 fixture through the real codec and loader, and a world wider than 2,001 tiles valid through its frame. Behaviour-preserving for the free game and Europe. |
| 2026-12-20 | **PR 2a: the world seam** (D-72): the package `packages/game_world`, `TileMap.generated` / `fixed` / `pristine`, `mapId`, the four self-barrel imports removed (the closure test enforces it, the `map.scenario` allowlist lost `terrain_events.dart`). Behaviour-preserving: the PR 1 tests, the world fingerprint and `determinism_check` are unchanged. |
| 2026-12-20 | **The Go** (owner, in chat): the whole concept, stages 0 to 6 including Phase M, autonomously; no Fable agents. **PR 1 (stage 0): tests and CI**, tests only, no production code: the legacy oracle (`test/support/legacy_start.dart`, generated mechanically from the start sources), differential, profile, stale-container, world-fingerprint, round-trip, option, fixture, import-closure and `map.scenario` tests, the new-game detection widget test, and the CI jobs. Findings: D-71, K-31, K-32, K-33. |
| 2026-12-20 | Added "Working in parallel during the implementation" (section 16): which areas stay free and which are conflict zones. |
| 2026-12-20 | Owner: the hot-seat dialog ("Setup multiplayer") is removed, `backend_service` stays out of scope (D-70); Q-14 closed, no question is open. |
| 2026-12-20 | **Owner answers, second round** (D-65 to D-69): `GameStarter` in `game_core` with an injected map loader; an explicit game generation now; `game_scenarios` as a package; the campaign far future; the Go also covers the maximum-scale items, now specified in 6.14 (stage 6); the hot-seat dialog is reachable from the HUD's More menu (Q-14 still open). |
| 2026-12-20 | **Owner answers on the open questions** (D-54 to D-64): the Go covers the whole concept; CI jobs yes; `game_world` as a package; AI level behaviour as in the free game; assets in `flutter_app/assets/maps/`; play styles saved; per-scenario alliance limit; new terrain kinds only centrally; Q-07, Q-10, Q-14 and Q-15 explained and still open; Q-18 added. |
| 2026-12-20 | Owner: the AI can still change, so it stays frozen (D-53); Q-17 closed; the legacy oracle stays. |
| 2026-12-20 | **Final review integrated** (Opus: clean code, DRY, modularity, extensibility; the owner's question about changing the AI): honest layering (the engine block is one connected import block), two-step `adoptGame` and the turn-service rule, `Faction` value and holdings, pipeline input adapters, name pool, `Maps.worldOf` and `GameState.regionLayer`, map identity in one place, one pure function per option, a fuller inventory of start paths and setup UIs, `GameStarter.load`, `WorldPicture`, new decisions D-42 to D-52, alternatives A-32 to A-36, risks K-19 to K-29, questions Q-13 to Q-17, sections 6.12 and 6.13, corrections of the errors found. |
| 2026-12-20 | **Entered in `docs/concept/` after the repository's template** (this file replaces the earlier draft `docs/scenario-engine-concept.md`, which never reached `main` and is removed; it stays in the history of the pull request branch). Integrated the two sign-off reviews (Opus, Fable): `StartPlan` / `StartKind` / `StartedGame`, the façade over the four `InitGameForGuiService` entry points, `adoptGame` with profiles, `RegionLayer` in `world/` with `ScenarioState.regions`, a tested import closure, differential tests and CI, the re-sliced PR plan with shims, the contradictions of the earlier draft removed. Added mockups, Mermaid diagrams, ADRs and the analysis scripts. |
| 2026-12-20 | Owner decision: variant B, the free game starts through the same `ScenarioStart` (commit `9085a374`). |
| 2026-12-20 | Owner decision: consolidation A (shared `StartSteps`) and one `GameSetupScreen` (commit `e0dba14e`). |
| 2026-12-19 | Maps at scale, reviewed by Fable: terrain / region layer / bulk start data, flat asset folder, self-describing binaries, generic pipeline (commits `74224025`, `9582300f`). |
| 2026-12-19 | Architecture review by Fable: maps below the engine, scenarios above it; `ScenarioState`; `SetupPolicy`; PR slicing (commit `9582300f`). |
| 2026-12-19 | The owner's decisions (no bans, victory/scoring unchanged, no timeline, no validation, maximum scale, one file per scenario) and round 5 and 6 reviews (commits `28dcb10d`, `57f77c2e`, `3989b5a5`). |
| 2026-12-19 | First concept of a central scenario engine, reviewed in four rounds (commit `d4fccc07`). |
| 2026-12-19 | Document created (as `docs/scenario-engine-concept.md`). |

## 20. References

- **Code (checked 2026-12-20):** `packages/game_core/lib/src/services/controlService/init_game_for_gui_service.dart`, `.../europe_start_service.dart`, `.../game_action_service.dart`; `models/map/tile_map.dart`, `europe_data.dart`, `europe_raster.dart`, `europe_world.dart`, `europe_nation.dart`; `models/game/game_setup.dart`, `game_state.dart`; `rules/city_area.dart`, `terrain_events.dart`, `research_rules.dart`, `diplomacy_rules.dart`; `services/game/game_state_notifier.dart`, `turn_service.dart`; `agents/turn_orchestrator.dart`, `agents/neural/game_env.dart`, `episode.dart`; `packages/game_core/tool/determinism_check.dart`; `tool/europe_map/build_europe.py`; `.github/workflows/{tests,speedup-guard,deploy-pages}.yml`; `flutter_app/lib/screens/start/*`, `screens/game_screen.dart`, `ui3d/widgets/game_3d_screen.dart`, `services/settings_service.dart`.
- **Related docs:** [`docs/scenario-europe-plan.md`](../../scenario-europe-plan.md) (the Europe scenario as built), [Territory and borders](../borders/ConceptBorder.md), [`docs/city-fall.md`](../../city-fall.md), [`docs/era-research.md`](../../era-research.md), [`docs/ai_levels.md`](../../ai_levels.md), [`concept_template.md`](../concept_template.md).
- **External:** Natural Earth (the map data of the Europe pipeline; pinned to a commit in Phase M); the Flutter asset documentation (non-recursive asset directories).

## 21. Appendix

### A. Entry point inventory (checked 2026-12-20, `analysis/count_code.sh`)

| Entry point | Defined | Files calling it |
|---|---|---|
| `initSinglePlayerGame` | `init_game_for_gui_service.dart:27` | 22 (app: `start_flow.dart:25,42`, `game_screen.dart:497`, `game_3d_screen.dart:95`; many tests and tools) |
| `initMultiPlayerGame` | `:95` | 1 (no real caller: README text) |
| `initAITestGame` | `:151` | 39 (the AI trainer `game_env.dart:72`, `episode.dart:114`; `tool/determinism_check.dart:40`; tests; tools) |
| `initCustomGame` | `:197` | 5 (`game_screen.dart:2223`; screenshot fixtures; tests) |

### B. The Europe start's side effects and where each goes
See the table in 6.11. The order of the Europe start (pinned, as read by the final reviewer; the legacy oracle is authoritative): per nation cities, settler, resources; then iron for all; build-up; handicap; camera; options. The free start's order (pinned): world style, players with their profiles interleaved, current player, settlers (circle), handicap, options.

### C. Binary asset header (proposal)

Common: magic, `schema: 1`, kind (`terrain` / `regions`), frame (originX, originY, width, height), km per tile, content hash, config hash, input hashes, tool versions. Terrain: chunk table (256 x 256, RLE), relief, gazetteer. Region layer: the bound terrain id and hash, 16-bit region raster in chunks, region table (id, name, label anchor, colour hint, `strength`), start sites (per region: capital, ordered sites, spares, minimum gap), name overrides. The artefact version is part of the **file name**.

### D. Pipeline config sketch (proposal)

```json
// tool/scenario_maps/maps/europe.json
{ "id": "europe", "projection": {"centre": [10.0, 52.0]}, "frame": {"lon": [-25, 45], "lat": [34, 72]},
  "kmPerTile": 8, "naturalEarth": ["land", "rivers", "lakes"], "relief": true, "minLandPatch": 4, "straits": [], "freeLand": [] }
// tool/scenario_maps/regions/europe_modern.json
{ "id": "europe_modern", "terrain": "europe", "source": "naturalEarth:admin0",
  "merge": {"microStates": "neighbour", "KOS+MNE+MKD": "balkans"}, "exclude": ["RUS"],
  "sites": {"reserve": 2, "minGap": 3, "capitalOverrides": {}}, "strength": "gdp" }
```

### E. Scenario API sketch (illustrative; fixed in PR 3b and 8)

```dart
final class Scenario extends Equatable {
  final String id, title, blurb, group;
  final StartKind start;            // CircleStart | SiteStart
  final SetupPolicy setup;
  final StartProfile profile;       // defaults; a faction's StartProfile merges over it
  final List<Alliance> alliances;
  final List<War> wars;
  Scenario copyWith({...});         // the one top-level copyWith
  StartPlan resolve(GameSetup chosen);
  static final Scenario free = Scenario(id: 'free', title: 'Free game', start: CircleStart(), setup: SetupPolicy.free);
}
```

### F. How the visuals were made
Section 7: three HTML mockups rendered with Playwright/Chromium at 2x; the source is `analysis/mockups/*.html`, regenerated by `analysis/mockups/render.js`. Section 12: Mermaid in the Markdown; all diagrams were parsed and rendered with `@mermaid-js/mermaid-cli` on 2026-12-20 to check the syntax (not rendered by GitHub itself). The companion explainer page (a Claude artifact, "Scenario engine: the planned architecture in plain words") shows the same architecture in a block diagram and two sequence diagrams.

### G. Discussion timeline (condensed)
2026-12-19: the owner asks for a central scenario engine with only the differences per scenario (medieval Europe, American Civil War, WW2, WW1, Vietnam, Rome); the concept is reviewed by Opus in six rounds and by Fable for architecture; the owner decides: no bans, victory/scoring as free, no timeline, no validation, maximum scale, one file per scenario; Fable's architecture review splits maps and scenarios; the owner asks for 20+ maps and the maps-at-scale design is added. 2026-12-20: the owner asks whether more can be consolidated; decides A and B and one setup screen; asks for English artefacts and a final sign-off; both reviewers approve with conditions; the concept is rewritten into this folder after the template.

### H. Reproducing the numbers
`bash docs/concept/scenario_engine/analysis/count_code.sh` (code sizes, Europe-only files, entry points, barrel importers, frozen edge) and `python3 docs/concept/scenario_engine/analysis/scale_numbers.py` (the scale arithmetic of 6.3).

### I. The engine block's internal import edges (checked 2026-12-20)

| From | To | Why it matters |
|---|---|---|
| `commands/game_recorder.dart:9` | `services/game/turn_service.dart` (imports `game_state_notifier.dart`) | the recorder reaches the notifier |
| `agents/agent_session.dart:1` (frozen) | `commands/commands.dart` (re-exports `game_recorder.dart`) | the frozen AI reaches the notifier transitively; `turn_orchestrator.dart:7` imports `agent_session` |
| `rules/build_rules.dart:33`, `city_fall.dart:7`, `combat_rules.dart:12`, `training_rules.dart:5`, `models/combat/combat_system.dart:13` | `services/score_service.dart` (reaches `stats_service.dart`, which imports `agents/rule_based/ai_view.dart`) | rules and models reach services and agents |
| `agents/neural/features.dart:18` (frozen) | `services/stats_service.dart` | the frozen AI reaches services |
| `agents/neural/{game_env,episode}.dart` (frozen) | `services/controlService/init_game_for_gui_service.dart`, `models/game/game_setup.dart` | the one edge into the start; the closure test cuts it |
| `models/game/game_state.dart:8-9,39-40` | `rules/` | models reach rules |

### J. What a new setup option costs today (about nine places)

`GameSetup` (field, constructor, `copyWith`, `toJson`, `fromJson`, `props`: `game_setup.dart:90-205`); the `GameState` field; the notifier setter (`game_state_notifier.dart:100-138`); the apply line in the free start; the apply line in the Europe start (until it is deleted); the panel row in the setup screen. The concept keeps the first group, makes the apply step one pure function per option, and the panel row one `SetupOption` entry.
