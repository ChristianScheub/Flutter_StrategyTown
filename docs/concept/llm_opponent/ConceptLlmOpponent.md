# Concept: Local LLM opponent (optional download)

> **DRAFT**: this is a concept, not a specification. Nothing described here is implemented.

| | |
|---|---|
| **Status** | Draft |
| **Created** | 2026-12-25 |
| **Last updated** | 2026-12-25 |
| **Implementation** | Not planned (no Go yet, see section 16) |
| **Scope** | `flutter_app` (a new service layer, settings and setup screens), the tools in `flutter_app/tool` (a measuring tool; `flutter_app` depends on `game_core`, not the other way round). `packages/game_core/lib/src/agents/**` stays untouched (C-01); the game rules and saves do not change. |
| **Related** | [`docs/ai/README.md`](../../ai/README.md), [`docs/ai/levels-and-styles.md`](../../ai/levels-and-styles.md), [`docs/ai/measuring.md`](../../ai/measuring.md), [`docs/ai_levels.md`](../../ai_levels.md), [`concept_template.md`](../concept_template.md) |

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

A new, optional kind of computer opponent whose big decisions come from a **small language model (LLM) that runs on the
player's own device**. It is meant as *another kind of opponent*, not as a stronger one (D-02): it plays differently, it can say
why, and it can speak in character. It does not move units itself. Every few rounds the model reads a short text summary of what
the opponent knows, answers with a **style** (one of the six doctrines) plus a few **dial tweaks**, and the existing rule AI (the
"Hard" logic) carries the decisions out. This is exactly the seam the trained neural network ("Adaptive AI") already uses
(`externalKnobs`, section 2.1), so the engine, the saves and the rule code do not change (C-01, C-02).

The model is **not part of the app** (D-03). It is a separate download that the player starts on purpose (about 0.4 to 1.1 GB,
Wi-Fi by default, resumable, checked against a pinned SHA-256, deletable). Without the model the game is unchanged and the option
shows how to get it. If the model is missing, slow or answers nonsense, the seat falls back to the Adaptive AI, so a turn never
waits and a game never stalls (D-08).

Cost: medium to large, in six stages (section 16): core with a fake runtime and a measuring tool, model manager, screens, an
Android runtime, then the other platforms and an optional "voice" for diplomacy lines. The largest risks are the native runtime
on three app targets, battery and heat on phones, and the quality of a very small model (section 14).

### 1.2 In plain words

Today every computer opponent is the same brain with different dials, and the "Adaptive AI" is a tiny trained network that
turns those dials. A language model can turn the very same dials, but it works differently: it reads a description of the game
in words and decides in words. That makes it unpredictable in a human way, lets it give a reason ("I am arming because you are
the weakest and I have iron"), and lets it talk in character. It will probably not beat the Hard AI, and it does not have to:
the hard work (building, moving, fighting) stays with the proven rule AI, so the model can only steer the game; how much damage a bad answer can do is to be measured in stage 1. The
model file is big, so it is a download the player chooses, like an add-on, and the app stays as small as it is.

## 2. Background and motivation

### 2.1 Current state

Checked in the code on 2026-12-25 (read, not run). Nothing in `docs/`, `packages/game_core/lib` or `flutter_app/lib` implements or plans a
language model or any on-device machine-learning runtime other than the small trained network (three code comments mention "a language model" only as a way of speaking).

| Piece | Where | What it does today |
|---|---|---|
| Agent interface | `packages/game_core/lib/src/agents/player_agent.dart` | `PlayerAgent.playTurn(AgentSession)`: synchronous, one call per AI player and round. The comment already says "a learned model behind the REST API can be another". |
| Choice of agent | `agents/turn_orchestrator.dart` (constructor, `_agentFactory`) | `profile.neural ? NeuralAgent : RuleBasedAgent`, wrapped by `ErraticAgent` when the profile has noise. |
| The network as a strategist | `agents/neural/neural_agent.dart` | `NeuralAgent` decides the **14 strategy dials** every `interval = 3` rounds and hands them to the rule AI (`inner.knobs`, `inner.dialOffset`). If `externalKnobs[player]` is set, it uses those dials and asks no network. Without an external value and without a network it plays neutral dials. |
| The seam | `externalKnobs` (`neural_agent.dart`, top level `Map<String, StrategyKnobs>`) | Set by the training environment (`tool/training/environment.dart`, `agents/neural/game_env.dart`). Not exported by `package:game_core/game_core.dart` (`services.dart` exports `agents/agents.dart`, which does not export `neural/` or `StrategyKnobs`). The app already uses implementation imports with `// ignore: implementation_imports` in four services (`auto_explore_service.dart`, `march_service.dart`, `auto_travel_service.dart`, `worker_autopilot.dart`). |
| The dials | `agents/rule_based/strategy_knobs.dart` | `StrategyKnobs`: aggression, caution, expansion, armySize, martialResearch, navalAirResearch, ranged, siege, air, sea, pacts, alliances, targetWeak, eagerness; each -1..+1, 0 = "as the rules always did"; `fromList` clamps; `count = 14`. Six named vectors exist (`StrategyKnobs.rusher`, `.turtle`, `.boomer`, `.skyAndSea`, `.raider`, neutral). The names are not exported, but the values are reachable through `Doctrine.knobs` and `RuleBasedAgent.knobs`; only `externalKnobs`, naming the type `StrategyKnobs` and `DoctrineChooser.every` (`agents.dart` exports `doctrine.dart` with `show Doctrine`) need the implementation import. `AiView` and `AiMemory` are exported. |
| The doctrines | `agents/rule_based/doctrine.dart`, `docs/ai/levels-and-styles.md` | `Doctrine` (balanced, rusher, turtle, boomer, skyAndSea, raider) each carries its `knobs`; menu names Strategist, Warlord, Bastion, Pioneer, Admiral, Raider; the adaptive style re-decides every `DoctrineChooser.every = 10` rounds (`doctrine.dart`). **The Hard level, and with it the Adaptive AI, plays `StyleMode.adaptive` (`ai_levels.dart`), so the rule agent adds `dialOffset` (what `NeuralAgent` hands over) to the dials of its own current doctrine: `knobs = clamp(doctrine.knobs + offset)` (`rule_based_agent.dart`, in `_playTurn`). **The order matters:** `NeuralAgent.playTurn` reads `externalKnobs` first; only then `_playTurn` re-picks the doctrine, when `turn - memory.doctrineTurn >= DoctrineChooser.every`, and adds the offset to the doctrine it has just picked. A fresh `AiMemory` has `doctrineTurn = -1000`, so the first turn of a game and the first turn after a load re-pick too. Modules that are gated by the doctrine, e.g. `FortifyModule` (only when the agent's own doctrine is turtle), follow the agent's doctrine, not the offset.** |
| What the network sees | `agents/neural/observation.dart` | `Observation.encode(state, me, memory, phase)`: 54 numbers (`33 + 3 * 7`): own empire, research, diplomacy, and three opponents (nearest, weakest, strongest). Built from the player's known state. Not exported publicly. |
| The network | `agents/neural/hard_weights.dart` | `[54, 32, 14]`, about 23 KB of weights, written by `tool/training/install.dart` from a run of the evolution-strategies trainer (`tool/train_es.dart`; header of the file: run lauf4). Built in; `AiDifficulty.hard` ("Adaptive AI") is offered when `hardIsTrained` (`AiDifficulty.available`; without a network `AiSeat.resolve` returns null for it and a loaded seat keeps the game's default profile). |
| Strength of the dials | `docs/ai/levels-and-styles.md` | Measured at 1000 rounds with fog: Adaptive AI against Hard **51.2 % +/- 7.9**; Hard against Medium 100 % (24 of 24 decided). Styles differ: in a six-player game the rusher was the weakest, the turtle the strongest. So the dials move play a little, not a lot. |
| Level storage | `models/game/game_setup.dart`, `models/game/game_state.dart` (`aiLevels`) | `GameSetup.levels` are `AiDifficulty.name` strings; `GameState.aiLevels` (player id to level name) is saved and restored (`game_state_notifier.dart` sets the profiles on load). |
| Setup screen | `flutter_app/lib/screens/start/rival_sheet.dart` | Per rival: level list (`LevelInfo.available`) and play style. |
| Words of the AI | `agents/rule_based/diplomacy_texts.dart` | `DiplomacyTexts.say(doctrine, occasion, turn, speaker)`: five occasions (offerPeace, refuse, offerTrade, tribute, thanks), two sentences per doctrine and occasion, "display only: it changes no decision", picked by a hash so the same game says the same. Used by the app in `ui3d/hud/diplomacy_forecast.dart` (`OfferForecast.voice`, about lines 108 to 112) with translation keys `rivalLine:...`; the doctrine comes from `ruleAgents[ai]`, which holds only `RuleBasedAgent`s, so a `NeuralAgent` seat always speaks as "Strategist" (`TurnOrchestrator.allRuleLogic` includes the network players). |
| When the AI plays | `services/game/turn_service.dart` | `nextTurn()` runs all AI players synchronously; a stepped variant gives each AI player its own step, pausing for the screen after about `slice` = 50 ms of work (`breath` is zero). The AI plays when the human ends the turn. Scripted scenario seats bypass the agent (`scriptedAgentFor` in `turn_orchestrator.dart`). |
| Recordings | `commands/game_recorder.dart` (class comment, lines 22 to 31) | A recording holds the start and **every accepted command, the computer players' too** ("a recording holds everybody's moves"), plus a checksum per round. So a replay does not run the AI again. |
| Platforms | `.github/workflows/`, `flutter_app/` | Web to GitHub Pages (`flutter build web --release`); Android APK and iOS IPA built in CI and attached to GitHub releases (tags `v*`); iOS deployment target 13.0; `minSdk = flutter.minSdkVersion`. `flutter_app` has only `android`, `ios` and `web` targets: **no desktop target exists**. A native-assets build hook already exists (`flutter_app/hook/build.dart`, used by `flutter_scene`). |
| Android permissions and the store | `flutter_app/android/app/src/*/AndroidManifest.xml`, `docs/store/play-store.md` | **The release manifest has no `INTERNET` permission** (only the debug and profile manifests have it). The planned Play Store entry (an app bundle, `docs/store/play-store.md`) answers "collects no user data" on exactly that basis and says the answers hold only as long as that stays true. |
| File storage | `services/storage/save_store_open_io.dart`, `..._web.dart` | A platform split (files through `path_provider` / IndexedDB in the browser) with a test hook for the folder. `path_provider` is a declared dependency (its Android and iOS parts are deliberately held below the releases that need `jni` / `objective_c`, "which would add native build steps to the app", `pubspec.yaml`); `crypto` and `ffi` are only transitive (in `pubspec.lock`). |
| Rules for AI work | `docs/ai/README.md` | One brain for all levels, levels differ by dials; **do not touch `lib/src/agents/neural/`, `tool/train_es.dart`, `tool/saves/*`**; the judge is the hard facts at round 1000, fog first; measuring protocol in `docs/ai/measuring.md`. |

**Not verified** (the authoring environment cannot reach `huggingface.co`, has no GPU and no phone): that any runtime builds in
this repository's CI for Android or iOS; model sizes, licence texts, download addresses and hosting limits such as the size limit of a release file (the numbers
in section 6.3, section 15 and the appendix are from memory and must be checked in stage 1); decoding speed, memory and battery on real devices; whether a 0.5 to 2 B
model can produce useful dials at all (section 17 says how to find out).

### 2.2 Problem

- Every opponent level is the same rule AI with other dials; the Adaptive AI is a numeric network. Players get no *different
  kind* of opponent and no explanation of why a rival acts as it does.
- The words of the AI are two canned sentences per doctrine and occasion. They are good, but they repeat in a long game.
- The owner wants another kind of opponent, as an option next to the trained network, without making the app bigger by
  gigabytes (user, 2026-12-25).

### 2.3 Why now

- The seam exists and is stable: a numeric dial vector set from outside (`externalKnobs`), the doctrines as ready-made vectors,
  a known state per player. No rule change is needed.
- Small instruction-tuned models (about 0.5 to 2 billion parameters, 4-bit quantised) now run on recent phones and in browsers
  with WebGPU; choosing a style from a short text is expected to be within their reach (not verified, see below).
- The trained network is the owner's own project and is not touched (C-01). The language model is an independent option next to
  it, and the measuring tools of `docs/ai/` can compare the two (section 17).
- The realistic map is being optimised for performance by another line of work (user, 2026-12-25). A language model on a phone
  competes for CPU, GPU and heat; this is why the plan keeps all inference off the main isolate and makes it pausable (section
  11.4) and why the Android runtime comes late (stage 4).

## 3. Goals, non-goals, constraints and principles

**Goals**

- G-01 Another kind of opponent: chosen per rival in the setup like a level, playing visibly differently from the rule AI.
- G-02 Fully local: after the download, no network is needed and no data leaves the device.
- G-03 The app does not grow by the model. The player gets the model only on purpose, with its size shown first.
- G-04 Never harms the game: no waiting, no stall, no crash when the model is missing, slow, broken or deleted.
- G-05 Explainable and in character: a short reason for the current plan and, later, diplomacy lines in a persona.
- G-06 Measurable with the tools the project already uses (paired games, fog, decision tapes), and cheap to switch off.
- G-07 Staged: the first stage runs against a model server on a PC, so the idea can be judged before any phone work.

**Non-goals** (explicitly out of scope)

- NG-01 Being stronger than Hard or the Adaptive AI (D-02). No strength claim is made in the app.
- NG-02 The model giving commands, moving units or building: it only sets dials and words. No agentic play.
- NG-03 A cloud model (OpenAI, Anthropic, Google, ...): no accounts, keys, costs or data leaving the device (D-05). A "bring your
  own server address" field may exist as a developer feature (Q-05), never as the normal path.
- NG-04 Training or fine-tuning a model. The first version uses an existing small instruction model as it is.
- NG-05 Free-text chat between the human and the AI, an advisor for the human, or story generation (section 6.8).
- NG-06 Online multiplayer or any mode that needs identical AI decisions on two machines (Concept Multiplayer): an LLM seat is for
  single-player games.
- NG-07 Changing `lib/src/agents/**`, the rules, the save format of the game or the checksum.
- NG-08 Bundling the model, or downloading executable code (D-03, A-04).

**Hard constraints**

| ID | Constraint | Source |
|---|---|---|
| C-01 | `packages/game_core/lib/src/agents/**` (notably `agents/neural/`), `tool/train_es.dart` and `tool/saves/*` are not changed. The seam is used as it is. | `docs/ai/README.md` rules; owner's own work area ([D-26 of the borders concept](../borders/ConceptBorder.md): the network is the owner's task) |
| C-02 | `packages/game_core` stays pure Dart and deterministic; no model, runtime, network or file code goes into it. | `determinism_check`, web arithmetic, `docs/ai/README.md` |
| C-03 | A turn never waits for the model: no `await` of inference in the turn path; the model's answer arrives whenever it arrives. | G-04; `TurnService.nextTurn` is synchronous |
| C-04 | The prompt is built from what the AI player knows (its known state under fog of war), never from the true state. | Fog of war is the favourite mode (`docs/ai/README.md`) |
| C-05 | The installers do not contain model weights. A download starts only by an explicit action of the player. On mobile data it asks first. | User, 2026-12-25 (D-03); D-13 |
| C-06 | No telemetry. The only network use is the one download (and, optionally, a small manifest check). | G-02 |
| C-07 | The game, saves and settings work without the model. A save with an LLM seat opens without the model. | G-04 |
| C-08 | The web build keeps compiling: native or `dart:io` code sits behind conditional imports, as the save store does. | `save_store_open_io.dart` / `_web.dart` pattern |
| C-09 | The licence of the chosen model is shown to the player and obeyed (attribution, use policy). | Model licences (section 6.3) |
| C-10 | The model download is verified against a SHA-256 pinned in the app before it is used (Android and iOS; for the web see Q-16). | K-04, K-13 |
| C-11 | The Android release build has no `INTERNET` permission today and the planned Play Store answers depend on it. Adding the download needs a conscious change: manifest, privacy text (web page and in the app), the store's data-safety form, and a decision (Q-15). | `docs/store/play-store.md` |
| C-12 | The feature is offered only where the built-in network exists (`hardIsTrained`, true today), because an LLM seat is an Adaptive AI seat (D-10). | `AiDifficulty.available`, `AiSeat` |
| C-13 | No screen is changed before the UX expert session ("UX-Experte für StrategyTown (Handy-Spiele)", guide "StrategyTown UX-Leitfaden") has agreed to what was described to it, in portrait and landscape and with the new texts; no answer is not agreement; the owner has the last word (`CLAUDE.md`). The wireframes in appendix E are proposals to put to it, not agreed designs. | `CLAUDE.md` |

**Guiding principles**

1. **One brain.** The model supplies dials and words; the rule AI executes. Nothing the model says can make an illegal move.
2. **Bounded.** Every answer is parsed strictly, clamped and rate-limited; a bad answer costs nothing but a missed update.
3. **Asynchronous and optional.** Inference runs beside the game, never in it. The fallback ladder always has a next rung.
4. **Honest labelling.** "Experimental", with the size, the speed and the licence visible, and no promise of strength.
5. **Measured like the rest.** The same paired games, mirrored seats and fog as the rule AI levels; tapes make runs repeatable.

## 4. Requirements

| ID | Requirement | Priority | Source / decision |
|---|---|---|---|
| R-01 | A rival can be set to "Mind (LLM, experimental)" in the setup (rival sheet) when the model is installed. | MUST | G-01 |
| R-02 | With no model installed the entry is shown but disabled, with the download size and a way to the download page. | MUST | G-03, C-07 |
| R-03 | An LLM seat plays as the Hard logic with dials taken from the model's last valid answer, re-asked every 3 rounds (proposal). The dials the rule agent really plays equal the model's target dials on every turn except the turns in which the agent re-picks its own doctrine (one turn in ten, and the first turn after a start or load); on those it plays its newly picked doctrine (D-18). | MUST | D-04, D-18 |
| R-04 | When the model has no valid answer for two intervals, the seat plays as the Adaptive AI (its built-in network). (A last rung of neutral dials exists for tools and tests only: in the app the option needs the network, C-12.) | MUST | D-08 |
| R-05 | The model manager downloads with progress, pause/resume, Wi-Fi-only by default, free-space check, SHA-256 verification, and can delete the model. | MUST | C-05, C-10 |
| R-06 | The prompt contains only what the AI knows; names and texts from the game are sanitised before they go into it. | MUST | C-04, K-10 |
| R-07 | Answers are accepted only as the documented JSON; style must be one of the six doctrines; tweaks only for the 14 known dials, at most four, each at most 0.5 in either direction (proposal); the target is clamped to -1..1; per-decision change limit (proposal 0.6). | MUST | D-09 |
| R-08 | An LLM seat is saved by the app next to the game save and restored on load; without the model the seat plays as the Adaptive AI and says so once. | MUST | D-10, C-07 |
| R-09 | Every place that shows an AI level shows "Mind (LLM)" for such a seat: the foreign-player card, the country card, the statistics, the game screen (`AiLevelLabel`), the in-game difficulty page (`DifficultyPage` in `more_pages.dart`), the setup screen's rival rows (`game_setup_screen.dart`) and the save summary (`SaveGameService.levelSummary`, shown on the load screen). | SHOULD | G-01 |
| R-10 | The plan's short reason ("why") is shown to the player only where it cannot leak the AI's knowledge (no fog, or after the game). | SHOULD | D-14 |
| R-11 | The strategist is paused while the app is in the background and can be limited ("think only while it is my turn", "quality: fast/normal"). | SHOULD | K-03, K-07 |
| R-12 | A test button in the model page runs one sample decision and shows speed and result. | SHOULD | N-02, N-05 |
| R-13 | Diplomacy lines in a persona ("voice"), cached, short, filtered, falling back to the canned sentences. | MAY | G-05; stage 6 |
| R-14 | A Dart tool plays AI-only games with a live model through the HTTP adapter, with the same strategist and mapper code as the app, and writes one **tape** per seed and seat (the target dials of every decision). A tape repeats that same game without a model; it is not used to compare the model in other positions. | MUST | D-15 |
| R-15 | A developer switch (debug and profile builds only) can use an OpenAI-compatible HTTP server (Ollama, LM Studio, llama.cpp server) instead of the on-device runtime. | SHOULD | D-07, stage 3 |
| R-16 | A new game, a restart, a load, a replay, a change of a seat's level and the elimination of a seat clear that seat's `externalKnobs` entry. The single entry for start, load and replay is `adoptGame`, which raises `gameGenerationProvider`; **a level change on the difficulty page does not raise it** (it calls `setAiDifficultyFor` or `setAiDifficulty`, which discard the agent), so that page tells the strategist directly: any pick there, for one seat or for all, removes the marker of the affected seats, clears their entries and drops a running request, also a pick of "Adaptive AI" (for which `aiLevels` stays `hard`). Elimination is noticed at round start (`isEliminated`). An answer asked in an earlier generation never lands in a later one. | MUST | K-17 |
| R-17 | The option is not offered for scripted scenario seats, for the human's autopilot (`playSide`) or without the built-in network. | MUST | C-12, 6.6 |
| R-18 | Every new text is in `flutter_app/assets/i18n/translations.json` and shown with `context.t(...)`; every new screen or window is added to `pseudo_screens_test.dart` and `ui_texts_test.dart` stays green (`CLAUDE.md`); progress, "thinking" and the model page have accessibility labels; the licence text is readable before the download and offline after it. | SHOULD | N-07, C-13 |
| R-19 | At most two LLM seats per game: with two chosen, the row for a third is greyed with a short text. | MUST | D-16 |

Non-functional requirements:

| ID | Requirement | Priority |
|---|---|---|
| N-01 | The main isolate never runs inference; a decision never delays a frame or a turn. | MUST |
| N-02 | Decision latency (prompt in, valid answer out) at most 45 s on a reference mid-range phone and 15 s on a PC server (proposal); a slower answer is dropped. | SHOULD |
| N-03 | The installers grow by at most 15 MB per CPU architecture for the runtime (proposal; to be measured in stage 4). | SHOULD |
| N-04 | The model's memory is released after an idle time (proposal 2 minutes, to be settled by the stage 4 measurements because a human turn can be longer), under memory pressure and when the game is left. A reload before a request is a step of its own with its own limit (proposal 60 s) and does not count against the decision timeout of N-02. | SHOULD |
| N-05 | A device with too little memory (proposal: below 4 GB) does not offer the on-device model. | SHOULD |
| N-06 | Saves, recordings, checksums, `determinism_check` and all existing tests are unchanged. | MUST |
| N-07 | Works with the app's languages for the "voice"; the dials and the schema are language-free. | SHOULD |

## 5. Glossary

| Term | Meaning in this concept |
|---|---|
| LLM | Large language model; here always a small one (about 0.5 to 2 billion parameters). |
| Mind | Working name of the LLM opponent (Q-01); "Strategist" is already the menu name of the adaptive doctrine. |
| Dials / knobs | The 14 numbers of `StrategyKnobs` (-1..+1) that bend the rule AI's decisions. |
| Doctrine / style | A named dial vector (balanced, rusher, turtle, boomer, skyAndSea, raider). |
| Seat | One computer player (`ai_player_N`). An LLM seat is a seat whose dials come from the model. |
| Plan / decision | The model's answer: style, tweaks, reason, optional line. |
| Tape | A file of recorded decisions (seat, round, dials) that a simulator replays instead of asking a model. |
| Runtime | The software that runs a model file (llama.cpp, WebLLM, an HTTP server, ...). |
| Model manager | The part of the app that downloads, verifies, stores and deletes the model file. |
| GGUF, Q4 | The common file format for local models, and a 4-bit quantisation of the weights (a quarter of the 16-bit size). |
| Prefill / decode | Reading the prompt, and producing the answer token by token. |
| Grammar / schema constraint | A decoding mode that allows only output matching a grammar or JSON schema. |
| Fallback ladder | The order of what plays a seat when the model has no answer (section 6.2). |

## 6. The concept

### 6.1 Overview

Three parts, all in the app, none in `game_core`:

1. **Model manager**: knows the models the app may use (a small manifest bundled in the app: name, size, address, SHA-256,
   licence), downloads, verifies, stores and deletes the file.
2. **Runtime**: one interface (`LlmRuntime`) with adapters: an OpenAI-compatible HTTP client (first, for development and
   a PC), llama.cpp through FFI (Android, iOS), WebLLM through JavaScript interop (web), and later possibly the
   system model of the phone.
3. **Strategist** (and later **Voice**): builds the prompt from the AI's known state, asks the runtime in the background,
   validates the answer, turns it into dials and writes them into `externalKnobs[seat]`; keeps a short decision log.

```mermaid
flowchart LR
    H[Human ends the turn] --> O[TurnOrchestrator runs AI seats]
    O --> N[NeuralAgent reads externalKnobs]
    N --> R[Rule AI plays the turn]
    S[Strategist in the app] -->|writes dials| K[(externalKnobs)]
    K --> N
    S -->|prompt| RT[LlmRuntime]
    RT -->|JSON plan| S
    M[Model manager] -->|model file| RT
```

The game loop is not changed. The strategist is a background helper that keeps one value up to date (the dials of a seat); the
agent already reads that value on every turn.

### 6.2 Rules

**Which seats.** Any computer rival can be an LLM seat (R-01), at most two per game (D-16, proposal), because every seat adds a
decision to ask. A seat is a normal Adaptive AI seat in the game (`aiLevels` says `hard`; its profile is `neural`), plus a marker
kept by the app (D-10). The engine therefore needs no new level and a save without the app's marker is still a valid game.
Precondition (C-12): the built-in network exists (`hardIsTrained`, true today). Without it `hard` is not available
(`AiDifficulty.available`), a loaded seat would silently get the game's default profile, and the option is hidden. The seat is
never a scripted scenario seat and never the human's autopilot side (`playSide`); with the autopilot in its quick "full" mode the
human ends turns so fast that answers rarely arrive, which is accepted.

**When it asks.** At the start of each round (when the human's turn begins), for every LLM seat that is due, the strategist asks
one decision, one seat at a time. A seat is **due when 3 or more rounds have passed since its last request was sent** (not since
its last applied answer), and the first request goes out in round 1; a failed request is therefore retried after 3 rounds like
any other, never every round. The human's own turn is the time the model has: the AI seats play only when the human ends the
turn. **One rule for late answers:** an answer is applied when it arrives if it was asked in the current game generation
(`gameGenerationProvider`, R-16) and its request is at most 3 rounds old; otherwise it is dropped. A request that is still
running when the seat is due again is cancelled, not stacked. The per-request timeout (N-02) is the hard cut.

**What is written, and when.** At the start of every round, and again whenever an answer is applied, the strategist writes the
offset of every LLM seat (next paragraph) into `externalKnobs`. A seat without a target yet (before the first answer) has no entry
and plays as the Adaptive AI until the first answer arrives.

**What it is asked.** A fixed system prompt (the role, the 14 dials in one line each, the six styles, the answer schema) and a
state summary of the AI's *known* game (section 21.A): round, own cities, army, resources, food balance, research, the phase the
rule AI is in, threat level, wars, pacts and alliances, and up to three rivals (nearest, weakest, strongest) with status, city
difference, strength ratio and distance. All numbers are rounded and worded ("about twice as strong"). Strength is a sum over the units
the AI has *seen*, so an unseen rival would look weakest: the prompt says "seen so far" and "unknown" instead of a number where it
does not know. Threat and phase live in the agent's memory, which is empty after a load: those lines are left out then. Player
and city names are cut to a safe character set and length (K-10). Size target: at most 900 tokens in, 160 out (proposal).

**What it answers.** JSON only (section 21.B):

```json
{"style": "turtle", "tweaks": {"pacts": 0.5, "siege": -0.5}, "why": "...", "say": "..."}
```

`style` is one of `balanced, rusher, turtle, boomer, skyAndSea, raider`; `tweaks` has at most four of the 14 dial names with
values of -0.5, 0 or 0.5 (proposal: small tweaks keep a target near the area the six named styles span; stage 1 measures a worst-case vector, 6.5); `why` is at most 140 characters; `say` (at most 120) is part of the schema only from the
voice stage (stage 6), to save tokens before.

**From answer to dials.** First the *target* (figure 12.10). The **commitment rule** comes first: with no current style (the first answer) the style is taken at once; a *different* style is taken
over only if the current one is at least 9 rounds old (the rule applies unchanged after rung 2) (the adaptive doctrine re-decides every 10 rounds; tweaks always apply);
the style then fixes the target: `target = clamp(doctrine(style).knobs + tweaks, -1, 1)`. A **change limit** follows: no dial
moves more than 0.6 from the target applied last (proposal, so a switch of style takes two or more decisions for most pairs of styles; raider to rusher differs by at most 0.6 and completes in one). The **first
answer of a game, the first after a load without saved seat state and the first after rung 2 have no last target and are not
limited.** The seat's state (style, the round the style began, the target, the round of the last request and of the last
applied answer) is saved with the seat marker (11.2), so a load continues where the game was.

Then what is written. The rule agent of a Hard seat does not play the dials it is handed: it adds them to the dials of *its own*
doctrine (`knobs = clamp(ownDoctrine.knobs + dialOffset)`, section 2.1). Writing the target as it is would count a doctrine
twice (a model "turtle" on an engine "turtle" gives doubled, clamped dials; on an engine "rusher" a mix). So the strategist
writes the **offset** `offset = target - ownDoctrine.knobs` into `externalKnobs[seat]` (D-18). The own doctrine is read from the
rule logic of the seat (`TurnOrchestrator.allRuleLogic[seat].memory.doctrine`, null while the agent has not played: then the
agent re-picks in its first turn, see below); the offset is built with the plain constructor of `StrategyKnobs` (the list
factory would clamp the difference) and is recomputed at the start of every round.

**The re-pick turn, stated plainly.** The agent re-picks its doctrine *inside* its turn, after `NeuralAgent` has read the offset.
An offset computed against the old doctrine would therefore be added to the new one and give an arbitrary mix. The strategist
knows when this happens (`state.turn - memory.doctrineTurn >= DoctrineChooser.every`, with `doctrineTurn` from the same memory;
this is also true in the first turn of a game and the first turn after a load; while `allRuleLogic` has no entry for the seat, because the orchestrator creates the agent in the seat's first turn or a profile change discarded it (`setPlayerProfile`), the turn counts as a re-pick turn too) and then writes a **zero offset**
(`StrategyKnobs.neutral`): in a re-pick turn the seat plays its newly picked own doctrine unchanged. So the effective dials equal
the target on every turn except that one turn in ten (the first turn of a game, the first after a load, then every 10 rounds);
the model's influence is missing in that turn. A test checks both (the effective dials `inner.knobs` after the seat's turn,
with a small tolerance for floating-point rounding, and a canary that fails if the agent's re-pick rule changes). Predicting the
doctrine the agent will pick (calling the chooser in advance) would close the gap but needs a second implementation import
and duplicates engine logic: Q-17.

**Limit, stated plainly:** modules the agent gates by its own doctrine (the wall rings of `FortifyModule` only for an own
"turtle", `rule_based_agent.dart`) follow the agent, not the model: the model's style moves dials, it does not switch such
modules on. A seam to set the seat's doctrine would need changes in `agents/` (a fixed doctrine through the profile is not
possible for a seat that plays by the network: `AiSeat.resolve` applies a style only to levels that allow one, and changing a
profile discards the agent and its memory, `setPlayerProfile`); it is a question to the owner (Q-14), not part of this work.

**Fallback ladder** (the next rung is used the moment the one above fails; the seat never idles):

1. the model's last valid answer, kept for two intervals after it was applied (6 rounds at the normal pace; the thermal guard of
   11.4 doubles the interval and the expiry with it), written as a fresh offset every round;
2. the external dials are removed: `NeuralAgent` asks its own network, i.e. the seat plays the Adaptive AI. The external path
   never updates the network's decision round, so the network decides at once when external dials stop (after 3 or more rounds of
   them); if it decided within the last 3 rounds, the last dials stay until its interval is over (`neural_agent.dart`, `playTurn`);
3. no network (**defensive only**: in the app this rung cannot occur, because the option needs the built-in network, C-12, and
   without it the seat would be a plain `RuleBasedAgent` that never reads `externalKnobs`; the rung is reachable in tools and
   tests that build a `NeuralAgent` without a network): `NeuralAgent` keeps `lastKnobs` when it has neither external dials nor
   a network, so removing the entry would leave the last model dials in place for ever. The strategist writes
   `StrategyKnobs.neutral` explicitly (the Hard logic as it is).

A failed request (no answer in time, unparsable, schema broken) is counted in the decision log and changes nothing else. When
rung 1 expires, i.e. the seat moves to rung 2, it shows one notice, "Mind is not answering: playing as Adaptive AI"; the seat
keeps asking every 3 rounds, and the first valid answer returns it to rung 1 (without a change limit). Before the very first
answer the seat plays as the Adaptive AI without a notice, and the notice appears if no valid answer has come after two intervals.

**Fog of war.** The prompt is built from the AI's known state (C-04; `Perception.of` is public). The *reason* the model gives ("I
attack you because you are weakest and I know where your cities are") and the *current style* can reveal what the AI knows and
plans, so both are shown to the human live only without fog of war, and otherwise only after the game ends (D-14). The optional diplomacy *line* is limited to the five occasions the player
already sees today and must not contain numbers or names of places.

**Voice (stage 6, optional).** Today the app takes the doctrine for the canned lines from `ruleAgents[ai]`, which has no network
seat, so an LLM seat would always speak as "Strategist": the voice takes the persona from the strategist (the style it last chose)
instead, a small change in `diplomacy_forecast.dart`. For the five occasions of `DiplomacyTexts` the app may ask the model for one sentence in the
persona of the seat's current style (Warlord, Bastion, Pioneer, Admiral, Raider, Strategist), in the app's language, cached per
seat, occasion and 10-round block. The text is display only, exactly as the canned lines are, and it is filtered (length,
characters, a small deny list); a failed or filtered line falls back to the canned sentence. Decisions stay with `DealPolicy`.

**Measuring.** A Dart tool in `flutter_app/tool/` (next to `model_report.dart`; `flutter_app` depends on `game_core`, so the tool
can import both `game_core` and the pure parts of `lib/services/llm/`, which have no Flutter imports; to be verified with `dart run`
in that package) plays AI-only games and asks a real model **live** through the HTTP adapter, with the same strategist, mapper and
offset code as the app. It may block on the model between rounds, so it has no real-time limit. It writes a **tape** per seed and
seat: one line per decision with seat, round, style, tweaks and the *target* dials (never the offset: the offset depends on the
agent's own doctrine sequence and is computed again every round by the same mapper). A tape is **open loop**: replayed, it repeats
that same game without a model (same seed, same seat positions), but it does not react to a different position, so it is not
used to compare the model with other opponents in other positions; those comparisons play the live model, game by game (section
17). Without a model, a **scripted runtime** (a runtime that answers with the JSON a few simple rules would give) stands in for it
in tests and in CI.

### 6.3 Numbers and tuning values

All numbers are proposals until measured (stage 1 and stage 4).

| Value | Proposal | Why |
|---|---|---|
| Decision interval | 3 rounds, counted from the last request | Same as `NeuralAgent.interval`; hides latency. |
| Prompt budget | 900 tokens in (system about 450, cached; state about 400), 160 out | Keeps prefill short on phones. |
| Sampling | temperature 0.3, top-p 0.9, fixed seed from (game seed, seat, round) where the runtime supports it | Few surprises, repeatable where possible. |
| Timeout | 45 s on a phone, 15 s on a PC server | N-02. |
| Change limit per dial | 0.6 per decision | Bounds the damage of a bad answer. |
| Style commitment | 9 rounds | `DoctrineChooser.every = 10`. |
| Answer kept without a fresh one | 2 intervals (6 rounds) | Two missed intervals; doubles with the interval. |
| LLM seats per game | 2 | Cost and heat. |
| Idle unload | 2 minutes (to be settled by measurement) | N-04: a human turn can be longer, so the model may reload often. |
| Minimum memory | 4 GB | N-05. |

**Model candidates** (all from memory, not verified: check size, licence, whether the file is freely downloadable, and the exact
file in stage 1). Sizes are for a 4-bit GGUF file.

| Model | Parameters | File (approx.) | Licence | Notes |
|---|---|---|---|---|
| Qwen2.5-0.5B-Instruct | 0.5 B | 0.4 GB | Apache-2.0 | Fastest, weakest; multilingual. A "fast" setting. |
| Qwen2.5-1.5B-Instruct | 1.5 B | 1.0 to 1.1 GB | Apache-2.0 | First candidate for "normal". |
| SmolLM2-1.7B-Instruct | 1.7 B | 1.0 to 1.1 GB | Apache-2.0 | Mostly English. |
| Llama-3.2-1B-Instruct | 1.2 B | 0.8 GB | Llama 3.2 Community Licence | Attribution and use policy; the usual download needs a licence acceptance (gated). |
| Gemma-3-1B-it | 1 B | 0.6 to 0.8 GB | Gemma Terms of Use | Gated download; use terms. |
| Qwen2.5-3B-Instruct | 3 B | about 2 GB | not Apache (research licence) | Excluded: too big and a different licence. |

Preference (D-12): an **ungated model with a permissive licence** (the Apache-2.0 ones), because a download that needs a login
or a licence click-through cannot be a one-tap download, and because we may then host a copy ourselves. Expected decode speed on
a recent phone CPU for a 1 B model at 4 bits is "some tens of tokens per second" and the prefill of a few hundred tokens takes
seconds (a mid-range CPU may be well below the fast figures), so one decision takes roughly 10 to 30 seconds or more (proposal,
to be measured in stage 4); memory is roughly 1.3 to 2 times the file size. The list may be out of date for the time of the
build: check newer small models (for example the Qwen3 0.6 B and 1.7 B sizes) and the current Gemma terms in stage 1. A different
runtime may need a different file format (WebLLM uses its own compiled artefacts, not GGUF): the manifest therefore lists
artefacts per runtime, each with its own hash (ADR-003).

### 6.4 User interface and interaction

Text wireframes are in the appendix (21.E); they are mockups, not screenshots.

**Model page** (More menu > "AI models"). One card per offered model (Q-02: "Normal" and, if both are offered, "Fast"; the card says which is chosen for
games): state (not installed / downloading 42 % / installed, size on disk), the buttons Download, Pause, Resume, Delete, "Test
run", the licence line, a note "Runs on this device. Nothing is sent anywhere." and two switches: "Download on Wi-Fi only" (on by
default) and "Think only while it is my turn" (off). On mobile data with Wi-Fi only switched off it asks once before it starts.
Before the first download it shows the size, the free space and says that the app itself does not grow.

**Setup.** In the rival sheet's level list a new row "Mind (LLM, experimental)" with the line "A small language model picks the
style; plays differently from the Adaptive AI". Not installed: the row is greyed and offers "Get the model (about 1 GB)". The
style picker is hidden for such a seat (the model chooses), as for the Adaptive AI. With two Mind seats chosen the row is greyed
for a third (R-19).

**In the game.** Everything that shows an AI level reads the marker: the foreign card chip, the country card and the statistics
(`AiLevelLabel`, `foreign_card_3d.dart`, `diplomacy_country_card.dart`, `stats_3d.dart`), the in-game difficulty page (`more_pages.dart`, where a seat with the marker shows "Mind (LLM)"; Mind cannot be picked there, so any pick on that page ends the seat's Mind role and removes the marker, R-16), the rival rows of the setup screen and the save summary on the load screen say "Mind (LLM)". While a decision is
being worked out, a small "thinking" mark may show on the AI strip; it never blocks. A "Mind's plan" detail shows the current
style and the reason where allowed (D-14: without fog). When the model is not answering, one notice says so.

**On the web.** The page first checks for WebGPU; without it the row says "needs a browser with WebGPU".

**Download details.** Resumable (HTTP Range with `If-Range`/ETag: an answer `200` to a Range request means "start again", not
"append"), written to a `.part` file in the app support folder; the original address is asked again on a resume (redirects
expire); the hash is computed over the whole file after the last byte (the hash library cannot save its state, so a resume after
an app restart rehashes the `.part` file or simply the finished file); moved into place only when the hash matches; on mismatch
the file is deleted and the error is told. The size is checked again whenever the model is loaded. The file is excluded from
iCloud and Android auto-backup (a 1 GB file could use up the backup quota and stop the *saves* from being backed up). On iOS a
download in the background needs a background URL session; without it the download pauses when the app is left. A cancelled or
failed download can be resumed later. The model is never deleted by an app update.

### 6.5 Computer players and AI behaviour

An LLM seat is the Hard logic with changing dials, so every decision the rules make (build, research, move, fight, diplomacy
answers by `DealPolicy`) is unchanged; only the dials move every few rounds. Consequences:

- **Expected, not measured:** a strength in a band set by the existing levels: with sensible dials about as strong as the
  Adaptive AI or Hard (the measured effect of the dials of the network is small, 51.2 % +/- 7.9), with unlucky dials as weak as
  the weakest style. The reasons to expect this are that the rule logic is the same, that the tweaks are small (at most 0.5), and
  that the commitment and change limits slow a bad answer down. It is not proved: a target can leave the area the named styles
  span (for example four tweaks that all point away from expansion and army size), and the measured styles say nothing about such
  vectors. Stage 1 therefore measures a fixed worst-case vector against Medium and Hard.
- It plays *differently*: style shifts over the game, in a way that depends on the model, the persona and the situation.
- It is not reproducible from the seed alone, which is fine for single-player (recordings hold the commands, see 6.6).

### 6.6 Special cases and edge cases

| Case | Behaviour |
|---|---|
| Model not installed when a save with an LLM seat is loaded | The seat plays as the Adaptive AI; one notice. The marker stays, so installing the model later brings the seat back. |
| Download interrupted, no space, hash mismatch | Resume later / error with the needed space / file deleted and error; the game is not affected. |
| Two LLM seats | One request at a time, in seat order; each seat has its own state; the runtime is shared. |
| The human ends the turn at once | The AI plays with the dials it has; the answer lands for the next round. |
| Autoplay at high speed (AI-only game) | The seat mostly plays on old dials; accepted and documented. |
| App in the background, phone call, battery saver | The seat is paused inside its attached state: the in-flight request is cancelled, no new request goes out, the round-start offset write and the expiry go on, so the seat plays on its last target until it expires. |
| The model is deleted during a game | The strategist removes the seat's entry at once; the seat plays as the Adaptive AI (rung 2) and is detached. |
| Replays and recordings | A recording holds the commands of the LLM seat like any other (`game_recorder.dart`), so a replay does not need the model. The decision log is for people, not for replays. |
| Game over screen | The decision log of each LLM seat (round, style, reason) can be shown (D-14). |
| Language change during a game | Dials and schema are language-free; only the optional line follows the new language. |
| Player or city names with odd text | Sanitised before the prompt (K-10); the answer is clamped anyway. |
| Memory pressure | The runtime unloads; the next decision reloads (slower); on repeated failure the seat falls back. |
| Model file replaced by a newer one | The manifest pins the hash per model id; a new file is a new id (K-13). |
| Scenario games with scripted seats | Scripted seats bypass the agent (`scriptedAgentFor`): the option is not offered for them (R-17). |
| The human's autopilot (`playSide`) | Never an LLM seat (R-17). |
| The player changes the level of the seat on the difficulty page, or of all rivals | The marker of the affected seats is removed, their entries cleared, a running request dropped; the seat plays the level that was picked (R-16). Mind cannot be picked mid-game. |
| A third LLM seat | Not offered (R-19). |
| A seat is eliminated, the game restarts, a replay starts | The seat's `externalKnobs` entry is cleared (R-16). |
| Load of an old save made without the app's extension | The seat plays as the Adaptive AI; nothing else changes. |

### 6.7 Comparison matrix

| | Adaptive AI (trained network) | Mind (language model) |
|---|---|---|
| Decides | the same 14 dials | the same 14 dials, via a style plus tweaks |
| Size | about 23 KB, built in | 0.4 to 1.1 GB, separate download |
| Latency | microseconds, in the turn | seconds to tens of seconds, beside the turn |
| Reproducible | yes (from the seed) | no; a tape makes a run repeatable |
| Trained against the game | yes, by evolution strategies | no (an existing general model) |
| Explains itself | no | yes (short reason, persona) |
| Strength | measured, 51.2 % against Hard | not a goal; bounded by the rule AI |
| Platforms | all | after the runtime work: Android first, then others |
| Failure mode | none known | no answer, bad JSON, slow: falls back to the left column |

### 6.8 Future scope (named, not forgotten)

- Free-text conversation with the AI rulers; "ask the advisor" for the human using the same runtime.
- The model naming a war target or setting the seat's doctrine (needs a seam in `agents/`: today there is only `targetWeak`, and a style cannot be fixed for a network seat; Q-08, Q-14).
- A system model without our own download (Android AICore / Gemini Nano, Apple Foundation Models) as another runtime adapter.
- A small model fine-tuned on tournament logs, or distilled from the trained network.
- Persona packs and an "explain this rival" screen after the game.

### 6.9 How to extend it later

- **A new runtime:** implement `LlmRuntime` (load, generate, unload, capabilities) and register it for a platform; the strategist
  and the model manager do not change.
- **A new model:** add an entry to the bundled manifest (id, name, size, address, SHA-256, licence, prompt format); the model
  page lists it.
- **A new persona or occasion:** add a persona text and, for the voice, an occasion with its canned fallback.

## 7. Visuals: mockups and screenshots

No images yet. Text wireframes of the model page, the rival sheet row and the in-game chip are in the appendix (21.E); real
screenshots and mockup images follow with stage 3.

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
| D-01 | 2026-12-22 | The language model runs locally on the player's device. | Owner, 2026-12-22 ("n lokales"). No accounts, keys or data leaving the device. | Decided |
| D-02 | 2026-12-25 | The LLM opponent is "another opponent", not necessarily a better one; no strength goal. | Owner, 2026-12-25. Lets us keep the rule AI in charge of execution. | Decided |
| D-03 | 2026-12-25 | The model is a separate download after installation, offered to the player; the app does not get 1.5 GB bigger. | Owner, 2026-12-25. | Decided |
| D-04 | 2026-12-25 | Hybrid: the model sets a style and a few dial tweaks every 3 rounds; the Hard rule logic plays. | Small models cannot play moves; the seam exists; bounded effect. | Proposed |
| D-05 | 2026-12-25 | No cloud API in the normal path. | D-01; privacy, offline, cost. | Proposed |
| D-06 | 2026-12-25 | All new code lives in `flutter_app` (pure services without Flutter imports in `lib/services/llm/`, screens, and tools in `flutter_app/tool/`); none in `game_core` or `agents/**`. | C-01, C-02; `flutter_app` depends on `game_core`, so a tool in `game_core` could not reach the app's code. | Proposed |
| D-07 | 2026-12-25 | One `LlmRuntime` interface; the OpenAI-compatible HTTP adapter comes first, then llama.cpp (FFI), then WebLLM. | Judge the idea against a model server on a PC before any native work. | Proposed |
| D-08 | 2026-12-25 | Never wait: asynchronous decisions and a fallback ladder (last answer, Adaptive AI, neutral dials). | C-03, G-04. | Proposed |
| D-09 | 2026-12-25 | Output is a style (6 doctrines) plus at most four tweaks of -0.5, 0 or 0.5, a reason (the optional line only from stage 6), not 14 free numbers. | Small models are unreliable with many floats; the doctrines are ready-made vectors; small tweaks keep the target near the named styles. | Proposed |
| D-10 | 2026-12-25 | An LLM seat is an Adaptive AI seat (`hard`) in the game plus an app-side marker saved next to the save. | No new `AiDifficulty` value in `agents/`; a save stays valid without the app marker. | Proposed |
| D-11 | 2026-12-25 | Working name "Mind (LLM, experimental)". | "Strategist" is taken by the adaptive doctrine. | Proposed |
| D-12 | 2026-12-25 | First model: an ungated model with a permissive licence (Qwen2.5 1.5B, 0.5B as "fast"), checked in stage 1. | A one-tap download needs no login or click-through; we may host a copy. | Proposed |
| D-13 | 2026-12-25 | Downloads start only on an explicit tap, Wi-Fi only by default, size and space shown first. | C-05. | Proposed |
| D-14 | 2026-12-25 | The model's reason and its current style are shown live only without fog of war, otherwise after the game. | They can reveal what the AI knows and plans (C-04). | Proposed |
| D-15 | 2026-12-25 | Measure with tapes and a scripted runtime; the protocol of `docs/ai/measuring.md`. | Repeatable and cheap runs. | Proposed |
| D-16 | 2026-12-25 | At most two LLM seats per game. | Cost and heat. | Proposed |
| D-17 | 2026-12-25 | The app reaches `externalKnobs`, `StrategyKnobs` and `DoctrineChooser.every` (the predicate of D-18) by an implementation import with `// ignore: implementation_imports`, as four services already do; alternatively it keeps its own constant 10, guarded by the canary test of 6.2. A tidy public export is a request to the owner, not part of this work. | C-01. | Proposed |
| D-18 | 2026-12-25 | The strategist writes the **offset** `target - ownDoctrine.knobs` (recomputed every round), not the target, because the Hard rule agent adds the offset to its own doctrine's dials; in a turn in which the agent re-picks its doctrine (one in ten, and the first after a start or load) it writes a zero offset. | Without it a doctrine is counted twice; the agent re-picks after it has read the offset (`rule_based_agent.dart`, `neural_agent.dart`). | Proposed |
| D-19 | 2026-12-25 | The download needs the `INTERNET` permission on Android, which the release build does not have today. The manifest change, the privacy text (`privacy:` section of `translations.json`, shown by `about_window.dart`, and `web/privacy.html`) and the store data-safety answers land in the one pull request that lifts the build flag, not before; debug and profile builds have the permission already, so stages 1 to 3 need none. | The planned store answers rest on "no internet permission" (C-11); a Dart compile-time flag cannot gate a manifest. | Proposed |
| D-20 | 2026-12-25 | In stage 1 the model is asked from a Dart tool (no platform rules apply). Using the HTTP adapter from the app (developer switch, stage 3) is to be verified: Android release builds block cleartext HTTP by default, iOS needs ATS and local-network entries, and an HTTPS page (GitHub Pages) cannot call an `http://` address on the LAN (localhost is the usual exception); none of these settings exists in the manifests today. There is no desktop app target. | `flutter_app` has only android, ios and web; the platform rules are from general knowledge, not looked up. | Proposed |

## 10. Alternatives considered

| ID | Alternative | Why it was considered | Why it was not chosen |
|---|---|---|---|
| A-01 | A cloud model through an API | Much stronger language models, no download. | Accounts, keys, costs, privacy, no offline play; the owner asked for a local one (D-01). |
| A-02 | The model plays the turn itself (agentic: it issues commands) | The "real" LLM opponent. | Far too slow and error-prone for hundreds of commands per round; the rule AI already plays well. |
| A-03 | Bundle the model in the app | Simplest for the player. | 0.4 to 1.1 GB more in every installer; rejected by the owner (D-03). |
| A-04 | Download the runtime library as well | Smaller installers. | Downloading executable code is not allowed on iOS and is a security risk; the runtime is small (target 15 MB) and stays in the app. |
| A-05 | The model sets all 14 dials as free numbers | More freedom. | Small models are poor at many floats; doctrine plus tweaks is reliable (D-09). |
| A-06 | A new `AiDifficulty.llm` level in `agents/` | A clean entry in the ladder. | It touches the owner's area (C-01) and makes saves depend on it; the app-side marker does not (D-10). |
| A-07 | LLM code in `game_core` | One place for the AI. | Breaks determinism, web arithmetic and the pure-Dart rule (C-02). |
| A-08 | Run the model on a server (`backend_service`) | One strong model for everybody. | Hosting cost, latency, privacy, no offline; could be a later adapter. |
| A-09 | A bigger model (3 to 8 B) | Better answers. | Size 2 to 5 GB, memory and heat on phones; licences differ; no strength goal anyway. |
| A-10 | Only improve the canned diplomacy lines | Cheap variety. | Possible and independent; it does not give a different *kind* of opponent. Keep it in mind as the fallback of the voice. |
| A-11 | Host the weights on GitHub releases, on Hugging Face or on a CDN | Where the file lives. | Not decided: Hugging Face is the usual source but several models there are gated; releases allow single files up to 2 GB and fit the existing release flow; a CDN costs money. See Q-03. |
| A-12 | The system model of the phone (AICore, Foundation Models) | No download at all. | Only on some devices, different APIs, not verified here; kept as a future adapter (6.8). |
| A-13 | A mobile runtime of the platform vendors (MediaPipe LLM Inference / LiteRT-LM) instead of llama.cpp | Maintained by Google, no own native build. | Not decided: model formats differ from GGUF, support and licences are to be checked; kept as an adapter candidate for the Android spike (stage 4). |

## 11. Software architecture

### 11.1 Components and responsibilities

New code under `flutter_app/lib/services/llm/` (names are proposals):

| Component | Responsibility |
|---|---|
| `LlmModelSpec`, `models.json` (asset) | The models the app may use: id, display name, file size, address(es), SHA-256, licence name and text link, context length, prompt format. A few KB; the weights are not an asset. |
| `ModelStore` (platform split) | Folder in the app support directory (`path_provider`, with a test hook like `supportFolder`), `.part` files, free-space check, verified move, delete, "which model is installed". On the web it delegates to the runtime's own cache. |
| `ModelDownloader` | HTTP download with Range and `If-Range` resume, progress stream, pause, Wi-Fi policy, SHA-256 after the last byte, backup exclusion, a background session on iOS. New direct dependencies: `crypto` (already transitive) and, for the metered-connection check, a connectivity package (Q-10). |
| `LlmRuntime` + adapters | `load`, `generate(request)`, `unload`, `capabilities`. `OpenAiCompatibleRuntime` (HTTP), `LlamaCppRuntime` (FFI, own isolate), `WebLlmRuntime` (JS interop), later `SystemModelRuntime`. |
| `StrategistPrompt` | Builds system prompt and state summary from the AI's known state (`Perception`), using public `GameState` queries only; sanitises text. |
| `PlanParser` | Lenient extraction of the first JSON object, strict schema check, clamping. |
| `DialMapper` | Commitment rule, style plus tweaks to the target, change limit, the offset against the agent's own doctrine (zero in a re-pick turn). |
| `LlmStrategist` (a plain Dart class without Flutter imports, so that the measuring tool can run it; `flutter_app` depends on `flutter_riverpod`, which imports Flutter, so a tool started with `dart run` could not load a notifier; the app wraps it in a thin Riverpod notifier that passes in the round, the generation, the known game and the agent logic and listens to `gameStateProvider` and `gameGenerationProvider`) | One state machine per seat (attached or detached; idle, asked, not answering; section 12.9) with its `SeatState`, cadence, one request at a time, fallback ladder; the only owner of `externalKnobs` (writes the offset, removes entries and clears the map when `gameGenerationProvider` changes); keeps the decision log and the statistics. |
| `LlmSeats` + save extension | Which seats are LLM seats, saved next to the game save in the way the auto-harvest orders are (`auto_harvest_save.dart`). |
| `LlmVoice` (stage 6) | Lines for the five occasions: cache, filter, fallback. |
| Screens | `AiModelsPage`, the row in `rival_sheet.dart`, the chip in `foreign_card_3d.dart`, the plan detail. |
| Tools (`flutter_app/tool`) | A measuring tool that plays AI-only games against a live model through the HTTP adapter and writes and replays tapes (the existing tools in `packages/game_core/tool` are not edited). |

### 11.2 Data model and persistence

- **Not in `GameState` and not in the game save.** The game keeps saying `hard` for the seat (`aiLevels`).
- **App side:** the LLM seats (saved with the save, same pattern as the auto-harvest orders; per seat: id, style, the round the
  style began, the target dials, the rounds of the last request and of the last applied answer); the model registry (per installed
  model: id, file name, size, hash, install date) as a small JSON in the support folder; settings in `shared_preferences` (Wi-Fi
  only, think only on my turn, which model is chosen for games).
- **Decision log:** last 50 decisions per seat (round, style, tweaks, reason, latency, source: model / fallback), kept in memory
  and in the app save so the game-over screen can show them. Prompts and raw answers are not stored (privacy, space), except in a
  debug build that writes tapes.
- **Migration:** none. Old saves have no marker; saves with a marker opened by an older app version simply play the seat as the
  Adaptive AI.

### 11.3 Interfaces and commands

- **No new game command, no change to `executeCommand`, `GameState` or the checksum.**
- **Seam:** `externalKnobs[seat]` is set or removed (D-17). `NeuralAgent` reads it on every turn of that seat.
- **Profile:** the seat's profile stays the Adaptive AI's (`neural: true`); set through the existing
  `GameStateNotifier.setAiPlayerProfile` where needed.
- **Entry points that change:** the rival sheet and the setup choice (a marker per rival), the start path (apply markers after
  the game exists), the save and load path of the app (marker), the game screen (lifecycle of the strategist), the in-game
  difficulty page (`more_pages.dart`: tells the strategist about a level change, R-16), the More menu (model page), the foreign
  card (chip), the setup screen rows and the save summary (level labels), the game-over screen (log), and `diplomacy_forecast.dart`
  (voice, stage 6).
- **Android manifest:** `android.permission.INTERNET` in the release manifest (C-11), in the pull request that lifts the build flag (D-19), with the privacy text and the data-safety form of `docs/store/play-store.md` updated in the same change.
- **Voice:** `OfferForecast.voice` in `diplomacy_forecast.dart` takes the persona from the strategist for LLM seats.
- **Tools:** a tape format (JSON lines: `{"seat":"ai_player_2","round":7,"style":"turtle","tweaks":{...},"target":[...14 numbers...]}`;
  the target, never the offset) and a tool that plays with a live model or replays a tape through the same mapper, which computes
  the offset every round.

### 11.4 Determinism, performance and platform constraints

- **Determinism.** The game is untouched. Recordings hold commands, not decisions (`game_recorder.dart`), so replays work
  without the model. `determinism_check` and the tournaments run without any model; tapes make LLM seats repeatable in them.
- **Threads.** Inference never runs on the main isolate: the HTTP adapter is I/O, the FFI adapter runs in its own isolate, the
  web adapter uses the browser's worker. A request is cancellable.
- **Memory and heat.** The model stays loaded only while a game with an LLM seat is open and for the idle time after the last
  request; the strategist asks nothing while the app is in the background; a measured latency of more than twice the median
  doubles the interval and the expiry of an answer (thermal throttling guard, proposal).
- **Web.** The model is cached by the browser through the runtime (quota may evict it, K-14); WebGPU is required; the
  `dart:io` parts are behind conditional imports (C-08). WebLLM runs its own compiled model artefacts, not GGUF files, and keeps
  its own cache, so the hash check of C-10 is done by our code over the downloaded shards only if we download them ourselves;
  otherwise the web build trusts the runtime's cache and says so (Q-16). Release assets of GitHub reportedly carry no CORS headers,
  so a browser may not be able to fetch them: the web needs a host that sends them (Q-03).
- **Installer size and native build.** Only the runtime library (target at most 15 MB per CPU architecture, N-03) is added to the
  Android and iOS builds, through the native-assets hook mechanism the app already uses or a plugin; measured in stage 4. This
  goes against the project's wish to avoid native build steps (the `pubspec.yaml` comment on `path_provider`), and the same holds
  for a connectivity plugin: both are decisions, not details (K-01, Q-10). To verify: the iOS minimum of current llama.cpp builds
  (the app targets 13.0) and the 16 KB memory page support that Google Play asks of native libraries.
- **`externalKnobs` lifecycle.** The map is global and keyed by seat ids such as `ai_player_1`, so it survives a new game: it is
  cleared on every start, restart, load, replay, level change and elimination (R-16): the strategist listens to
  `gameGenerationProvider` (raised by `adoptGame`, the one entry for start, load and replay), clears the map and attaches the
  seats of the new game; a level change does not raise the generation, so the difficulty page calls the strategist directly;
  elimination is checked at every round start; every answer carries the generation it was asked in. Attaching a seat counts as a
  round start: the strategist writes its offset at once (a seat with no agent yet is in a re-pick turn, so the offset is zero),
  otherwise the network's dials would be added to a new doctrine in the first turn.
- **Tests.** All of it runs against a fake runtime that returns scripted JSON, in `flutter test`, as in the other app tests.

### 11.5 Architecture decision records (ADR)

#### ADR-001: Hybrid through the existing dial seam

- **Status:** Proposed
- **Date:** 2026-12-25
- **Context:** `NeuralAgent` already decides 14 dials every 3 rounds and takes dials from outside (`externalKnobs`); the rule AI
  executes. A language model cannot play moves reliably or quickly.
- **Decision:** The strategist writes dials into `externalKnobs[seat]`; the seat is an Adaptive AI seat with an app-side marker.
- **Consequences:** No change in `agents/**` or `game_core`; the fallback (no external dials) is the Adaptive AI once its interval
  has run; strength is expected to be bounded (6.5; to be measured in stage 1); the strategist writes an offset against the agent's own doctrine (D-18) and the model's style does
  not switch doctrine-gated modules on; `externalKnobs` is a global map (one game at a time, as the training environment
  assumes) and is reached by an implementation import (D-17).
- **Alternatives:** A-02, A-06, A-07.

#### ADR-002: One runtime interface, the HTTP adapter first

- **Status:** Proposed
- **Date:** 2026-12-25
- **Context:** Three app targets (Android, iOS, web) with four ways to run a model, and an unproven idea.
- **Decision:** `LlmRuntime` with adapters; stage 1 uses an OpenAI-compatible HTTP server (Ollama, LM Studio, llama.cpp server)
  on a PC (reached from a Dart tool, from the web build with CORS enabled, or from a phone over the LAN), with schema-constrained output where the server supports it.
- **Consequences:** The prompt, parser, mapper, strategist, tapes and measurement can be built and judged before any native
  work; the HTTP adapter stays as a developer feature (Q-05). Native adapters follow with the same tests.
- **Alternatives:** native first (costly before the idea is shown to work), WebLLM first (WebGPU only).

#### ADR-003: Model delivery: manifest in the app, weights downloaded, hash pinned

- **Status:** Proposed
- **Date:** 2026-12-25
- **Context:** The app must not grow by the model (D-03); a wrong or swapped file would be loaded by native code.
- **Decision:** The app bundles a small manifest (model id, and per runtime an artefact with size, addresses, SHA-256, licence);
  the downloader verifies the hash before the file is used; the file lives in the app support folder; deleting it frees the space.
- **Consequences:** A new model or a new file needs an app release to be pinned; hosting is a separate decision (Q-03); the
  downloader is real code with its own tests (resume, mismatch, disk full).
- **Alternatives:** A-03, A-04, A-11.

#### ADR-004: Seats are saved by the app, not by the game

- **Status:** Proposed
- **Date:** 2026-12-25
- **Context:** `aiLevels` stores a level *name* that the engine must know; the engine is the owner's area.
- **Decision:** Keep `hard` in the game and a marker in the app's own save extension.
- **Consequences:** Old and new apps open each other's saves; an app without the extension plays the seat as the Adaptive AI.
- **Alternatives:** A-06.

#### ADR-005: Asynchronous cadence with a fallback ladder

- **Status:** Proposed
- **Date:** 2026-12-25
- **Context:** Inference takes seconds to tens of seconds; the AI turn is synchronous.
- **Decision:** Ask at the start of the human's turn, apply on arrival, never wait; ladder: last answer, Adaptive AI, neutral.
- **Consequences:** Decisions lag one round at times; very fast autoplay mostly runs on old dials; a turn is never delayed.
- **Alternatives:** blocking the AI turn until the answer is there (a stalled game on a slow phone).

## 12. UML and other diagrams

All diagrams are Mermaid code (rendered by GitHub) and were parsed with the Mermaid parser and rendered in headless Chromium while
this concept was written (no errors; the layout of the larger ones was looked at, not all of them). They show the design of sections 6 and 11; where a diagram and the text differ, the text and the
decisions (section 9) rule and the diagram is a bug. Names are those of section 11.1.

| # | Kind | Shows |
|---|---|---|
| 12.1 | Block diagram | The system: what is new, what is unchanged, what is downloaded |
| 12.2 | Class diagram | The classes of the new service layer and the existing types it touches |
| 12.3 | Sequence diagram | One round: the offset, one decision, the AI turn |
| 12.4 | State diagram | The model file |
| 12.5 | Flowchart | Who plays the seat this turn (fallback ladder) |
| 12.6 | Entity diagram | The data the app keeps |
| 12.7 | Sequence diagram | Download and install of the model |
| 12.8 | Sequence diagram | Setup, start, save and load of an LLM seat |
| 12.9 | State diagram | One LLM seat |
| 12.10 | Flowchart | From the model's answer to the dials the agent plays |
| 12.11 | Block diagram | Deployment: where each part runs on each platform |
| 12.12 | Flowchart | Stages, gates and dependencies |
| 12.13 | Sequence diagram | A voice line (stage 6) |

### 12.1 Overview (block diagram)

The new code is in the app. The game, the agents and the saves are not touched. The model file and its host are the only things that
are not part of the installer.

```mermaid
flowchart TB
    P(["Player"])
    subgraph DEV["The player's device"]
        subgraph APP["flutter_app: new code in services/llm and screens"]
            UI["Screens: model page, rival sheet row, chip, plan detail"]
            ST["LlmStrategist: prompt, parse, map, fallback ladder"]
            MM["Model manager: manifest, downloader, store"]
            RT["LlmRuntime adapters"]
            SV["Seat marker and seat state: save extension"]
        end
        subgraph CORE["packages/game_core: unchanged"]
            PE["Perception: the AI's known game"]
            TO["TurnOrchestrator"]
            NA["NeuralAgent"]
            EK[("externalKnobs")]
            RA["Rule AI: Hard logic, own doctrine"]
        end
        MF[("Model file: separate download")]
    end
    HOST[["Model host: release asset, CDN or Hugging Face"]]
    P --> UI
    UI --> MM
    UI --> SV
    SV -->|"which seats, last state"| ST
    MM -->|"download, only after a tap"| HOST
    MM -->|"writes and verifies"| MF
    RT -->|"reads"| MF
    ST -->|"asks"| RT
    ST -->|"reads known game, phase and threat"| PE
    ST -->|"reads own doctrine and its re-pick round"| RA
    ST -->|"writes offset"| EK
    TO --> NA
    EK -->|"read every AI turn"| NA
    NA --> RA
```

### 12.2 Structure (class diagram)

New classes are those of `flutter_app/lib/services/llm/` (section 11.1). `NeuralAgent`, `RuleBasedAgent`, `AiMemory`, `Doctrine`,
`StrategyKnobs`, `Perception` and `externalKnobs` exist today and are not changed. The `ScriptedRuntime` answers with the JSON a few
simple rules would give; the `FakeRuntime` answers what a test tells it to.

```mermaid
classDiagram
    class LlmModelSpec {
        <<data>>
        +String id
        +String name
        +String licence
        +int contextTokens
        +String promptFormat
        +List~ModelArtefact~ artefacts
    }
    class ModelArtefact {
        <<data>>
        +String runtime
        +int bytes
        +List~String~ addresses
        +String sha256
    }
    class ModelStore {
        +installed() List~LlmModelSpec~
        +freeSpace() int
        +delete(id)
    }
    class ModelDownloader {
        +start(spec)
        +pause()
        +resume()
        +discard()
        +progress Stream
    }
    class LlmRuntime {
        <<interface>>
        +load(model)
        +generate(request) Future~String~
        +unload()
        +capabilities
    }
    class OpenAiCompatibleRuntime
    class LlamaCppRuntime
    class WebLlmRuntime
    class ScriptedRuntime
    class FakeRuntime
    class StrategistPrompt {
        +system() String
        +state(perception, seatState, phase, threat) String
    }
    class PlanParser {
        +parse(text) Plan
    }
    class Plan {
        <<data>>
        +String style
        +Map tweaks
        +String why
        +String say
    }
    class SeatState {
        <<data, saved>>
        +String playerId
        +String style
        +int styleSince
        +List target
        +int lastRequestRound
        +int lastAppliedRound
    }
    class DialMapper {
        +target(plan, seatState) List
        +offset(target, ownDoctrine, repickNow) StrategyKnobs
    }
    class StrategistNotifier {
        <<Riverpod wrapper in the app>>
    }
    class LlmStrategist {
        +onRoundStart()
        +onAnswer(seat, text)
        +decisionLog(seat) List~LlmDecision~
    }
    class LlmDecision {
        <<data>>
        +int round
        +String seat
        +String style
        +Map tweaks
        +String why
        +int latencyMs
        +String source
    }
    class LlmSeats {
        +isLlm(seat) bool
        +save()
        +load()
    }
    class LlmVoice {
        +line(seat, occasion) String
    }
    class NeuralAgent {
        <<existing>>
        +playTurn(session)
    }
    class RuleBasedAgent {
        <<existing>>
        +AiMemory memory
        +StrategyKnobs dialOffset
    }
    class AiMemory {
        <<existing>>
        +Doctrine doctrine
        +int doctrineTurn
    }
    class Doctrine {
        <<existing>>
        +StrategyKnobs knobs
    }
    class StrategyKnobs {
        <<existing>>
    }
    class externalKnobs {
        <<existing, global map>>
    }
    LlmRuntime <|.. OpenAiCompatibleRuntime
    LlmRuntime <|.. LlamaCppRuntime
    LlmRuntime <|.. WebLlmRuntime
    LlmRuntime <|.. ScriptedRuntime
    LlmRuntime <|.. FakeRuntime
    LlmModelSpec "1" *-- "1..*" ModelArtefact
    ModelDownloader --> ModelStore : writes
    ModelDownloader --> LlmModelSpec : reads
    LlmRuntime ..> ModelStore : loads from
    StrategistNotifier --> LlmStrategist : wraps
    LlmStrategist --> LlmRuntime : asks
    LlmStrategist --> StrategistPrompt : builds prompt
    LlmStrategist --> PlanParser : parses answer
    LlmStrategist --> DialMapper : maps to dials
    LlmStrategist --> LlmSeats : which seats
    LlmStrategist "1" *-- "0..2" SeatState : one per seat
    LlmStrategist "1" o-- "0..*" LlmDecision : logs
    LlmSeats ..> SeatState : saves and loads
    PlanParser ..> Plan : makes
    DialMapper ..> Plan : reads
    DialMapper ..> SeatState : reads and updates
    DialMapper ..> StrategyKnobs : makes
    LlmStrategist ..> AiMemory : reads doctrine and doctrineTurn
    LlmStrategist ..> externalKnobs : writes offset
    LlmVoice ..> LlmStrategist : persona from the style
    LlmVoice ..> LlmRuntime : asks
    NeuralAgent *-- RuleBasedAgent : inner
    NeuralAgent ..> externalKnobs : reads
    RuleBasedAgent o-- AiMemory
    AiMemory --> Doctrine : current
    Doctrine --> StrategyKnobs : knobs
```

### 12.3 Behaviour (sequence diagram): one round

The human's turn is the time the model has. The offset is written at the start of every round (and again when an answer is applied),
also in rounds in which no new answer comes (D-18). In a turn in which the agent re-picks its own doctrine it is zero.

```mermaid
sequenceDiagram
    participant G as Game screen
    participant S as LlmStrategist
    participant P as Prompt, parser, mapper
    participant R as LlmRuntime
    participant K as externalKnobs
    participant A as NeuralAgent and rule AI
    G->>S: round starts, human to move
    S->>A: read own doctrine and doctrineTurn
    S->>K: write offset of every LLM seat from its last target
    opt seat due: 3 rounds since the last request, none running
        S->>P: build prompt from the known game
        S->>R: generate(prompt, schema, timeout)
        Note over S,R: the human plays meanwhile
        alt valid answer, same game generation, request at most 3 rounds old
            R-->>S: JSON text
            S->>P: parse, check, commitment, target, change limit
            P-->>S: new target
            S->>K: write the offset again
        else timeout, error, invalid or too late
            R-->>S: nothing usable
            S->>S: count a failure, keep the last target
        end
    end
    G->>A: human ends the turn
    A->>K: read the offset of the seat
    A->>A: re-pick own doctrine if due, then play clamp of own doctrine plus offset
```

### 12.4 Life cycle (state diagram): the model file

```mermaid
stateDiagram-v2
    [*] --> NotInstalled
    NotInstalled --> Downloading: player taps Download
    Downloading --> Paused: pause, no Wi-Fi, connection lost or app left
    Paused --> Downloading: resume
    Paused --> NotInstalled: discard the part file
    Downloading --> Failed: no space or repeated errors
    Failed --> Downloading: retry, resumes where it stopped
    Failed --> NotInstalled: discard the part file
    Downloading --> Verifying: all bytes received
    Verifying --> Installed: hash matches
    Verifying --> NotInstalled: hash differs, file deleted
    Installed --> Loaded: a game with an LLM seat opens, or a test run
    Loaded --> Installed: idle unload, memory pressure or game left
    Installed --> NotInstalled: file missing or size differs at load, or evicted by the browser
    Loaded --> NotInstalled: player deletes, runtime unloads first
    Installed --> NotInstalled: player deletes
```

### 12.5 Logic (flowchart): who plays the seat this turn

```mermaid
flowchart TD
    Start["AI turn of an LLM seat"] --> Q1{"Valid answer applied at most 2 intervals ago?"}
    Q1 -->|yes| D1["Rung 1: the model's target, written as an offset; zero in a re-pick turn"]
    Q1 -->|no| Q2{"Built-in network available?"}
    Q2 -->|yes| D2["Rung 2: remove external dials, Adaptive AI plays; one notice once answers have expired"]
    Q2 -->|no| D3["Rung 3, defensive only, not reachable in the app: write neutral dials"]
```

### 12.6 Data (entity diagram)

What the app keeps. Nothing is added to `GameState` or to the game save (section 11.2).

```mermaid
erDiagram
    SAVE ||--o| LLM_SEATS : "has marker set"
    LLM_SEATS ||--o{ SEAT : "lists, at most 2"
    SEAT ||--o{ DECISION : "logs last 50"
    MODEL_REGISTRY ||--o{ INSTALLED_MODEL : "records, one per model"
    SETTINGS ||--|| MODEL_PREFERENCES : "holds"
    SAVE {
        string id
    }
    SEAT {
        string playerId
        string style
        int styleSince
        string target
        int lastRequestRound
        int lastAppliedRound
    }
    DECISION {
        int round
        string style
        string tweaks
        string why
        int latencyMs
        string source
    }
    INSTALLED_MODEL {
        string modelId
        string fileName
        int bytes
        string sha256
        string installedAt
    }
    MODEL_PREFERENCES {
        bool wifiOnly
        bool thinkOnlyOnMyTurn
        string chosenModelId
    }
```

### 12.7 Behaviour (sequence diagram): download and install

```mermaid
sequenceDiagram
    actor U as Player
    participant PG as Model page
    participant D as ModelDownloader
    participant H as Model host
    participant ST as ModelStore
    U->>PG: opens AI models
    PG->>U: size, free space, connection type, licence
    U->>PG: taps Download
    PG->>D: start(spec)
    D->>ST: free space enough?
    alt not enough space
        ST-->>D: no
        D-->>PG: error with the needed space
    else enough space
        opt on mobile data and Wi-Fi only is off
            D-->>PG: ask once: download on mobile data?
            PG-->>D: answer of the player
        end
        loop until all bytes are there
            D->>H: GET with Range and If-Range
            alt 206 partial content
                H-->>D: next bytes
                D->>ST: append to the part file
            else 200 whole file
                H-->>D: file from the start
                D->>ST: start the part file again
            end
            break connection lost or the player pauses
                D->>ST: keep the part file
                D-->>PG: paused, resume later
            end
        end
        opt all bytes received
            D->>ST: hash the whole file
            alt hash matches
                ST->>ST: move into place, write registry
                ST-->>PG: installed
            else hash differs
                ST->>ST: delete the file
                ST-->>PG: error, nothing kept
            end
        end
    end
```

### 12.8 Behaviour (sequence diagram): setup, start, save and load of an LLM seat

The game only ever sees `hard` (D-10). The marker is the app's own. The strategist is the only owner of `externalKnobs` (11.1). A
load without the model, or without the marker, plays the Adaptive AI.

```mermaid
sequenceDiagram
    actor U as Player
    participant RS as Rival sheet
    participant SC as SetupChoice
    participant GS as Game start
    participant LS as LlmSeats
    participant ST as LlmStrategist
    participant K as externalKnobs
    U->>RS: picks Mind (LLM) for rival 2
    RS->>SC: level hard, marker on
    U->>GS: starts the game
    GS->>GS: levels list says hard for the seat
    GS->>GS: adoptGame raises gameGenerationProvider
    ST->>K: generation changed: clear all entries
    GS->>LS: marker for player id ai_player_2
    LS->>ST: attach seat, if the model is installed
    ST->>K: attaching counts as a round start: write the zero offset
    Note over ST: first request in round 1
    U->>GS: saves the game
    GS->>LS: save marker and seat state next to the game save
    U->>GS: loads the game later
    GS->>GS: adoptGame raises gameGenerationProvider
    ST->>K: generation changed: clear all entries
    GS->>LS: load marker and seat state
    alt model installed
        LS->>ST: attach seat with its saved state
        ST->>K: write the zero offset for the first turn
    else model missing
        LS-->>U: one notice, seat plays as Adaptive AI
    end
```

### 12.9 Life cycle (state diagram): one LLM seat

```mermaid
stateDiagram-v2
    [*] --> Attached: seat with an installed model at start or load
    [*] --> Detached: seat without the model
    state Attached {
        [*] --> Idle
        Idle --> Asked: due, 3 rounds since the last request
        Asked --> Idle: valid answer applied, or failure counted
        Idle --> NotAnswering: last answer older than 2 intervals
        Asked --> NotAnswering: failure, and the answer is older than 2 intervals
        NotAnswering --> Asked: due again, every 3 rounds
        Idle --> Paused: app in background
        Asked --> Paused: app in background, request cancelled
        NotAnswering --> Paused: app in background
        Paused --> Idle: app in foreground
    }
    Attached --> Detached: game left or model deleted, entry removed at once
    Detached --> Attached: model installed and game open
    Attached --> [*]: seat eliminated, game over or level changed
    Detached --> [*]: seat eliminated, game over or level changed
```

### 12.10 Logic (flowchart): from the answer to the dials

The upper part (style, target, change limit) runs when an answer is applied. The lower part (the re-pick check and the offset) runs at
the start of every round, and again when an answer is applied, with the last target.

```mermaid
flowchart TD
    A["Plan: style, tweaks"] --> C{"Style differs from the current style?"}
    C -->|"yes, current style at least 9 rounds old"| D["Take the new style, styleSince is now"]
    C -->|"yes, current style younger"| E["Keep the current style, tweaks still apply"]
    C -->|no| F["Keep the current style"]
    D --> B["target = clamp of style dials plus tweaks"]
    E --> B
    F --> B
    B --> L{"A last target exists?"}
    L -->|yes| G["Limit: no dial moves more than 0.6 from the last target"]
    L -->|"no: first answer, first after a load without state, first after rung 2"| H["No limit"]
    G --> R{"Does the agent re-pick its doctrine this turn?"}
    H --> R
    R -->|"yes: turn minus doctrineTurn at least 10"| Z["offset = zero; the seat plays its new own doctrine"]
    R -->|no| I["offset = target minus own doctrine dials, not clamped"]
    I --> J["Write into externalKnobs: the agent plays clamp of own doctrine plus offset, which equals the target"]
    Z --> J2["Write the zero offset into externalKnobs"]
```

### 12.11 Deployment (block diagram): where each part runs

The runtime differs by platform; the strategist, the prompt and the model manager do not. There is no desktop target (section 2.1);
a PC only serves a model to a Dart tool, and, as a developer switch (to be verified, D-20), to a phone or the web build.

```mermaid
flowchart LR
    subgraph AND["Android phone"]
        A1["App: strategist, model manager"]
        A2["LlamaCppRuntime in its own isolate"]
        A3[("GGUF file in the app support folder")]
        A1 --> A2 --> A3
    end
    subgraph IOS["iPhone"]
        I1["App: strategist, model manager"]
        I2["LlamaCppRuntime in its own isolate"]
        I3[("GGUF file in the app support folder")]
        I1 --> I2 --> I3
    end
    subgraph WEB["Browser with WebGPU"]
        W1["Web build: strategist, model manager"]
        W2["WebLlmRuntime in a web worker"]
        W3[("Model shards in the browser cache")]
        W1 --> W2 --> W3
    end
    subgraph PC["PC on the same network or the same machine"]
        P1["Ollama, LM Studio or llama.cpp server"]
        P2[("Model of the server")]
        P1 --> P2
    end
    TOOL["Dart tool in flutter_app/tool: live games and tapes"]
    A1 -.->|"developer switch, cleartext rules to verify"| P1
    W1 -.->|"developer switch, CORS and mixed content to verify"| P1
    TOOL -->|"HTTP, no platform rules"| P1
```

### 12.12 Plan (flowchart): stages, gates and dependencies

Gates are the diamond shapes. Stages 1 and 2 touch no screen and no manifest; every screen waits for the UX expert (C-13).

```mermaid
flowchart LR
    GO{"Go from the owner"} --> S1["Stage 1: core, measuring tool, HTTP runtime"]
    S1 --> S2["Stage 2: model manager, no screen"]
    Q3{"Q-03: where the weights live"} --> S2
    S2 --> UX{"UX expert agrees to each screen: C-13"}
    UX --> S3["Stage 3: screens, seat marker, developer switch"]
    S3 --> S4["Stage 4: Android runtime, measurements"]
    MAP{"Map performance work settled"} --> S4
    S4 --> LIFT{"Q-15 decided and UX agrees to the privacy text"}
    LIFT --> FLAG["Pull request that lifts the build flag"]
    S4 --> S5["Stage 5: web, iOS"]
    S4 --> S6["Stage 6: voice"]
    UX --> S6
    UX --> LIFT
```

### 12.13 Behaviour (sequence diagram): a voice line (stage 6)

```mermaid
sequenceDiagram
    participant UI as Diplomacy window
    participant V as LlmVoice
    participant C as Cache
    participant S as LlmStrategist
    participant R as LlmRuntime
    participant T as DiplomacyTexts
    UI->>V: line for seat, occasion
    V->>C: cached for seat, occasion, 10-round block?
    alt cached
        C-->>V: line
        V-->>UI: line
    else not cached
        V-->>UI: canned line from DiplomacyTexts now
        V->>S: persona = style the seat last chose
        V->>R: generate(persona, occasion, language)
        alt answer passes length, character and deny-list filter
            R-->>V: sentence
            V->>C: store
        else slow, failed or filtered
            V->>T: keep the canned line
        end
    end
    Note over UI,V: the decision of the AI is never taken from the line
```

## 13. Impact analysis

| Area | Impact | Action needed |
|---|---|---|
| Game rules (`packages/game_core`) | None. | None (C-02). |
| Computer players / AI | A new source of dials for one seat kind; `agents/**` untouched. | Measure against the ladder (section 17); ask the owner about a public export of `externalKnobs` (Q-09). |
| Saves and migration | App-side marker only; the game save is unchanged. | Save extension; old saves unaffected. |
| Replays, commands, determinism | Recordings hold commands; no change. Tournaments use tapes. | Tape tool and scripted runtime. |
| Backend / multiplayer | None; LLM seats are single-player (NG-06). | A note in the multiplayer concept when it is built. |
| UI and rendering | A model page, a setup row, a chip, a detail view; no change to the map. | Screens in HUD style; phone layouts. |
| Balance | A new opponent kind with a band of strength; the ladder is not changed. | Measure; label as experimental. |
| Performance | Inference competes for CPU, GPU, memory and battery on phones. | Own isolate, pausable, 1 to 2 seats, idle unload; coordinate with the map performance work. |
| Build and CI | A native runtime for Android and iOS; web interop. | Stage 4 spike; keep the web build compiling; CI for the runtime build. |
| Distribution and store | Hosting of the weights (cost, availability, licence, CORS for the web); the Android `INTERNET` permission, the privacy text and the Play data-safety answers. | Decide Q-03 before stage 2 ships and Q-15 before the pull request that lifts the build flag. |
| Documentation and tests | New docs, new tests with a fake runtime, device measurements. | This concept; `docs/ai/` entry when built. |

## 14. Risks and mitigations

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| K-01 | The native runtime does not build or run reliably on Android and iOS (FFI, native assets, CI time), and it adds native build steps the project has so far avoided. | High | High | Stage 1 needs none; stage 4 is a spike with an exit criterion; the HTTP adapter stays; start with Android only. |
| K-02 | A 0.5 to 1.5 B model gives poor or inconsistent plans (bad JSON, flip-flopping). | Medium | Medium | Schema-constrained decoding where available, strict parser, doctrine plus tweaks, change limit, commitment rule, fallback ladder. The measured effect of dials is small anyway. |
| K-03 | Battery, heat and memory on phones. | High | Medium | Own isolate, 1 to 2 seats, interval 3, pause in background, idle unload, thermal guard, minimum memory, "think only on my turn". |
| K-04 | Hosting the weights: availability, cost, link rot, licence of redistribution. | Medium | High | Pinned SHA-256, more than one address in the manifest, a permissive licence so we can mirror (D-12), decision in Q-03. |
| K-05 | The best-known small models are gated (login or licence click). | Medium | Medium | Prefer ungated Apache-2.0 models (D-12). |
| K-06 | Store rules. A Play Store release is planned (`docs/store/play-store.md`, an app bundle) and its answers depend on the missing `INTERNET` permission; Play's rules on large downloads and on AI-generated content (the voice) and Apple's rules apply. | Medium | High | Weights are data, not code (A-04); the permission change and the privacy answers are part of the pull request that lifts the build flag after stage 4 (D-19, C-11); read the current store policies before any store release. |
| K-07 | Interference with the ongoing performance work on the realistic map. | Medium | Medium | All inference off the main isolate; pausable; the Android runtime comes after the map work settles (stage 4). |
| K-08 | Players expect a strong opponent from the word "AI". | Medium | Low | Label "experimental", no strength claim, text in the setup row. |
| K-09 | The reason or voice line leaks what the AI knows under fog. | Medium | Medium | D-14; limits on the line; filter. |
| K-10 | Prompt injection through player or city names. | Low | Low | Sanitise; the answer is clamped dials only, so the worst case is odd dials within the limits. |
| K-11 | Offensive or odd voice lines from a small model. | Medium | Low | Length, character and deny-list filter; fallback to canned lines; voice is the last stage. |
| K-12 | Maintenance of a second AI path. | Medium | Medium | Everything in one folder behind one interface; tests with a fake runtime; no change to the shared code. |
| K-13 | A new file version under the same name silently changes behaviour. | Low | Medium | One manifest entry per file; hash pinned; new file means new id. |
| K-14 | The browser evicts the cached model. | Medium | Low | Ask for persistent storage; treat a missing cache as "not installed". |
| K-15 | Licence obligations are missed (attribution, use policy). | Low | Medium | Licence line and text link on the model page; review per model before adding it to the manifest. |
| K-16 | Flaky tests from timing and I/O. | Medium | Low | Fake runtime, fake clock, local test server for the downloader. |
| K-17 | `externalKnobs` is a global map keyed by seat ids; it survives a new game and an answer of an old game could land in a new one. | Medium | Medium | Clear it on every start, restart, load, replay, level change and elimination; game generation on every request; a test "new game after an LLM game" (R-16). |
| K-18 | The doctrine is counted twice if the strategist writes the target instead of the offset; the offset is wrong in the turn in which the agent re-picks its doctrine, or if the own doctrine it read is stale. | Medium | Medium | D-18 (zero offset in a re-pick turn, offset recomputed every round); tests on the effective dials and a canary on the agent's re-pick rule; Q-17. |

## 15. Open questions

| ID | Question | Options | Recommendation | Needed by | Status |
|---|---|---|---|---|---|
| Q-01 | Name of the opponent. | Mind; Oracle; Sage; "LLM" only | Mind (working name) | stage 3 | Open |
| Q-02 | Which model first, and is there a "fast" and a "normal" choice? | Qwen2.5 0.5B / 1.5B; SmolLM2 1.7B; a gated model | Qwen2.5 1.5B normal, 0.5B fast; verify files and licences in stage 1 | stage 1 | Open |
| Q-03 | Where do the weights live? | GitHub release assets (under 2 GiB per file, fits the release flow, but reportedly no CORS headers for the web); Hugging Face direct (CORS yes, several models gated); own CDN | A release asset for the apps if the licence allows, with the original address as a second source; a CORS-capable host for the web | before stage 2 ships | Open |
| Q-04 | Which platform first for the on-device runtime? | Android; web; iOS (there is no desktop target) | Android (APK is the main release); a PC server through the HTTP adapter meanwhile | stage 4 | Open |
| Q-05 | Is the "own server address" field allowed in release builds? | developer only (debug and profile builds); hidden setting; off | Developer only, as R-15 says; a warning for non-local addresses | stage 3 | Open |
| Q-06 | Show the reason live in fog games? | never; live; after the game | After the game (D-14) | stage 3 | Open |
| Q-07 | Minimum device? | 4 GB / 6 GB RAM; arm64 only | 4 GB, arm64; refine with measurements | stage 4 | Open |
| Q-08 | Should the model be able to name a war target? | not now; add a seam in `agents/` | Not now; ask the owner when the dials prove useful | after stage 4 | Open |
| Q-09 | Ask the owner for a public export of `externalKnobs` and `StrategyKnobs`? | implementation import (D-17); a small export | Implementation import first; ask when the feature ships | stage 1 | Open |
| Q-10 | Which package detects a metered (mobile data) connection? | `connectivity_plus`; a platform channel of our own; ask every time on mobile | Ask every time on mobile unless a plugin is accepted (native build steps, K-01) | stage 2 | Open |
| Q-11 | Which languages must the voice support? | the app's languages; English only first | English first, then the app's languages as far as the model is good enough | stage 6 | Open |
| Q-12 | Is the decision latency acceptable on a mid-range phone? | measure | Measure in stage 4 on at least two devices | stage 4 | Open |
| Q-13 | How many games and which seeds for the strength band? | the usual protocol (16 paired / 40 paired) | The protocol of `docs/ai/measuring.md`, tapes from a run against a model server on a PC | stage 1 | Open |
| Q-14 | Ask the owner for a seam in `agents/` to set a network seat's doctrine (so that doctrine-gated modules such as the wall rings follow the model's style)? | not now; a small seam | Not now; revisit when the dials prove useful | after stage 4 | Open |
| Q-15 | Accept the `INTERNET` permission, the changed privacy text and the Play data-safety answers for a download feature? | yes, with the changes of D-19; no: the feature stays out of the store build (a build flavour) | Yes, with the changes; decide before the pull request that lifts the build flag | before the lifting pull request (after stage 4) | Open |
| Q-16 | Web integrity: hash the shards ourselves or trust the runtime's cache? | own download and hash; trust the cache | Trust the cache for the experimental web build and say so | stage 5 | Open |
| Q-17 | Predict the doctrine the agent will pick (call the chooser in advance) so that the offset is right in the re-pick turn too? | no: zero offset in that turn; yes: calling `DoctrineChooser.choose` in advance, which duplicates engine logic that can change (the import itself is no obstacle) | No: accept the zero offset, measure its cost in stage 1 | stage 1 | Open |

## 16. Implementation plan

| Stage | Scope | Exit criteria | Must not change | Depends on |
|---|---|---|---|---|
| 1 | Core in `flutter_app/lib/services/llm/` (pure Dart without Flutter imports, so that a tool can use it): prompt builder, parser, dial mapper (commitment, change limit, the offset of D-18 with the zero offset in a re-pick turn), strategist with the fallback ladder, the seat state and the `externalKnobs` lifecycle, a fake runtime, a scripted runtime, the HTTP runtime; the measuring tool in `flutter_app/tool/` with the tape format; first measurements with a model on a PC (Ollama or LM Studio). No screen is touched. | Unit tests green (including the effective dials of the agent on every turn but re-pick turns, the canary, and "new game after an LLM game"); a game with an LLM seat plays 200 rounds without a stall; valid-answer rate and latency measured; the cost of the re-pick turn and a worst-case vector measured; paired games against the Adaptive AI, Hard and a scripted runtime written down. | `agents/**`, `game_core`, saves, checksums, existing tests | none |
| 2 | Model manager: manifest asset, store, downloader (resume with `If-Range`, Wi-Fi policy, mobile-data question, hash, backup exclusion), delete. No screen and no manifest change. | Download, resume, mismatch, no-space, pause, connection loss and delete work in tests against a local server; a Dart tool downloads the real file once from the chosen host and reports address, size, hash and (for the web) CORS headers. | Everything in stage 1 | stage 1; Q-03 |
| 3 | Screens, each only after the UX expert has agreed (C-13): model page, setup row (the marker travels in `RivalChoice` and `SetupChoice` and becomes the seat marker at the start), chip and every other level label, plan detail, game-over log, the developer switch (R-15); save and load of the seat marker and state (removed with its save, as the auto-harvest orders are); feature behind a build flag until stage 4. | The UX agreement is written down; screenshots in portrait and landscape; every new screen in `pseudo_screens_test.dart`; texts in `translations.json`; save and load keep the seat; a missing model degrades as in 6.6; semantic labels and the offline licence text tested. | Setup flow for other levels, `GameSetup` | stages 1 and 2; UX agreement |
| 4 | On-device runtime for Android (llama.cpp through FFI or native assets, or A-13), device measurements, thermal and memory guards; then, if the decision is to continue, the pull request that lifts the build flag with the `INTERNET` permission, the privacy text and the store answers (D-19, Q-15). | A real game on two phones; latency, memory, battery and installer growth measured against N-02 to N-05; decision in the history whether to continue; privacy text and store form updated in the lifting pull request. | The rest of the app's performance (measured before and after) | stage 3; the map performance work settled; for the lifting pull request also Q-15 and the UX agreement for the privacy text (C-13) |
| 5 | Other runtimes: web (WebLLM, WebGPU), iOS; each as its own spike with an exit criterion (a desktop target would be new work and is not planned). | Each platform either works behind the same interface or is dropped with a reason. | The web build still compiles everywhere | stage 4 |
| 6 | Voice for the five diplomacy occasions: cache, filter, fallback, languages; the persona from the strategist. A screen-adjacent change: UX agreement first (C-13). | Lines in a persona, no leaks, fallback proven by tests. | `DealPolicy` decisions | stage 4; UX agreement |

**Approval gate.** Nothing is built before an explicit "Go". Not approved yet. (Owner's statements so far: local, another
opponent not necessarily stronger, model as a later download: decisions D-01 to D-03.)

**Slicing into pull requests** (each small, behaviour-preserving for everything else, behind a build flag until stage 4; every slice that touches a screen waits for the UX agreement, C-13):

1. Prompt builder, parser, dial mapper and their tests (S).
2. Strategist, fallback ladder, seat marker, fake runtime, scripted runtime (M).
3. HTTP runtime; the measuring tool with live model and tapes; first measuring run and its report in `analysis/` (M).
4. Model manifest, store and downloader with tests (M).
5. Model page, setup row, chip, plan detail, developer switch, save extension (M, after the UX agreement).
6. Android runtime spike and report (L); then the lifting pull request with the manifest, privacy text and store answers (S, after the UX agreement for the changed privacy text, C-13, and the decision on Q-15).
7. Voice (M, after the UX agreement); other platforms (L each).

Feature flags and compatibility: a compile-time flag (`LLM_OPPONENT`, proposal) hides every entry point until stage 4 shows that an
on-device runtime works (before that there would be a model page without a way to run the model); with the flag off nothing in the
app changes.

Rollback: remove the setup row and the model page; saves keep working because the game save never knew about the feature; seats
with a marker play as the Adaptive AI; the downloaded file is deleted from the model page or by clearing app data.

## 17. Test and validation plan

- **Unit tests:** the prompt builder (deterministic, fog-safe: a state with hidden enemy buildings produces a prompt without
  them; sanitised names); the parser (garbage, text around the JSON, missing keys, wrong types, values out of range, unknown
  style); the mapper (clamping, change limit, commitment rule); the strategist's cadence and ladder with a fake runtime and a
  fake clock (late answer, no answer, expiry after two intervals, recovery, two seats, load with a pending request); the seat marker's save
  and load; the downloader (resume with Range, hash mismatch, disk full, cancel, Wi-Fi policy) against a local test server; the
  model page and setup row (widget tests, phone and wide-screen sizes, as the other HUD tests).
- **More unit and widget tests:** the offset (the effective dials `inner.knobs` of a Hard seat after its turn equal the target within a small
  tolerance, with the agent's own doctrine turtle, rusher and balanced, on turns that are not re-pick turns; on a re-pick turn they
  equal the newly picked doctrine; a canary that fails if the agent's re-pick rule changes); fallback rung 3 writes neutral dials
  (in a tool or test, since it cannot occur in the app); late answers (same generation, older than 3 rounds, other generation);
  the seat state saved and loaded; R-19 (a third seat is not offered); R-10 and D-14 (reason and style hidden under fog, shown
  after the game); R-09 (every place that shows an AI level); R-15 (the developer switch is absent in a release build); the
  texts in `translations.json`, `pseudo_screens_test.dart` for each new screen and `ui_texts_test.dart` (R-18, `CLAUDE.md`), and
  `tool/check.sh` before every push; the `externalKnobs` lifecycle (new game,
  load, elimination, generation check, a level change on the difficulty page including "Adaptive AI", attaching a seat); R-11 (no request while in the background), R-12 (the test button), N-04 (idle unload with a
  fake clock), N-05 (the memory gate), R-17 (the option is absent for scripted seats and without the network).
- **Determinism and replay checks:** `determinism_check` and the existing suites unchanged and green; a tape replayed twice
  gives the same game; a recording of a game with an LLM seat replays without the model.
- **Balance and AI tournaments** (protocol of `docs/ai/measuring.md`: fog on, paired games, mirrored seats, 500 rounds to screen
  and 1000 to confirm, stop early at |effect| > 2.5 standard errors): compare (a) Adaptive AI, (b) Hard with neutral dials, (c)
  a scripted runtime, (d) the live model played by the measuring tool, against Medium and against each other, plus (e) a fixed
  worst-case vector (6.5). Report wins,
  cities held, players knocked out, and the **diversity** of the dials over a game (are they all the same?). Small numbers of
  games are expected for (d): a model run costs time; a tape repeats one such game cheaply (it is not a stand-in for the model in
  other positions).
- **Device tests (stage 4):** decision latency p50 and p95, valid-answer rate, memory, battery drain over 30 minutes of play,
  thermal behaviour, installer growth per architecture, frame rate of the map with the runtime loaded (the map performance work
  is the reference).
- **UI checks:** semantic labels on the progress, the "thinking" mark and the model page, and the licence text readable offline once the model is installed (R-18; widget tests); screenshots of the model page, the setup row (installed and not), the chip, the plan detail, at wide-screen and
  phone sizes, through the existing screenshot test pattern.
- **Acceptance criteria** (how we know the concept works in play; strength is not one of them, D-02):
  1. No turn is ever delayed by the model; no stall in 200-round games against a PC server and 100-round phone games.
  2. At least 90 % of answers are valid with constrained decoding, at least 70 % without (proposal).
  3. Decision latency p95 within N-02 on the reference devices.
  4. The dials change over a game (not constant) and the seat plays recognisably different from the Adaptive AI in the paired
     games (a measurable difference in at least two of: cities, army, wars, pacts).
  5. The seat is not a collapse: in 40 paired games against Medium it wins some games and holds cities at a level between the
     weakest style and Hard (proposal; this is where the expectation of 6.5 is tested).
  6. Download, resume, verify, delete and "model missing at load" behave as in 6.4 and 6.6.
  7. Installer growth at most 15 MB per architecture; the app without the flag is byte-identical in behaviour.

## 18. Review log

| Date | Reviewer | Scope | Finding | Resolution |
|---|---|---|---|---|
| 2026-12-25 | Author | Facts in 2.1 against the code | Read, not run; the items listed as not verified need device and network access the authoring environment lacks. | Marked in 2.1 and in 6.3; to be checked in stage 1. |
| 2026-12-25 | Independent reviewer (AI, read only; raw report in [`reviews/2026-12-25-opus-factcheck.md`](reviews/2026-12-25-opus-factcheck.md)) | The whole document against the code | **Wrong:** the doctrine would be counted twice (the Hard rule agent adds the offset to its own doctrine's dials, so the strategist must write `target - ownDoctrine.knobs`). Fallback rung 3 did not neutralise the dials (the agent keeps `lastKnobs`). The fallback profile claim ("the trick the training environment uses") was wrong. The Android release build has no `INTERNET` permission and the Play answers depend on it. K-06 left out the planned Play release. No desktop target exists. Smaller facts: `DoctrineChooser.every`, four implementation-import services, `install.dart` and run lauf4, the meaning of `slice`, the recorder quote. | Accepted and checked against the code before it went in: D-18 (offset), the ladder in 6.2 and 12.5, C-12, C-11, D-19, D-20, Q-14 to Q-16, K-01, K-06, K-18 and the corrected rows of 2.1. |
| 2026-12-25 | Same reviewer | Gaps and details | Voice takes its persona from `ruleAgents`, which has no network seat; `externalKnobs` survives a new game; late answers contradicted N-02; fog leaks through unseen-rival strength, the style and the reason; download details (`200` to a Range request, `If-Range`, backup quota, iOS background sessions); WebLLM needs other artefacts than GGUF and GitHub release assets lack CORS; native build steps go against the project's habit; a stale model list; where the seat marker lives; scripted seats and the human autopilot; accessibility and translations; tests for R-11, R-12, N-04, N-05; the flag stage; small nits. | Accepted: R-16 to R-18, the rules in 6.2, 6.4, 6.6, 11.1, 11.3, 11.4, appendix D, A-13, stage rows, the extra tests in section 17 and the nits. The model sizes and licences stay marked "not verified". |
| 2026-12-25 | Independent reviewer, round 2 (AI, read only; raw report in [`reviews/2026-12-25-opus-round2.md`](reviews/2026-12-25-opus-round2.md)) | Fixes of round 1 against the code, the 13 diagrams, a fresh read | **Blocker:** the offset does not reproduce the target in a turn in which the agent re-picks its doctrine (it re-picks after `NeuralAgent` has read the offset; the reviewer measured 35 wrong seat-turns of 1,617, and a fresh memory re-picks in the first turn after a load). Also: tape format and open-loop tapes contradicted D-18 and the live-model comparison; a tool in `game_core` cannot reach app code; cadence, expiry and notice disagreed; undefined first decision and load state; rung 3 cannot occur in the app; the strength band was claimed, not shown; the stage plan put screens and the manifest change before the UX gate and the flag; local HTTP platform rules; requirements without tests; diagram errors (12.1 to 12.10, 12.12); stale appendix D and slicing line; nits. | Verified against `rule_based_agent.dart` (lines 124 to 130) and `neural_agent.dart` before it went in. Accepted: zero offset in a re-pick turn (D-18, 6.2, 12.3, 12.10, R-03, K-18, Q-17), tapes store the target and are replayed for the same game only while a Dart tool in `flutter_app/tool` plays a live model (R-14, 6.2, D-06), cadence from the last request with expiry of two intervals (6.2, 6.3, 12.5, 12.9), `SeatState` saved (11.2, 12.2, 12.6), rung 3 defensive, strength band marked as an expectation with a worst-case measurement and tweaks of at most 0.5 (D-09, R-07, 6.5), gates and manifest timing (D-19, plan, 12.12), D-20, R-19, new tests, rewritten diagrams (all rendered in headless Chromium and parsed), the nits. |
| 2026-12-25 | Independent reviewer, round 3 (AI, read only; raw report in [`reviews/2026-12-25-opus-round3.md`](reviews/2026-12-25-opus-round3.md)) | The re-pick mechanism against the code, a fresh read, the diagrams | **No blocker.** The mechanism checks out against the code (predicate, turn numbers, zero offset gives exactly the new doctrine's dials, agent resets). **Should-fix:** the in-game difficulty page changes levels without raising `gameGenerationProvider` and without changing `aiLevels` for a pick of "Adaptive AI", so the marker survives; two more places show a level; the timing of the `INTERNET` permission and Q-15 contradicted itself in K-06, section 13 and Q-15; the lifting pull request changes the privacy text without the UX gate; Q-05 against R-15; `LlmStrategist` as a Riverpod notifier cannot run in a Dart tool; the export claims of D-17 and Q-17; no rule for a detached seat; diagram 12.7 would hash a paused file; Q-16 against C-10; the intro of section 12; nits. | Verified in the code and accepted: R-09, R-16, 6.4, 6.6, 11.3, 11.4 (the difficulty page tells the strategist directly), K-06, section 13, Q-15, stage 4, slicing, 12.12 (UX gate for the lifting pull request), Q-05, the plain Dart `LlmStrategist` with a thin wrapper (11.1, 12.2), D-17, Q-17, 12.9 (paused and detached), 12.7, C-10, the intro of section 12 and the nits. The reviewer expects no further full round, only a check of the changed passages. |

## 19. History

| Date | Change |
|---|---|
| 2026-12-25 | Review round 3 incorporated (section 18): the difficulty page and the level-change path, permission timing, UX gate for the lifting pull request, plain Dart strategist, export facts, paused and detached seats, diagram corrections. |
| 2026-12-25 | Section 12 rewritten into 13 diagrams (block, class, sequence, state, entity, deployment, plan, voice), parsed and rendered; constraint C-13 (UX agreement before any screen change) added. |
| 2026-12-25 | Review round 2 incorporated (section 18): the re-pick turn (zero offset, Q-17), live-model measuring tool and open-loop tapes, cadence and expiry, seat state, gates and manifest timing, diagram corrections, R-19, D-20. |
| 2026-12-25 | Review of the first draft by an independent reviewer incorporated (section 18): offset instead of target (D-18), the fallback ladder corrected, the `INTERNET` permission and the store (C-11, D-19, Q-15), no desktop target (D-20), the `externalKnobs` lifecycle (R-16), fog and download details, new decisions D-18 to D-20, questions Q-14 to Q-16, risk K-18. |
| 2026-12-25 | Document created as a draft after the owner's request (local model, another opponent not necessarily stronger, model as an optional download). Decisions D-01 to D-03 are the owner's; D-04 to D-17 are proposals. |

## 20. References

- Code (checked 2026-12-25): `packages/game_core/lib/src/agents/player_agent.dart`, `agents/turn_orchestrator.dart`,
  `agents/neural/neural_agent.dart`, `agents/neural/observation.dart`, `agents/neural/hard_weights.dart`,
  `agents/rule_based/strategy_knobs.dart`, `agents/rule_based/doctrine.dart`, `agents/rule_based/diplomacy_texts.dart`,
  `agents/rule_based/ai_difficulty.dart`, `commands/game_recorder.dart`, `models/game/game_setup.dart`,
  `models/game/game_state.dart` (`aiLevels`), `services/game/turn_service.dart`, `services/services.dart`;
  `flutter_app/lib/screens/start/rival_sheet.dart`, `ui3d/hud/diplomacy_forecast.dart`, `services/storage/save_store_open_io.dart`,
  `hook/build.dart`, `pubspec.yaml`; `.github/workflows/` (Pages, Android, iOS).
- Related docs: `docs/ai/README.md`, `docs/ai/levels-and-styles.md`, `docs/ai/measuring.md`, `docs/ai_levels.md`,
  [`../multiplayer/ConceptMultiplayer.md`](../multiplayer/ConceptMultiplayer.md).
- External (not opened from the authoring environment; verify in stage 1): llama.cpp (`github.com/ggml-org/llama.cpp`), WebLLM
  (`github.com/mlc-ai/web-llm`), Ollama (`github.com/ollama/ollama`), the model cards of Qwen2.5, SmolLM2, Llama 3.2 and Gemma 3
  with their licences, Google AI Edge LLM Inference, Apple Foundation Models, Android AICore.

## 21. Appendix

### A. Example prompt (proposal)

System (fixed, about 450 tokens):

```
You are "Mind", the strategist of one computer player in a turn-based strategy game. You do not move units. Every few rounds you
choose a style and at most four adjustments; the game's rule AI carries them out.
Styles: balanced, rusher (hits the nearest rival early, few cities, no pacts), turtle (towers, walls, pacts), boomer (many cities
first), skyAndSea (ships and aircraft), raider (raids the weakest rival).
Dials, each from -1 to 1: aggression, caution, expansion, armySize, martialResearch, navalAirResearch, ranged,
siege, air, sea, pacts, alliances, targetWeak, eagerness. 0 means "as usual". Each of your adjustments is -0.5, 0 or 0.5.
Answer with one JSON object and nothing else: {"style":..., "tweaks":{...}, "why":"<=140 chars"}
(from the voice stage on, the schema also allows "say": one in-character sentence of at most 120 characters)
```

State (about 400 tokens):

```
Round 46. Fog of war: you only know what you have seen.
You: 6 cities, 41 fighters (about 1.2 times the average rival), 9 workers. Wood 320, stone 210, iron 95, food 410 (+12 per round).
Research: era II, 18 of 60 technologies. Phase: gather. Threat: low.
Wars: none. Pacts: Rival 3. Alliances: none. Known traitors: none.
Nearest rival: Rival 1, peace, 5 cities (1 fewer than you), about as strong as you, distance 18.
Weakest rival: Rival 3, pact, 3 cities (3 fewer), about 0.4 times your strength, distance 31.
Strongest rival: Rival 1.
Your current style: balanced (since round 37). Last tweaks: none.
```

### B. Answer schema (proposal)

```json
{
  "type": "object",
  "required": ["style"],
  "properties": {
    "style": {"enum": ["balanced", "rusher", "turtle", "boomer", "skyAndSea", "raider"]},
    "tweaks": {
      "type": "object",
      "maxProperties": 4,
      "propertyNames": {"enum": ["aggression", "caution", "expansion", "armySize", "martialResearch", "navalAirResearch",
                                  "ranged", "siege", "air", "sea", "pacts", "alliances", "targetWeak", "eagerness"]},
      "additionalProperties": {"enum": [-0.5, 0, 0.5]}
    },
    "why": {"type": "string", "maxLength": 140}
  },
  "additionalProperties": false
}
```

From the voice stage (stage 6) the schema also has the property `"say": {"type": "string", "maxLength": 120}`.

### C. Size and time sums (proposal, to be replaced by measurements)

| Item | Estimate |
|---|---|
| 1.5 B model at 4 bits | 1.5e9 x 0.5 byte = about 0.75 GB of weights plus the embedding and file overhead: about 1.0 GB file |
| Memory while loaded | file size plus the context cache (about 100 to 200 MB for 2k tokens) plus the runtime: about 1.3 to 2 times the file size |
| One decision | prefill 400 new tokens (the system prompt cached) at a few hundred tokens per second: a few seconds; decode 80 to 160 tokens at some tens of tokens per second: 3 to 15 seconds; total about 10 to 30 seconds on a mid-range phone |
| Load per game | one read of the file into memory: seconds to tens of seconds; hence the idle unload is minutes, not 0, and a reload is its own step (N-04) |
| Decisions per 100-round game | 33 per seat |

### D. Download flow

1. Player taps Download; the page shows size, free space and the connection type; on mobile data it asks.
2. `GET` with `Range: bytes=<n>-` and `If-Range` (the ETag of the first answer) into `<name>.gguf.part` in the app support
   folder; an answer `200` means the server sent the whole file, so the part file starts again; the original address is asked
   again on every resume. The hash cannot be saved between runs, so the file is hashed once at the end (after an app restart too).
3. At the end: compare with the manifest hash; on a match rename to `<name>.gguf` and write the registry; on a mismatch delete
   the file and show the error.
4. Delete removes the file and the registry entry; clearing the app data does the same.

### E. Wireframes (text mockups)

```
More > AI models
+--------------------------------------------------+
| Mind (LLM, experimental)                         |
| A small language model picks the style of a      |
| rival. Runs on this device. Nothing is sent.     |
|                                                  |
| Model: Qwen2.5 1.5B (Apache-2.0)                 |
| Status: not installed       Size: 1.0 GB         |
| Free space: 18 GB                                |
| [ Download ]   [x] Wi-Fi only   [ ] Think only   |
|                                 on my turn       |
| (a second card "Fast: Qwen2.5 0.5B" if offered)  |
+--------------------------------------------------+

New game > Rival 2 > Difficulty
 ( ) Hard
 ( ) Adaptive AI
 (o) Mind (LLM, experimental)   style chosen by the model
 ( ) Very hard
 When the model is not installed the Mind row is greyed and reads "Get the model first (1.0 GB)".

Foreign card:  Rival 2   [AI: Mind (LLM)]   Pact   ...
```

### F. Conversation timeline (what was discussed, in order)

| Date | What |
|---|---|
| 2026-12-22 | The owner asked whether a simple local LLM could be offered as another AI opponent. Answer: yes, as a hybrid (the model picks the strategy dials, the rule AI executes), because the code already has that seam. |
| 2026-12-23 | The owner asked whether it makes sense next to the trained neural network. Answer: not as a stronger option; as a clearly labelled extra opponent, and best measured with the existing tools. |
| 2026-12-25 | The owner asked for a deeper concept document, said it need not be better, only another opponent, and that the model must be an optional download after installation so that the app does not grow by 1.5 GB. This document was written. |
