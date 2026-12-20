# Concept: Online multiplayer (asynchronous rounds, serverless, free of charge)

> **DRAFT**: this is a concept, not a specification. Nothing described here is implemented.

| | |
|---|---|
| **Status** | Draft |
| **Created** | 2026-12-20 |
| **Last updated** | 2026-12-20 |
| **Implementation** | Not planned yet. Go: not given (section 16). |
| **Scope** | `packages/game_core` (new `multiplayer/` module, one hook in `executeCommand`), `flutter_app` (new `services/online/` and `screens/online/`, a seam at the end of round, an audit of every place that writes the game state), a new backend folder `online_backend/` (Azure Functions, TypeScript). **Not** `packages/game_core/lib/src/agents/`. The old `backend_service/` is not touched. |
| **Related** | [Scenario engine](../scenario_engine/ConceptScenarioEngine.md) (the start of a game from a list of seats), `packages/game_core/lib/src/commands/game_recorder.dart` (recording and replay), [`backend_service/README_BACKEND.md`](../../../backend_service/README_BACKEND.md) (the old single-game REST server) |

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

Online play for 2 to 4 players that costs (almost) nothing to run. The game is round based, so nothing needs to be live. In each round **all players plan at the same time** on a local copy of the game. When a player presses "Done", the client sends **one batch of that player's commands** to a small serverless backend. When every seat has a batch (or the round deadline has passed), every client loads the round-start state, applies the batches **in a fixed, rotating seat order**, lets the towers fire and the round advance, and arrives at the same state. A checksum per round detects any difference.

The server **stores and forwards batches and knows no game rules**. It is a handful of HTTP functions (Azure Functions, TypeScript) on a free document database (Cosmos DB free tier). There are no timers, no WebSockets and no accounts. Clients poll.

A player who waits **60 seconds alone** in a lobby gets computer opponents with random names, so the game does not feel empty while the player base is small. A general notice on the lobby screen and in the store text says that opponents may be computers. The computer seats are planned **on a human player's device**, which uploads the bot's batch like a human batch; the server pays for nothing.

Cost of building: moderate to high. The command layer, codec, recorder with checksums and the seat-based game start exist. The hard parts are (1) making every write of the game state go through the one executor, including autopilot and end of round, and (2) giving new objects the same ids in the preview and in the real resolution.

### 1.2 In plain words

Think of play by mail. Everyone writes down their moves for the round on their own copy of the game, and posts them. When all letters are in, everybody opens all letters and plays them through in the same order. Because the game rules are exactly the same on every device and the order is fixed, everyone sees the same result. The post office (the server) only keeps and hands out letters. It does not need to understand the game.

If you are alone in the lobby for a minute, a computer player takes a seat. One of the real players' phones thinks for it and posts its letter.

## 2. Background and motivation

### 2.1 Current state

Checked on 2026-12-20 on `origin/main` (`fdf47c37`) by reading the code. Paths are relative to the repository root. Nothing was measured unless it says so.

| Piece | Where | What it does today |
|---|---|---|
| Pure rules package | `packages/game_core/pubspec.yaml` ("pure Dart package, NO Flutter dependencies") | The rules, the AI and the command layer run on any device, web and native. |
| Commands as data | `packages/game_core/lib/src/commands/game_command.dart` (26 command classes), `command_codec.dart` (`CommandCodec.toJson/fromJson`) | Everything a player does is a plain data object with a JSON form. |
| Single executor | `packages/game_core/lib/src/commands/command_executor.dart` (`executeCommand`) | Applies one command to a state; a rejected command returns `ActionResult.fail`. The rules check ownership, action points and resources. It also reports every applied command to `GameRecorder.active`. |
| Entry in the app | `packages/game_core/lib/src/services/game/game_state_notifier.dart:68` (`dispatch`), wrapped by `services/controlService/game_controller.dart:127` | Applies a command through the executor and stores the new state. The pattern `dispatch(` appears 32 times in 23 files of `flutter_app/lib` (19 times as `.dispatch(`), excluding `tap_dispatcher.dart`. |
| Writes that skip `dispatch` | `services/controlService/game_action_service.dart:240,256`, `services/game/turn_service.dart:43-45` (`playSide` → `orchestrator.playPlayer` → `updateState`), `flutter_app/lib/services/autopilot/mode_provider.dart:14,16` | Autopilot "full" mode plays a whole side without `dispatch`. All entries to end the round (HUD button `ui3d/hud/game_hud_3d.dart:301`, Enter key `:345`, `ui3d/widgets/game_3d_screen.dart:246`, `screens/game_screen.dart:754`, autopilot) call `endTurnAsync` → `nextTurnAsync`, which runs the local AI for every player with `isAI` and then `finishRound`. (Reported by a review on 2026-12-20; the lines above were re-read.) |
| Recording and replay | `packages/game_core/lib/src/commands/game_recorder.dart` (`rulesVersion = 3`, `GameRecorder.replay`) | A recording is a start line (rules version, seeds, the whole start state), the accepted commands (each with the id counter before it, `'i'`) and, per round, a checksum. A replay applies the commands, counts rejected ones and compares checksums. Computer players' commands are recorded like human ones. |
| End of round | `packages/game_core/lib/src/services/game/turn_service.dart` (`finishRound`, "pure: the same state always gives the same result, which a replay relies on"; `recordRound` defaults to false) | Towers fire (and draw ids for fortress shots), resources and research advance, eliminated players are removed. |
| AI order | `packages/game_core/lib/src/agents/turn_orchestrator.dart` (`runAiPlayersSteps`; `playPlayer` at line 158) | Computer players act after the human, in an order that rotates each round (`state.turn % ids.length`). `playPlayer(state, id, profile:)` plays one side. Changing a player's profile removes its agent, so it restarts with fresh memory (`setPlayerProfile`). |
| Game start from seats | `packages/game_core/lib/src/scenario/scenario.dart` (`Seat.human/ai`, `CirclePlan.custom(seats)`) | A game is described by an ordered list of seats. `Seat.ai` gets ids `ai_player_N` (`scenario/start/player_ids.dart`). |
| Rules that depend on `isAI` | `packages/game_core/lib/src/rules/tech_trade_rules.dart:64`, `event_rules.dart:593,1043` | Tech-trade windows for computer players; the "sword" event only for humans. |
| Ids | `packages/game_core/lib/src/models/game_rng.dart` (global id stream; `nextId` used at 34 creation sites), `GameRecorder` (`restoreIdStream`, `advanceIdsTo`) | Every new object draws an id from one global stream. UI previews and AI what-ifs also create objects and so also draw ids (for example `flutter_app/lib/ui3d/hud/action_panel_3d.dart:239,396,515`). |
| Old backend | `backend_service/` (Dart, Shelf) | One game in memory, REST API, no lobby, no persistence. A development tool. |
| Web build and stores | `.github/workflows/deploy-pages.yml`, `release-android.yml`, `release-ios.yml` | The app ships as web, Android and iOS. |
| Direct rule calls in the UI | 27 call sites in 12 files of `flutter_app/lib` (`action_panel_3d.dart` 9, `wall_plan.dart` 4, `auto_travel_service.dart` 3, `send_build.dart` 2, `auto_harvest_service.dart` 2, and one each in `march_service.dart`, `auto_explore_service.dart`, `unified_action_panel.dart`, `troop.dart`, `combat_3d.dart`, `border_prompt.dart`, `wall_chain.dart`) | They call mutating rule functions (`MovementRules.moveUnit`, `CombatRules.attack`, `TrainingRules.trainUnit`, `BuildRules.*`, ...) outside the command layer. **Many are read-only what-ifs** (button availability, attack odds, planning, or `AutoStep`s that the auto-harvest runner dispatches later: `auto_harvest_runner.dart:763,900`); some already dispatch (`wall_chain.dart`). Counted by a regular expression on 2026-12-20, **not exhaustive**, **not yet classified** into preview and real write (stage 1). |

**Not verified:** how long a computer player needs to plan a round on a phone; how large the start state JSON is; that native and web produce the same state for a long game with AI and events (the checksum code states "web and native agree", but the rules use doubles and `Random(seed)` in map and event code, and no test in this repository was run for it); how the UI knows which seat is the local one (`GameState.currentPlayerId` exists); the current numbers of the Azure free tiers; that `PathFinder`'s static memo (`path_finder.dart:249`) is harmless during resolution.

### 2.2 Problem

- The game can only be played alone against computer players. There is no way to play with or against other people.
- The existing backend cannot be the base: one game in memory, no lobby, no players, no persistence.
- A new multiplayer game has an empty-room problem. With few players online, a lobby that waits for humans stays empty and the first players leave.
- The owner wants a running cost of zero and the simplest standard solution.

### 2.3 Why now

The central gameplay works and the command layer, recorder and checksums exist, so the protocol is a thin layer over what is there. Making every state write a command is also useful without multiplayer (every action becomes recordable and replayable). The AI is under active development by the owner and others, so the plan **never touches `agents/`** (section 3, C-02).

## 3. Goals, non-goals, constraints and principles

**Goals**

- Play with 2 to 4 players online. Rounds are planned simultaneously and resolved together.
- Running cost zero or close to zero in normal use (free tiers).
- Never an empty lobby: bots fill free seats after 60 seconds.
- Simple, standard, replaceable backend: a new backend means implementing one small HTTP contract.
- Game rules and AI unchanged. The same rules run on every device.

**Non-goals** (explicitly out of scope, so nobody has to ask)

- Live play (rounds in seconds, WebSockets, SignalR).
- Hiding the map from a modified client (anti map-hack). A client knows the whole state.
- Accounts, sign-in with Apple/Google, friends lists, ranking, chat, spectators, push notifications (named in 6.8).
- Server-side rule checking or simulation.
- Changing game balance, the AI or the rules.
- Repairing a desynced game (6.6).
- Labelling single opponents as bots, and any switch for it (D-06).

**Hard constraints**

| ID | Constraint | Source |
|---|---|---|
| C-01 | Running cost is zero in normal operation: free tiers; a hard usage cap protects against surprises. | Owner, 2026-12-20 |
| C-02 | No change in `packages/game_core/lib/src/agents/` and no change of game rules because of multiplayer; `rulesVersion` is not raised by this concept. | The AI is developed in parallel (same constraint as the scenario engine concept) |
| C-03 | Standard solutions only: plain HTTPS/JSON, one managed document database, no custom infrastructure. | Owner, 2026-12-20 ("do not over-engineer") |
| C-04 | No persistent connection between client and server. | Owner, 2026-12-20 ("it is not a live game") |
| C-05 | Web and native must agree on every round checksum. | `game_recorder.dart` (the checksum is a replay contract) |
| C-06 | All clients of one game run the same build compatibility version (rules, codec, protocol). | `rulesVersion`, review finding 6 |

**Guiding principles**

1. **The command is the unit of exchange.** State never crosses the network; only commands, checksums and (as a possible fallback) the start state do.
2. **The server stores and forwards.** It verifies identity, seat, round, size and that every command carries the sender's seat; it never evaluates a rule.
3. **Resolution is a pure function** of (round-start state, batches, seat order). Every client, the tests and the tools call the same function.
4. **Reuse before build.** Executor, codec, recorder hook, checksum, seat list, `playPlayer` and AI order already exist and are used as they are.
5. **One concern, one module.** Protocol and resolution in `game_core`, transport and screens in `flutter_app`, storage and lobby logic in `online_backend`, each behind a small interface.

## 4. Requirements

| ID | Requirement | Priority | Source / decision |
|---|---|---|---|
| R-01 | A player can start a quick match. If no other human has joined 60 s after the first player (owner requirement), the free seats are filled with bot seats. | MUST | D-05 |
| R-02 | Bot seats get a random display name from a name pool. The lobby screen and the store text say that opponents may be computers. | MUST | D-05, D-06 |
| R-03 | All players plan the current round at the same time on a local copy. Planning needs no network. | MUST | D-02 |
| R-04 | "Done" sends one batch with the player's commands of the round. Sending again with the same content is harmless (idempotent). | MUST | D-02, D-03 |
| R-05 | The round closes when every non-eliminated seat has a batch (humans submitted, bots uploaded) or the deadline has passed. A seat without a batch at the deadline plays an empty batch. | MUST | D-21 |
| R-06 | When the round is closed, every client resolves it in seat order rotated by the round number and reports a checksum. A difference is detected and shown. | MUST | D-02, D-13 |
| R-07 | The server accepts a human batch only from the seat's owner, and a bot batch only from a human seat that has already submitted this round. In both cases for the open round, with every command carrying that seat's player id, within the size limit. | MUST | D-04, D-21 |
| R-08 | Batches of a round are not readable by others until the round is closed. | MUST | D-04 |
| R-09 | A seat that misses the deadline plays an empty batch. After 3 missed rounds (proposal) the seat is planned by a bot planner. | SHOULD | D-16 |
| R-10 | A client plans the missing bot batches only after its own batch was accepted; the first accepted upload per bot seat and round wins. | MUST | D-07, D-21 |
| R-11 | A client resumes from its local save and fetches only the rounds it lacks; a client without a save rebuilds the game from the start and replays all rounds. | MUST | D-12, D-20 |
| R-12 | A player is identified by a random id and secret created on the device, plus a display name. | MUST | D-10 |
| R-13 | A lobby only matches clients with the same compatibility version. | MUST | C-06, D-23 |
| R-14 | The round report lists the player's commands that were rejected at resolution. | SHOULD | D-02 |
| R-15 | Every write of the game state in an online game is either a command applied through `executeCommand` or the resolution of a round. Autopilot and end of round are included. | MUST | D-25 |
| R-16 | The checksum post carries the hash, the eliminated seats and the game-over flag; the server acts on them once all human posts agree. | MUST | D-22 |

Non-functional requirements:

| ID | Requirement | Priority |
|---|---|---|
| N-01 | Resolution gives identical results on web and native for a long game with AI and events (same checksum every round). A test proves it before the first release. | MUST |
| N-02 | Server usage stays inside the free tiers for the assumed load (Appendix A); a daily usage cap is set. | MUST |
| N-03 | Batch size limit 64 KB (proposal). | MUST |
| N-04 | Planning, the local game and single-player work fully offline; online play needs the network only to submit, poll and fetch rounds. | MUST |
| N-05 | Bot planning for one round stays below 3 s on a mid-range phone (proposal; to be measured, Q-05). On web, which has no isolates, this blocks the UI and must be measured separately. | SHOULD |
| N-06 | Personal data: only a random install id, a display name and game data are stored (Q-09). | MUST |

## 5. Glossary

| Term | Meaning in this concept |
|---|---|
| Seat | One player slot of a game, with a player id. In an online game every seat is a `Seat.human` with a neutral id (D-19). |
| Seat kind | Server-side label `human` or `bot`: it only says who plans the batch of that seat. |
| Round | One step of the game (`GameState.turn`). All seats plan it, then it is resolved once. |
| Command | One `GameCommand` (move, attack, train, ...). |
| Batch | The list of commands of one seat in one round, plus seat, round and game id. |
| Round-start state | The state at the beginning of a round, the same on every client. |
| Resolution | Applying all batches in resolution order to the round-start state, then `finishRound`. |
| Resolution order | The seats in seat order, rotated by `round % seatCount` (the same rule the AI uses today). |
| Bot planner | The human client that plans and uploads the batch of a bot seat. |
| Id policy | The rule that reseeds the id stream before every command from (game seed, round, seat, position in the batch), D-18. |
| Compatibility version | One number or string for rules version, codec and protocol; a game is pinned to it. |
| Lobby | A game that has not started yet and still has free seats. |
| Lazy evaluation | The server decides time-based things (fill lobby, close round) when a request arrives, not with a timer. |
| Checksum | `GameRecorder.checksum(state)`, the hash of the whole state. |

## 6. The concept

### 6.1 Overview

1. **Identity.** On first start the app creates a random player id and secret (kept in local storage) and asks for a display name. The server learns them at the first join and stores a hash of the secret.
2. **Quick match.** The client asks the server for a lobby. The server returns an open lobby with the same compatibility version or creates one. While in the lobby the client polls the game status every 5 s (proposal).
3. **Fill.** If the lobby is full, the game starts. If it is older than 60 s with free seats, the server fills all free seats with bot seats (names from the pool) and starts the game. The decision is made on whichever poll arrives first, by one conditional write on the game document.
4. **Start state.** Every client builds the start state itself from (seed, seats, settings) with the existing start code (`CirclePlan.custom(seats)`); the checksum of this round-0 state is compared across clients (D-20). If stage 0 shows that web and native build different start states, the fallback is that one client uploads the start state.
5. **Rounds.** Each round: planning (local, offline) → "Done" uploads the batch → the client then plans and uploads the missing bot batches → when every seat has a batch the round closes and the batches are released → every client resolves → every client posts its checksum.
6. **End.** The game ends by the existing game-over rule (`isGameOver`). Clients report it with the checksum post; the server marks the game finished when all human posts agree.

### 6.2 Rules

| Rule | Text |
|---|---|
| Simultaneous planning | During a round every seat can give any number of commands. Commands apply to the local copy at once (preview). Nothing is visible to others. |
| Batch | The commands accepted locally, in the order given. Rejected ones are not in the batch. |
| Submit | "Done" sends the batch. After that the player cannot change it (v1). |
| Close | The round closes when every non-eliminated seat has a batch, or at the deadline (missing batches are empty). |
| Release | The server returns the batches of a round only after it is closed. |
| Resolution order | Seat list rotated left by `round % seatCount`. Each seat's batch runs completely, then the next seat's. |
| Failed commands | A command that fails at resolution (target moved, tile taken, not enough resources, unit dead) is skipped, counted and shown in the round report. This is deterministic, so every client skips the same ones. |
| After the batches | `finishRound` (towers, resources, research, elimination) runs once, with `recordRound: false` and the id stream set for (seed, round, "end"). |
| Ids | Before every command (in preview, in bot planning and in resolution) the id stream is reseeded from (game seed, round, seat, position of the command in the batch) (D-18). |
| Deadline | The server sets the round deadline when the round opens (24 h, proposal). After 3 missed rounds in a row (proposal) a seat is planned by a bot planner. |
| Eliminated seat | Its commands fail (`ActionError.eliminated`) and the round does not wait for it. The server learns eliminations from the checksum posts (D-22). |
| Game state writes | In an online game the only ways to change the game state are `executeCommand` and the round resolution (R-15). |

### 6.3 Numbers and tuning values

| Value | Proposal | Reason |
|---|---|---|
| Wait before bot fill | 60 s (owner requirement) | Owner requirement. |
| Seats in a quick match | 2 (proposal, Q-01) | Smallest meaningful game; 3 and 4 follow after the first tests. |
| Lobby poll interval | 5 s (proposal) | Short wait, small load. |
| In-game poll interval | 30 s while waiting, backing off to 2 min after 5 min, none in the background (proposal) | Cost and battery. |
| Round deadline | 24 h (proposal, Q-02) | Asynchronous play; rounds end early when all submitted. |
| Missed rounds before bot planning | 3 (proposal) | Keeps games from stalling. |
| Batch size limit | 64 KB (proposal) | A round has at most a few hundred commands. |
| Bot level | the app's default level (proposal, Q-03) | Not too strong at the start. |
| Name pool | about 200 names (proposal), no duplicates inside a game | Looks like players. |

### 6.4 User interface and interaction

- **Menu:** one entry "Online game" next to the existing start entries, added in the last pull request (D-27).
- **Lobby screen:** "Searching for players..." with the number of seats and a fixed, always visible notice (copy in Appendix D).
- **Planning:** the normal game screen. Every way to end the round (HUD button, Enter key, autopilot) calls one seam that submits the batch instead of running the local round (D-25). The label becomes "Done". After it the screen shows "Waiting for N players" with who is done (names only).
- **Round report:** the existing report (`ui3d/hud/round_report.dart`) after resolution, plus a section "Orders that failed" with a one-line reason each (R-14).
- **Out-of-sync:** if the checksums differ the game is shown as "out of sync" and ended for everyone (6.6). No repair in v1.
- **Store text and rules page:** the same sentence as the lobby notice.

### 6.5 Computer players and AI behaviour

- The AI code is used as it is. In an online game every seat is a `Seat.human` with a neutral id (D-19), so the local orchestrator never runs a bot, and the rules treat all seats alike (no `isAI` differences). Known effects, checked on 2026-12-20 in `rules/tech_trade_rules.dart` and `rules/event_rules.dart`: two bots trade technologies under the longer human window instead of the computer window, and the sword event can hit a bot seat. `agents/rule_based/tactics.dart` counts computer players with `isAI` and treats the other seats as human. "Bot" only means that a human client plans the seat.
- **Planning a bot batch:** the planner calls the existing `TurnOrchestrator.playPlayer(state, seatId, profile:)` on the round-start state with the id policy active, and collects the commands as they are applied (a bot batch is the commands an agent gave, as the recorder already stores them).
- **Difference to single player:** in single player the AI plays after the human and sees the human's moves. Online it plans on the round-start state, like every other seat.
- The agent keeps memory between rounds on the device that planned. If a different device plans the next round the agent starts with fresh memory and plays on from the current state (changing a profile does the same today).
- Display: a bot seat looks like a player (name from the pool). No per-opponent mark (D-06).

### 6.6 Special cases and edge cases

| Case | Behaviour |
|---|---|
| A human joins at second 59 | Join and fill are conditional writes on the same game document; only one wins. The loser is placed in a new lobby. |
| Player closes the app before "Done" | Pending commands are saved locally and restored on the next start of the same round. |
| Two uploads for the same seat and round | Same canonical hash: accepted (idempotent). Different content: rejected, the first wins. |
| Two clients plan the same bot batch | The first accepted upload wins; the other is dropped. |
| All human seats are eliminated | The game ends when the posts report it (D-22). |
| Client has a different compatibility version than the game | The client is told to update (or that the game cannot be continued). A release that changes the version ends running games (D-23). |
| Clock of the phone is wrong | Deadlines use server time only. |
| A command refers to an id created by an earlier command of the same batch | Works because of the id policy (D-18). If the earlier command failed at resolution the dependent command fails too. |
| Network lost while submitting | The client retries; the upload is idempotent. |
| Checksums differ | The server records the difference; clients show "out of sync" and the game ends. Reloading the server log would replay the same batches and reach the same state, so it does not repair anything. |
| Autopilot and auto-services | Autopilot "full" mode and every auto-service must produce their commands through `executeCommand` (R-15), so they land in the batch. Until they do, they are disabled in online games (stage 1). |
| Web | Web has no isolates; bot planning runs on the UI thread and is measured in stage 0. |

### 6.7 Comparison matrix

| | Today (single player) | With this concept |
|---|---|---|
| Opponents | Computer players only | Humans, with bots filling empty seats |
| Who acts when | The human acts, then the computer players, then the round ends | All seats plan at once; batches run in rotating seat order; then the round ends |
| First-strike advantage | Always the human | Rotates with the round number |
| Where the AI runs | The same device, after the human | A human player's device, on the round-start state, result shared as commands |
| Bot seat type | `Seat.ai` (`isAI` rules apply) | `Seat.human` with neutral id (no `isAI` differences) |
| Network | None | HTTPS requests only to submit, poll and fetch |
| Server | Optional old dev server | Serverless functions plus a free document database |
| Source of truth | The local state | The seed, the seats and the ordered batches |

### 6.8 Future scope (named, not forgotten)

- Push notification "your round is ready" (Firebase Cloud Messaging is free).
- Sequential turns as an option (the same batch protocol serves it).
- Checkpoints: a client uploads a state snapshot every N rounds so new devices do not replay the whole game, and a desynced game could be repaired from one.
- Private lobbies with a code, and friends.
- Ranking and results (only games with human seats).
- Phase-ordered resolution (economy, then movement, then attacks) for a fairer first strike.
- Server-side checking of batches by running `game_core` (Dart container).
- Sign-in with Apple/Google to restore an identity on a new device.
- Removing the bot fill by an app update when enough players exist (owner plan).

### 6.9 How to extend it later

- **A new command type:** add it to `game_command.dart`, `command_codec.dart` and the executor as for single player. Nothing in the online code changes, because batches carry the codec's JSON.
- **A new backend:** implement the contract of section 11.3 (`OnlineApi` in the app, the same HTTP endpoints elsewhere). The app talks only to `OnlineApi`.
- **A new storage:** implement the domain-shaped `GameStore` interface of the backend (section 11.1).
- **More seats or other scenarios:** the seat list and `CirclePlan` already take them; the lobby only needs a bigger seat count.

## 7. Visuals: mockups and screenshots

Not applicable yet: no screens are built. The lobby, waiting and report additions reuse the existing style and are designed in stage 4 (section 16). Section 12 holds the diagrams.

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

The plan changes only by new decision rows: a finding that contradicts a row is recorded as a new row that supersedes it, never by editing the old one. Status values: Decided (the owner confirmed it explicitly), Proposed (suggested, not yet confirmed), Superseded by D-NN.

| ID | Date | Decision | Rationale | Status |
|---|---|---|---|---|
| D-01 | 2026-12-20 | Online play is asynchronous and round based. No live connection. | The game is turn based; live infrastructure costs money and effort. | Decided |
| D-02 | 2026-12-20 | All seats plan simultaneously; when all are done the batches are applied in player order. | Nobody waits for a turn. | Decided |
| D-03 | 2026-12-20 | The batch of commands is exchanged, not the state or a state difference. | Small payload (estimate, not measured); replayable; fits the recorder; no state forging. | Proposed |
| D-04 | 2026-12-20 | The server knows no rules. It checks identity, seat, round, size and that each command's `playerId` equals the seat, and withholds batches until the round closes. | Keeps the backend tiny and replaceable; the rules reject illegal commands on every client. | Proposed |
| D-05 | 2026-12-20 | After 60 s alone in a lobby the free seats are filled with bot seats with random names. | Avoids an empty game while the player base is small. | Decided |
| D-06 | 2026-12-20 | Disclosure by a general notice on the lobby screen and in the store text; no mark on single opponents and no switch for it. The bot fill is removed by an app update one day. | Owner: a switch would be over-engineered. The risk is recorded as K-02. | Decided |
| D-07 | 2026-12-20 | A human client plans the bot batch and uploads it; first write wins. | No server compute; no need for the AI to be deterministic across devices. | Proposed |
| D-08 | 2026-12-20 | Backend: Azure Functions (TypeScript, HTTP triggers) and Cosmos DB free tier. | Owner asked for free Azure Functions; both have a permanent free tier (figures to be verified, Q-06). Details in D-26. | Proposed |
| D-09 | 2026-12-20 | The client polls. No SignalR, WebSocket or push in v1. | Rounds last hours; polling is simple. | Proposed |
| D-10 | 2026-12-20 | Anonymous identity: random id and secret per install; the server stores a hash of the secret at the first join. | No account system and no register endpoint needed. | Proposed |
| D-11 | 2026-12-20 | Ids of new objects come from a stream derived from (game seed, round, seat) restarted per batch. | Preview and resolution give equal ids. | Superseded by D-18 |
| D-12 | 2026-12-20 | The start state is built by the first client that sees the running game and uploaded; first write wins. | Reuses the recorder's start line. | Superseded by D-20 |
| D-13 | 2026-12-20 | Each client posts `GameRecorder.checksum` per round; the server records differences. | Reuses the existing replay contract. | Proposed |
| D-14 | 2026-12-20 | Resolution is one pure function `RoundResolver.resolve` in `game_core`, used by the client, the tests and the tools. | One implementation of the one rule that must never differ. | Proposed |
| D-15 | 2026-12-20 | A new folder `online_backend/`; the old `backend_service/` is not touched. | Different language and purpose. | Proposed |
| D-16 | 2026-12-20 | A seat that misses the deadline plays an empty batch; after 3 misses in a row it is planned by a bot planner. | Games do not stall. | Proposed |
| D-17 | 2026-12-20 | The server decides time-based things by lazy evaluation when requests arrive; no timers. | Less to build and run. | Proposed |
| D-18 | 2026-12-20 | The id stream is reseeded before **every** command from (game seed, round, seat, position of the command in the batch). The hook sits at `executeCommand` level, so preview, bot planning and resolution all use it. Resolution sets the stream for (seed, round, "end") before `finishRound`. | Review finding 1: UI what-ifs and AI what-ifs draw ids between commands, so a per-batch restart does not give equal ids. The recorder's counter `'i'` was the alternative (A-15). | Proposed |
| D-19 | 2026-12-20 | In an online game every seat is a `Seat.human` with a neutral id. "Bot" is only the server's seat kind and decides who plans the batch. The planner uses `TurnOrchestrator.playPlayer`. | Review finding 8: `isAI` changes rules (tech trade, events) and `endTurnAsync` would run the local AI; a bot-planned seat then needs no state change. Slightly changes how bots are treated by the rules (tech-trade window between two computer players, the sword event); the owner confirmed it on 2026-12-20 (Q-11). | Decided |
| D-20 | 2026-12-20 | Every client builds the start state from (seed, seats, settings) with the existing start code; a round-0 checksum is compared. Uploading the start state is the fallback if stage 0 shows a difference between web and native. | Removes the start endpoints and the first-write race. | Proposed |
| D-21 | 2026-12-20 | The round closes when every non-eliminated seat (bots included) has a batch, or at the deadline (missing batches are empty). A client plans missing bot batches only after its own batch was accepted; the server accepts a bot batch only from a human seat that already submitted. | Review finding 5: no bot gets an empty batch by a race, and the planner gets no look at the bot's orders before committing its own. | Proposed |
| D-22 | 2026-12-20 | The checksum post carries `{hash, eliminated[], gameOver}`; the server acts on it once all human posts of the round agree. | Review finding 4: the server needs eliminations and game over without knowing rules. | Proposed |
| D-23 | 2026-12-20 | A game is pinned to a compatibility version (rules version, codec, protocol). A release that changes it ends running games of the old version; old clients are told so. | Review finding 6: the app contains only one rules version. | Proposed |
| D-24 | 2026-12-20 | Orders are collected at the `executeCommand` level by one observer mechanism shared with `GameRecorder`, not by a second hook in `dispatch`. | Review finding 3 and 12: DRY, and it also catches commands from the bot planner. | Proposed |
| D-25 | 2026-12-20 | Every way to end a round and to let a side play (HUD, Enter key, autopilot, `playSide`, `endTurnAsync`) goes through one seam that, in an online game, submits the batch instead of running the local round. The app recording is switched off in online games. | Review finding 3. | Proposed |
| D-26 | 2026-12-20 | Storage layout: one Cosmos container with a `type` field and partition key `gameId` (documents `game` and `batch`); lobbies are found by a query on `status`; no separate lobby index; the checksum post is stored in the seat's batch document. The Functions app has a daily usage quota as hard cap. | Review finding 7: one container fits the free throughput; a single document makes join and fill atomic. | Proposed |
| D-27 | 2026-12-20 | No feature flag; the menu entry is added with the last pull request. | Owner: keep it simple. | Decided |
| D-28 | 2026-12-20 | The resolution order is the seat list rotated by `round % seatCount` (the rule the AI uses today). | Owner said "in player order"; the rotation removes the permanent first-strike advantage of one seat. | Proposed |
| D-29 | 2026-12-20 | A desync ends the game (no repair) in v1. | Review finding 10: reloading the log reaches the same state. | Proposed |

## 10. Alternatives considered

| ID | Alternative | Why it was considered | Why it was not chosen |
|---|---|---|---|
| A-01 | Live lockstep: every command sent at once with a sequence number, via SignalR/WebSocket | Feels live | The game is not live; needs a connection service; more cost and failure cases. |
| A-02 | Send the resulting state or a difference after each player's turn | Simple idea, no replay | Probably large late in the game (estimate, not measured), the server cannot check anything, no replays. |
| A-03 | Sequential turns (one player at a time) | No conflicts, no preview rewind | Players wait for each other. Named in 6.8: the same batch protocol serves it. |
| A-04 | Server runs `game_core` (Dart container or Functions custom handler) and is authoritative | Cheat protection, hidden map | Not free, more code, more operations. Named in 6.8. |
| A-05 | Cloudflare Workers with D1 or Durable Objects | Free tier, no cold starts | Owner asked for Azure. The protocol is the contract, so a move later is possible. |
| A-06 | Firebase (Firestore, Auth) | Live listeners and auth built in | Vendor lock-in; live features are not needed. |
| A-07 | Every client runs the bot AI deterministically | No planner needed | The agent keeps memory; any small difference desyncs the game. |
| A-08 | Bot AI on the server | Always available | Costs compute; needs Dart on the server. |
| A-09 | Timer functions for lobby fill and round close | Works with nobody polling | 43,200 timer runs per month for no benefit; lazy evaluation is enough. |
| A-10 | A configuration flag to mark individual opponents as computers | Policy safety | Rejected by the owner as over-engineered (D-06). |
| A-11 | Accounts with Apple/Google sign-in | Identity on many devices | Not needed to start; named in 6.8. |
| A-12 | Deploy the existing Dart `backend_service` as a container | One language | Not free; it is a single-game development server. |
| A-13 | Peer to peer (WebRTC) | No server | Needs a signalling server anyway; players are rarely online together. |
| A-14 | Phase-ordered resolution from the start | Fairer first strike | More rules to define; rotating order is enough for v1 (6.8). |
| A-15 | Keep the recorder's per-command id counter `'i'` in each command instead of reseeding | Reuses the replay logic | Needs the counter stored and transmitted with every command; reseeding needs no extra data (D-18). Still open to switch if stage 2 finds a problem. |
| A-16 | Table Storage in the Functions' own storage account instead of Cosmos DB | One service less, ETag support, cents per month | Not free in the strict sense; Cosmos free tier also gives queries. Kept as the fallback if the Cosmos free tier is not available (Q-06). |
| A-17 | Seats as `Seat.ai` for bots | Matches today's start code | `isAI` changes rules, bot takeover of a human seat needs a state change, and the local AI would run (D-19). |
| A-18 | Upload the start state from one client | No dependence on identical generation on all devices | More endpoints and a race; kept as fallback (D-20). |

## 11. Software architecture

### 11.1 Components and responsibilities

| Module | New or changed | Responsibility | Depends on |
|---|---|---|---|
| `packages/game_core/lib/src/multiplayer/round_batch.dart` | new | `RoundBatch` (gameId, round, seat, commands) and JSON via `CommandCodec`; canonical hash for idempotency. | `commands/` |
| `.../multiplayer/command_id_policy.dart` | new | The id policy (D-18): reseeds the id stream before each command; set by the app in online games. | `GameRng` |
| `.../multiplayer/round_resolver.dart` | new | `RoundResolver.resolve(roundStartState, batches, order)` → `ResolvedRound` (new state, rejected commands, checksum). Pure; `finishRound(recordRound: false)`. | `commands/`, `TurnService.finishRound` |
| `.../multiplayer/bot_planner.dart` | new | Runs `TurnOrchestrator.playPlayer` for a seat on a state and returns the commands applied. | `agents/` (read only) |
| `.../commands/command_executor.dart` | changed (small) | Notifies a list of command observers (today only `GameRecorder.active`) and calls the id policy before applying a command. | none |
| `flutter_app/lib/services/online/online_api.dart` | new | Abstract `OnlineApi` and `HttpOnlineApi` (`package:http`, already a dependency). The only code that knows URLs. | none |
| `.../services/online/online_session.dart` | new | Identity, polling, retry and back-off. Talks to `OnlineApi`. | `OnlineApi`, `IdentityStore` |
| `.../services/online/identity_store.dart` | new | Install id, secret, display name (`shared_preferences`, already a dependency). | none |
| `.../services/online/online_game_controller.dart` | new | State machine of 12.4: lobby, planning, submitted, waiting, bot planning, resolving, finished, out of sync. Owns the round-start snapshot and the pending orders; calls the resolver. | `OnlineSession`, `game_core/multiplayer` |
| `flutter_app/lib/screens/online/` | new | Lobby, waiting and report additions. | controller |
| End-of-round seam | changed | `GameActionService.endTurnAsync`/`playSide` call the controller in an online game (D-25). | controller |
| Writers of the game state (audit) | changed | Every place that calls `updateState` outside `dispatch` or the resolver is routed through `executeCommand` or disabled online (stage 1). | `dispatch` |
| `online_backend/src/domain/` | new | Pure TypeScript: join/fill logic, round close logic, validation. No Azure imports. | `GameStore` |
| `online_backend/src/store/` | new | `GameStore` interface, domain-shaped (`loadGame`, `saveGame(etag)`, `putBatchIfAbsent`, `findOpenLobby`); `CosmosGameStore`; `MemoryGameStore` that implements the same ETag semantics so race tests mean something. | none |
| `online_backend/src/functions/` | new | One thin HTTP handler per endpoint: parse, call domain, return JSON. | domain |

Ownership: the server owns lobbies, seats, batches, checksum posts and deadlines. The client owns the game state, which is derived and never uploaded (fallback aside).

### 11.2 Data model and persistence

**Server** (one Cosmos DB container, JSON documents, partition key `gameId`, D-26):

| Document | Fields |
|---|---|
| `game` | `id`, `type`, `status` (`lobby`, `running`, `finished`, `desynced`), `compat`, `settings` (including the seed), `createdAt`, `round`, `roundDeadline`, `seats[]` with `{seat, kind: human or bot, playerId, secretHash, name, missed, eliminated}`. |
| `batch` | `id = gameId:round:seat`, `commands[]`, `canonicalHash`, `receivedAt`, and once posted `hash`, `eliminated[]`, `gameOver`. |

Lobbies are found by a query on `status = lobby` and `compat`. Join, fill, round close and "first write wins" are conditional writes (ETag) on a single document, so they are atomic.

**Client:** the existing saved game (`SaveGameService`), plus `OnlineGameRef {gameId, seat, secret, lastResolvedRound}` and the pending orders of the open round. Old saves are unaffected.

**Deliberately not stored:** full states on the server, accounts, AI memory, chat.

### 11.3 Interfaces and commands

No new `GameCommand`. HTTP contract (JSON over HTTPS; headers `X-Player-Id`, `Authorization` with the secret, `X-Api-Version: 1`):

| Endpoint | Purpose | Notes |
|---|---|---|
| `POST /api/lobby/join` | `{name, compat}` → `{gameId, seat}` | Finds or creates a lobby; the first join stores the secret hash. |
| `GET /api/games/{id}` | Status | Returns status, seats (names, kind, submitted flag), round, deadline, seed. Honours `If-None-Match` (304). Evaluates lazily: fills the lobby after 60 s, closes the round when due. |
| `PUT /api/games/{id}/rounds/{n}/batch/{seat}` | Submit a batch | Rules in R-07. Idempotent for the same canonical hash. |
| `GET /api/games/{id}/rounds/{n}/batches` | All batches of a closed round | 403 until closed. |
| `PUT /api/games/{id}/rounds/{n}/check/{seat}` | Post `{hash, eliminated[], gameOver}` | Stored in the seat's batch document (R-16). |

Server checks on a batch: sender matches the rule of R-07, round equals the open round, size ≤ 64 KB (proposal), every command has `playerId` equal to the seat's player id, JSON parses. Anything else is a 4xx with a short code. A daily usage quota on the Functions app is the hard cost cap; there is no further rate limit in v1 (K-13).

Entry points that must change in the app: the end-of-round seam, autopilot, every writer of the game state found by the audit, and the start flow (new menu entry).

### 11.4 Determinism, performance and platform constraints

- **Resolution** uses `executeCommand` and `finishRound`, both existing and pure. The statics `GameRng`, `GameRecorder.active` and `PathFinder`'s memo (`path_finder.dart:249`) are process-wide: one game is resolved at a time per isolate, resolution calls `finishRound` with `recordRound: false`, and a test asserts that the recorder is not active and the memo is off (or harmless) during resolution.
- **Ids:** the id policy (D-18) reseeds before each command and before `finishRound`. A test compares preview, bot planning and resolution for equal ids including UI what-ifs and agent runs.
- **Web vs native:** the checksum code is written to give equal results (`_fnv`), but the rules use doubles and `Random(seed)` in map and event code. Stage 0 runs a long game with AI and events on both and compares every round checksum (N-01).
- **Bot planning time** is unknown and measured in stage 0 (on web it blocks the UI thread).
- **Polling load:** see Appendix A. Poll only while the screen is visible, with back-off and conditional requests.
- **Memory:** the client keeps the round-start state and the live state (two states).

### 11.5 Architecture decision records (ADR)

#### ADR-001: Exchange command batches and resolve with one pure function

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** Players plan at the same time on a copy; the result must be identical everywhere; the server must stay trivial.
- **Decision:** A batch is the list of commands of one seat and round (JSON via `CommandCodec`). `RoundResolver.resolve` applies batches in rotated seat order, then `finishRound`. Ids follow the id policy.
- **Consequences:** Small payloads, replays for free, the same code in app, tests and tools. Requires that every state write is a command (stage 1) and equal arithmetic on web and native (N-01).
- **Alternatives:** A-01, A-02, A-03, A-15 (section 10).

#### ADR-002: Store-and-forward serverless backend with lazy evaluation

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** Zero running cost, no operations, no rules on the server.
- **Decision:** Azure Functions HTTP triggers over a domain-shaped `GameStore` on one Cosmos DB container (free tier). Time-based decisions happen when a request arrives. Domain logic is pure and has no Azure imports.
- **Consequences:** Nothing runs when nobody plays. A round whose players are all offline closes at the next request. Moving to another provider means new handlers and a new store.
- **Alternatives:** A-04, A-05, A-06, A-09, A-12, A-16.

#### ADR-003: Bots are planned by a human client and are ordinary seats

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** The agent has memory; the server must not compute; `isAI` changes rules.
- **Decision:** Online seats are `Seat.human`; the server's seat kind says who plans. After its own batch was accepted a client plans missing bot batches with `playPlayer` and uploads them; the first accepted upload wins.
- **Consequences:** No AI determinism across devices; no state change for takeover; extra CPU on one device; duplicate planning possible but harmless.
- **Alternatives:** A-07, A-08, A-17.

#### ADR-004: Anonymous identity

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** No accounts; the server must still know who may submit for a seat.
- **Decision:** Random id and secret per install; the server keeps a hash of the secret.
- **Consequences:** A lost install loses its running games; sign-in can be added later (6.8).
- **Alternatives:** A-11.

## 12. UML and other diagrams

### 12.1 Overview (block diagram)

```mermaid
flowchart LR
    subgraph Client["Flutter app (every player)"]
        UI[Screens]
        OGC[OnlineGameController]
        OS[OnlineSession]
        CORE["game_core: executeCommand, id policy, RoundResolver, bot planner"]
        SAVE[("Local save and pending orders")]
    end
    subgraph Cloud["Azure (free tier)"]
        API["Azure Functions: HTTP handlers"]
        DOM["Domain logic: lobby, rounds, validation"]
        DB[("Cosmos DB free tier, one container")]
    end
    UI --> OGC
    OGC --> OS
    OGC --> CORE
    OGC --> SAVE
    OS -- "HTTPS JSON: batches, status, checksums" --> API
    API --> DOM
    DOM --> DB
```

*Caption: the app talks to the server only through `OnlineSession`; the server never sees a rule.*

### 12.2 Structure (class diagram)

```mermaid
classDiagram
    class RoundBatch {
        +String gameId
        +int round
        +String seat
        +List~GameCommand~ commands
        +toJson()
        +canonicalHash()
    }
    class CommandIdPolicy {
        +seedFor(seed, round, seat, index)
    }
    class RoundResolver {
        +resolve(state, batches, order) ResolvedRound
        +order(seats, round) List~String~
    }
    class ResolvedRound {
        +GameState state
        +List~RejectedCommand~ rejected
        +int checksum
    }
    class BotPlanner {
        +plan(state, seat, profile) List~GameCommand~
    }
    class OnlineApi {
        <<interface>>
        +join(name, compat)
        +status(gameId)
        +putBatch(gameId, round, seat, batch)
        +getBatches(gameId, round)
        +putCheck(gameId, round, seat, check)
    }
    class HttpOnlineApi
    class OnlineSession {
        +poll()
        +retry()
    }
    class IdentityStore
    class OnlineGameController {
        +submit()
        +planBots()
        +resolveRound()
    }
    class GameStore {
        <<interface>>
        +loadGame(id)
        +saveGame(game, etag)
        +putBatchIfAbsent(batch)
        +findOpenLobby(compat)
    }
    class CosmosGameStore
    class MemoryGameStore
    class LobbyDomain {
        +join()
        +fillIfDue()
        +closeIfDue()
    }
    OnlineApi <|.. HttpOnlineApi
    OnlineSession --> OnlineApi
    OnlineSession --> IdentityStore
    OnlineGameController --> OnlineSession
    OnlineGameController --> RoundResolver
    OnlineGameController --> BotPlanner
    RoundResolver --> RoundBatch
    RoundResolver --> CommandIdPolicy
    RoundResolver --> ResolvedRound
    BotPlanner --> CommandIdPolicy
    LobbyDomain --> GameStore
    GameStore <|.. CosmosGameStore
    GameStore <|.. MemoryGameStore
```

*Caption: top, `game_core`; middle, the app; bottom, the backend domain and its storage behind an interface.*

### 12.3 Behaviour (sequence diagrams)

**Lobby and bot fill**

```mermaid
sequenceDiagram
    participant P as Player client
    participant S as API
    participant D as GameStore
    P->>S: POST /lobby/join
    S->>D: find open lobby or create
    S-->>P: gameId and seat
    loop every 5 s while in the lobby
        P->>S: GET /games/id
        S->>D: read game
        alt lobby older than 60 s and seats free
            S->>D: fill free seats with bot seats (conditional write)
        end
        S-->>P: status, seats and seed
    end
    Note over P: status running, build start state from seed and seats
    P->>P: compare round-0 checksum
```

**One round**

```mermaid
sequenceDiagram
    participant A as Client A
    participant B as Client B (plans the bot)
    participant S as API
    Note over A,B: round N, all plan locally
    A->>A: commands applied to local copy
    A->>S: PUT batch seat A
    B->>B: commands applied to local copy
    B->>S: PUT batch seat B
    B->>B: plans bot seat on round-start state
    B->>S: PUT batch bot seat
    S->>S: every seat has a batch, close round
    loop poll
        A->>S: GET /games/id
        S-->>A: round closed
    end
    A->>S: GET batches
    S-->>A: all batches
    A->>A: reset to round-start, resolve in order, finishRound
    A->>S: PUT check (hash, eliminated, gameOver)
    B->>S: GET batches then PUT check
    Note over A,B: round N plus 1 opens
```

**After losing the local save (same install)**

```mermaid
sequenceDiagram
    participant C as Client without local save
    participant S as API
    C->>S: GET /games/id
    S-->>C: seed, seats, round
    C->>C: build start state, check round-0 checksum
    loop each closed round
        C->>S: GET batches of round
        S-->>C: batches
        C->>C: resolve round, compare with posted checksum
    end
    Note over C: now at the open round, plans as usual
```

### 12.4 Life cycle (state diagram)

```mermaid
stateDiagram-v2
    [*] --> Lobby
    Lobby --> Running: seats full or bot fill
    Running --> Running: round closed
    Running --> Finished: game over reported
    Running --> Desynced: checksums differ
    Finished --> [*]
    Desynced --> [*]
```

*Caption: the game on the server.*

```mermaid
stateDiagram-v2
    [*] --> Lobby
    Lobby --> Planning: game running
    Planning --> Submitted: Done
    Submitted --> BotPlanning: own batch accepted
    BotPlanning --> Waiting: bot batches uploaded or none needed
    Waiting --> Resolving: round closed
    Resolving --> Planning: next round
    Resolving --> Finished: game over
    Resolving --> OutOfSync: checksums differ
    Planning --> Planning: app restart restores pending orders
    Finished --> [*]
    OutOfSync --> [*]
```

*Caption: the client's round state (`OnlineGameController`).*

### 12.5 Logic (flowchart)

```mermaid
flowchart TD
    Req[Request GET game status] --> L{status lobby?}
    L -->|yes| Full{seats full?}
    Full -->|yes| Start[write: status running]
    Full -->|no| Old{older than 60 s?}
    Old -->|yes| Fill[write: fill free seats with bots, status running]
    Old -->|no| Ret
    L -->|no| R{running and round open?}
    R -->|no| Ret[return status, no write]
    R -->|yes| All{every non-eliminated seat has a batch?}
    All -->|yes| Close[write: close round, release batches]
    All -->|no| Late{deadline passed?}
    Late -->|yes| Miss["write: empty batch for missing seats, count misses, close round"]
    Late -->|no| Ret
    Start --> Ret
    Fill --> Ret
    Close --> Ret
    Miss --> Ret
```

*Caption: the whole time-based behaviour of the server; every branch that changes state is one conditional write on the game document. A game over or a desync is recorded when the checksum posts arrive (not shown).*

## 13. Impact analysis

| Area | Impact | Action needed |
|---|---|---|
| Game rules (`packages/game_core`) | None. New module `multiplayer/`, one small change in `executeCommand` (observers, id policy). | Stage 2. |
| Computer players / AI | Not changed. A bot seat runs the existing agent via `playPlayer`; online seats are `Seat.human`, so `isAI` rules do not apply to them. | None in `agents/`. Decided by the owner (D-19). |
| Saves and migration | New optional `OnlineGameRef`; old saves unaffected. | Stage 4. |
| Replays, commands, determinism | Every state write must be a command; id policy; web/native equality. | Stage 0, 1, 2. |
| Backend / multiplayer | New `online_backend/`; old `backend_service/` untouched. | Stage 3. |
| UI and rendering | End-of-round seam, autopilot and auto-services audited; new lobby and waiting screens, "Done" button, report section. | Stage 1 and 4. |
| Balance | Rotating order changes who strikes first in a round; bots are treated like humans by the rules. | Observe in tests (17). |
| Performance | Bot planning on a phone (and on the web UI thread); polling. | Measure in stage 0. |
| Documentation and tests | New concept README row, protocol tests, simulation tool. | Stage 2, 3. |
| Legal / stores (row added to the template table) | Notice about computer opponents; privacy text for the stored id and name. | Stage 5 (Q-09). |

## 14. Risks and mitigations

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| K-01 | Web and native give different results, games desync | Medium | High | Stage 0 test with a long game, AI and events (N-01); checksum per round; the game ends honestly when it happens. |
| K-02 | Players think they play humans while they play bots; trust or store-policy problems | Medium | Medium | Notice on the lobby screen and in the store text (D-06); remove the bot fill later; revisit if complaints come. |
| K-03 | A state write bypasses `executeCommand` (autopilot, auto-services, end of round) and is missing from the batch | High | High | Stage 1 audit of all writers; a record-and-replay test of UI-driven sessions (replay checksums must match); checksum per round catches the rest. |
| K-04 | Bot planning is slow on weak phones and blocks the UI on the web | Medium | Medium | Measure in stage 0; isolate on native; on web plan in small steps (the orchestrator already yields between players). |
| K-05 | Free tiers change or need a payment card; Functions needs a storage account (cents) | Medium | Medium | Daily usage cap, `GameStore` and handlers are small; fallbacks A-05, A-16; verify in stage 0 (Q-06). |
| K-06 | A modified client reads the whole map (no hidden information) | High | Low for friends, higher for public | Accepted non-goal; server-side simulation is future scope (A-04). |
| K-07 | A modified client sends commands for another seat | Medium | High | Server checks `playerId == seat` on every command (R-07). |
| K-08 | Abandoned games fill the database | Medium | Low | Games without any human batch for 30 days (proposal) are deleted when a request touches them. |
| K-09 | A rules release ends running games (D-23) and games last months | High | Medium | State it plainly in the release notes; pin per game; consider a shorter deadline (Q-02). |
| K-10 | The preview differs from the real result and confuses players | High | Low | Round report with failed orders (R-14); wording in the UI. |
| K-11 | Polling exceeds the free request quota | Medium | Low | Back-off, conditional requests, no polling in background, estimates and a cap (Appendix A); exceeding the grant costs cents (to verify). |
| K-12 | Player names are offensive | Medium | Low | Length limit and a simple word filter (Q-09). |
| K-13 | Abuse of the join endpoint uses up the free grant | Low | Medium | Daily usage cap; rate limiting deferred until it happens. |
| K-14 | Treating bot seats as `Seat.human` changes bot behaviour in tech trade and events | Medium | Low | Accepted by the owner (D-19, Q-11); covered by tests; documented in 6.5. |

## 15. Open questions

| ID | Question | Options | Recommendation | Needed by | Status |
|---|---|---|---|---|---|
| Q-01 | How many seats does a quick match have? | 2 / 4 / chosen by the player | 2 first | Stage 3 | Open |
| Q-02 | Round deadline | 1 h / 24 h / chosen per game | Decide with Q-10 and K-09; 24 h is the default proposal | Stage 3 | Open |
| Q-03 | Bot difficulty | Easy / Medium / adapted to the player | Default level | Stage 4 | Open |
| Q-04 | Do web and native build the same start state from the seed (D-20)? | Yes / no (then upload fallback) | Test in stage 0 | Stage 0 | Open |
| Q-05 | Bot planning time on a mid-range phone and on web | n/a | Measure | Stage 0 | Open |
| Q-06 | Current Azure free-tier limits, card requirement, Flex Consumption vs Consumption | n/a | Verify on the official pricing pages | Stage 0 | Open |
| Q-07 | Which writers of the game state skip `executeCommand` (autopilot `playSide`, auto-services, others)? | Route through commands / disable online | Audit in stage 1 | Stage 1 | Open |
| Q-08 | How does the UI learn the local seat? | `currentPlayerId` / new field | Check in stage 1 | Stage 1 | Open |
| Q-09 | Privacy (stored id and name), name filter, data deletion | Minimal text and delete-on-request | Decide before store release | Stage 5 | Open |
| Q-10 | What happens to running games when the compatibility version changes | End them (D-23) / keep old rules builds | End them | Stage 3 | Open |
| Q-11 | Does the owner accept that online bots are ordinary `Seat.human` seats for the rules (D-19)? | Yes / keep `Seat.ai` with a state change for takeover | Yes | Before stage 2 | Closed: yes, all online seats are `Seat.human` (D-19, 2026-12-20) |

## 16. Implementation plan

| Stage | Scope | Exit criteria | Must not change | Depends on |
|---|---|---|---|---|
| 0 | Spikes and measurements: long game with AI and events resolved on web and native with equal checksums every round; start state from the seed on web and native; bot planning time at rounds 50/100/200 with 2 to 4 bots, native and web; free-tier figures | Written results in section 21; Q-04, Q-05, Q-06 answered | Any behaviour | none |
| 1 | Classify the 27 direct rule calls into preview and real write; audit every writer of the game state (`updateState`, `playSide`, `nextTurnAsync`, auto-services, autopilot) and route real writes through `executeCommand` or disable them online; add a test that plays a UI-driven session with the recorder on and replays it with all checksums equal | `dart test` and `flutter test` green; existing recordings replay with all checksums equal; Q-07 and Q-08 answered | Game behaviour, AI, `rulesVersion` | none |
| 2 | `game_core/lib/src/multiplayer/` (batch, id policy, resolver, bot planner), the observer change in `executeCommand`, and a simulation tool that plays N clients against a `MemoryGameStore` | Two simulated clients and a bot reach equal checksums over 100 rounds; preview, bot planning and resolution give equal ids; resolver equals the recorder replay for the same commands | `agents/`, rules | 1 |
| 3 | `online_backend/` (domain, `MemoryGameStore`, handlers, `CosmosGameStore`), contract tests, local run, usage cap | Contract tests green against `MemoryGameStore`; deployed to a test subscription; Q-01, Q-02, Q-10 decided | the app | 0 |
| 4 | App: identity, `OnlineApi`, `OnlineSession`, `OnlineGameController`, end-of-round seam, lobby/waiting/report screens, notice text, menu entry | Two phones (one web, one native) play a full game through the deployed backend; resume works | single-player flows | 1, 2, 3 |
| 5 | Release: usage cap check, privacy text, store text, closed test with friends | Closed test of at least 5 games without a desync | | 4 |

**Approval gate.** Nothing is built before an explicit "Go". Record it here: `Not approved yet`.

**Slicing into pull requests** (each small and behaviour preserving until stage 4):

1. Stage 0 spike results (documentation plus the tests).
2. Stage 1 classification (documentation) and then the fixes in several pull requests by file group: action panel, combat and troops, wall plan, auto services, autopilot.
3. Observer and id policy in `executeCommand` (behaviour preserving when no policy is set).
4. `RoundBatch`, `RoundResolver`, `BotPlanner` and tests.
5. Simulation tool.
6. Backend domain with `MemoryGameStore` and contract tests.
7. Functions handlers and `CosmosGameStore`.
8. App client and screens; the menu entry in the last pull request.

Feature flags and compatibility: no feature flag (D-27). The protocol carries the compatibility version (D-23), so clients cannot join games of another version.

Rollback: the backend is redeployed from the previous commit; online data is disposable. The app is rolled back by an update; single-player is unaffected.

## 17. Test and validation plan

- Unit tests: `RoundBatch` JSON round trip and canonical hash; `RoundResolver` order and rotation; rejected commands counted; id policy (preview, bot planning, resolution give equal ids, including UI what-ifs and agent runs); resolution leaves the recorder and the path memo out; backend domain (fill, close, validation, first-write-wins, idempotency) against `MemoryGameStore` with ETag semantics.
- Determinism and replay checks: the resolver gives the same state as the recorder replay for the same command sequence; a long game with AI and events resolved on web and native has equal checksums every round; resolving the same batches twice gives equal checksums; existing recordings still replay after stage 1; a UI-driven session recorded and replayed matches (finds writes that skip `executeCommand`).
- Balance and AI tournaments: not applicable, the AI and the rules are not changed (C-02). A short check that bots as `Seat.human` do not play noticeably differently (tech-trade window, sword event) is part of stage 2.
- UI checks (screenshots, devices): screenshots of lobby, waiting and report on phone and desktop size; a test that every way to end a round in an online game calls the seam.
- Acceptance criteria (how we know the concept works in play): two real devices (one web, one native) complete a game; the lobby fills with a bot after 60 s; a closed and reopened app resumes; no checksum difference in the closed test; usage stays under 10 percent of the free limits.

## 18. Review log

Raw reports are in [`reviews/`](reviews/).

| Date | Reviewer | Scope | Finding | Resolution |
|---|---|---|---|---|
| 2026-12-20 | Opus (AI), [report](reviews/2026-12-20-opus-architecture-review.md) | Architecture, executability, simplicity | 1. Blocker: per-batch id restart does not give equal ids (UI and AI what-ifs draw ids) | Accepted: D-18 (reseed before every command, hook in `executeCommand`), A-15, test in 17 |
| 2026-12-20 | Opus | | 2. The 27 call sites are mostly read-only what-ifs | Accepted: 2.1 rewritten, stage 1 now classifies and audits all writers |
| 2026-12-20 | Opus | | 3. Real bypasses: autopilot `playSide`, four end-of-round entries run the local AI, recording | Accepted: R-15, D-24, D-25, 6.6, stage 1 |
| 2026-12-20 | Opus | | 4. Server must know eliminations and game over | Accepted: R-16, D-22 |
| 2026-12-20 | Opus | | 5. Round close and bot planning inconsistent; planner sees bot orders first | Accepted: R-05, R-07, R-10, D-21, 12.3, 12.5 |
| 2026-12-20 | Opus | | 6. Pinning the rules version ends games on each release | Accepted: D-23, K-09, Q-10; deadline stays open (Q-02) |
| 2026-12-20 | Opus | | 7. Cosmos/Azure cost traps (containers, atomicity, storage account, Flex Consumption, no hard cap) | Accepted: D-26, A-16, K-05, Q-06, usage cap in 11.3 |
| 2026-12-20 | Opus | | 8. Bots differ in rules (`isAI`); takeover needs a state change; use `Seat.human` and `playPlayer` | Accepted as a proposal: D-19, A-17, Q-11, K-14 (needs the owner) |
| 2026-12-20 | Opus | | 9. Start state from the seed; no register endpoint; fewer document kinds | Accepted: D-20, A-18, D-10, D-26 |
| 2026-12-20 | Opus | | 10. Protocol gaps (rate limit, canonical hash, ETag, API version, out-of-sync repair, path memo, web isolates) | Accepted except rate limit (deferred, K-13): 11.3, D-29, 11.4, 6.6 |
| 2026-12-20 | Opus | | 11. Determinism: doubles and `Random(seed)` not covered | Accepted: N-01, stage 0, K-01 |
| 2026-12-20 | Opus | | 12. Split `OnlineSession`; domain-shaped store; `MemoryStore` with ETags; duplicate hook | Accepted: 11.1, 12.2, D-24 |
| 2026-12-20 | Opus | | 13. Diagrams incomplete or wrong; 14. cost figure inconsistent; 15. template deviations | Accepted: section 12 and Appendix A revised, template items fixed |
| 2026-12-20 | Haiku (AI), [report](reviews/2026-12-20-haiku-consistency-review.md) | Template compliance, consistency, facts | Errors 1 to 9 (poll arithmetic, R-07, eliminations, A-03 pointer, section 17 labels, two false statements in 2.1 and 6.6, bot close rule, recorder during resolution) | Accepted: Appendix A recomputed, R-07, R-16, A-03, section 17, 2.1, 6.6, R-05, 11.4 |
| 2026-12-20 | Haiku | | Warnings 10 to 20 and nits 21 to 31 (decision wording, decisions outside section 9, banner, proposal marks, Q-06 date, dispatch count 32 in 23 files, estimates, Lobby state, German string, paths, previews) | Accepted: D-02 and D-28 split, D-27, D-29, banner, 6.3, Q-06, 2.1, 12.4, Appendix D |

## 19. History

| Date | Change |
|---|---|
| 2026-12-20 | Owner decided D-19: all online seats are `Seat.human` (Q-11 closed). |
| 2026-12-20 | Revised after two AI reviews (section 18): new decisions D-18 to D-29 (D-11 and D-12 superseded), requirements R-15 and R-16, risks K-13 and K-14, question Q-11, 2.1 rewritten, stages 0 to 2 changed, diagrams and Appendix A revised, raw reports added in `reviews/`. A row "Legal / stores" was added to the table in section 13. |
| 2026-12-20 | Document created from the design discussion of 2026-12-20. |

## 20. References

- Code: `packages/game_core/lib/src/commands/` (`game_command.dart`, `command_codec.dart`, `command_executor.dart`, `game_recorder.dart`), `services/game/game_state_notifier.dart`, `services/game/turn_service.dart`, `services/controlService/game_action_service.dart`, `agents/turn_orchestrator.dart`, `scenario/scenario.dart`, `models/game_rng.dart`; `flutter_app/lib/services/autopilot/mode_provider.dart`.
- Related docs: [Scenario engine](../scenario_engine/ConceptScenarioEngine.md), [`backend_service/README_BACKEND.md`](../../../backend_service/README_BACKEND.md), [review reports](reviews/).
- External: Azure Functions pricing and hosting plans, Azure Cosmos DB free tier, Azure Table Storage (to be checked, Q-06).

## 21. Appendix

### A. Load and cost estimate (assumptions, not measured)

Assumed game: 2 humans, 100 rounds, quick match of 2 seats (Q-01).

Calls per game = batch uploads + batch downloads + checksum posts + polls
= 2 × 100 + 2 × 100 + 2 × 100 + 2 humans × 100 rounds × P,
where P is the number of status polls per human per round while waiting.

| Scenario | Assumption | P | Calls per game | Games per 1,000,000 calls |
|---|---|---|---|---|
| Light | Player has the app open about 10 min per round, poll every 30 s | 20 | 600 + 4,000 = 4,600 | about 217 |
| Heavy | Player has the app open about 1 h per round, poll every 30 s | 120 | 600 + 24,000 = 24,600 | about 40 |

Polling dominates. Back-off (2 min after 5 min), conditional requests (304) and no polling in the background lower P. Each lazy check can also write, which costs database throughput; the free Cosmos DB throughput (about 1000 RU/s, to be verified) is far above this load, storage is small (batches of about 2 KB). If the Functions free grant of 1,000,000 requests per month (to be verified, Q-06) is exceeded, the price per additional million is in cents (to be verified); a daily usage quota is the hard cap (D-26).

### B. Example batch

```json
{
  "gameId": "g_8f3a",
  "round": 12,
  "seat": "player_1",
  "commands": [
    {"type": "moveUnit", "playerId": "player_1", "unitId": "u_41", "x": 14, "y": 9},
    {"type": "trainUnit", "playerId": "player_1", "buildingId": "b_7", "unitType": "archer"}
  ]
}
```

### C. Discussion timeline (2026-12-20)

1. Owner asked how to make the game an online multiplayer that costs as little as possible, for example free Azure Functions.
2. Analysis of the repository: command layer, recorder with checksums, seat-based start, direct UI rule calls.
3. Owner: it is not a live game, so send the data only when the player ends the round. → asynchronous batches (D-01, D-03).
4. Owner: everyone gives orders at any time; when all are done, execute in player order. → simultaneous planning (D-02).
5. Owner: when a player is alone in the lobby for 60 s, an AI joins with a random name, running on the player's device. → D-05, D-07.
6. Concern about presenting bots as players raised; owner: put a general hint on the screen, otherwise there will be no users at the start. → D-06.
7. Owner: no switch for labelling opponents ("over-engineered"), remove the AI by an update later; keep everything simple and standard. → D-06, D-27, C-03.
8. Owner asked for the concept in the repository's concept template and for a review by an Opus and a Haiku agent. The two reviews led to the revision recorded in section 18.

### D. UI copy

| Where | English | German |
|---|---|---|
| Lobby notice (fixed, always visible) | When few players are online, you may also play against computer opponents. | Wenn gerade wenige Spieler online sind, spielst du auch gegen Computergegner. |
