# Variant B: everything lives inside the Autopilot hub

## Idea (5 lines)
1. No separate mode screen. The existing Autopilot hub gets a segmented control on top: Manual | Selective | Full.
2. The hub body follows the mode: Manual = invitation, Selective = today's area list, Full = the AI panel.
3. Full means the game's own computer-player AI plays your side, same logic as the opponents. The only settings are the existing AI difficulty and AI character, plus "hand back at round N" (default never).
4. Nothing is asked at game start (default Manual). A one-time hint card explains the three modes. The menu entry carries a small mode label.
5. END TURN reacts to the mode: Full opens the round digest first. Your own commands always win; orders are tagged You / AI (Autopilot in Selective).

## Flow per mode (arrows = what the user taps)
**Common**
1. b01 Game menu: "Autopilot" + mode label -> 2 (first visit) or 3 / 4 (by current mode).

**Manual**
2. b02 Hub, Manual, first visit: control on Manual, one-time hint card, invitation "Pick areas" / "Let the AI play". *Chosen:* default, or segment Manual. *Settings:* none. *HUD:* b15, today's HUD, no banner. *End of round:* plain END TURN. *Leave:* segment Selective -> 3, segment Full -> 7, "Let the AI play" -> 7.

**Selective**
3. b03 Hub, Selective: control, "Stop all", 7 area rows with switches, money order (today's hub). *Settings:* the area screens. *HUD:* b13, plain END TURN plus strip "Autopilot · 2 areas on · Open" (Open -> 3). *End of round:* b14 round report listing autopilot actions (tag Autopilot) and your own (tag You). *Leave:* segment Manual (all areas switch off, settings kept), segment Full -> 7.

**Full (AI plays)**
7. b07 Confirm Manual -> Full: what starts, your round changes, your commands win, shows difficulty/character/hand-back with "Change", note that Selective areas rest meanwhile. "Start Full autopilot" -> 4. Cancel -> 2.
4. b04 Hub, Full (phone), b18 (desktop): AI is playing card, rows "AI difficulty" -> 5, "AI character" -> 6, "Hand back automatically" (Never / At round + stepper), "Round digests" -> 16, "Take over now" -> 10. Close -> 9.
5. b05 AI difficulty window (b21 on desktop): the existing difficulty look, real names: Very easy, Easy, Medium, Hard, Adaptive AI. "Very hard" (head start) is not offered. Pick -> back to 4.
6. b06 AI character window: Strategist (adapts), Warlord, Bastion, Pioneer, Admiral, Raider with attack/defence/growth bars. Greyed with Adaptive AI. Pick -> 4.
9. b09 HUD Full (b20 desktop): END TURN becomes "Review & end round"; banner "AI plays · round 17 of 30 · Take over". END TURN or banner text -> 11. "Take over" -> 10.
11. b11 Round digest (b19 desktop, two columns): resources, threats, done by the AI grouped (units trained, buildings built, research, attacks and moves, diplomacy), kept-as-ordered note. "Confirm & end round" -> next round, back to 9. "Take over" -> 10.
10. b10 Take over now: Selective (-> 3) / Manual (-> 2) / Keep the AI playing. Everything the AI ordered stays.
8. b08 Confirm Full -> Manual (via segment): what stays, what stops. "Go Manual" -> 2, "Switch to Selective instead" -> 3.
12. b12 Hand-back (only if "At round" is set): rounds, AI actions, your orders. Choice: let the AI play on N more rounds -> 9, Selective -> 3, Manual -> 2. Link -> 16.
16. b16 Digest history (from the hub, hand-back or banner): filters All / Fights / My orders. Row -> 17.
17. b17 Past digest, read only, tags You / AI, previous / next round, back -> 16.

## Strengths
1. One entry point and one screen: all three modes are one tap apart, current mode visible in the menu label and the hub header.
2. Full reuses what players already know (difficulty window look, character names), so no new rules or settings to learn.
3. Safe default and reversible: Manual costs nothing, switching never loses settings, "Take over" is one tap from the banner.

## Weaknesses
1. Discoverability: players who never open the menu may never find Full; the hint card shows only on the first hub visit.
2. The hub does three jobs; the Full panel is short but the area list is hidden while the AI plays, so players cannot mix AI play with single areas.
3. Taking over from the HUD opens a sheet (two taps to Manual), and the digest gives no per-action reasons because the AI does not record any. Medium still carries a head start in its real description.
