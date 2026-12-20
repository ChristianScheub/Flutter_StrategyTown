# Review: ConceptMultiplayer.md against concept_template.md (Haiku, consistency and template compliance)

Reviewer: AI (Haiku), 2026-12-20. Scope: template compliance, internal consistency, facts about the code, Mermaid syntax, language. Raw report as returned; line numbers refer to the first version of the concept.

## Errors

1. Appendix A (L745-756): the poll count does not follow from its assumptions. 1,500 polls at 30 s is 12.5 h of waiting, summed over players, not tied to round length. Rounds can last 24 h and there are 100 rounds. At an assumed 1 h average wait per round each human polls 100 x 120 = 12,000 times, so a two-human game is about 24,000 calls, not 2,300; "about 400 games per month" drops to about 40. Fix: derive polls as rounds x average wait x 3600 / 30 x humans, state the wait assumption, recompute, re-check N-02 and K-11.
2. R-07 vs 11.3: R-07 says a batch is accepted "only from the seat's owner". Bot seats have no owner and 11.3 accepts any human's upload for them. Fix R-07.
3. 6.6 vs D-04, 11.2, 6.2: the server "knows no rules" and the `game` document has no elimination field, yet the server must skip eliminated seats and mark the game finished. Fix: a per-human alive flag posted with the checksum, recorded in D-04 and 11.2.
4. A-03: "(6.8)" points to a passage that does not mention sequential turns.
5. Section 17: the template labels were changed ("Balance and AI tournaments" missing, "Determinism and replay checks" renamed, two items added). Restore the five labels.
6. 2.1: "Diplomacy, research, mastery, era gifts and deals already go through dispatch" is false: `ui3d/hud/border_prompt.dart:50` calls `DiplomacyRules.propose` directly.
7. 6.6: "Auto-services issue their commands through dispatch" is false for auto-harvest, travel, march and explore services (`auto_harvest_service.dart:243,274`, `auto_travel_service.dart:296,341,349`, `march_service.dart:202`, `auto_explore_service.dart:257`).
8. R-05, 12.5, R-10, 6.2: the round closes when all human seats submitted, but bot batches are not required; a late bot batch is dropped or missing and the document does not say which.
9. 11.4: "GameRecorder.active is null during resolution" is not enforced anywhere; `finishRound(..., recordRound: true)` calls `GameRecorder.active?.endRound` (`turn_service.dart`). State that resolution calls `finishRound` with `recordRound: false` and test it.

## Warnings

10. D-02 is "Decided (owner)" but the owner said "in player order"; the rotation is the assistant's addition. Split.
11. Decisions outside section 9: "no feature flag", fresh AI memory after a device change, first-write-wins for the same seat and round.
12. Status banner has two lines; the template says exactly one.
13. 6.3: numbers not marked "(proposal)" individually; "60 s: Owner requirement" conflicts with R-01 "(proposal)".
14. Appendix A assumes 2 humans and 2 bots (4 seats) but the quick match is 2 seats.
15. Q-06 "Needed by: Stage 3" but the stage 0 exit criteria say it is answered in stage 0.
16. 2.1: "Used 19 times" counts only the `.dispatch(` form; bare `dispatch(` adds 13: 32 call sites in 23 files (excluding `tap_dispatcher.dart`). `GameController.dispatch` (`game_controller.dart:127`) is not mentioned.
17. A-02, D-03: "hundreds of KB" and "a few KB" stated as facts although Q-04 says the size is unknown.
18. 12.4 vs 11.1: 11.1 lists a Lobby state that the client diagram lacks.
19. 12.4: `Running --> Running: round closed and resolved`; the server never resolves.
20. Language: a German UI string sits in the English document.

## Nits

21. Paths in 2.1 are relative to `packages/game_core/lib/src/` without saying so; use full repository paths.
22. 6.5 "a `AgentSession`" should be "an".
23. 6.5 "the orchestrator already does this when the level is changed" is not checked.
24. Section 7: say why it is not applicable.
25. Section 13: an extra row was added to the template table; say so in History.
26. Section 9: "Decided (owner)" is not the template's "Decided (explicitly confirmed)".
27. 12.5 caption "Every branch ends in one conditional write" is false for the return branches.
28. 6.1 step 2: the 5 s poll applies only in the lobby.
29. Section 10: "for nothing" is awkward.
30. Appendix A and 11.3: "size <= 64 KB" is not marked "(proposal)".
31. Three of the 27 sites are `.error` previews, not state changes (`action_panel_3d.dart:444,486`, `unified_action_panel.dart:249`).

## OK

Template headings 1-21 and subsections match; 27 call sites in 12 files reproduced (9, 4, 3, 2, 2, 1, 1, 1, 1, 1, 1, 1); 26 `GameCommand` subclasses; `rulesVersion = 3`; `dispatch` at `game_state_notifier.dart:68`; `finishRound`, `runAiPlayersSteps`, `CirclePlan.custom`, `Seat`, `GameRecorder.replay`, `_fnv`, workflows exist; all referenced IDs exist; all Mermaid blocks parse; no first-person voice.
