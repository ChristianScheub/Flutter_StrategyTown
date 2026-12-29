# Review: architecture of `game_ai` and the port

Independent reviewer 8, 2026-12-29, on the code at `cb435300` (step 2c included) and the concept of that day. Shortened by the coordinator; what was
decided on each point stands in section 9 (D-50 to D-52) and 11.1 of the [concept](../ConceptCentralAi.md).

**Verdict: go with changes.** The split into a package, the port and the idea of kinds are right. The order of the layers, two definitions of kinds and the
folders of the modules should change before the move.

## Before the move

1. Order of the layers `dials → perception → analysis → memory → planning → session → actions → modules → orders → agents → learning`: 0 imports upwards
   over all 72 files, whole as they are.
2. The session above everything that judges. No file of perception, analysis, memory or planning imports it today, so "who judges cannot command" needs no
   search in the text.
3. `analysis/` without memory. `ThreatModel`, `IdleArmy` and `DoctrineChooser` read and write the memory: they belong to `planning/`.
4. A small kind `actions/`: one act of one unit, used by modules and orders. Then `orders/` imports no module.
5. No level `combat/` and `empire/` in `modules/`; it only served a rule that 4 replaces. Eight topics.
6. The engine opens the session and hands it to the port.
7. One table and one set of names in the concept; a place for the cleaning in the plan.
8. The move stays a pure move. No file has to be cut for it.

## After the move, before the orders

A base class and a context of the turn (constructors only); one list of steps; the agent's own rules out of the agent; 13 constants and one-line questions
between modules to a lower layer; `drafted` and `homeBusy` out of the memory; parts of the memory for the hunt and the planner.

## Not at all

- "The planner does not write": its 15 writes are knowledge from earlier rounds (`ai_plan.dart:479`, `:531`, `:556`, `:788`). Moving them changes moves.
- "One owner for every field of the memory" as a check: 91 of 101 fields have one writer already, 10 have two to seven for a reason.
- One `run()` per module: aircraft are trained and flown at two places of the turn.
- A second list of steps for the combat autopilot: two lists drift apart.
- Interfaces or a container per module.

## Good as it is

One turn of one player through the port, `ComputerRound` in the engine; a factory per game and a stand-in that throws; **a port that never waits** (the AI
relies on turns that do not interleave: remembered ways, sight bonus, shared buffers of the land search); the session as the only door; `DirectedTurn`
outside the brains; `Engagement` with `mayStand`; modules made anew each turn; the caches that hang on the identity of the state; the list of static state.

## What could be regretted in two years

- Values per player id in statics (`externalKnobs`, `neuralPlayers`, `visionBonus`): two games in one process collide.
- `AiView` as the easy place for every new question.
- `internals.dart` as the real public surface (66 test files).
- 71 trial switches of `AiExperiment` that nobody retires.
- A list of exceptions that never shrinks: aim for none after stage 4.
