# Control mode, variant D: mode chip + one Autopilot hub

Mix of A (always-visible chip, PLAYING state, banner, hand-back) and B (no picker at start, no separate window, everything in the Autopilot hub).

## Idea
1. The game starts in Manual. A one-time hint card on the chip (d02a) and in the hub (d02b) explains Manual, Selective, Full.
2. A small chip beside the minimap (desktop: left of the research chip) always shows the mode: Full · Hard / Selective · 3 on / Manual. On phone it collapses to an icon-only dot while the map is panned.
3. All settings live in ONE place, the Autopilot hub, with the segment Manual | Selective | Full. Tapping the chip opens a chip menu (quick switch, direct "Take over" in Full, link "Autopilot settings"); the menu entry "Autopilot" carries the same mode label.
4. Full = the game's own computer player, same logic as the opponents. Only settings: level (Very easy, Easy, Hard, Adaptive AI), character (not with Adaptive AI), hand back at round N (default never), digest skipping.
5. END TURN follows the mode; the round report shows only WHAT happened (AUTO / YOU), never why. Your own commands always win.

## Screens and arrows (files d01a … d13; phone unless noted)
1. HUD: d01a Manual, d01b Selective ("3 AUTO" on END TURN), d01c Full (banner "Take over", PLAYING), d01d chip collapsed while panning, d01e chip states, d01f menu with mode label. Tap chip → 8; menu "Autopilot" → 3 / 4 / 5 by mode.
2. d02a first-run hint on the chip → "Show me" → d02b hub with hint card → "Got it" → 3.
3. d03 Hub, Manual: invitation. "Pick areas" → 4; "Full autopilot" → 5a.
4. d04 Hub, Selective: today's area list, Stop all. Segment Manual → all areas off, settings kept; segment Full → 5a.
5. d05a Hub, Full before start: level, character, hand back, digest, "Areas by hand · 3 paused" (collapsed; d05c opened: they come back in Selective), big "Hand over" → 7a → game in Full (1c). d05b same panel while running, button "Take over now" → 7c.
6. Level d06a, character d06b, Adaptive AI greys the character d06c (opened from the rows in 5; real names and texts). "Choose" → back to 5.
7. Confirmations: d07a Manual/Selective → Full, d07b Full → Selective, d07c Full → Manual (stops / stays / remembered).
8. Chip menu: d08a in Full (direct "Take over" → 11b), d08b in Selective (quick switch; Full goes through 7a), d12d desktop.
9. Full running: d01c; END TURN (PLAYING) → d09a digest (what only, grouped, resources, threats; "Confirm & end round" / "Take over") with skip row; d09b skip options (1, 3, 5, 10 rounds, until round N); d09c while skipping: round ends at once, toast "Read now".
10. d10a Selective round report (AUTO / YOU lines); d10b Manual: plain end of round.
11. d11a Hand-back (round N reached): hand over again / Selective / by hand; d11b result of "Take over": stays AUTO, then Manual, Selective or Undo.
12. Desktop: d12a hub in Full (two columns), d12b digest (two columns), d12c HUD with chip + banner, d12d chip menu.
13. d13 overview matrix.

## Per mode
| | Manual | Selective | Full |
|---|---|---|---|
| Chosen | Default; hub segment or chip menu | Hub segment or chip menu | Hub segment, "Hand over", confirm (7a); chip menu → 7a |
| HUD | Grey chip, plain END TURN | Blue chip "Selective · 3 on", END TURN with "3 AUTO" | Gold chip + green dot, banner "Take over", END TURN = PLAYING |
| Settings | None (invitation) | Area list in the hub | Level, character, hand back at round, digest skipping; "areas paused" note |
| End of round | Nothing extra | Normal report, AUTO / YOU lines | Digest per area, resources, threats; Confirm & end round / Take over; skippable |
| Leave | Chip menu / hub | Chip menu / hub (Manual keeps settings) | Chip menu "Take over" (1 tap), banner, hub, hand-back round |

## Strengths
- One place for settings, one chip for status: no separate window, no picker before the player knows the game.
- The chip menu makes taking over a single tap; confirmation dialogs say what stays, stops and is remembered.
- The digest lists only what happened and can be skipped for several rounds (it still opens early if a city is attacked).
- Full never hides the area list: a visible "Areas by hand · paused" note says they rest and return in Selective.

## Weaknesses
- The chip still adds one HUD element, even compact; the dot state needs a test on real maps.
- Chip and hub both lead to the same setting (two entry points), by design.
- The Full segment is a draft until "Hand over" is confirmed, so players may expect the segment tap to act at once.
- Skipping digests means fewer chances to step in; only an attacked city interrupts.
- The level list shows four levels only; the reason (head start) is a short note.
