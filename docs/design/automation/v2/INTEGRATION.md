# Worker autopilot: HUD-style redesign (v2.1)

Mockups: `screens.html` (source), `w01`–`w08.png`, rendered with `shot.js` (Playwright, 2x) over the real screenshots in `ref/`.

| Picture | Shows |
|---|---|
| w01 | Workers window, phone (390x800) |
| w02 | Workers window, desktop (1280x720) |
| w03 | Menu entry |
| w04 | The real selected-lumberjack panel (r1) with the autopilot chip, phone |
| w05 | Round report with the autopilot line |
| w06 | States: off, nothing to do (no free site), built, "How it works" tab |
| w07 | Desktop overview of all entry points (real unit panel, report line, menu) and what is not added |
| w08 | The unit-panel chip in its states |

## What the real screens taught (and what changed against the first draft)

- Windows (Diplomacy, Statistics, Research) share one convention: a gold icon plus a **bold sans gold title** (not serif), a muted subtitle line (Statistics: "Round 46 · 3 players"), a close X at the right and a thin gold divider under the header. Sections are small gold, letter-spaced upper-case labels. Cards have the thin gold rim and a 3 px coloured bar on the left edge (Diplomacy uses the player colour). Tabs and choices are **fully rounded pills**: selected = filled gold with dark text, others dark blue-grey with rim (Statistics). Primary actions are filled gold pills with an icon ("Accept"), secondary ones outlined pills.
- The selected-unit panel is a bottom panel: portrait ring, name, health bar with action dots, a tune icon (phone) or "Details" (desktop) and X. Below that a row of buttons: outlined **"Send to…"** and a brown-gold toggle chip **"Auto-harvest on"**, then the build tile and a hint text.

So: serif title dropped, segmented control replaced by pills, the invented unit panel replaced by the real one, the window now follows Diplomacy/Statistics.

## Modelled on

The **Diplomacy window** (header, divider, section labels, accent-bar cards, gold primary pill) plus the **Statistics tabs** (pill tabs: "Workers" | "How it works"). Fixed order inside the Workers tab: sections "Autopilot per worker type" (three cards) and "Taken over" (blue accent bar, "Give back" gold pill).

## Presentation: recommendation (answers open questions 1 and 2 of the first report)

- **Phone**: a window like Diplomacy: inset 12 px from the sides and top, height to its content (about 760 px with everything), body scrolls if the screen is shorter. Not a bottom card: it is a settings window, the bottom area belongs to the selection panel, and every other window of the game (Diplomacy, Statistics, Research) is a full window. It covers END TURN while open, as those do.
- **Desktop**: a **centred modal like Diplomacy**, 600 px wide (Diplomacy is about 700, Statistics about 1075; ours has less content), top 40. Each card is one row: icon, name and description on the left, the three pills on the right, live numbers below. This replaces my earlier side-panel idea: all windows of the game are centred modals, so a side panel would be the odd one out.

## Where each piece lives

- **Window**: replaces the body of `lib/widgets/worker_autopilot_sheet.dart`; same provider calls (`autoHarvestProvider`, `setAutopilot`, `WorkerMode`) and the same `ValueKey`s (`workerAutopilotSheet`, `workerMode-<type>-<mode>`). `WorkerAutopilotSheet.show` stops using `showModalBottomSheet` and opens the way Diplomacy opens (`_showDiplomacy` in `lib/screens/game_screen.dart` and the diplomacy view in `ui3d/hud/`; reuse its dialog shell and `HudStyle.themed`).
- **Menu entry**: stays in `game_screen.dart` (case `'worker_autopilot'`, `PopupMenuItem` key `menu-worker-autopilot`), directly under Auto-upgrade. The text suffix " (on)" becomes a gold "On" pill (also for Auto-upgrade).
- **Unit-panel chip** (w04, w07, w08): in the real selected-unit panel (`ui3d/hud/action_panel_3d.dart`, fed from `lib/widgets/unified_action_panel.dart`) in the slot of the "Auto-harvest on" chip. Same size and style as that chip (brown-gold, 40 px high, rounded 8), text "Autopilot: Build" / "Autopilot: Harvest", loop icon. Tap opens the Workers window. When the type's mode is Off, the existing "Auto-harvest on" chip stays unchanged. A worker the player took over shows a blue chip "Taken over · Give back"; tap = give that one worker back (needs a per-unit call on the runner). Only for farmer, lumberjack and miner.
- **Round report line** (`ui3d/hud/round_report.dart`): the existing runner line gets the gold loop icon and an `act` so a tap opens the window. Text unchanged.

## Reused from HudStyle / existing widgets

`HudStyle.panelSolid`, `rim`, `gold`, `text`, `muted`, `good`, `own` (blue accent for "taken over"), `radius`, `touch` (44 px: pills, tabs, X, "Give back", chip tap area), `HudStyle.themed`. Window shell, pill tabs and section labels from the diplomacy/statistics code.

## New

- Worker type tile (36 px rounded square, gold line icon: wheat, axe, pickaxe; use the game's own icons if there are any).
- Card with left accent bar: gold when the mode is not Off.
- Live line per type: "12 on autopilot", "3 on their way to build" (Build only), "4 waiting" in amber ("waiting, no free field" in Harvest mode). Hidden when Off.
- "Taken over" card with "Give back".
- Amber `warn` (#F0B35A) for waiting numbers and the "no free site" note; either add `HudStyle.warn` or use `gold`.
- The unit-panel chip states (w08).

## Dropped from the first draft

- Gold ring on workers on the map: the selected worker already has a ring on the real map and the chip says it, so no extra marker.
- Side panel on desktop and the bottom card on phone.

## Same look for the sibling "Auto-upgrade" sheet

`lib/widgets/auto_upgrade_sheet.dart` becomes the same window: same header (icon, gold bold title, subtitle, X, divider), same pill tabs where it has more than one view, same accent-bar cards and gold pills for its choices, "On" pill state in the menu. Extract the shell once (for example `HudWindow({icon, title, subtitle, children})` plus `HudModeCard` in `ui3d/hud/`) and use it for both sheets and, ideally, for the diplomacy window, so they cannot drift apart.

## Open questions for the owner

1. The unit-panel chip replaces "Auto-harvest on" when a type has a mode, and tapping it opens the window. Should a tap instead toggle that one worker between autopilot and by-hand, with the window behind "Details"?
2. Should "Give back" exist per worker (chip) as well as the global button, as drawn?
3. The round-report message "every field in reach has its workers, waiting" appears in w05 as a "Needs you" item. Given there is autopilot, should that wait be silent, shown only in the Workers window as the "waiting" number?
4. Menu entry: only "On", or live counts ("Worker autopilot · 17 active")?
5. Is the 600 px desktop width right, or should the window be as wide as Diplomacy?

## Owner decisions (after review)

- A tap on the unit chip changes only that worker, never the window. The chip offers for the selected worker: Harvest, Build (a farm, lumber camp or mine for its type, the site is found automatically), or By hand. So the type setting is the default for every new worker (for example Harvest), and one worker can be given Build on top of it.
- Stock targets are not wanted anywhere. Queues are (training per city, build plan for architects).
- The message "every field in reach has its workers" is gone from the round report; the window counts the waiting workers instead.
