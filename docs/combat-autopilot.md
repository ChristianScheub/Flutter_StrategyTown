# Selective combat AI

Open **Autopilot → Selective → Combat AI** and choose who commands your troops: **Me** (the default), **AI defends** or **AI attacks too**. Both AI choices use the Hard combat tactics, and combat then runs automatically at the start of each of your turns without confirmation. **Run now** is optional for the current turn. Check a unit in the searchable roster to keep it under manual control. The report counts accepted commands, including attacks. You still end the turn.

## AI defends

The same Hard tactics, told to stay at home (`CombatSession.defendOnly`, `AiPlan.defendOnly`). Opponents never have it set, so their play is unchanged.

- The units fight enemies threatening the empire, also just past the border. Threats are measured from home (`AiView.homeThreats`): enemy fighters on the player's land, or within 7 tiles of their buildings or of their civilians on their land. A spy or settler far away does not draw the army out.
- Cities, buildings and walls are attacked only on the player's own claimed land. That includes walking onto a hostile building (which would capture it), air strikes, sabotage, air drops and units garrisoned in a building abroad.
- A unit away from home leaves first and fights back only when it cannot move.
- Loaded boats sail back (round coasts too) and unload at home; loaded transport planes fly home and let their troops out. Paratroopers fight and walk home like other soldiers. Troops on another island stay until the player ships them back.
- An expendable unit (a missile) is not spent on something abroad.
- No siege, no march on a campaign target. A city that was lost is not retaken; the round report says so once (`RoundReport.notRetakenNews`).
- The choice is stored per player in the save sidecar. Old saves with the combat AI on keep attacking.

## Shared rules

The app holds a RuleBasedAgent with AiDifficulty.hardRules for each participating human. CombatSession extends PlayerSession. Both opponents and the assistant call RuleBasedAgent.playTurn with the same doctrine, tactical plan, perception, military, siege, transport, air, conventional strike and targeting logic. No second combat scoring model or extra starting resources are needed. Different available troops, missing orders from other modules and human decisions can produce different moves.

The selective path omits economic planning, recruitment, research, upgrades, diplomacy and espionage. Existing transports use the Hard fleet landing routine. The separate hunt for overseas settlements and new port construction stays with the full AI. Military units still respond to hazards, plague and expiring passage rights. Mixed modules may still consider a construction or training action. CombatSession only dispatches movement, attack, embarkation, disembarkation and the air orders through the player's usual controller. A carrier stays while an aircraft on it is under manual control, and a stealth aircraft is not flown across closed land. It rejects all other commands before execution. Gas artillery, nuclear warheads, spies and civilian workers stay outside this area. Covert paths must pass ordinary border rules. Conventional missiles can be spent. The assistant never advances the turn.

## Ownership and timing

- The conductor runs rotation first, then combat, then the spending areas. Manual mode, Full mode and Stop all pause selective combat. Changing mode does not erase the roster.
- Existing orders, rotating or released casualties, units with spent actions and checked units are held for the run. Transport movement cannot drag a held passenger along. The player can still control every unit manually.
- Run now uses the same checks as turn start. It never restores actions. Multiple notifications of one turn schedule only one automatic run. Loading or clearing cancels pending runs.
- The save sidecar stores participating player IDs and excluded unit IDs. AI memory lasts across turns in a single game and resets on load. The game state and scenario schema do not change.

## Verification

The Flutter combat and conductor tests exercise real orders, the pause switch, a delayed turn start, exclusions, transport protection, restore, roster controls and immediate execution. Core regression tests cover Hard decisions, air, naval, landing, covert, siege movement and reserve logic. A tactical change belongs in the shared game_core modules.


## Review

Claude Code reviewed the proposed diff once before publication. The resulting changes wait for the command lock to clear, disable immediate execution during transitions, keep construction-dependent hunts out of the fleet plan and pin the human sight bonus to zero. The hub follows the current player. The save omits lost units. Regression fixtures cover consecutive automatic turns, mode changes, loading, reserved cargo, ordinary border paths, spy missions and recruitment differences in full and selective play.
