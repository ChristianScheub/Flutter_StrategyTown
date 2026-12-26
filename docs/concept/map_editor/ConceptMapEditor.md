# Map editor: make your own map and play on it

> **ACCEPTED**: this is a concept, not a specification. Nothing described here is implemented yet.

| | |
|---|---|
| **Status** | Accepted |
| **Created** | 2026-12-24 |
| **Last updated** | 2026-12-24 |
| **Implementation** | Go given 2026-12-24 for flow 2 (section 16) |
| **Scope** | free game: a new world source, map editor UI, local map library |
| **Related** | [Scenario engine](../scenario_engine/ConceptScenarioEngine.md), [Campaign](../campaign/ConceptCampaign.md), [i18n](../../i18n.md), `packages/game_world`, `tool/europe_map` |

## Table of contents

1. [Summary](#1-summary)
2. [Background and motivation](#2-background-and-motivation)
3. [Goals, non-goals, constraints and principles](#3-goals-non-goals-constraints-and-principles)
4. [Requirements](#4-requirements)
5. [Glossary](#5-glossary)
6. [The concept](#6-the-concept)
7. [Visuals: mockups and screenshots](#7-visuals-mockups-and-screenshots)
8. [Where the content of this document lives](#8-where-the-content-of-this-document-lives)
9. [Design decisions](#9-design-decisions)
10. [Alternatives considered](#10-alternatives-considered)
11. [Software architecture](#11-software-architecture)
12. [UML and other diagrams](#12-uml-and-other-diagrams)
13. [Impact analysis](#13-impact-analysis)
14. [Risks and mitigations](#14-risks-and-mitigations)
15. [Open questions](#15-open-questions)
16. [Implementation plan](#16-implementation-plan)
17. [Test and validation plan](#17-test-and-validation-plan)
18. [Review log](#18-review-log)
19. [History](#19-history)
20. [References](#20-references)
21. [Appendix](#21-appendix)

## 1. Summary

### 1.1 In short

The player makes a small map (land, water, mountains, forests, resources: shaped or painted), sets two to nine start places, and plays
a normal free game on it against the computer players. The engine already has the needed seam (`WorldSource`, a
hand-sketched world for the missions); the work is a data format, a validator, a start variant with fixed positions,
save and load of the map, and an editor screen. Computer players, rules and the existing free game do not change, so
saves, replays and the determinism check stay as they are. Three screen flows are offered for the owner to choose
from (section 6.4); the engine part is the same for all three.

### 1.2 In plain words

Today a game world is either invented by the generator or is the fixed map of Europe. This adds a third kind: a map
the player made. The game treats it like the generator's world, only the ground is read from the player's map,
and everyone starts where the player placed them. The drawing travels inside every save, so deleting or changing the
map later never breaks a saved game.

## 2. Background and motivation

### 2.1 Current state

All facts read in the code on 2026-12-24; nothing was run or measured for this section.

| Piece | Where | What it does today |
|---|---|---|
| World seam | `packages/game_world/lib/src/world/world_source.dart` | `WorldSource` says water kind (`kindAt`), optionally the exact ground (`groundAt`) and a `frame`. |
| Hand-drawn world | `packages/game_world/lib/src/world/sketch_world.dart` | One character per tile (`. ~ ^ I f s w`); everything outside is sea; origin (0, 0). Used by the campaign. |
| Ground to tile | `packages/game_core/lib/src/models/map/tile_map.dart` `_groundTile` | grass, water, mountain (impassable), iron mountain (walkable), forest 60 wood, stone 40, food 60. No fish on such worlds (`_withFish`). |
| File maps | `packages/game_world/lib/src/world/map_codec.dart`, `world_catalog.dart`, `tool/europe_map/` | Binary terrain and region files with hashes; built by a pipeline for very large maps. |
| Free game start | `packages/game_core/lib/src/scenario/scenario_start.dart` `_circleStart`, `rules/start/settler_circle.dart` | Generated world, one settler per player on a circle; positions drawn from `GameRng.misc`; all on one connected land of at least 3,000 tiles. |
| Mission start | `scenario/placed_start.dart`, `game_scenarios/lib/src/campaign/` | Sketch map with every piece placed by code; registered with `Maps.register`. |
| City site rule | `packages/game_core/lib/src/rules/build_rules.dart` `citySiteError`, `foundCity` | A city stands on grass without resource and building, apart from other cities (`cityGap`). |
| Save of a map | `tile_map.dart` `toJson` / `fromJson` | `seed`, the map id under `scenario`, and the changed tiles. A save of a fixed map needs that map to be present. |
| Free-game start from the app | `init_game_for_gui_service.dart` `initSinglePlayerGame(setup:)` | Builds `CirclePlan.free(setup)`; called from `start_flow.dart`, `game_screen.dart` (New game in a running game) and `ui3d/widgets/game_3d_screen.dart`. |
| Load | `save_game_service.dart` `loadGame`, `game_recorder.dart` (replay), `game_starter.dart` `load` | The app and replay call `GameState.fromJson` directly; `GameStarter.load` first loads the named map (no app caller found). |
| Set-up screen | `flutter_app/lib/screens/start/game_setup_screen.dart` | One screen for the free game and scenarios; `Scenario.hiddenOptions` hides what a start cannot use. |
| Start screen | `flutter_app/lib/screens/start/start_screen.dart` | Continue, New free game, Campaign, Scenario Game, Load game, How to play. |
| Storage | `flutter_app/lib/services/storage/save_store.dart` | Text by key; IndexedDB in a browser, preferences elsewhere. |

### 2.2 Problem

The only worlds are the generator's and Europe. A player cannot make a situation of their own (a narrow pass, a two
island duel, a map for practising defence), and cannot replay the same map. There is no way to choose where anyone
starts.

### 2.3 Why now

The owner asked for it (2026-12-24). The campaign added `SketchWorld` and `GroundKind`, which is most of what a drawn
map needs.

## 3. Goals, non-goals, constraints and principles

**Goals**

- Make a map on a phone, check it, and play a free game on it in a few minutes.
- Save several maps; edit them later.
- A saved game on a drawn map is complete on its own.
- Computer players and rules work unchanged.

**Non-goals** (explicitly out of scope, so nobody has to ask)

- Regions, countries, factions, scenarios, objectives, missions from the editor.
- Placing cities, buildings or units (the missions do that in code).
- Sharing maps online, a backend, multiplayer maps (maps travel as a text the player copies, D-26).
- Editing the map of a running game.
- Maps larger than 128 x 128.
- Rivers with fords, real relief data, custom textures.

**Hard constraints**

| ID | Constraint | Source |
|---|---|---|
| C-01 | Existing free game, scenarios and missions make byte-for-byte the same states | determinism job, `CLAUDE.md` |
| C-02 | Screen changes need the UX expert's agreement before code | `CLAUDE.md` |
| C-03 | All player text from `translations.json`, checked by the pseudo-language test | `CLAUDE.md`, `docs/i18n.md` |
| C-04 | Web build keeps working (no `dart:io`, exact arithmetic below 2^53) | `tool/check.sh web-build`, `tool/arch` |
| C-05 | `game_world` imports nothing of the engine | `game_world.dart`, `tool/arch` |

**Guiding principles**

1. A drawn map is just a world: below the engine it is data, above it the normal free game.
2. One validator, used by the editor and by the start: what the editor calls playable, starts.
3. In the painting editors a map that cannot be played can always be saved as a draft.
4. A save never depends on the map library.

## 4. Requirements

| ID | Requirement | Priority | Source / decision |
|---|---|---|---|
| R-01 | A map holds the eight ground kinds and renders them in the game | MUST | D-02, D-20 |
| R-02 | Set 2 to 9 start places; the first is the human | MUST | D-06 |
| R-03 | Check the map and name each problem with its place | MUST | D-07 |
| R-04 | The real game on a drawn map goes over the normal free-game set-up (rivals up to places minus 1, levels, fog, events, research victory) | MUST | D-08, D-18 |
| R-05 | Save, list, rename, duplicate, delete maps on the device | MUST | D-09 |
| R-06 | A game saved on a drawn map loads without the map in the library | MUST | D-03 |
| R-07 | Undo and redo in the editor | MUST | D-13 |
| R-08 | Start from a ready shape instead of an empty map | MUST for flow 2, else SHOULD | D-10, D-19 |
| R-09 | Export and import a map | MUST | D-26 |
| R-10 | Land units cannot leave a drawn map, unless the endless world is on (R-14) | MUST | D-22, D-25 |
| R-11 | A set-up with a drawn map is remembered apart from the random-world set-up | MUST | D-16 |
| R-12 | Paint single tiles | MUST for flows 1 and 3, later for flow 2 | D-14 |
| R-13 | The player chooses how many players there are and where each starts, also in an endless world; no stage drops this | MUST | owner, 2026-12-24 |
| R-14 | An "Endless world" switch, off by default: on, the world goes on at random beyond the map | MUST | D-25 |

Non-functional requirements:

| ID | Requirement | Priority |
|---|---|---|
| N-01 | Deterministic: the same map and set-up and world seed give the same start on VM and web | MUST |
| N-02 | The embedded map adds at most about 20 KB to a save (128 x 128, one character per tile); changes by play (events) are stored as overrides as in every game | MUST |
| N-03 | Painting stays fluid on a mid-range phone at 128 x 128 (not measured yet; stage 3 measures it) | SHOULD |
| N-04 | Targets of at least 48 dp (stricter than the HUD's 44), no gesture that is needed to do something (every gesture has a button) | MUST |

## 5. Glossary

| Term | Meaning in this concept |
|---|---|
| Drawn map | A map made by the player: size, one ground character per tile, start places, a name. |
| Start place | A tile where one player's settler begins. |
| Map library | The drawn maps stored on the device. |
| Draft | A saved map that the validator rejects; it can be edited, not played. |
| Ground kind | `GroundKind` of `game_world`: grass, water, mountain, iron, forest, stone, food, and new: fish. |

## 6. The concept

### 6.1 Overview

Editor (app) -> `DrawnMap` (data, `game_world`) -> validator (`game_core`) -> free-game start with fixed positions
(`game_core`) -> `GameState` whose map carries the `DrawnMap` -> save.

### 6.2 Rules

Map:

- Width and height 48, 64 or 96 (proposal; the format allows 32 to 128). The frame is centred on (0, 0).
- Everything outside the frame is open sea, as on a mission map: land units cannot go there, boats and aircraft can
  (movement does not ask `isValidPosition`, see `path_finder.dart` `_enterAt`), and nothing lies there (D-22).
- Ground: the seven characters of `SketchWorld` plus `h` (the new `GroundKind.fish`) for water with fish. The game adds
  no random resources at its start: what is in the map is what is there. A shape of flow 2 puts wood, stone, iron,
  wheat and fish into the map when it is made (visible in the preview), with at least one of wood, stone, iron and
  wheat within reach of every start (D-19).
- 2 to 9 start places (9 = the human and `GameSetup.maxOpponents` = 8), ordered; number 1 is the human.

Play: a free game. All rules as today. The set-up chooses opponents (at most `starts - 1`), levels, styles, fog,
events, city spacing and research victory. City spacing offers only values up to the smallest Manhattan distance
between the used starts (D-24), and a remembered set-up is capped the same way; "start distance" is hidden. Opponent *i* starts on place *i + 1*; unused
places are ignored.

Validator (`MapCheck`, pure function, returns a list of issues with a kind and a position):

| Check | Kind | Result if it fails |
|---|---|---|
| At least 2 start places, at most 9, none twice | blocking | |
| Every start on grass without resource (the city site rule) | blocking | names the start |
| At least 4 of the 8 tiles around every start are walkable (as `SettlerCircle`) | blocking | |
| At least 8 building sites (grass without a resource) within 4 tiles of every start (`CityArea.minSitesFor(1)`) | blocking | |
| All starts on one connected land (4-neighbour walk, iron mountains are walkable) | blocking in the first version (D-11) | names the start that is cut off |
| Starts at least 10 tiles apart (Manhattan distance, as `cityGap`) | blocking below 10, warning below 20 (proposal) | |
| Each start has wood, stone and food within 10 tiles | warning (proposal) | |
| Each start has iron within 15 tiles | warning (proposal) | |
| More than 600 walkable tiles on the connected land of the starts (`SettleWater.smallLand`, see 6.5) | warning | |

The rules of the circle start (`SettlerCircle`: a region of at least 3,000 tiles, 5 tiles apart, drawn positions) apply only
to drawn positions on generated worlds and are not used here (a 48 x 48 map has only 2,304 tiles). The table above is
the whole rule for drawn maps; a test checks that every map it accepts also starts.

A fish tile is water (`TileType.water`, resource food, amount 60 (proposal)); the validator treats it as water.

**Endless world** (D-25). Off (default): as above, open sea around the map. On: the map lies in the middle and
everything outside its frame is made like the free game's world, from the game's seed; the game then has no frame, as a
free game. Inside the map `groundAt` answers exactly. Outside it is null, also in an edge ring; the ring (8 tiles,
proposal) only changes `kindAt` (sea or land), so forests, resources and fish come from the generator as in a free
game. In the ring the kind of the nearest edge tile (the position clamped to the map; distance the larger of |dx| and
|dy|) wins with a chance that falls with the distance; the chance is compared with a smooth value (hashes on a 4-tile
grid, interpolated, plain integer arithmetic as `WorldGen._hash`), not one draw per tile, so the coast has no single
specks. A test counts isolated ring tiles. Start places stay inside the map and the validator checks only the map.
The rules of this section about the open sea and "no random resources", R-10 and "fish only where drawn" hold inside
the map only when the switch is on.

**Export and import** (D-26, D-29). The export is a short prefix with the version, then base64url of the map's JSON
(11.2, without the recipe) with run-length coded rows: chat apps cannot take `~` for strikethrough, and the text stays
short. White space is ignored on import. It is foreign input: the size limit (64 KiB, proposal) applies to the text and
again to the decoded data; every field is type-checked before use and any failure is a refusal, never a thrown error;
there are exactly `h` rows of `w` legend characters, starts are integer pairs inside the map, unknown fields are
dropped, and the id is always computed, never read. A name has at most 40 characters (the limit of rename too) and no
control, line-break or bidirectional-control characters. A text that is no map is refused, each kind with its own
sentence (incomplete, from a newer version, too large). A readable map then gets the same `MapCheck` as playing; one
with a blocking problem is imported as a **draft** (D-28). An import never overwrites a map (a taken name gets a
number); a full library or storage refuses with a message. A draft cannot be exported, and the button says why. No file
picker or share sheet, so no new package; it works in the browser and on a phone.

Warnings do not block. The connectivity and city checks call the engine's rules (`Tile.isWalkable`,
`BuildRules.citySiteError`) instead of copying them.

### 6.3 Numbers and tuning values

| Value | Number | Note |
|---|---|---|
| Sizes offered | 48, 64, 96 squared | proposal |
| Format limit | 32 to 128 | proposal |
| Start places | 2 to 9 | from `GameSetup.maxOpponents` |
| Blocking / warning distance | 10 / 20 tiles | proposal |
| Reach for wood, stone, food / iron | 10 / 15 tiles | proposal |
| Little land (warning) | 600 walkable tiles or fewer on the connected land of the starts | from `SettleWater.smallLand` |
| Edge ring of an endless world | 8 tiles | proposal |
| Largest imported text | 64 KiB | proposal |
| Autosave delay after a stroke | 1 second | proposal |
| Undo steps | 50 strokes | proposal |
| Maps in the library | 50 | proposal |

### 6.4 User interface and interaction

The three flows are portrait-first and share the frame; the engine part (6.1, 6.2, section 11) is identical. Pictures
are in section 7. Texts are new keys under `editor:` in `translations.json`, short and English first.

**Common to all three**

- Entry: no new start-screen button. "New free game" -> set-up, a new first panel **World: Random | My map** above the
  rivals (visible without scrolling). With "My map" a card shows the chosen map, "Start distance" is hidden and the
  rivals are capped at `starts - 1`.
- "My maps": one card per map (preview, size, starts, date) with Choose, Edit and "More" (Rename, Copy, Delete; delete
  is set apart and asks first) and "New map". A draft cannot be chosen and says why. Start 1 is labelled "You".
- A map gets a default name ("My map 1"). The painting editors (flows 1 and 3) save after a stroke (debounced by about
  a second, proposal) and on leaving; flow 2 saves when "Use map" is tapped (D-23); a write replaces the old copy only after it was read back. Tapping the title
  renames it.
- One word per thing: the editor sets **start places** (part of the map), the set-up sets **rivals**, capped at places
  minus 1 ("of N", the plus button off at the cap). Changing places later does not change a set-up already chosen; it
  is capped again when opened.
- The World switch exists only for the free game.
- Endless world: a switch in the World panel, under the World choice, only with "My map"; remembered with the drawn-map
  set-up. Export is in a map's "More", import is a button beside "New map" (place and form as agreed with the UX expert,
  section 18).
- Screen reader: start places and problems are labelled (number, position, problem); the problem list is the accessible
  way to the places on the map; the zoom hint is announced. The screens are checked at 200 % text scale.
- Undo and redo per stroke. Problems are a list, error and warning look different (icon and border), a tap on an entry
  jumps to the place.
- Touch: two fingers always move and zoom; one finger paints only in the visible mode **Paint** (switch Paint |
  Move), a second finger discards the stroke; painting starts only when a tile is at least 24 dp, otherwise a larger
  brush (see Zoom below); a start is moved by tapping it (it is highlighted), then tapping the new place, with undo. Targets at least 48 dp, text at least 12 sp, tools show a word, kinds differ
  by shape and not only by colour.
- Zoom: the map opens fitted to the screen; below the painting size one finger only moves and the screen says "Zoom in
  to paint". Above it: 24 to 32 dp per tile paints with brush 3 by default, above 32 dp with brush 1 (proposals). A
  128 x 128 map is about 3 dp per tile when fitted, so it is painted zoomed in.
- The palette is one row that scrolls (a fade at the edge shows there is more, as `edge_fade.dart` does); in landscape
  it is a grid in the side panel.
- The start tool is always visible beside the scrolling palette.
- Landscape: tools in a side panel, the map keeps the full height; checked at 844 x 390 and 800 x 330 with safe areas,
  and at 360 x 640 with text at 1.3.

**Conditions of the UX expert for the implementation** (2026-12-24, on the pictures of commit 3999265; the pictures
do not show them yet):

- At 360 x 640 with text at 1.3 nothing is cut off ("Mountain", the map name, "saved"), and flow 3's top bar does not
  take two lines that cover half the height.
- The question when leaving "Touch up" makes the safe choice the strong button ("Keep stamps"); the other is "Discard
  stamps", not "Go back".
- Every implementation step is shown to the UX expert again, with real screens.

**Conditions of the UX expert for the additions** (2026-12-24): the import error has no arrow (it leads nowhere); a
locked "+" says why ("Use a larger map"), and the limits 2 and 9 are as clear; the whole "Endless world" row can be
tapped and its off state has a contrast of at least 3:1; "Copy text" gets a short confirmation.

**Flow 1 "Paint"** (top-down editor). New map -> size and template -> paint with a palette (8 ground kinds, start,
fill, brush 1/3/5; the "Mirror" tool in the pictures is later, 6.8) -> "Done" runs the check -> back to the set-up -> Start game. 6 taps to the first real game,
painting not counted.

**Flow 2 "Shape"** (no painting needed). New map -> pick size and shape (island, lakes, two valleys, plains), move
sliders for water, forest and mountains, "Shuffle" (undo brings the map before back) -> tap to move the starts and set
the number of start places -> "Use map" -> Start game. "Touch up" (stamps) is optional and not in version 1. 6 taps to
the first real game.

- Generator: `shape(shape, size, water, forest, mountains, seed, places) -> DrawnMap`, a pure function. It places the
  starts on the largest land, clears the tiles round each, puts the resources near (D-19) and joins the starts by land,
  so every result passes `MapCheck` (tested for every shape at the slider ends, every size, many seeds).
- Start places: default 2; "+" adds one on the free grass of the same connected land farthest from the others; "-" removes the last. Up to 9 on every size (D-27). "Shuffle" and the sliders make a new map with fresh starts (undo brings the old one).
- Edit: an imported map has no recipe; it opens with its stored tiles, where starts and name can be changed, and
  "Make a new shape" (asks first, it replaces the tiles) leads to size, shape, sliders and "Shuffle".
- Edit: a map with a recipe opens with its stored map and starts; it is generated again only when size, shape, a slider
  or "Shuffle" is used. "Use map" replaces that map (saved games keep theirs).
- Leaving with unsaved changes asks first.

In flow 2, "+" and "-" set how many start places there are (2 to 9) and a tap moves each one (R-13). The generator
makes room for the chosen number (it clears the ground round each start and joins them by land), so the sliders never
lower it; "+" is locked at 9, or when moved starts leave no free place 10 tiles from the others, and says why.

**Flow 3 "Build in the world"** (3D view). New map opens a generated world in the real 3D view with a palette like the
build bar; tap or drag paints. "Test" starts a game on the map at once with the remembered drawn-map set-up (none yet:
all places taken, Easy); a fixed strip says that nothing is saved and leads back to the editor. "Done" goes to the
set-up for the real game. 5 taps to the first real game, 4 to the first test.

**Comparison and recommendation** (tap counts: from the start screen to the first real game, counted on the pictures,
with the defaults and no scrolling on 390 x 844; painting strokes not counted. Not measured with players.)

| | 1 Paint | 2 Shape | 3 In the world |
|---|---|---|---|
| First game without skill | medium: templates help | best | good to test, painting needs skill |
| Control over the map | full | low without stamps | full |
| Painting with a finger | good (flat tiles, zoom, brush) | not needed | hardest (small, overlapping tiles, buildings hide ground) |
| New code (app) | editor, palette, painter | shape generator, two screens, stamps | 3D picking and repaint of changed terrain, palette, test mode |
| Effort (section 16) | L | M | L+ |
| Looks like the game | no | no | yes |

**Recommendation: version 1 is flow 2 without "Touch up".** Shape, sliders, starts and "Use map" give a playable own
map in under a minute without finger painting and have the smallest new interaction risk. "Shuffle" draws a new seed and
keeps shape and sliders; the map is only kept when "Use map" is tapped. The data format, checker, "My maps" and set-up
entry are what painting needs too. Painting (flow 1 or its stamps) is stage 4, decided after version 1 was played; the
pictures of step 7 of flow 2 show that later step. Exit criteria of version 1 are in section 16. If the owner's aim is to
draw exact maps, choose flow 1. Flow 3 is the most fun to look at but costs the most and is the hardest on a phone.

### 6.5 Computer players and AI behaviour

No change to AI code is planned. The AI already plays on fixed maps with a frame (Europe); `LandParts` uses
`map.frame` (inactive with the endless world, which has no frame, as in a free game). One assumption matters here: `SettleWater` (`agents/rule_based/settle_water.dart`) calls land of at most 600
tiles poor when it has fewer than 8 resource tiles, no wood, or neither stone nor iron, and then ships settlers over
water (read, not run). "Land" is the walkable land its cities stand on, with connected starts the one region they
share (other islands do not count), so the validator counts that region and warns when it is that small.
Measured on 2026-12-25 (`analysis/ai_maps.dart`, run from `packages/game_core`): Medium computer players on five kinds of
shaped maps (48 to 96, 2 to 9 places), 60 rounds: all 147 sides had a second city.
Not verified: how it plays on very small or very narrow maps and on drawn maps with choke points; stage 2 runs AI
games on a few test maps before the editor ships. Sea-only maps are blocked (D-11) because the free game has always
guaranteed one connected land, so nothing proves that a computer player that must cross water behaves well.

### 6.6 Special cases and edge cases

| Case | Behaviour |
|---|---|
| Fewer opponents than start places | Places 2 to N+1 are used, the rest ignored. |
| Map changed after a game was saved | The save keeps its own copy. |
| Map deleted | Saves unaffected. |
| Two maps with the same content | Same id `drawn:<hash>`; harmless, the content is the same. |
| Start on the map edge | Allowed if it passes the checks. |
| Events on a drawn map (floods, meteorites) | As on any map; they change tiles, stored as overrides. |
| Fish | Only where drawn (no random fish), so a harbour is only worthwhile where the player put fish. A fish tile is `WorldKind.sea` for `kindAt` (reusing `SketchWorld` as it is would call it land). |
| Remembered set-up | The random world keeps its key (`setting_game_setup`). A drawn-map set-up has its own, with the chosen map's library key (`map.<number>`, not the content id `drawn:`, which changes with every edit) beside it. A missing or draft map falls back to "Random"; capping rivals never writes into the random-world memory. |
| Scenarios and missions | No World switch: it is a hidden option for every scenario; only the free game has it. |
| Chosen map deleted or turned into a draft | The set-up shows "Random" again and says so. |
| Copy of a map | A new entry "<name> 2"; same content, same id, harmless. |
| Rename | A small dialog from the title; empty keeps the old name; duplicate names are allowed. |
| Storage full while editing | A message ("Not saved: storage is full"), the edit stays in memory, the last saved copy stays intact. |
| Old save list | A save on a drawn map also records the map name (a new optional key), shown in the load list. |
| Older app version reads such a save | "Save not loaded" message, as for any unknown map. |

### 6.7 Comparison matrix

| | Today | With this concept |
|---|---|---|
| Worlds | generated, Europe, mission sketches | plus drawn maps |
| Start positions | circle, sites, code | plus places set by the player |
| Save of a map | id of a built-in or loaded map | drawn maps embedded |
| Set-up screen | rivals, distance, options | on a drawn map: no distance, opponents capped by places |

### 6.8 Future scope (named, not forgotten)

- Sea-only maps after AI games show the computer players cross water.
- A warning for narrow corridors between starts.
- Rivers and fords, more sizes, symmetric painting ("mirror").
- Placing buildings, units, ruins and goals (own missions).
- Regions and countries on a drawn map.

### 6.9 How to extend it later

A new ground kind: add it to `GroundKind`, the legend of the drawn map and `_groundTile`; add its button and text.
A new check: add a case to `MapCheck` and a text key. A new template shape: add a function in the shapes file.

## 7. Visuals: mockups and screenshots

Made by `analysis/render.sh` from the real app widgets and theme on a throwaway copy of the repository; the editor
screens are mockups and do not exist in the app. Portrait is 390 x 844 (safe areas 47/34), landscape 844 x 390 and
800 x 330 (safe areas 47/47/21), plus 360 x 640 with text at 1.3; the dark shapes are the simulated notch and home bar.
Pictures are stored at 1.5 x. Maps in the pictures are examples, not proposals for templates. Steps that are the same
in two flows (start screen, set-up, "My maps", whose draft card only occurs with a painting editor, and the set-up and game on "Two valleys" in flows 1 and 3) are the same
picture. Seen in the landscape game pictures and not checked on a device: the existing globe button of the game screen
lies under the simulated notch.

### Flow 1 "Paint"

![Flow 1](images/01-overview-flow1.png)

### Flow 2 "Shape"

![Flow 2](images/02-overview-flow2.png)

Version 1 as recommended is steps 1 to 6, 8 and 9; the "Touch up" button and step 7 (stamps) come with stage 4.

### Flow 3 "Build in the world"

![Flow 3](images/03-overview-flow3.png)

| # | Image | What it shows | Based on |
|---|---|---|---|
| 1 | [`images/01-overview-flow1.png`](images/01-overview-flow1.png) | Flow 1: all steps side by side | composite |
| 2 | [`images/02-overview-flow2.png`](images/02-overview-flow2.png) | Flow 2: all steps side by side | composite |
| 3 | [`images/03-overview-flow3.png`](images/03-overview-flow3.png) | Flow 3: all steps side by side | composite |
| 4 | [`images/f1-01-start.png`](images/f1-01-start.png) | Flow 1: Start screen | real app screen (unchanged) |
| 5 | [`images/f1-02-setup-random.png`](images/f1-02-setup-random.png) | Flow 1: Set-up with the new World switch (Random) | real set-up screen with a mockup addition |
| 6 | [`images/f1-03-mymaps.png`](images/f1-03-mymaps.png) | Flow 1: "My maps" list | mockup (app theme and widgets) |
| 7 | [`images/f1-04-new.png`](images/f1-04-new.png) | Flow 1: New map: size and template | mockup (app theme and widgets) |
| 8 | [`images/f1-05-editor.png`](images/f1-05-editor.png) | Flow 1: Editor | mockup (app theme and widgets) |
| 9 | [`images/f1-06-error.png`](images/f1-06-error.png) | Flow 1: A problem is shown and blocks playing | mockup (app theme and widgets) |
| 10 | [`images/f1-07-setup-mymap.png`](images/f1-07-setup-mymap.png) | Flow 1: Set-up with a chosen map | real set-up screen with a mockup addition |
| 11 | [`images/f1-08-play.png`](images/f1-08-play.png) | Flow 1: Running game on the map (2 places) | real game screen on a drawn map (engine `SketchWorld`) |
| 12 | [`images/f1-09-setup-mymap-l.png`](images/f1-09-setup-mymap-l.png) | Flow 1: Set-up, 844 x 390 | real set-up screen with a mockup addition |
| 13 | [`images/f1-10-editor-l.png`](images/f1-10-editor-l.png) | Flow 1: Editor, 844 x 390 | mockup (app theme and widgets) |
| 14 | [`images/f1-11-editor-s.png`](images/f1-11-editor-s.png) | Flow 1: Editor, 800 x 330 | mockup (app theme and widgets) |
| 15 | [`images/f1-12-editor-t.png`](images/f1-12-editor-t.png) | Flow 1: Editor, 360 x 640, text 1.3 | mockup (app theme and widgets) |
| 16 | [`images/f1-13-error-t.png`](images/f1-13-error-t.png) | Flow 1: Problem list, 360 x 640, text 1.3 | mockup (app theme and widgets) |
| 17 | [`images/f2-01-start.png`](images/f2-01-start.png) | Flow 2: Start screen | real app screen (unchanged) |
| 18 | [`images/f2-02-setup-random.png`](images/f2-02-setup-random.png) | Flow 2: Set-up with the new World switch (Random) | real set-up screen with a mockup addition |
| 19 | [`images/f2-03-mymaps.png`](images/f2-03-mymaps.png) | Flow 2: "My maps" list | mockup (app theme and widgets) |
| 20 | [`images/f2-04-shape.png`](images/f2-04-shape.png) | Flow 2: Shape and sliders | mockup (app theme and widgets) |
| 21 | [`images/f2-05-starts.png`](images/f2-05-starts.png) | Flow 2: Set the starts | mockup (app theme and widgets) |
| 22 | [`images/f2-06-error.png`](images/f2-06-error.png) | Flow 2: A problem is shown and blocks playing | mockup (app theme and widgets) |
| 23 | [`images/f2-07-touchup.png`](images/f2-07-touchup.png) | Flow 2: Optional stamps | mockup (app theme and widgets) |
| 24 | [`images/f2-08-setup-island.png`](images/f2-08-setup-island.png) | Flow 2: Set-up with a chosen map | real set-up screen with a mockup addition |
| 25 | [`images/f2-09-play-island.png`](images/f2-09-play-island.png) | Flow 2: Running game on the shaped map | real game screen on a drawn map (engine `SketchWorld`) |
| 26 | [`images/f2-10-shape-l.png`](images/f2-10-shape-l.png) | Flow 2: Shape, 844 x 390 | mockup (app theme and widgets) |
| 27 | [`images/f2-11-starts-s.png`](images/f2-11-starts-s.png) | Flow 2: Starts, 800 x 330 | mockup (app theme and widgets) |
| 28 | [`images/f2-12-confirm.png`](images/f2-12-confirm.png) | Flow 2: Question before leaving stamps | mockup (app theme and widgets) |
| 29 | [`images/f2-13-error-t.png`](images/f2-13-error-t.png) | Flow 2: Problem list, 360 x 640, text 1.3 | mockup (app theme and widgets) |
| 30 | [`images/f3-01-start.png`](images/f3-01-start.png) | Flow 3: Start screen | real app screen (unchanged) |
| 31 | [`images/f3-02-setup-random.png`](images/f3-02-setup-random.png) | Flow 3: Set-up with the new World switch (Random) | real set-up screen with a mockup addition |
| 32 | [`images/f3-03-mymaps.png`](images/f3-03-mymaps.png) | Flow 3: "My maps" list | mockup (app theme and widgets) |
| 33 | [`images/f3-04-editor.png`](images/f3-04-editor.png) | Flow 3: Editor | mockup (app theme and widgets) |
| 34 | [`images/f3-05-error.png`](images/f3-05-error.png) | Flow 3: A problem is shown and blocks playing | mockup (app theme and widgets) |
| 35 | [`images/f3-06-test.png`](images/f3-06-test.png) | Flow 3: Test game with the fixed strip | real game screen with a mockup strip |
| 36 | [`images/f3-07-setup-mymap.png`](images/f3-07-setup-mymap.png) | Flow 3: Set-up with a chosen map | real set-up screen with a mockup addition |
| 37 | [`images/f3-08-play.png`](images/f3-08-play.png) | Flow 3: Running game on the map (2 places) | real game screen on a drawn map (engine `SketchWorld`) |
| 38 | [`images/f3-09-editor-l.png`](images/f3-09-editor-l.png) | Flow 3: Editor, 844 x 390 | mockup (app theme and widgets) |
| 39 | [`images/f3-10-editor-s.png`](images/f3-10-editor-s.png) | Flow 3: Editor, 800 x 330 | mockup (app theme and widgets) |
| 40 | [`images/f3-11-editor-t.png`](images/f3-11-editor-t.png) | Flow 3: Editor, 360 x 640, text 1.3 | mockup (app theme and widgets) |
| 41 | [`images/f3-12-play-l.png`](images/f3-12-play-l.png) | Flow 3: Game, 844 x 390 | real game screen on a drawn map (engine `SketchWorld`) |

The owner's additions of 2026-12-24 (switch for an endless world, import and export; a mockup; the UX expert's answer is in section 18, the picture does not show the conditions yet and shows the export as raw text, not the form of D-29):

![Additions](images/04-additions-endless-import-export.png)

The screens as built (stage 3, real app, 2026-12-25; `flutter_app/test/screenshots/own_map_screenshots_test.dart`):

![The built screens](images/05-screens-flow2.png)

## 8. Where the content of this document lives

| Looking for | Section |
|---|---|
| What was decided, when and why | 9 |
| What was considered and rejected | 10 |
| Why the software is built this way | 11 (ADRs) |
| Pictures of structure and flow | 12 |
| What is unclear | 15 |
| What reviewers found and what was done | 18 |
| What changed in this document and when | 19 |

## 9. Design decisions

| ID | Date | Decision | Rationale | Status |
|---|---|---|---|---|
| D-01 | 2026-12-24 | Concept only; no app code | Owner's task | Decided |
| D-02 | 2026-12-24 | A drawn map is a `WorldSource` of exact ground, built on the `SketchWorld` legend | Existing seam; no new terrain engine | Proposed |
| D-03 | 2026-12-24 | The save carries the whole drawn map | A save must not depend on the library; 16 KB at most for 128 x 128 | Proposed (size: see D-17) |
| D-04 | 2026-12-24 | The id is `drawn:<FNV-1a of the canonical content>` | A cache key (`terrain_events.dart` keys on `mapId`) and a name; loading reads the embedded map, never looks the id up, so a 32-bit collision cannot load a wrong map | Superseded by D-17 |
| D-05 | 2026-12-24 | New ground kind "fish" | Drawn worlds get no random fish | Proposed |
| D-06 | 2026-12-24 | Start places are ordered, 2 to 9 | Matches `GameSetup` | Proposed |
| D-07 | 2026-12-24 | One validator in `game_core`; blocking errors and warnings | Editor and start agree | Proposed |
| D-08 | 2026-12-24 | A drawn map is the free game with another world (no `ScenarioState`) | Reuses set-up, victory, saves; no new scenario kind | Proposed |
| D-09 | 2026-12-24 | Maps live in the app's `SaveStore` under `map.<n>` | Works on web and devices | Proposed |
| D-10 | 2026-12-24 | Empty map never required: templates and a shape generator | Painting 9,000 tiles by finger is too much | Proposed |
| D-11 | 2026-12-24 | Starts must be connected by land in the first version | AI on sea maps not verified | Proposed |
| D-12 | 2026-12-24 | Entry via "New free game" > "Your world", no new start-screen button | UX expert: the start screen is full in landscape | Proposed |
| D-13 | 2026-12-24 | Paint/Move switch; two fingers always pan and zoom; targets 48 dp | UX expert | Proposed |
| D-14 | 2026-12-24 | Three flows are offered; recommendation: flow 2 first | Owner asked for a choice (6.4) | Decided (Go of 2026-12-24) |
| D-15 | 2026-12-24 | On a drawn map the frame is the valid area | Boats and settlers must not leave a small map | Superseded by D-22 |
| D-16 | 2026-12-24 | Drawn-map set-up has its own memory; World switch only in the free game | A 2-place map must not set the random world to 1 rival | Proposed |
| D-17 | 2026-12-24 | The id is two 32-bit FNV-1a values of size, rows and places (not the name); the embedded map is about 17 KB at 128 x 128. Supersedes D-04 and the size in D-03 | `terrain_events.dart` keys a process-wide cache on the id; loading never looks the id up | Proposed |
| D-18 | 2026-12-24 | Flow 3's "Test" skips the set-up and saves nothing; the real game goes over the set-up | Quick trial is the point of flow 3 | Proposed |
| D-19 | 2026-12-24 | Shapes write resources into the map; nothing is added at game start | Flow 2 has no painting, a map without ore is not playable | Proposed |
| D-20 | 2026-12-24 | A fish tile is water with food 60 | `GroundKind` needs one tile for it | Proposed |
| D-21 | 2026-12-24 | The World switch is the first panel of "New game"; "My maps" has "More" for rename, copy, delete; a start is moved by tapping it first; the start tool is always visible. The switch is labelled "World: Random / My map" (replaces the wording "Your world" of D-12) | UX expert on the first pictures | Proposed |
| D-22 | 2026-12-24 | The sea around a drawn map stays open to boats and aircraft. Supersedes D-15 | A real bound needs a new world capability asked in path finding, moving, spawning, dams and computer sea searches; missions already live with it | Proposed |
| D-23 | 2026-12-24 | Flow 2 keeps the recipe (shape, size, sliders, seed) in the library entry, saves on "Use map", and its generator places valid starts itself | Maps can be reshaped later; no half-made maps | Proposed |
| D-24 | 2026-12-24 | On a drawn map only city spacings up to the smallest distance between the used starts are offered | A wider spacing would stop a rival from founding on its place | Proposed |
| D-25 | 2026-12-24 | An "Endless world" switch, off by default; on, the map sits in a generated world (the sea of D-22 applies when off) | The owner's wish | Decided |
| D-26 | 2026-12-24 | Export and import of maps in version 1, as a text to copy and paste | The owner's wish; no new package, works on web and phone | Decided (form proposed) |
| D-27 | 2026-12-24 | Up to 9 start places on every offered size; the generator makes room for them | The owner: the player chooses how many and where | Proposed |
| D-28 | 2026-12-24 | An imported map with rule problems is kept as a draft; only unreadable text is refused. Changes that part of D-26 | UX expert's condition | Proposed |
| D-29 | 2026-12-24 | The export text is versioned, run-length coded and base64url, not raw JSON | Chat apps eat `~`; message limits | Proposed |

## 10. Alternatives considered

| ID | Alternative | Why it was considered | Why it was not chosen |
|---|---|---|---|
| A-01 | Write map files with `MapCodec` / `RasterWorld` | Exists, chunked, hashed | Made for thousands of tiles with a separate region file; no resource kinds (only water and mountains) |
| A-02 | New `StartKind DrawnStart` and a scenario per map | Sealed type forces every place to handle it | A drawn map changes only the world and positions; a scenario would add `ScenarioState`, hide options and touch menus and saves |
| A-03 | Register drawn maps with `Maps.register` and save only the id | Mirrors missions | Saves would depend on the library; process-global registry |
| A-04 | Seed-based maps only (no painting: share a seed) | Smallest | Not an editor; no control of starts |
| A-05 | External editor (file import, `tool/`) | No UI work | Not usable on a phone |
| A-06 | Paint on the isometric 3D view as the only editor | Looks like the game | Offered as flow 3; not recommended first (6.4) |
| A-07 | A new start-screen button "My maps" | Direct access | UX expert: no further button (D-12) |

## 11. Software architecture

### 11.1 Components and responsibilities

| Component | Package / file | New or changed |
|---|---|---|
| `DrawnMap` (size, name, ground rows, start places; canonical text and JSON codec, hash id) | `packages/game_world/lib/src/world/drawn_map.dart` | new |
| `DrawnWorld extends WorldSource` (frame centred on 0,0; `groundAt`, `kindAt`) | same folder; may reuse `SketchWorld` with an optional origin | new |
| `GroundKind.fish` and its `_groundTile` case | `world_source.dart`, `tile_map.dart` | changed |
| Shape generator (island, lakes, two valleys, plains) | `game_world/lib/src/world/map_shapes.dart`, pure function of shape, size, sliders, seed, number of places | new (R-08) |
| `TileMap.drawn(map, seed)`, `toJson` with `drawn` | `tile_map.dart` | changed |
| Drawn-map set-up memory (with the map's library key), map name in saves, rival count heading and steppers (`game_setup_screen.dart`) | `settings_service.dart`, `save_game_service.dart`, `load_game_screen.dart` | changed |
| Fixed start positions | `scenario/scenario.dart` `CirclePlan`, `scenario_start.dart` `_circleStart` | changed (only when a drawn map is given) |
| `MapCheck` | `game_core/lib/src/scenario/drawn/map_check.dart` | new |
| Reading a drawn map | `tile_map.dart` `fromJson` (the common point of every load): build from `drawn`, check version, row lengths, legend and places, fail on a `drawn:` id without data | changed |
| Second load entry | `game_starter.dart` `_load`: no `Maps.ensureLoaded` for a save with `drawn` | changed |
| Start chain | `SetupChoice.drawn` (`setup_choice.dart`) -> `initSinglePlayerGame(setup:, drawn:)` -> `CirclePlan.free(..., drawn:)` -> `_circleStart`; all three callers above | changed |
| Flood plan cache | `terrain_events.dart` `_plans`: the key gets the `mapId` (today only `_scans` has it) | changed |
| `MapLibrary` (list, read, write, delete) | `flutter_app/lib/services/map_library.dart` over `SaveStore` | new |
| Editor screens and painter | `flutter_app/lib/screens/editor/` (the flow chosen in 6.4) | new |
| Endless switch | `TileMap.drawn(map, seed, endless:)`, `SetupChoice` and `initSinglePlayerGame` carry `endless` with the map, `CirclePlan`, the drawn-map set-up memory | changed |
| Set-up screen (World switch, map chosen, hidden distance, capped opponents) | `start_flow.dart`, `game_setup_screen.dart` | changed |
| Texts | `translations.json`, `engine_texts.dart` for the issue kinds | changed |
| Test game (flow 3 only): not autosaved, way back to the editor | `services/recording/auto_saver.dart`, game screen | changed |

`game_scenarios` needs no change: a drawn map is not a scenario in the catalog.

The data owner is the library entry while editing; once a game starts, the game state owns its own copy.

### 11.2 Data model and persistence

Shape of the data (rows and width shortened to fit here):

```json
{"v": 1, "name": "Two valleys", "w": 8, "h": 2,
 "rows": ["~~~~....", "..ff..^^"],
 "starts": [[-3, -1], [2, 0]]}
```

- One string of `w` characters per row; the legend of section 6.2.
- Positions are tile coordinates of the frame (origin `-w~/2, -h~/2`).
- In the game save: `map: {seed, scenario: "drawn:<hash>", drawn: {...}, overrides: {...}}`.
- Every load goes through `TileMap.fromJson`, which branches on `drawn` **before** anything looks at the id: it builds
  the world from `drawn`, never calls `Maps.worldOf` for it, and never reaches the old `TileMap(scenario:)` shim (which
  silently gives a generated world for an unknown name). `GameStarter._load` skips `Maps.ensureLoaded` for such a save.
  Tests with an empty library through all three entries (`SaveGameService.loadGame`, `GameStarter.load`, replay), and a
  `drawn:` id without data fails.
- The hash covers size, rows and start places, not the name (renaming keeps the id). It is two 32-bit FNV-1a values
  (different offset bases), because the process-wide cache in `terrain_events.dart` is keyed by the id.
- In the library: one `SaveStore` entry per map (`map.<number>`, holding the map and its date); the list is made from
  the keys with that prefix, so there is no second list to keep in step. The prefix is added to `isSaveKey`
  (`move_saves.dart`), which copies such keys unchanged; stage 3 tests that move.
- Endless world: `endless` belongs to the game, not to `DrawnMap` (not in the content hash, the library entry or the
  export). A game save then has `scenario: "drawn:<hash>:endless"` and `map.endless: true`; `fromJson` builds
  `DrawnWorld(map, outside: the generator of the seed)` with `frame` null. A suffix and a field that disagree fail the
  load. The suffix keeps the two apart in everything keyed by seed and map id (`TileMap.props`, `TerrainEvents`,
  `TerrainHeight`, `game_map_3d.dart`).
- A flow 2 map also keeps its recipe `{shape, size, water, forest, mountains, seed}` in the library entry only (not
  hashed, not in saves).
- Not stored: validation results, undo history, previews (derived).
- Unknown `v`: the map is not loaded and a message says so.

### 11.3 Interfaces and commands

No new game command: the editor changes a `DrawnMap`, not a `GameState`. A recording starts with the whole state
(`game_recorder.dart`, `start`: `jsonEncode(state.toJson())`), so it carries the drawn map; stage 2 replays one to prove it.
`CirclePlan` gets an optional `drawn` (`DrawnMap`) and uses its places; `_circleStart` throws when there are more seats than places
or the map fails `MapCheck` (not `CirclePlan` itself, which is built outside the `try`); `GameStarter.startPlan` turns
that into `StartFailed` and `initSinglePlayerGame` returns false. The app shows a message and stays on the set-up (today `start_flow.dart` opens the game
screen even when `initSinglePlayerGame` returns false; the drawn path must check it).
`MapCheck.check(DrawnMap) -> List<MapIssue>` (kind, start index, position).

### 11.4 Determinism, performance and platform constraints

- A game without a drawn map runs the same code path and draws the same `GameRng` numbers (C-01). The determinism
  job stays green without the `game-change` label. That job plays generated worlds only, so it proves nothing about
  drawn maps; their own tests are in section 17.
- With a drawn map, positions are fixed; the settler id stream is as today.
- Flow 3 only: `game_map_3d.dart` drops all terrain when `mapId` changes, so its editor needs a stable working id and
  `withTiles` for strokes, and the content id only when the map is used.
- Hash and codec use `MapCodec.fnv1a`-style arithmetic, exact on the web.
- 128 x 128 is 16,384 tiles, fully within `TileMap`'s fast grid around the origin.
- `MapCheck` is a few flood fills (well under a frame at this size; not measured).
- The editor paints a cached picture of the map and repaints only the strokes' area.
- The shape generator may use `Random(seed)`; the result is stored as tiles, so it need not be equal across platforms.

### 11.5 Architecture decision records (ADR)

#### ADR-001: A drawn map is a world, not a scenario

- **Status:** Proposed
- **Date:** 2026-12-24
- **Context:** The missions have hand-drawn worlds; scenarios carry factions and regions the editor does not offer.
- **Decision:** `DrawnMap` is a world plus start places; the game is the free game (`CirclePlan`).
- **Consequences:** Small change, no menu or save change for others. A later editor for missions needs more.
- **Alternatives:** A-02, A-03.

#### ADR-002: The save embeds the map

- **Status:** Proposed
- **Date:** 2026-12-24
- **Context:** Maps are player data that can be changed or deleted.
- **Decision:** Embed `DrawnMap` in `map` of the state JSON.
- **Consequences:** Saves and recordings are complete on their own; up to about 17 KB more per save.
- **Alternatives:** A-03.

## 12. UML and other diagrams

### 12.1 Overview (block diagram)

```mermaid
flowchart LR
    UI[Editor and set-up, flutter_app] --> Lib[(MapLibrary / SaveStore)]
    UI --> Check[MapCheck, game_core]
    UI --> Plan[CirclePlan with a DrawnMap]
    Plan --> Start[ScenarioStart, game_core]
    Start --> State[GameState: TileMap over DrawnWorld]
    World[DrawnMap, DrawnWorld, game_world] --> State
    Check --> World
```

### 12.2 Structure (class diagram)

```mermaid
classDiagram
    class WorldSource {
        +kindAt(x, y)
        +groundAt(x, y)
        +frame
    }
    class DrawnMap {
        +name
        +width
        +height
        +rows
        +starts
        +id
        +toJson()
    }
    class DrawnWorld {
        +map DrawnMap
    }
    class MapCheck {
        +check(DrawnMap) List~MapIssue~
    }
    class CirclePlan {
        +seats
        +drawn DrawnMap?
    }
    WorldSource <|-- DrawnWorld
    DrawnWorld --> DrawnMap
    MapCheck --> DrawnMap
    CirclePlan --> DrawnMap
```

### 12.3 Behaviour (sequence diagram)

```mermaid
sequenceDiagram
    participant P as Player
    participant E as Editor
    participant C as MapCheck
    participant S as ScenarioStart
    P->>E: paint, set starts
    E->>C: check(map)
    C-->>E: issues
    P->>E: play
    E->>S: build(CirclePlan with map)
    S-->>E: GameState (map embedded)
```

### 12.4 Life cycle (state diagram)

```mermaid
stateDiagram-v2
    [*] --> Draft: new or template
    Draft --> Playable: check passes
    Playable --> Draft: edit breaks a rule
    Draft --> Draft: save
    Playable --> Game: play (copy in the save)
```

### 12.5 Logic (flowchart)

```mermaid
flowchart TD
    A[Check map] --> B{2 to 9 starts on grass with room?}
    B -->|no| X[Draft, show issue]
    B -->|yes| C{starts connected by land and at least 10 apart?}
    C -->|no| X
    C -->|yes| D{resources near every start?}
    D -->|no| W[Playable with warnings]
    D -->|yes| OK[Playable]
```

## 13. Impact analysis

| Area | Impact | Action needed |
|---|---|---|
| Game rules (`packages/game_core`) | New validator, drawn world in `TileMap`, fixed positions in the start | Stage 2, tests |
| Computer players / AI | None in code | AI games on test maps |
| Saves and migration | New optional `drawn` in `map`, map name in the save list; old saves unchanged; no migration | Round-trip and load tests |
| Replays, commands, determinism | No new command; recordings carry the map | Replay test on a drawn map |
| Backend / multiplayer | None | None |
| Endless world | Drawn world with a generator outside; `TileMap.frame` null then, so camera and minimap treat it as a free game | Stage 2b |
| Foreign input | Imported map texts are checked before use | Stage 5 tests |
| UI and rendering | New screens, entry in the set-up screen; 3D view renders any `TileMap` | UX expert agreement, l10n tests |
| Balance | Player-made maps can be unfair; accepted | Warnings in the checker |
| Performance | Editor painting | Measure in stage 3 |
| Documentation and tests | This concept, i18n keys, screenshots | With each stage |

## 14. Risks and mitigations

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| K-01 | AI plays badly on tight or odd maps | Medium | Medium | AI games on test maps in stage 2; warnings for little land |
| K-02 | Painting by finger is tedious or wrong tiles get painted | High | High | Templates and shapes, brush sizes, undo, separate pan mode (UX expert) |
| K-03 | The pseudo-language test finds cut tool names | Medium | Low | Icon plus short label; add each screen to the test |
| K-04 | Code elsewhere assumes a fixed map is a built-in one (`Maps.worldOf`) | Medium | Medium | Grep in stage 1; load test of a drawn save |
| K-05 | Scope creep (rivers, units, regions) | Medium | Medium | Non-goals; section 6.8 |
| K-06 | A narrow land bridge passes the checks and the computer players jam there | Medium | Low | A warning for narrow corridors is future work (6.8) |

## 15. Open questions

| ID | Question | Options | Recommendation | Needed by | Status |
|---|---|---|---|---|---|
| Q-01 | Which screen flow? | 1, 2, 3 (6.4) | 2, later with painting from 1 | Go | Decided 2026-12-24: the recommendation (flow 2) is built; the owner may still choose another |
| Q-02 | Islands without a land bridge (sea-only starts)? | block / warn | block in version 1 | stage 2 | Answered 2026-12-24 by the owner: islands without a land bridge later; boats and aircraft may use the sea around the map |
| Q-03 | Sharing maps as text in version 1? | yes / later | later | stage 3 | Answered 2026-12-24 by the owner: import and export now (D-26) |
| Q-04 | Does the UX expert agree to the pictures? | agreed / conditions / rejected | agreed with conditions (6.4, section 18); asked again before code | stage 3 | Answered 2026-12-24 for the concept |

## 16. Implementation plan

Effort is a relative size (S, M, L), not a date.

| Stage | Scope | Exit criteria | Must not change | Depends on |
|---|---|---|---|---|
| 1 (S) | `game_world`: `DrawnMap`, codec, `DrawnWorld`, `GroundKind.fish` with its `_groundTile` case; shapes if flow 2 | Unit and web tests; codec round trip; arch test | all behaviour | Go |
| 2 (M) | `game_core`: `TileMap.drawn`, save/load, `CirclePlan` with places, `MapCheck`, AI games on test maps | Save/load and replay tests; determinism green | free game, scenarios, missions | 1 |
| 2b (M) | Endless world in the engine: `DrawnWorld` with the generator outside and the edge ring, `endless` in the save beside the map (the map id gets a suffix, so caches keep the two apart) | Same seed gives the same world on VM and web; save, load, replay; computer games | a game with the switch off | 2 |
| 3 (flow 2: M, flow 1: L, flow 3: larger than L) | App: map library, screens of the chosen flow, set-up changes (with the endless switch), texts | pseudo screens test, UX agreement, screenshots; a first-time user plays an own map within five minutes (timed with at least three people) | other screens except the agreed entry | 2, 2b |
| 4 (M) | After flow 2: the painting editor. After flow 1 or 3: more templates and shapes. Both: warnings shown on the map | UX agreement | stage 2 data format | 3 |
| 5 (S, right after 3) | Export and import as text, with its screens | round trip; broken and oversized texts refused with a message; UX agreement | format v1 | 3 |

**Approval gate.** Nothing is built before an explicit "Go". Record it here: `Go: 2026-12-24, the owner: build right
after the Fable acceptance, the recommended flow (flow 2), in the stages above, one small pull request per stage.`
Usual rules for each: UX agreement before a code change that touches a screen, an Opus review, green `ci-ok`.

**Slicing into pull requests:**

| PR | Stage | Content | Changes behaviour |
|---|---|---|---|
| 1 | 1 | Data model, codec, world, fish | no |
| 2 | 1 | Shapes (the test that every shape passes `MapCheck` comes with PR 4) | no |
| 3 | 2 | World in `TileMap`, save and load, flood cache key | no (no way to make a drawn map yet) |
| 4 | 2 | Start with places, `MapCheck` | no |
| 5 | 2b | Endless world in the engine | no (no switch yet) |
| 6 | 3 | Map library | no |
| 7 | 3 | Screens, set-up entry and the endless switch | yes, the feature appears |
| 8 | 5 | Export and import | yes |
| 9 | 4 | Second editor or more shapes, warnings | yes |

Feature flags and compatibility: none needed; the entry appears with stage 3. Format version `v` in the map.

Rollback: revert the app entry; saves made on drawn maps would then not load, so keep stages 1 and 2 once released.

## 17. Test and validation plan

- Unit tests: the two set-up memories stay apart; a full store while editing; codec round trip, hash stable on VM and `dart test -p node`; `groundAt` of every legend character;
  each `MapCheck` rule with a tiny map; start places used in order; opponents capped; every start can found its city after all others have, for each offered spacing; each of the three
  New-game entries starts the chosen map.
- Determinism and replay checks: existing determinism job unchanged; new tests that a drawn map and a world seed give
  the same start state on VM and web (the new file is added to the `dart test -p node` list in `tests.yml` and
  `tool/check.sh`), and save, load and replay of a game on a drawn map.
- Balance and AI tournaments: AI games on test maps (open 48, pass 64, lakes 64, nine starts on 96); no crash, every
  side founds a second city by round 60 (proposal), at least 9 of 10 games; one of them a small land without ore.
- UI checks: screenshots of the new screens (phone portrait and landscape), pseudo-language screen test, tap targets.
- AI games include an endless island map and nine starts on 48; the generator tests nine starts on every size.
- Endless world: the tiles inside the frame are the map's, outside they repeat for the same seed; switch off is as before.
- Import: too long, not JSON, wrong version, wrong sizes, bad characters: each refused with its message; a readable map
  that cannot be played becomes a draft.
- Acceptance criteria: on a phone, from the start screen to a running game on an own map with two players in under
  five minutes by a first-time user (proposal).

## 18. Review log

| Date | Reviewer | Scope | Finding | Resolution |
|---|---|---|---|---|
| 2026-12-24 | UX expert (cloud session), input before the pictures | the three flow ideas | No new start button; save/copy/delete list; undo per stroke; fill; problem list with jump; paint/move switch; 48 dp; landscape side panel; show error case and tap counts | Accepted (6.4, D-12, D-13). Not yet an agreement to the pictures |
| 2026-12-24 | Haiku 1 ([summary](reviews/2026-12-24-haiku-1.md)) | whole concept | 32-bit id "never collides" | Accepted: wording (D-04, 6.6) |
| | | | UX agreement not recorded | Accepted: this log |
| | | | Free-game region rule versus validator | Accepted: 6.2 states which rules apply |
| | | | Recommendation weak, stamps make flow 2 two editors | Accepted: version 1 without stamps, Shuffle defined, exit criteria |
| | | | Fish model unclear | Accepted: 6.2 |
| | | | 44 px versus 48 dp; zoom and brush rule | Accepted: N-04, 6.4 |
| | | | Save size ignores overrides | Accepted: N-02 reworded |
| | | | `isSaveKey` and a map list | Accepted: no second list (11.2) |
| | | | Recordings unverified | Checked in `game_recorder.dart` (11.3) |
| | | | Choke points and test maps | Partly: more test maps, risk K-06, warning deferred (6.8) |
| | | | Palette looks cut off | Accepted: scroll with a fade stated (6.4) |
| | | | Tap counts and acceptance not measured | Accepted: counting rule stated, timed test in stage 3 |
| 2026-12-24 | Haiku 2 ([summary](reviews/2026-12-24-haiku-2.md)) | edge cases, engine assumptions | Set-up memory shared with the random world | Accepted: D-16, 6.6 |
| | | | Load path of a drawn save | Accepted: 11.2 |
| | | | Pictures show "of 8" rivals on a 2-place map | Accepted: pictures redrawn, 6.4 |
| | | | Autosave per stroke, storage full | Accepted: 6.4, 6.6 |
| | | | Units can leave a small map | Accepted: D-15, later replaced by D-22 |
| | | | Hash used as process cache key | Accepted: two hashes, name not hashed |
| | | | Scenario screens not covered | Accepted: free game only |
| | | | Missing flows, map name in the load list | Accepted: 6.6, 11.1 |
| | | | "Players" and "Rivals" mean the same | Accepted: "start places" and "rivals" |
| | | | Screen reader and text scale | Accepted: 6.4 |
| 2026-12-24 | UX expert, first pictures (commit 956ed60), no agreement yet | three overviews, 6.4 | World switch needs scrolling; start tool scrolls away, landscape 3D lacks brush and check; unclear which start moves; Shuffle and going back lose work; copy/delete only as icons; "Players" beside "Rivals"; mountain, iron, stone alike; position text and floating button in flow 3; safe areas and large text not shown; tap counts not comparable | All accepted: pictures redrawn, 6.4, D-21 |
| 2026-12-24 | Haiku 3 ([summary](reviews/2026-12-24-haiku-3.md)) | template, consistency, stages, AI, CI | Fish value breaks stage 1 alone | Accepted: case moved to stage 1 |
| | | | Flow 2 has no resources; R-01 and goal speak of drawing | Accepted: D-19, R-01, R-08, R-12 |
| | | | `SettleWater` thresholds not named | Accepted: 6.5, warning at 600, test |
| | | | Flow 3 test skips the set-up; its effort missing | Accepted: D-18, stage 3 |
| | | | Hash and size figures disagree; D-04 edited in place | Accepted: D-17 |
| | | | Determinism job cannot see drawn maps; node test list | Accepted: 11.4, 17 |
| | | | 4 versus 8 neighbours; example rows | Accepted: 6.2, 11.2 |
| | | | PRs do not map to stages | Accepted: 16 |
| | | | UX agreement to the pictures not an open question; ID order; history | Accepted: Q-04, reordered, 19 |
| | | | Same pictures captioned as different flows | Accepted: note in 7 |
| 2026-12-24 | Opus, pass 1 ([summary](reviews/2026-12-24-opus.md)) | architecture against the code, pictures | R-10 cannot be met through `isValidPosition` | Accepted: D-22 |
| | | | Start chain from the set-up missing, three entries | Accepted: 11.1, 11.3, tests |
| | | | Flow 2 under-specified | Accepted: 6.4, D-23, size control in the picture |
| | | | City spacing can block a start | Accepted: D-24 |
| | | | Pictures against own rules (start on forest, "of 8", iron warning) | Accepted: redrawn; the mock maps are now checked against 6.2 by the script |
| | | | App loads through `SaveGameService`, not `GameStarter` | Accepted: 2.1, 11.1, 11.2 |
| | | | Fish `kindAt`, flood plan cache, 3D rebuild in flow 3 | Accepted: 6.6, 11.1, 11.4 |
| 2026-12-24 | Opus, pass 2 | the changes of pass 1 | Start check in the wrong place; remembered map by content id; drafts in flow 2 and Edit unclear; little-land rule measured the wrong land | All accepted (11.3, 6.6, principle 3, 6.4, 6.2). Verdict: satisfied with these in |
| 2026-12-24 | UX expert, the finished pictures (commit 3999265) | all three flows | **Agreed with conditions**: all three may go to the owner; ten earlier points done, size choice in flow 2 fine. Conditions: no cut texts at 360 x 640 / 1.3; safe button strong when leaving stamps; ask again with real screens. The globe button under the notch is noted as an existing fault | Recorded in 6.4; Q-04 |
| 2026-12-24 | Fable agent, final acceptance ([summary](reviews/2026-12-24-fable.md)) | diff, template, code claims, pictures | **Accepted**, no blocking finding; seven small text points | All fixed. The UX expert's answers live in that session and are quoted in this log |
| 2026-12-24 | The owner, after the Go (relayed by the coordinator session and checked there) | flow 2 | Endless-world switch; number and places of the players stay choosable; import and export now; sea around the map is fine; islands later | D-25 to D-27, R-13, R-14, R-09, stages 2b and 5 |
| 2026-12-24 | UX expert, the additions (mockup picture) | endless switch, import and export, places | **Agreed with conditions**: place and form fit | Recorded in 6.4 and D-28 |
| 2026-12-24 | Opus, the addendum ([summary](reviews/2026-12-24-opus.md)) | engine design, import, order | PR order, ring noise, `endless` not in the save format, Edit of imports, places guarantee, export text, rules without "switch off" | All accepted: 6.2, 6.4, 11.1, 11.2, 16, D-29 |

## 19. History

| Date | Change |
|---|---|
| 2026-12-24 | UX expert agreed with conditions to the additions; Opus review of the addendum (D-28, D-29). |
| 2026-12-24 | The owner's additions: endless world, import and export, players and places (D-25 to D-27). |
| 2026-12-24 | Fable accepted; owner's Go recorded; status Accepted. |
| 2026-12-24 | UX expert agreed with conditions to the pictures (6.4, 18). |
| 2026-12-24 | Opus pass 2: four corrections; Opus and author agree. |
| 2026-12-24 | Opus review: D-22 to D-24, start chain, load path, flow 2 specified, pictures corrected. |
| 2026-12-24 | Challenge round 3 and UX feedback on the first pictures: D-17 to D-21, pictures redrawn. |
| 2026-12-24 | Challenge rounds 1 and 2: D-15, D-16, edge cases. |
| 2026-12-24 | UX: three flows with mockups (6.4, 7), UX expert's requirements (D-12 to D-14). |
| 2026-12-24 | Document created (architecture first). |

## 20. References

- Code: see section 2.1.
- Related docs: [scenario engine](../scenario_engine/ConceptScenarioEngine.md), [campaign](../campaign/ConceptCampaign.md), [i18n](../../i18n.md).
- External: none.

## 21. Appendix

The pictures are made by the script in `analysis/` (see section 7).
