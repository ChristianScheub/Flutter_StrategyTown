# Review 2 of the central AI concept, round 3

2026-12-28, AI reviewer 2 in the role of software architect and senior lead Flutter/Dart developer. Read: the draft at `f7337380`. Line numbers refer to that draft.

The raw report. What was done about each finding is in section 18 of the concept.

---

Round 3 check of docs/concept/central_ai/ConceptCentralAi.md (commit f7337380). Read only; worktree unchanged. I checked the diff against the code; no tests run.

The seven round-2 fixes are in and right in the code's terms: the lock table, `Campaign.isOutdated` in both places, the two profile methods staying until stage 6, `strike` with `scan`, `sally` and the guard row, and the leftovers. You were right on the tile searches: `MapScan(danger:)` and `standFor(danger:)` can carry `mayStand` without any change to them.

Two small things are left. Paths: C = docs/concept/central_ai/ConceptCentralAi.md, G = packages/game_core/lib/src.

**1. MINOR — 11.3 (C:746-747): `actorOf` is not the lock's list of units**
- The switch in G/commands/command_executor.dart:14-28 returns one unit and ends in `_ => null`. It feeds the refusal `state.isEmbarked(actor)` → `ActionError.embarked`.
- It does not list `Embark`, `Disembark`, `AirAttack`, `AirScout`, `AirPatrol` or `AirRelocate`, and the lock needs several units for some commands. So "the list of units that act is the one `executeCommand` has already" is not so.
- A developer who makes `actorOf` serve the lock by adding `Disembark` would have every disembarking refused as `embarked`. A lock that relies on `actorOf` with its `_` default loses the compile-time check promised two paragraphs above.
- **Change:** say there are two things. `actorOf(command)` is the single acting unit, exactly today's cases, used by the executor and by the lock's single-unit rows. The lock has its own `switch` without a default, which adds the multi-unit and air rows.

**2. MINOR — stage 2 (C:633, stage table row 2): the rename to `CentralPlayers` has no stage**
- G/agents/neural/game_env.dart:65 and episode.dart:109 use `TurnOrchestrator.verbose` and import `turn_orchestrator.dart`.
- Stage 2 builds the port and the hand-made dials in `CentralPlayers`, and 6.1 says "`TurnOrchestrator`, renamed; the old name goes". Renaming there breaks the new exit criterion "nothing under `neural/` has changed".
- **Change:** say that up to stage 5 the class keeps its name (or a `typedef TurnOrchestrator = CentralPlayers` stays), and that the rename happens in stage 6 with the other `neural/` import changes under Q-01.

VERDICT: happy after fixes. These two sentences are all I need; with them I sign the concept off without another round.
