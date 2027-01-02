# Screenshots of the new interface

Real pictures of the app's own widgets (no mockups): the screens are drawn by
a widget test with the game's real code, real fonts (Roboto, the Material icon
font, Noto Color Emoji for the 2D screen) and a real, seeded game state.

## Make them again

```
tool/pr_screenshots.sh            # writes docs/pr-screenshots/*.png (about one minute)
tool/pr_screenshots.sh /some/dir  # or somewhere else
```

The test is `flutter_app/test/screenshots/pr_screenshots_test.dart`. A plain
`flutter test` skips it (it only runs with `--dart-define=SCREENSHOTS=true`,
which the script sets). It needs Flutter on the `PATH` and the font files named
in `flutter_app/test/screenshots/shot_tools.dart`. PNGs above 400 KB are
reduced to 256 colours (pngquant, or Pillow if that is missing).

## The game behind the pictures

`flutter_app/test/screenshots/scenario.dart`: seed 5, three seats (the player
and two rivals), start distance Near, city spacing Wide (12), Medium computer
players for 45 rounds on every seat; then the first seat becomes the human
player "You" (4 cities; for the world overview scouts see the rivals nearest cities). The scenes add one unit
(a settler, a rider or a dragoon) and put the camera where the new feature is.

The diplomacy pictures (06 to 13) use a second game, `diplomacyGame` in the
same file: seed 5, the player's seat plus three Medium computer players, city
spacing Normal (9), deep diplomacy, 100 rounds with the computer on every seat;
then the first seat becomes the human player "You". By round 100 there are
wars, a conquered city, refused peace, alliances and running deals. Where a
picture needs a state that this game does not have by itself, the test builds
it from the real game state (the same way the diplomacy widget tests do):

- 07 to 13: one broken peace treaty of the player is added to the incidents, so
  that there is a reputation to show (-8, "doubtful").
- 08 and 11b: Rival 3 gets a large army (and the two other rivals make peace
  with it), so that it does not want peace and "What would help?" offers a payment.
- 10: the alliance with Rival 1 is turned into a peace of 8 rounds, so that
  declaring war breaks a treaty.
- 11a: the player's deals with Rival 1 are removed (a deal like a running one is
  not allowed), one round is played for the computer players' plans, and the
  notice of that round is cleared.
- 12: the open offers are replaced by one trade-and-sight offer of Rival 1.

Desktop is 1280x720 (the diplomacy window needs height: 1280x1000;
the new-game picture 06 is 1280x1150), phone 390x800 (logical pixels, 3D map unless it says 2d).

## Pictures

| File | Shows |
| --- | --- |
| `01-new-game-huge-wide-desktop.png`, `01-new-game-huge-wide-phone.png` | New game screen with start distance Huge and city spacing Wide chosen, with the line "Two cities need at least 12 tiles between them ..." |
| `02a-founding-rings-and-sites-*.png` (3d-desktop, 2d-desktop, 3d-phone) | A settler is selected with a city gap of 12: dashed no-found zones round every city, green tiles where it can found a city, the disabled "Found city" button with its reason |
| `02b-founding-too-close-note-*.png` | Tap on a closed tile: "Too close to Greywood: distance 6, needed 12" |
| `03-world-overview-desktop.png`, `03-world-overview-phone.png` | World overview: own cities (green), known rival cities (red), their zones, lines with distance and march rounds, the "Cities need at least 12 tiles between them" note |
| `04a-auto-explore-modes-menu-*.png` | A rider's "Auto-explore" menu with the modes "Fan out" and "Find rivals" |
| `04b-auto-explore-flag-and-line-*.png` | The rider exploring ("Exploring: Fan out", Stop): flag at its goal and a dashed line to it |
| `05a-rider-action-bar-auto-explore-*.png` | The rider's action bar with the "Auto-explore" button |
| `05b-dragoon-explore-anyway-question-*.png` | The question "This unit is worth more with the army. Explore anyway?" for a dragoon |

| `06-new-game-deep-diplomacy-wide-huge-desktop.png`, `...-phone.png` | New game screen with "Diplomacy: Deep", "City spacing: Wide" and start distance "Huge" chosen together (the "Your game" box lists all three) |
| `07-diplomacy-overview-desktop.png`, `...-phone.png` | Diplomacy window: your reputation on top, one card per computer player with the opinion bar, status, running deals, "Make a deal" |
| `08-diplomacy-reasons-desktop.png`, `...-phone.png` | "Reasons" tab: why the player thinks what it thinks, the table of factors for an offer of peace with sum, result and chance, and "What would help?" with a payment |
| `09-diplomacy-history-desktop.png` | "History" tab: war since round, who is at war with whom, the refused peace offers, the conquered city, the declaration of war, each with the rounds until it fades |
| `10-declare-war-outlook-desktop.png` | The question before a declaration of war with the consequences: allies, armies, reputation (treaty broken), missing reason, the expected opinion of every other player |
| `11a-deal-builder-trade-and-sight-desktop.png` | "Make a deal": payment, trade every round, shared sight, runs for 10 rounds, with the factors of their answer and their words |
| `11b-deal-builder-peace-with-payment-desktop.png` | "Peace with payment" in a war: only a payment can go with the offer; their answer is no, "What would help?" says which payment turns it into a yes |
| `12-incoming-offer-desktop.png`, `...-phone.png` | An offer of a computer player: its words, the terms, what it is worth to you, and the buttons Accept, Counter, Decline |
| `13-running-deals-desktop.png`, `...-phone.png` | Running deals per player with the rounds left, and "End deals" |

## Limits

The test engine paints text without a font family (the small troop count
badges and route numbers that the 3D map draws itself) as squares, whatever
fonts are loaded; those few labels are not readable in the pictures. The
pictures show the 2D map as the app draws it, including the computer players'
walls.

## Random events (`events/`)

`flutter_app/test/screenshots/events_screenshots_test.dart` with the states of `events_scenario.dart` (the played game of the other pictures with events switched on and the situation built from it). Make them with
`flutter test test/screenshots/events_screenshots_test.dart --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=../docs/pr-screenshots/events` (run in `flutter_app`).

| File | Shows |
| --- | --- |
| `01-weather-report-desktop.png`, `...-phone.png` | The weather report in the round report: a drought that is coming, with the numbers and "What you can do" (only what is possible), more cards below |
| `02-drought-decision-window.png` | The decision window: buy food, build the granary, sit it out, with the consequences |
| `03-event-history-statistics.png` | The "Events" tab of the statistics: coming and so far |
| `04-new-game-random-events-desktop.png`, `...-phone.png` | New game with "Random events: Normal" |
| `05-find-site-on-map-2d.png`, `...-3d.png` | A ruin (find) a unit has seen |
| `06-sword-ruin-on-map-2d.png`, `...-3d.png` | A ruin with the magic sword |
| `07-find-dialog.png` | "You found: Medicine (Era 1)" with the gap in the tree |
| `08-sword-commander-aura-2d.png`, `...-3d.png` | A commander with the sword: reach of 3 tiles, the sword's card in the report |
| `09-plague-region-2d.png`, `...-3d.png` | A plague: its region, the units that fell ill, the card with the rounds left |

## The realistic world (`map/`)

`tool/map_screenshots.sh` runs `flutter_app/test/screenshots/map_screenshots_test.dart` (the same tools as above: real screens, real fonts, a seeded game) and writes `docs/pr-screenshots/map/`. See `map/README.md` for the pictures. The pictures above this section were taken before the realistic world existed: they show the classic world (a new `tool/pr_screenshots.sh` run draws the realistic one, with other maps at the same seeds).

## Floods, receding water, meteorites and fog (`events2/`)

`flutter_app/test/screenshots/events2_screenshots_test.dart` (the played game of the other pictures, round 70, every event and the sky switch on, the situation built from it; the flood runs round by round with `nextTurn`). Make them with
`flutter test test/screenshots/events2_screenshots_test.dart --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=../docs/pr-screenshots/events2` (run in `flutter_app`; about one minute). The map is seed 5 with its real river past the player's cities; the player has a dam on the river, a farm and four units on the land that floods. The troop badges of the 3D map are squares in the test engine (known); the rounds left on a meteorite ring are dots for that reason.

| File | Shows |
| --- | --- |
| `01-flood-1-warning.png` | The round before: the weather card ("It is coming", rings, tiles, what of yours is in the way, the dam that holds) and the land the flood reaches in blue, with the part round the dam left out |
| `02-flood-2-water-rises.png`, `02-flood-2-water-rises-2d.png` | Two rings under water: the river has spread over its banks along three stretches, units moved to dry land, the dam's land dry |
| `03-flood-3-water-falls-mud.png` | The water falls back: the outer ring is land again with fertile mud (brown) |
| `04-weather-flood-desktop.png`, `04-weather-flood-phone.png` | The report of a coming flood (high chance), with the numbers and "What you can do" |
| `05-drought-water-falls-back-3d.png`, `...-2d.png` | The water of the river fell back: a land bridge (sand), a boat stranded on the seabed, a rider beside it, the card of the running drought |
| `06-meteorites-rings-before-3d.png`, `...-2d.png` | Four rings announced two rounds ahead (dots / the number in the middle), units and a farm inside |
| `07-weather-meteorites-desktop.png`, `...-phone.png` | The weather card "Meteorites": it is coming, what stands in the rings, "Move your units" |
| `08-meteorites-craters-after-3d.png`, `...-2d.png` | Two rounds later: the craters (mountains with 500 iron, the 2D map shows the number), hurt units |
| `09-fog-before-sight-12.png`, `10-fog-during-sight-6.png` | The same place, fog of war: the rival's city and army that are in sight before are gone in the fog (sight 6) |
| `11-weather-fog-desktop.png`, `...-phone.png` | The weather card "Fog" with the one hint |
| `12-new-game-sky-events-desktop.png`, `...-phone.png` | New game with events Normal and "Sky events: Rare" |

## Polish 1 (`polish/`)

`flutter_app/test/screenshots/polish_screenshots_test.dart` (run it with the same `--dart-define`s as the script, or `tool/pr_screenshots.sh`'s test command with this file): the statistics with the level names, the round report with an ended pact, and the deal builder with the relative cap at a big store.

## Economy 1 (`economy1/`)

`flutter_app/test/screenshots/economy_screenshots_test.dart` (same scenario as above: seed 5, 45 rounds, then a farm of level 6, a mine of level 12 and a lumber camp of level 30 and a store of 3000k of each resource). Run it with `flutter test test/screenshots/economy_screenshots_test.dart --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=docs/pr-screenshots/economy1`.

## Economy 2 (`economy2/`)

`flutter_app/test/screenshots/economy2_screenshots_test.dart` (same scenario as Economy 1: seed 5, 45 rounds, then a farm of level 7, a mine of level 12 and a lumber camp of level 20 and a store of 3000k of each resource). Run it with `flutter test test/screenshots/economy2_screenshots_test.dart --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=docs/pr-screenshots/economy2` (in `flutter_app`; use an absolute path for the directory).

| File | Shows |
| --- | --- |
| `01-balanced-farm-lv7-*.png` | Farm of level 7: "+20% production", the next value and "pays back in 12 rounds" (3D and 2D, desktop and phone) |
| `02-balanced-mine-lv12-*.png` | Mine of level 12: next stone and iron, "+31 stone, +11 iron per round", "pays back in 18 rounds" |
| `03-balanced-lumber-camp-lv20-*.png` | Lumber camp of level 20: the slow end of the curve ("pays back in 40 rounds") |
| `04-auto-upgrade-limit-60-*.png` | The auto-upgrade sheet: the limit now starts at 60 rounds |

## Research eras UI (`era-ui/`)

Made by `flutter_app/test/screenshots/era_ui_screenshots_test.dart` (run it like the others with
`--dart-define=SCREENSHOTS=true`; the scenario is `era_ui_scenario.dart`: the deep-diplomacy game, round 100, with the
research of the four seats set by hand: You in era III, Rival 3 (ally) level and ahead, Rival 1 (pact) in era II, Rival 2
in era I). Phone landscape 844x390, phone portrait 390x844, desktop 1440x900, 3D map. The eras UI lives in the 3D
interface only; the 2D developer view keeps its own older screens, so there are no 2D variants.

| Files | Show |
| --- | --- |
| `01-research-tree-*` | Tree with era tabs (0 and VI locked), gate meter, cards, star, side column (landscape, desktop) or sheet (portrait) with the fixed Research button |
| `01b`, `01c`, `01d` | Side column folded away; text scale 1.3; era IV with the Military filter |
| `02-header-era-chip-*` | The one header chip for era and research; portrait with the button column at the right |
| `03-era-comparison-*` | Comparison of eras from the arrow of the chip |
| `04-players-list-era-marks-phone-portrait`, `04b-first-hint-phone-landscape` | Era marks in the players list; the first hint |
| `05a-era-stamp-first-time-*`, `05b-era-banner-later-eras-*` | Era reached: full screen first, banner with Round report later |
| `06-round-report-era-research-*`, `06b-round-report-technology-traded-*` | Round report entries |
| `07-rival-card-era-catch-up-*` | Rival card with era comparison and catch-up chips |
| `08-deal-builder-technology-preselected-*`, `08c` | Deal builder opened by a chip, answer of the computer player; text scale 1.3 |
| `09-deal-builder-time-window-*` | Blocked by the time window |
| `10-technology-picker-reasons-phone-landscape` | Picker with reasons (era too high, bought lately) |

## Mastery, era gift, ranks and the fight verdict (`mastery-ui/`)

Made by `flutter_app/test/screenshots/mastery_ui_screenshots_test.dart` (the game of `era_ui_scenario.dart` with mastery
bought, ranks earned, two universities and stores added). Phone landscape 844x390, portrait 390x844, desktop 1440x900,
3D map.

| Files | Show |
| --- | --- |
| `01-mastery-panel-*` | Mastery tab: eight lines, pips up to the max level, cost, duration, why a level cannot be bought |
| `02-buy-dialog-*` | Buy dialog with cost, duration, slot and effect on the army, fixed footer |
| `03-mastery-slots-busy-*`, `03b`, `03c`, `03d` | Levels running, all slots busy; text scale 1.3 (panel and dialog); first hint for the research slot |
| `04-era-gift-*`, `04b`, `04c` | Era gift choice; gift waiting (mark on the chip, row in the comparison); the gift after the era stamp |
| `05-ranks-unit-and-map-*` | Unit with rank and XP bar (marks 8 and 32), rank signs on the map |
| `06-promotion-banner-and-hint-*` | Promotion banner and the first rank hint |
| `07-verdict-*`, `07b`, `07c` | Sure win, risky, loss threatens; the calculation behind Why?; text scale 1.3 |

## Fixes after the UX reviews (`ui-review-fixes/`)

Made by `flutter_app/test/screenshots/ui_review_fixes_screenshots_test.dart` (same game as the mastery pictures, the
computer players at Medium level). Phone landscape 844x390, portrait 390x844, desktop 1440x900, 3D map.

| Files | Show |
| --- | --- |
| `01-verdict-1-sure-win`, `2-probable-win`, `3-risky`, `4-loss-threatens` | All four verdicts, each by the real game rule (the target of the pair gets 1, 1/1.1 of the damage, 80 health; the attacker 1 health); gold ring on the target; the map stays visible |
| `01b`, `01c` | Two targets (menu), the calculation in its own dialog |
| `02-verdict-*` | Calculation held upright and on the desktop, at text scale 1.0 and 1.3; held upright End turn and the button column step aside |
| `03-comparison-military-mastery-*` | The comparison with the Military mastery row (and "1 free") and the era gift row |
| `04-first-hint-over-the-list-*` | First hint above the players list, Understood fully visible |
| `05-*-text-1.3-*` | Text scale 1.3 held upright and on the desktop: header, tree, mastery, buy dialog, era gift, offer |
| `06-*` | Research buttons named by university; the offer with a Medium computer player |
| `07-round-report-needs-you-era-gift-*` | "Needs you" with the waiting era gift and a Choose button |
| `08-army-overview-ranks-*` | Army overview with the rank summary and the bars |
| `09-*` | Promotion banner (pop, Show button), research complete banner |
| `10-mastery-level-bought-glow-*` | The card glows and the new pip pops after a purchase |

## Towers and cities fall by damage (`buildings-fall-ui/`)

Made by `flutter_app/test/screenshots/buildings_fall_screenshots_test.dart` (the real cards on a seeded scenario; phone
390 wide, one at text scale 1.3 and one sideways).

| Files | Show |
| --- | --- |
| `01-verdict-capture-city-*`, `02` (text 1.3), `03` (landscape) | A city in breach: Sure win, what the capture changes, the Capture button |
| `04-verdict-healthy-city-phone` | Healthy city: where the breach begins, Attack |
| `05-verdict-opens-breach-phone` | This attack opens the breach |
| `06-verdict-ranged-in-breach-phone` | A ranged unit: only a melee unit can take it |
| `07-verdict-capture-tower-phone` | A tower is taken over (level halves) |
| `08-troop-capture-city-phone`, `09-troop-hurt-city-phone` | Troop card: capture and damage with the breach row |
| `10-foreign-card-*` | Card of a foreign city (in breach, healthy) and tower with the breach line on the bar |
| `11-round-report-city-taken-phone` | Round report: my city was taken |

## Combat stance and saving up (`stance-saving/`)

The cases "save up" and "combat stance" of `flutter_app/test/screenshots/autopilot_screenshots_test.dart` (run it like the others with `--dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=../docs/pr-screenshots/stance-saving --plain-name "save up"`, then `"combat stance"`).

| Files | Show |
| --- | --- |
| `16-save-up-3d-phone.png`, `...-desktop.png` | "Who gets the money first": a switch per area, research saving up, with the line "Held for …" under it |
| `17-combat-stance-3d-phone.png`, `...-desktop.png` | Combat AI: Me / AI defends / AI attacks too |
| `16-save-up-narrow-large-text.png`, `17-combat-stance-narrow-large-text.png` | The same at 360 px with large text, two areas saving for the same resources (case `"narrow large text"`) |


## City templates (`city-templates/`)

Made by `flutter_app/test/screenshots/city_templates_screenshots_test.dart` (the played game of the other pictures, a
city founded for each template on a free site; only the technologies the templates need are researched). Run it in
`flutter_app` with `--dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=../docs/pr-screenshots/city-templates`.
Phone 390x800; the `-full` pictures are tall to show the whole list.

| Files | Show |
| --- | --- |
| `01` economy, `02` research, `03` frontier, `04` harbour | The choice, the city on the map with the planned buildings, the lines with their bonuses |
| `02-research-now`, `02-research-line` | "Now" (the city without the template); a line tapped: its building stands out on the map |
| `10-there-planned-not-possible` | A building that stands, a line of the player's own plan, a landmark that is not possible here |
| `05-waiting-economy` | A level 2 city without the technologies: lines wait, with their reason |
| `06-no-template`, `07-research-narrow-large-text` | No template chosen; 360 px with large text |
| `08-architects-sheet`, `09-plan-window` | Choice for new cities and per city; the entry in a city's plan |

## Research tree on a phone (`research-phone/`)

`flutter_app/test/screenshots/research_phone_screenshots_test.dart`, run like the others with `--dart-define=SCREENSHOTS=true` (390 × 844, two device pixels per logical one; sideways 844 × 390).

| Files | Show |
| --- | --- |
| `01`–`05` | The list of an era, the details, "Where to research", just started, "Your universities" |
| `06`–`09` | Search, a locked technology with the way there, the goal set, the goal |
| `10`–`13` | Era choice, a locked large era, era IV, the Digital Age by branches |
| `14` | Not enough resources |
| `15`, `16` | Phone held sideways |
| `17`–`19` | Text size 1.3, also at 360 wide |
| `20`–`22` | A new era with what it brings, the list after it, "Choose next research" in the round report |
| `23`–`27` | Branches in an open and a locked era with safe areas: upright, sideways, and at 360 × 640 with text size 1.3 |
