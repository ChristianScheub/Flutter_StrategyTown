# Control mode, flow variant A: "Mode picker first"

Full autopilot hands your side to the game's own computer player (same logic as the computer opponents). Its only settings are the ones the game already has: level (Very easy, Easy, Medium, Hard, Adaptive AI; "Very hard" is not offered because it has a head start) and character (Strategist, Warlord, Bastion, Pioneer, Admiral, Raider; none for Adaptive AI). Optional: "Hand back at round N" (default never).

## Idea
1. The mode is chosen in a picker of three big cards at new-game start and again from the game menu ("Control mode", next to "Autopilot").
2. A chip next to the minimap (phone) or left of the research chip (desktop) always shows the mode: Full · Hard / Selective · 3 on / Manual.
3. Full opens the same style of level window the game already has for computer opponents, plus a character grid.
4. Selective is the existing Autopilot hub with a Full / Selective / Manual switch on top; Manual is that hub locked off.
5. Your own commands always win; every autopilot action is marked AUTO (yours: YOU) in digests and reports.

## Per mode (chosen / HUD / settings / end of round / leave)
| | Full | Selective | Manual |
|---|---|---|---|
| Chosen | 1 or 3, then 4 | 1 or 3 | 1 or 3 |
| HUD | chip "Full · Hard" with green dot, banner "Computer player · Take over", End turn button shows PLAYING (5) | chip "Selective · 3 on" (2, 8) | chip "Manual" (9) |
| Settings | Computer player window: level, character, hand-back round (4) | Autopilot hub (8) | hub locked off, invitation to delegate (9) |
| End of round | digest sheet: Confirm & end round / Take over (6) | normal round report with AUTO / YOU lines (8c) | plain End turn, nothing extra (9) |
| Leave | "Take over" on banner or digest, then 7; or hand-back round, then 10 | Full/Manual segment in hub, or chip, then 3 | chip, then 3 |

## Screens and arrows (files a01 to a10; p = phone, d = desktop)
1. **New game: How do you want to play?** (a01p, a01d) → pick a card (Full card shows "Plays as Hard · Strategist", tap opens 4) → Continue → game in that mode.
2. **Chip and menu** (a02p, a02c states, a02m phone menu, a02d desktop) → tap chip, or ☰ → Control mode → 3.
3. **Control mode window** (a03p, a03d) → pick card, read what changes, tap switch → Full: 4; Selective: 8; Manual: 9. Cancel → map.
4. **Full: Computer player settings** (a04p, a04q Adaptive AI picked and scrolled, a04d) → Hand over → 5. Cancel → previous screen.
5. **Full running** (a05p, a05d: chip, banner, PLAYING button) → Take over → 7. End of round → 6. Hand-back round reached → 10.
6. **Digest** (a06p, a06d) → Confirm & end round → next round, back to 5; Take over → 7.
7. **Take over now** (a07p, a07d) → Manual → 9; Selective → 8; Keep playing → 5.
8. **Selective** hub (a08p, a08d) → Full segment → 4; Manual segment → 9. End of round: report (a08r, a08rd) → Continue → next round.
9. **Manual** (a09p map, a09h hub phone, a09d hub desktop) → Switch to Selective → 8; Full segment → 4.
10. **Round N reached: back to you** (a10p, a10d) → Hand over again → 5; Selective → 8; Play by hand → 9.

## Strengths
- Mode choice is explicit and happens early; nothing starts delegating silently.
- One chip gives constant status and one-tap access; Full has a visible "Take over" at all times.
- Full reuses the existing level window look, so it adds almost no new concepts.

## Weaknesses
- Choosing before the player knows the game is hard; no card is recommended.
- Three entry points (picker, chip, hub switch) to the same setting can feel redundant.
- The Full digest sheet at every round may get tedious over long autonomous stretches (only the hand-back round setting cuts it).
- The chip adds permanent HUD clutter, even though it no longer covers the minimap.
