# Review 2 of the central AI concept, round 1

2026-12-28, AI reviewer 2 in the role of software architect and senior lead Flutter/Dart developer. Read: the draft after review 1, with the code of `5c712ebb`. Line numbers refer to that draft.

The raw report. What was done about each finding is in section 18 of the concept.

---

REVIEW ROUND 1: docs/concept/central_ai/ConceptCentralAi.md

`C:n` is a line of the concept. `G/` is packages/game_core/lib/src/. I read the code and ran analysis/layers.py. I did not rerun the trial or any test. Nothing in the worktree was changed.

## BLOCKERS

**1. The old roles have no mapping, and the trial did not measure the proposed design (6.2.4, 21.1)**
- The concept never says what `SeatRole.guard` (154 sides) or `SeatRole.assault` (79 sides) becomes in a converted mission. The only hint is that `otherwise` allows `Assault()` (C:334).
- The "As proposed" row says "`assault` sides storm, then free on Medium" (C:1116). That is false.
  - `standard` is `grace8+field+weigh+orders+assault` (trial_notes.md), with no `release*` switch.
  - In trial.patch, assault sides skip the quiet/free branch (`!(keepAssault && role.name == 'assault')`). `free` stays false because `releaseRound` is null.
  - So a third of all sides ran the old script for the whole mission. C:1134 only partly says so.
- "About half of the missions work without rework", 68 solution wins and 49 missions to rework all rest on this.
- Change:
  - Add a mapping table: role plus existing orders → brief and orders.
  - Say whether the quiet start applies to former assault sides.
  - Rerun the trial with that mapping and correct 1.1 and 21.1.

**2. The quiet-start condition is not specified and partly cannot be built (6.2.3, ADR-004, N-02)**
- C:978 announces "two conditions". Neither is defined anywhere.
- "One tile closer than at the start" (C:318) needs the start distance.
  - A condition sees only `state`, `progress` and `round` (G/rules/objectives/objectives.dart:12-22).
  - N-02 forbids a new saved field.
  - 27 of 88 missions start within 5 tiles.
- "A unit of the player comes within 5 tiles" is wrong for computer allies of the player. 32 mission files have them, for example Schwerin (frederick/f06.dart:44), who starts beside the player's army. The trial used "units at war with the side", not "the player".
- Conditions are checked after every command of any side (G/rules/objectives/objective_rules.dart:29). A side's own ordered march can therefore end its own quiet start.
- "Wounded or lost": the existing `GroupStruck` works on tags (conditions.dart:167-183), not on a side. Shooting a side's walls, towers or city does not wake it, although R-06 says "when the player attacks it" (C:176).
- Change:
  - Write the condition out as a class, with side-wide struck/lost and "enemy of this side within N".
  - Replace the "start distance" rule with something computable, for example a per-mission `near` value in `SideBrief`.
  - Say what counts as an attack.
  - Say whether own movement may trigger it.

**3. `Engagement` cannot be both "moved, not rewritten" and what the table of 6.2.2 needs (11.1, K-09)**
- `_engage` first picks the best-scoring target (G/agents/rule_based/military_module.dart:1219-1296). Only then does it compute a stand tile, and it returns false if there is none (:1302-1305).
- Neither `tileToAttackFrom` (map_scan.dart:224) nor `standFor` (tactics.dart:629) takes a set of allowed tiles.
- Under Stand, Hold or Guard, if the best target cannot be hit from an allowed tile, the unit does nothing although another target is in reach.
- It also skips towers that the whole army cannot break (:1286). Today's guard shoots them.
- It writes module state (`_struck`, `_stack`) and it is on a hot path (N-04).
- Change:
  - Specify `Engagement.strike(unit, candidates, mayStand)` with feasibility tested inside the candidate loop.
  - Specify a separate tower rule for ordered units.
  - The free path must pass "anything" and keep today's no-fallback behaviour.
  - Stop calling this a move. Add a speedup check to slice 2e.

**4. Skipping step 4 kills the economy (6.1)**
- "If nothing is left under Free, step 4 is left out" (C:257).
- During the quiet start every unit is under `Stand`, so nothing builds or trains, even with `Economy.fromStart`.
- A side held by a whole-side `Hold` never has an economy. This contradicts "Orders and economy in one side: yes" (C:430) and R-08.
- Change: run the plan and the economy modules whenever `economy` is true. Skip only the military modules when no unit is free.

**5. The engine as the only owner of level and style cannot carry hand-made dials (D-17, 11.3)**
- The port passes only `AiSetting` and the state (C:616-632).
- 38 files in game_core `tool/` and `test/` call `setAiProfile` or `setAiPlayerProfile`, several with custom dials (for example fort_probe.dart:57).
- C:652 says an extension of `game_ai` handles them. An extension on `GameStateNotifier` cannot reach the `CentralPlayers` held privately inside `TurnService`. Holding dials there is exactly the second table that D-17 removes.
- `AiDirective.setting` (C:233) also duplicates the profile the agent is built with (G/agents/turn_orchestrator.dart:41-55). Nothing says which wins.
- Slice 2c, claimed to leave every game unchanged, cannot be built from this text.
- Change:
  - Give `CentralPlayers` an explicit dial override for tools and tests, with a stated way to reach it.
  - Drop `setting` from the directive, or make the agent read its dials from it. Choose one.

## MAJOR

**6. `economy` and `diplomacy` booleans cannot replace the session type (6.1)**
- `combat == null` gates events, diplomacy, capital, reserve, trade, hunt, research, cyber, defence, fortify, air.train, training, expansion, economy, explore, ruin and upgrades (G/agents/rule_based/rule_based_agent.dart:148-274).
- `combatOnly` also changes strike, covert and fleet (:244-253), and the vision bonus is zeroed (:113).
- A developer must guess which flag controls which. A mission side with `Economy.never` might silently get `combatOnly`.
- Change: add a table "module → directive field" for all four callers.

**7. "Default Medium" is implemented nowhere, and the head start is not switched off (D-07, D-15)**
- A seat without a level gets no profile (G/scenario/start/ai_seat.dart `resolve`). It plays the app's current default (services/controlService/game_starter.dart:76; `easy` in turn_orchestrator.dart:41). The port's `fallback` keeps that. Mission strength would follow the player's menu choice.
- `_placedStart` applies the head start to every seat that has a profile (G/scenario/scenario_start.dart:354).
- Change: `directed(...)` writes `level: medium` into the seat, and `_placedStart` skips the handicap for `directed`. Put both in stage 4.

**8. Parity (R-02) breaks against the free map because directed sides are seats**
- A seat without a library loses all technologies (G/rules/research_rules.dart:240) and is never eliminated (models/game/game_state.dart:585).
- So "as on the free map" is false for unit stats, and the parity test must be set up to hide it.
- Change: state the exceptions in R-02 and D-02, and have the parity test cover a seat with technologies and no library.

**9. The lock does not cover every write path (ADR-005)**
- `CombatSession.issue` does not call `super.issue` (G/agents/combat_session.dart:105), so a `UnitLock` in `AgentSession.issue` never applies to the autopilot.
- `_SettlerSession.issue` also overrides (settler_pilot.dart:273).
- `moveAlike` moves followers without `issue` (agent_session.dart:79). Missions are safe today only because the fast path is off while objectives run (commands/command_executor.dart:64). The "orders for the player's own units" of 6.8 would not be.
- Change: make it `bool refuses(GameCommand)`, used by all three issue paths and by `moveAlike`. Add the table "command → unit ids that are checked".

**10. Determinism protection disappears during stages 5 and 6 (16)**
- Once missions are in the check, every conversion pull request needs `game-change`. That label waives differences in all sets (packages/game_core/tool/determinism_base_vs_head.sh:61-63), so an accidental free-game change passes. K-01 is then unguarded.
- A new mission id (D-13) exists on only one side. Skipping an unknown set (C:669) does not cover an unknown mission.
- The test players live in game_scenarios/test/support, which a game_core tool cannot import. Stage 1 does not say who plays the human side.
- Change: waive per set, compare missions by the ids common to both sides, and say who moves for the human.

**11. The port cuts come earlier and cost more than the plan says (16)**
- While `agents/` is still inside game_core, stage 2c already forces `TurnService` to use the port. Every app, test and tool that plays a round must then install it in stage 2, not stage 3 (C:1023).
- The app is also told to use `AiInsight` "built from the CentralPlayers of the running game" (C:643). The port has no accessor, so the app must cast or reach into `TurnService`.
- Change: move the install lines into 2c's scope and define how the notifier exposes the instance.
- What goes wrong first in this plan is slice 2c (this finding and finding 5).

**12. The order of the stages puts the risk last (D-16, Q-02)**
- The package move delivers nothing a player sees and comes before the first proof that `Engagement`, the executor and the quiet start work.
- Change: stages 1, 2, 4, 4b, 5, then 3. Files still move only once, and `tool/arch` can enforce the layers in place during stage 2.

**13. `March` is two different things (11.1, 12.2)**
- C:580 builds it from MapScan stepping plus the script AI's marching (breach, ships).
- C:859 and C:591 make `MilitaryModule` call it.
- If `MilitaryModule` gets the script's wall and ship logic, the free game changes in stage 2.
- Change: draw it as two layers, shared step functions and order-only breach and sail, and say which of them `MilitaryModule` calls.

**14. The 4b condition is wrong as described (6.5)**
- The branch is `cities == 0` (G/agents/rule_based/ai_plan.dart:450). That is also every rival before it founds its first city, and a rival that lost its cities but has a settler.
- The trial patch only asked for a non-empty army.
- Change: the condition is "no city, no settler and has an army". Add a test for both excluded cases.

**15. A new mission id costs more than the text says (D-13, rollback)**
- Translations are keyed by id (16 keys per language for alexander_05), and so are the model solutions.
- `formerIds` is followed one hop only (flutter_app/lib/services/store/access.dart:31). Converting an already renamed mission (`varga_01b`) loses the older id.
- "Restoring the old definition under its old id" (C:1047) needs a reverse entry and strands the games started under the new id.
- Change: list this work per conversion, or keep ids and put a definition version on the running save.

## MINOR

16. **Over-engineering.**
    - `Stand` and `Guard` are `Hold` with a leash: `Hold(area, leash: 0)`, with the own tile for Stand. That removes two behaviours and two table rows.
    - `Free({defendOnly})` puts an autopilot switch into the engine's sealed `Behaviour` (C:273). `defendOnly` belongs in the directive.
17. **Shared view.** "The view is built once per turn and shared by executor and plan" (C:671) cannot hold. The executor changes the state before the plan is made, and views are per state (military_module.dart:567-571).
18. **SettlerRunner.** It does not rely on a session type (C:654). `SettlerPilot` has its own `_SettlerSession` and never reaches `RuleBasedAgent`. Drop it from that row.
19. **Stage names.** "4b" is a stage (C:1025) and also sits between slices 4a, 4c and 4d of stage 4 (C:1038-1039). Rename the stage.
20. **4b and the autopilot.** The table in 6.5 says "Combat autopilot, whole side: none" (C:394). 4b changes a whole side played by the computer once it has no city.
21. **Missing impact.** The LLM opponent concept builds on `allRuleLogic`, `externalKnobs` and the agent being discarded on a level change (llm_opponent/ConceptLlmOpponent.md:190 and :313). Section 13 names only multiplayer.
22. **`until` that is true at once.** A condition such as `Not(...)` over a group not yet spawned latches in round 1 (objectives.dart:31-35 warns about this for triggers). Add a test over all missions.

## VERDICT: not happy

For "happy" I need:
- Findings 1–5 resolved in the text:
  - a role mapping with a rerun trial;
  - a written-out quiet-start condition that works for allies and close starts;
  - an `Engagement` signature with allowed tiles;
  - a step-4 rule that keeps the economy;
  - one way for dials to reach the agent, tools included.
- Findings 6, 7 and 9 as tables or explicit rules a developer can code from.
- A plan in which the determinism check still guards the free game while missions are converted (10), slice 2c is scoped honestly (11), and the pilot comes before the package move (12), or a stated reason why not.
- Findings 8 and 13–22 fixed or rejected with a reason in section 18.
