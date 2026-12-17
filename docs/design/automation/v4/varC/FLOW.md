# Variant C: the END TURN button is the control

## Idea
- The mode lives on the one button the player touches every round. Hold it (desktop: chevron beside it) to open "Round control".
- Round control picks one of three modes: Full autopilot (the game's own computer-player AI plays your side), Selective (the existing Autopilot hub), Manual.
- The button shows the mode: Manual "END TURN"; Selective "END TURN" + green dot and number of areas on; Full gold "REVIEW & END" (locked "AI PLAYS" during a run).
- Full has only the settings a computer player already has: AI difficulty, AI character (not for Adaptive AI), optional "Hand back at round N" (default never). No "Very hard" for your own side.
- Your own commands always win; every order is tagged AUTO or YOU and listed in the round report/summary with a reason.

## Flow (screen ids in screens.html / PNGs)
1. **c01 / c01d HUD**: three END TURN corners (Manual, Selective, Full), phone + desktop. Hold / chevron → 2.
2. **c01c Round control** (phone sheet, desktop popover): mode cards, per-mode footer (Full: run rounds 1/5/10/until I stop; Selective: "Stop all"; Manual: note). "AI settings" → 5, "Choose areas…" → 9, Manual → 11, "Run 5 rounds" → 7.
3. **c02 First-run explainer**: 3 swipe cards (Full → Selective → Manual) with "Start with …" and Skip (= Manual). A choice leads to the mode; Full → 5.
4. (c12 is the one-page matrix: choose · HUD · settings · end of round · leave, for all three modes.)
5. **c03 / c03d AI settings** (Full): difficulty rows like the game's AI difficulty window (Very easy, Easy, Medium, Hard, Adaptive AI), character cards (Strategist, Warlord, Bastion, Pioneer, Admiral, Raider), hand-back round. "Let the AI play" → HUD gold button.
6. **c04 / c05 Round report** (Full, end of round; tap REVIEW & END): headline, per-area actions with reasons, your own orders, resources, threats. "Confirm & end round" → next round; "Take over now" → 8; "Run 5 rounds" → 7; history icon → 12.
7. **c06 / c06d AI playing a stretch**: strip "The AI is playing · Round 17" (progress only if a hand-back round is set), "Take over now", "Report so far" peek (→ full report, c04).
8. **c07 Take over now** (one tap from strip, report or popover): effective at once; lists orders the AI already gave (kept as normal orders); next: Manual / Selective / hand back to the AI.
9. **c08 Hand-back** (hand-back round reached): summary, then let AI play on / Selective / Manual / AI settings.
10. **c09 / c09d Selective**: Round control → "Choose areas…" → existing Autopilot hub with a mode bar and "Stop all". **c13** end of round: END TURN ends at once; note "Autopilot did 25 things" → Details sheet.
11. **c10 Manual**: popover with Manual; hub shows an invitation and all areas off (flip a switch → Selective; "Full autopilot" button). **c13** end of round: plain.
12. **c11 Report history**: list → one opened report (read-only, filter All / AI / Me).

## Strengths
1. The control sits on the button used every round: no hunting through a menu, the mode is always visible.
2. Full mode needs no new logic or settings: same AI, same difficulty and character choices as computer players; the report page is the natural "confirm" step.
3. Each mode has one clear end-of-round behaviour, so switching is cheap and "Take over now" is always one tap away.

## Weaknesses
1. Long press is hidden: new players may not find it (explainer, callout and desktop chevron only mitigate this).
2. The END TURN button changes meaning in Full (opens a report), which can surprise players who expect it to end the turn.
3. Too many controls near one button on small phones; the round-control sheet covers the map, and a mis-held press on END TURN is a risk.
4. Medium carries a head start in its real description; only "Very hard" is excluded here, so that may need a decision.
