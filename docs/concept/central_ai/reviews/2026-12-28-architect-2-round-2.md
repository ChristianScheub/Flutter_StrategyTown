# Review 2 of the central AI concept, round 2

2026-12-28, AI reviewer 2 in the role of software architect and senior lead Flutter/Dart developer. Read: the draft at `9c198461`. Line numbers refer to that draft.

The raw report. What was done about each finding is in section 18 of the concept.

---

Round 2 review of docs/concept/central_ai/ConceptCentralAi.md (HEAD 9c198461). Read only; worktree unchanged. I checked against code and document and re-ran analysis/summary.py, which reproduces the 21.1 table. I did not re-run the trial or any tests.

Paths: C = docs/concept/central_ai/ConceptCentralAi.md, G = packages/game_core/lib/src.

**Round 1 status:** closed: 2, 4–8, 10, 12–14, 16–22. Still open in part: 1 (finding 6), 3 (finding 4), 9 (findings 1 and 5), 11 (finding 3), 15 (finding 2).

**1. MAJOR — 11.3 lock table (C:728-734): three unit commands are listed as moving no unit**
- `Demolish`, `BuildOnWater` and `StealTechnology` fall into "all others → none". All three act with a unit (G/commands/game_command.dart: `Demolish.unitId`, `BuildOnWater.unitId`, `StealTechnology.spyId`). G/commands/command_executor.dart:14-28 already treats them as actor commands.
- Free modules issue them: G/agents/rule_based/covert_module.dart:140 (StealTechnology, which consumes the spy), event_response.dart:313/335 and hunt_module.dart:656 (BuildOnWater).
- So an ordered spy or dam builder can still be used up or spent by the free part, against R-05. The exhaustive `switch` only forces a decision, and the table makes the wrong one.
- **Change:** add `Demolish`, `BuildOnWater` and `StealTechnology` (spy) to the first row. The lock test should assert that every command with an actor in `command_executor` is refused for a locked unit.

**2. MAJOR — D-18, 6.6 (C:455), 11.2: comparing roles only in the load path misses the autosave rotation**
- flutter_app/lib/services/save_game_service.dart:436-446: `_isNoLongerLoadable` decides a `current` entry from the list entry alone (`Campaign.byId(mission) == null`), without reading the save.
- With a kept id, a stale save of a converted mission counts as loadable there. At lines 405-412 it is then counted among the autosaves and deleted by rotation. The code's own rule is that saves which no longer load are not thrown away behind the player's back.
- The list entry holds no seats, and N-02 forbids a new field.
- The concept also never says where the comparison lives. Section 13 does not list the save service.
- **Change:**
  - Add one function in `game_scenarios`, e.g. `Campaign.isOutdated(savedScenarioJson)`: the mission is missing, or its `{seat id: role}` differs from the saved `seats`.
  - `_isRemovedMission` calls it, so loading and rotation share it.
  - In `_isNoLongerLoadable`, a `current` entry of a mission with `directed` sides falls through to the full read (already cached in `_readBefore`).
  - Name this in stage 4, in section 13, and in a test ("stale autosave of a converted mission is not rotated away").

**3. MAJOR — stage 2 (C:705-710, 750, 1139-1140, stage table row 2): `neural/` cannot stay untouched and `default_players.dart` cannot be the only importer**
- G/agents/neural/game_env.dart:73,75 and episode.dart:121,124 call `notifier.setAiPlayerProfile`. These files import `game_state_notifier.dart` and nothing that would carry an extension of the AI.
- Dart extensions apply only where their library is imported or re-exported. So once 2c turns the method into "an extension of the AI", either `neural/` gets an import (C-02; Q-01 is only needed by stages 4 and 6), or `game_state_notifier.dart` re-exports it and imports `agents/`, which breaks the stage 2 exit criterion.
- The criterion is also unmet by the barrels: G/../game_core.dart:17 and G/services/services.dart:23 export `agents/`. The re-export of names covers types, not these calls.
- **Change:**
  - Up to stage 5, keep `setAiProfile` and `setAiPlayerProfile` as methods of the notifier. They write the setting and hand the dials to the port through `default_players.dart`.
  - Make them the AI's extension only at stage 6, when `neural/` gets its imports under Q-01.
  - Word the exit criterion as "only `default_players.dart` imports `agents/`; the two barrel exports stay until stage 6".

**4. MINOR — 11.1 `Engagement` (C:640-660): the signature cannot give "today's code line by line"**
- `MilitaryModule._engage` takes `{MapScan? scan}` (G/agents/rule_based/military_module.dart:1193-1194). Lines 902 and 981 pass a scan that carries the tower danger. `strike` has no such parameter, so free units would take their tile without it.
- The permitted-tile search for ordered units needs a predicate in `MapScan.tileToAttackFrom` (map_scan.dart:224, including its "stay where you are" shortcut) and in `Tactics.standFor` (tactics.dart:629). Neither has one, and the concept does not list that change.
- Lines 1267-1281: a siege unit holds fire on a breached tower while an own melee unit is near (`_breachFirst && _meleeNear`). Under an order, that melee unit may not be allowed to go there. This contradicts C:~290 "A tower in its reach is a target".
- **Change:**
  - Add `MapScan? scan` to `strike`.
  - Say that both tile searches get `mayStand`.
  - Say that the hold-fire rule applies only to free units, with a test.

**5. MINOR — 11.3 lock and `issue` (C:712-734): two behaviour differences the text does not mention**
- "cargo, aircraft on it" applies to `Attack` as well. Today `CombatSession` checks aircraft on a carrier only for `MoveUnit` (G/agents/combat_session.dart:105-107, `_freeToSail`), and the carrier can attack (unit_spec.dart:274). With a reserved aircraft aboard, the autopilot would newly refuse the carrier's attack, against C-01 in stage 4.
- The sample `issue` drops what G/agents/agent_session.dart:43-56 does today: the `allowsPurchase` hook with `_trainingTarget` and its `notEnoughResources` result, and the `accepted`/`rejected` counts.
- **Change:**
  - Table: "aircraft on it" applies to moves only.
  - State that the base `permits` is `allowsPurchase` and keeps its error, that `send` does the counting, and that `CombatSession.send` does the covert rewrite.

**6. MINOR — 6.2.5 (C:396-406): "This table is also what the trial measured" is not true for `sally`**
- Today `sally` is `Assault` while struck and the player is near, else `Hold(post)` (packages/game_scenarios/lib/src/campaign/mission_kit.dart:51-57).
- The table turns it into `Hold(post, leash: n)`, which removes the storming.
- The trial ran the existing orders unchanged: analysis/trial.patch hands order-held units to `ScriptedAgent`.
- The guard row also says "without orders", while its count is "154 with or without orders". So a guard side with orders has no row.
- **Change:**
  - Say that the `sally` row is untested and belongs to the Prague pilot, or map it 1:1 (`Assault` when struck and near).
  - Reword the guard row to "`SeatRole.guard`: units without an applying order: quiet start, then Free".

**7. MINOR — leftovers**
- C:~187 R-12 cites source D-13, which is superseded. It should be D-18.
- C:1118 Q-06 says "Needed by stage 6". Stage 6 is now the package; the balance question belongs to stage 7.

VERDICT: happy after fixes. For "happy" I need:
- (1) the three commands in the lock table;
- (2) D-18 covering the autosave rotation, with the place of the check named;
- (3) a stage 2 that is buildable without editing `neural/`, with an exit criterion that can be met;
- (4) to (7) as small text and signature corrections.

D-18 itself (keeping the id) I accept once (2) is in.
