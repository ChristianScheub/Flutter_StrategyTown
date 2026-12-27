# Scenario game: Europe (plan and status)

This file is the single source of truth for the Europe scenario. Whoever continues the work (a new
session, the hourly check-in, a person) reads it first and updates it in every pull request: the status
table, the work package they touched and the log at the bottom.

## Goal

Today the game is one long, nearly endless free game on a generated map. The plan has three new modes:

1. **Campaign** (later): a sequence of scenarios with progress.
2. **Scenarios** (this work starts here): fixed set-ups with their own map and goals.
3. **World domination map** (later): a map shaped like the real world, 64 countries, each with a computer player.

The first step is the **Europe scenario**: the real map of Europe, about 36 countries, each a player (the
human picks one country, all others are computer players). It is built so that the world map, further
scenarios and the campaign can reuse it: a fixed map, preset start positions per player, one common
difficulty, the existing win rule.

## Rules for this work (read before every change)

- **Only the scenario. Nothing else about the game changes.** The game dynamics, the rules, the economy,
  the interface of the running game and above all the **free, endless game** stay exactly as they are. No
  new game logic and no new interface except the selection at the start (the start screen, the scenario
  menu and the Europe set-up). Everything else is used as it is. If the scenario leads to performance
  problems, odd computer players or an overloaded interface (36 players, a big map), that is a separate
  problem for later: it is reported, not solved here.
- **One exception, decided by the owner on 2026-12-19: the display without fog of war** (see "Fog of war
  display" below). It changes what the free game shows, never its rules.
- **The computer players are not touched.** Nothing under `packages/game_core/lib/src/agents/` changes, and
  no tool or training file of the AI (`tool/train_es.dart`, `tool/saves/*`). The user and another agent
  are working on the AI logic at the same time. This work only uses the public API (levels, profiles,
  `AiHandicap.applyAtStart`). The AI has never started with seven cities: it is only checked that it plays
  without errors; odd behaviour is **reported, not fixed**.
- **Off means unchanged.** With the scenario not chosen, the game is byte for byte what it was:
  `dart run tool/determinism_check.dart` (in `packages/game_core`) gives the same lines as `origin/main`, old saves load, new keys
  are written to JSON only when they are not the default.
- Keep edits to shared files (`tile_map.dart`, `world_style.dart`, `game_setup.dart`,
  `init_game_for_gui_service.dart`, `start_screen.dart`) small; put new code into new files.
- Win rule is unchanged: the last player or the last alliance standing (`GameState._gameOver`).
- The CI must be green before a merge (`tests`: `dart test` in `packages/game_core`; `Deploy to GitHub
  Pages` builds the web app on pull requests; the Android build runs on pushes).
- Commit messages, code, comments and PR text describe the change only.

## Decisions

| Topic | Decision |
|---|---|
| Countries | About 36 real countries of Europe, **without Russia** (too big). Micro states join their neighbour (Monaco to France, Vatican and San Marino to Italy, Liechtenstein to Switzerland, Andorra to Spain, Luxembourg to Belgium, Isle of Man and the Channel Islands to the United Kingdom, Faroe to Denmark, Aland to Finland). Small islands (Malta, Cyprus) stay free land. Kosovo, Montenegro and North Macedonia form one country, **Western Balkans** (each alone is too small). Turkey is in (the part inside the frame). |
| Edge of the map | Land of Russia, North Africa and the Middle East is sea: a fixed edge of the world. |
| Scale | 8 km per tile, 592 x 517 tiles (as built), centred on the origin. Montenegro-sized countries still hold a capital and five cities. |
| Start of a country | A capital plus 5 to 8 more cities **by the GDP of the country** (from 1,000 billion US dollars 8, from 250 billion 7, from 50 billion 6, else 5; Natural Earth, 2019, summed over the parts of a merged country: 5 countries get 8, 13 get 7, 11 get 6, 7 get 5), placed on real cities and snapped to a free grass tile of the same country; one settler at the capital (the camera and the level handicaps need a settler). |
| Start resources | Scaled with the number of cities: 1 + 0.5 x (cities - 1) times the classic start. A first value, not tuned. |
| Difficulty | One level for **all** computer players, chosen in the scenario set-up (the existing levels). Later: a level per country by real strength. |
| Terrain | Seas and coasts from the real map; **real mountain ranges, big rivers with fords, and lakes** (see "Real terrain"). Forests and resources on the rest of the land: the classic generator. |
| City names | Real names live in the data table; showing them in the game is a later step. |
| Game flow | Start screen: "New game" becomes **"New free game"**; a new button **"Scenario Game"** below it opens a menu with one entry, "Europe". The Europe set-up looks like the free-game set-up: country list sorted A to Z, one difficulty for all computer players, the options that still apply (map section, fog of war, diplomacy, events, sky events, city spacing). "Start game" opens on your capital. The last choice is remembered. On the first visit Germany is preselected, and the whole list stays open for choosing another country. |

## Design

### Data (WP1)

- Tool `tool/europe_map/build_europe.py` (Python 3, Pillow, numpy). Inputs: Natural Earth (public domain)
  `ne_50m_admin_0_countries` and `ne_10m_populated_places_simple`, fetched from GitHub raw into a cache
  directory outside the repository. The script is deterministic.
- Projection: Lambert azimuthal equal-area around 15 E, 53 N, 8 km per tile, tile (0, 0) at the middle of the
  map, y growing to the south.
- Output, committed: `packages/game_world/lib/src/maps/europe/europe_data.dart` (generated; header names the
  tool). A run-length encoded raster of ids (0 sea, 1 free land, 2.. the countries) and the country table:
  id, name, capital, city sites (name, x, y; capital first), number of start cities. Pure Dart, no asset
  loading, so the web build and the command line tools read it the same way.
- Hand-written next to it: `europe_nation.dart` (`EuropeNation`, `EuropeSite`) and `europe_raster.dart`
  (`EuropeRaster`: decodes the raster once, `idAt`, `nationIndexAt`, `isLand`). Exported from `models.dart`.
- As built: 36 countries, raster 592 x 517 (22 KB encoded), 5 to 8 start cities besides the capital by the
  GDP of the country (`EuropeNation.gdp`, million US dollars from Natural Earth; tiers in
  `GDP_TIERS` of the tool), plus 3 spare sites each.
  A preview picture: `docs/pr-screenshots/europe/europe_map.png`. Re-running the tool gives the same file.
- Tests: `packages/game_core/test/europe_data_test.dart` (ids, tile counts, sites on their own land and
  apart, real capitals, layout, land borders connect and seas separate; the Oresund is kept open by a
  carved channel in the tool).

### Map (WP2)

- `WorldSource` (`kindAt(x, y)`, the `WorldKind` of a tile) is the interface `WorldGen` already offers;
  `WorldGen` implements it, `EuropeWorld` is the second implementation (reads the raster, outside it is sea).
- **Not a new `WorldStyle` value.** The free game's "World" switch (`new_game_screen.dart`,
  `new_game_dialog.dart`) lists `WorldStyle.values`: a third value would show up there. Instead
  `TileMap(seed:, scenario: 'europe')` carries the fixed map (`TileMap.europeScenario`, `TileMap.scenario`);
  `TileMap.nationIndexAt(x, y)` says which country a tile belongs to (-1 elsewhere). JSON gets a
  `scenario` key only when there is one, `props` carry it, old saves load as before.
- Checked: the existing `world_gen_test`, `events_terrain_test`, and `determinism_check` (in
  `packages/game_core`: `dart run tool/determinism_check.dart --seeds 7,52 --players 2,3 --turns 80`, and with
  `--classic`) give the same checksums before and after.
- Tests: `europe_world_test.dart` (water where the raster has sea, sea outside, the ordinary terrain on the
  land, determinism, wood/stone/food in every country, JSON, equality).
- Finding: the ordinary generator puts iron only on mountains, so some small flat countries (Albania, Belgium,
  Estonia, Latvia, Slovenia, depending on the seed) have none. WP3 adds a few iron deposits there (map
  content of the scenario, not a rule change); the generator stays as it is.

### Start (WP3)

- `GameSetup.scenario` (`'europe'` or null) and `GameSetup.nation` (country id), JSON only when set. For a
  scenario `levels[0]` is the one level of all computer players. The start sets the map with
  `TileMap(seed:, scenario: 'europe')` and gives a country without iron within 12 tiles of its capital two deposits (a mountain with iron outside every city's land).
- `EuropeStartService` (new file in `services/controlService/`, provider `europeStartServiceProvider`),
  called from the one-line hook in `InitGameForGuiService.initSinglePlayerGame` when
  `setup.scenario == 'europe'`: sets the fixed map, adds the players (the chosen country is
  `human_player_1`, the others `ai_player_N` in alphabetical order), sets the one level, founds the cities
  with `BuildRules.foundCity` (a temporary settler, so every rule is checked), gives the settler and the
  resources, adds iron where there is none, applies the level's `AiHandicap`, then fog, spacing, diplomacy
  and events as in a free game.
- Where a city goes: the nearest free grass tile of the country to its real site, up to 10 tiles away (the
  capital up to 24). The ordinary generator makes forests and mountains in blocks, and a real city can lie
  in one (there is no grass within 6 tiles of Prague, and round Belgrade the block is about 16 tiles wide);
  the terrain is not changed for it. The start cities are founded before the chosen city spacing is set, so
  with a wide spacing they stand closer together than a city founded later may.
- Measured over 10 seeds: the start takes 0.25 to 0.65 s (native, JIT), 268 cities in all, every country has
  at least 6 (the capital and 5), almost always as many as planned (Serbia fell short in 1 of 12 seeds). The
  capital is the first city founded. With the first reach of 14 the capital of Serbia fell back to another
  city in 4 or 5 seeds of 10 to 12 (up to 36 tiles from Belgrade); with 24 it stays within 18 tiles (about
  145 km) in 12 of 12 (found by the review, see WP6).
- Tests: `europe_start_test.dart` (set-up JSON, the players, the chosen country and the default, one level for
  all, cities on their own land and apart, settler and resources by cities, iron near every capital, the
  deposits are walkable mountains outside city land, the options, the head start of a level, same seed same
  game, save and load, a free game as it was, and three rounds of 35 computer players without errors).

### Interface (WP4)

- `start_screen.dart`: label "New free game" (the key `new-game` stays), new button `scenario-game`.
- `scenario_menu_screen.dart` (`ScenarioInfo`, the list of scenarios, only Europe), `europe_setup_screen.dart`
  (country list A to Z with the number of cities, Germany preselected; one difficulty for all as chips with
  the level's one-line explanation; city spacing (removed later for scenarios), starting zoom, fog of war, diplomacy, random events and sky
  events as in the free game), `StartFlow.scenarioGame` (menu, then set-up; Back from the set-up returns to
  the menu, Back from the menu to the start screen). The set-up is remembered under its own key
  (`SettingsService.loadScenarioSetup` / `saveScenarioSetup`), so the free game's remembered set-up is never
  touched.
- The free game's screens are not changed except the two labels on the start screen (key `new-game` stays).
- Tests: `flutter_app/test/start/scenario_flow_test.dart` (15): the start screen, the menu, the set-up on a
  wide window and a phone, every country can be picked, one level for all, the options, Back, what is
  remembered. The existing start-flow, new-game-dialog and storage tests pass. The Flutter SDK for them is
  installed in the scratchpad (`flutter_linux_3.50.3`, a git `safe.directory` given by environment variables,
  not by the global git config); the app tests are not part of the repository's CI, the web build is.

## Work packages and status

| WP | What | Status | PR |
|---|---|---|---|
| 0 | This plan, the hourly check-in | done | #204 |
| 1 | Map data pipeline and generated data | merged after its checks | #205 |
| 2 | Fixed Europe map through `TileMap(scenario:)` | merged after its checks | #206 |
| 3 | Start service, `GameSetup` fields, smoke test | merged | #209 |
| 4 | Screens | merged | #210 |
| 5 | Measurement and AI behaviour report (only at the end, report only) | merged | #211 |
| 6 | Review by Opus, fixes, close the plan | merged | #213 |

**State: all work packages are done and merged (2026-12-19).** What is not done is listed under "Open points
and risks" and in the review section; the next steps would be the world map with 64 countries, a level per
country by real strength, real mountain ranges, rivers and lakes, and the performance of 36 computer players
(especially on the web), which is a separate problem by the owner's rule.

## How the work is run (autonomous)

- One pull request per work package, from the branch `claude/vibrant-curie-9t4q7w` into `main`. After a
  merge the branch is reset to the new `origin/main` (it then holds only merged history) before the next
  package starts.
- Before a pull request: `git fetch origin main` and merge it into the branch; run the relevant tests
  (`dart test` for the touched area, `determinism_check` for the map and start packages). Update this file
  (status table, log) in the same pull request.
- Merge only your own pull request, with a merge commit as the repository does. The owner asked not to wait
  for the slow checks (the Android and iOS builds): merge when the tests and the web build are green, or at
  once on the owner's word, and watch `main` afterwards; a red `main` is fixed first.
- An hourly check-in (19:36, 20:36 and 21:36 Berlin time) wakes the session: read this file, look at open
  pull requests and their checks, continue with the first open work package.
- Cheap mechanical work (data tables, test boilerplate, text) may go to a Haiku sub-agent; its output is
  always read before it is committed. At the end (WP6) an Opus agent reviews the whole diff; its findings
  are checked, then fixed in a pull request.
- No Flutter or Dart SDK is installed in the cloud container by default. The Dart SDK for the command line
  tools comes from `storage.googleapis.com/dart-archive` into the scratchpad, never into the repository.

## Measurements and what the computer players do (WP5, report only)

`packages/game_core/tool/europe_sim.dart` plays the scenario with computer players only (the human is
played by the computer too) and prints the time of a round, players, cities, buildings, units, wars and agent
errors: `dart compile exe tool/europe_sim.dart` first, then e.g. `--seed 1 --rounds 150 --level hardRules
--every 10`. Compiled (AOT), one core, 36 computer players, one level for all, milliseconds a round (mean of
the 10 rounds up to the mark; ranges are different seeds):

| Round | Easy | Hard | Very hard | Hard, fog of war |
|---|---|---|---|---|
| 11 | 80 to 90 | 100 | 220 | - |
| 31 | 120 to 170 | 180 to 240 | 270 | - |
| 51 | 250 to 330 | 700 to 1,050 | 990 | - |
| 61 | 330 | 1,500 to 1,700 | 1,600 | 1,200 |
| 81 | - | 1,800 | - | 2,600 |
| 101 | 720 | 3,200 | - | - |
| 141 | 810 | 3,200 | - | - |

- Units: about 4,000 at round 150 (Easy), 9,300 at round 141 (Hard). The round time follows the number of units.
- Agent errors: none in any of 9 runs (up to 150 rounds). The start itself takes 0.2 to 0.4 s.
- Peace first: the first war declarations come at about round 50 (Hard: 28 pairs at war at round 51, 19 at
  round 91) or 90 (Easy); the first cities change hands at about round 90 to 100 (Hard: 304 cities at round 71,
  312 at 91, 361 at 141; the first countries are out at about round 100: 35 players at 101, 33 at 141). Easy
  has lost nobody by round 150 (355 cities). Nobody has won by round 150.
- The computer players found few cities early: 268 at the start, about 303 after the first rounds (each of the
  36 start settlers founds one), then almost constant until about round 100 (each country already holds 6 to
  9 cities); later it grows by conquest and by founding.
- Not measured: the browser build (one thread, JavaScript). A round that takes 3 s natively at round 100
  will take much longer there; with 36 players that is the known separate problem (see the owner's rule
  above), not solved here.

## Fog of war display (after the first try-out, free game included)

The owner could not make out Europe in the game, and without fog of war the map was not shown whole either.
Analysis (code, not a running game): there are two separate things.

1. **The rule** `GameState.fogOfWar`: what a player and the computer players may know (sight 12 tiles,
   `Vision`, `Perception`).
2. **The screen's "explored" area** `ExploredArea` (`flutter_app/lib/widgets/explored_area.dart`, never read by
   `game_core` or the computer players): every tile within 12 of an own building or unit, ever. It was applied
   **whatever the fog setting**: unexplored terrain was drawn dark, the mini map and the world overview framed
   only the explored land, and the overview showed rival cities only inside it. The free game's own help text
   ("Off: you see every rival") was therefore not true.

Done (the display only): `ExploredArea.showWorld(state)` (called where the screens track the explored area)
makes `showAll` true without fog of war, with a `box`: the whole map in the scenario of Europe, in a free
game (whose map has no end) the box round every building of every player and everything explored, plus 12
tiles, on a grid of 8. Only the display asks `shows`, `frame*` and `shownTiles`: the terrain is not drawn dark
and rival things are not faded, the mini map and the world overview frame and draw the whole box and show
every rival city. With fog of war it is all as before. `ExploredArea.contains`, `count` and the extents are
unchanged, so the automatic orders of the player (auto-harvest, auto-explore, which read them) and the round
report and army overview (which still list what was explored) behave as they did; the computer players are not
affected (nothing in `game_core` reads the area).

A side effect found by looking at a picture of the overview: with hundreds of rival cities (the scenario has
259) every name and every line to each of them made a thicket. With more than 12 rival cities
(`WorldOverviewData.crowded`) names and lines are drawn for the nearest 12 only; every city keeps its dot and
area; with fewer it is as before. Tests: `flutter_app/test/ui3d/shown_world_test.dart`.

### Countries on the maps (owner's wish: "who is where")

`flutter_app/lib/ui3d/hud/faction_view.dart` (`FactionView`, since the scenario engine's PR 5 (it was `nation_view.dart`, `NationView`), only for the Europe scenario, null in every other
game): a colour for each country (hues a golden angle apart over 285 degrees, none of them blue, because the
sea is blue and a blue country looked like water in the first picture), the place of its name (the tile of the
country nearest to the middle of its land), and what is written: the name and, without fog of war (or for the
own country), how many cities its player holds now, or "out". The world overview tints the land with the
country's colour (the own country in gold), draws the tiles on a border darker (gold for the own country) and
writes the names (the own country is always named, the others where the display shows their land). The mini
map tints the land too; without fog of war it draws only the rival cities, small (there were hundreds of
dots for every building). Tests: `flutter_app/test/ui3d/nation_view_test.dart` (14).

The owner's list after that, in this order: **rivers, lakes and mountain ranges like the Alps** (real data;
mountains without iron cannot be walked in this game, so ranges need passes and the flat small countries need
care), then **start cities that are built up**: a city with its land round it and farms, lumber camps, mines and
more, not only the city centre. Neither is built yet.

## Real terrain (rivers, lakes and mountain ranges like the Alps)

Asked for by the owner after the first try-out. The tool `build_europe.py` now also writes a second raster,
`europeTerrain` (same encoding as the country raster): bit 0 a mountain range, bits 1 and 2 the water on the
land (1 river, 2 lake, 3 ford). `EuropeRaster.terrainAt/isMountain/waterAt`, `EuropeWorld.kindAt` (river, lake,
ford) and `TileMap` (a mountain tile on the real ranges, none of the generator's own) read it.

- **Mountains** from real elevation: the AWS Open Data terrain tiles (Terrarium encoding, zoom 6, 182 tiles
  fetched into the cache directory; the dataset's page names its sources and terms), the mean height of each 8
  km tile and its rise over the 5 x 5 tiles round it: at least 1,500 m mean and 500 m above the surroundings (so
  the high plateau of Anatolia is not a wall), or a narrow high ridge (2,800 m, 1,200 m mean: the Pyrenees).
  3,161 tiles: Switzerland 32 %, Austria 17 %, Italy 7 %, Turkey 14 %, Western Balkans 7 %, Spain and France 2 %;
  none in the flat countries. Highland is **not** turned into forest (the Meseta of Spain is 600 to 1,000 m and is
  farmland). A mountain without iron cannot be walked, as in the whole game; three in ten hold iron and can
  (about the generator's own rate), the valleys and low saddles between the ranges are below the limit and
  stay open, so the Alps have passes and coasts at both ends (a test walks Austria to Italy and France to Spain
  over the raster alone).
- **Rivers** from Natural Earth (scale rank 6 and up: Danube, Rhine, Seine, Loire, Elbe, Oder, Vistula, Dnieper,
  Po, Rhone, Ebro, Tagus, Thames, ...): one tile wide, 2,473 tiles, water that cannot be walked; **300 fords**
  (a ford of one tile about every 8 tiles along a river, tiles that can be walked), so rivers slow an army but
  do not wall a country off. **Lakes** (rank 5 and up: Vanern, Vattern, Malaren, the Finnish lakes, Constance,
  IJsselmeer, ...): 1,022 tiles. The floods of the events now follow the real rivers (the flood scan uses the
  map of Europe since the review fix) and the real coast.
- Switzerland keeps room (32 % mountain, 9 % water of 651 tiles) for its capital and 7 cities. With this terrain
  every country got its planned number of cities in all 12 test seeds (before, Serbia fell short once) and the
  capital stays within 6 tiles of the real one (before, up to 18). 49 Europe tests; 144 tests with the old world
  and event tests; `determinism_check` unchanged; 36 computer players, 120 rounds Easy and 70 rounds Hard: no
  agent errors, round times as before.
- The iron deposits the start adds where a country has none near its capital stay (many countries have no real
  mountains).

## Built-up start cities

Asked for by the owner: a start city was only the city centre, no circle of its own and no farms, mines or
other buildings. `EuropeStartService._buildUp` (after the cities and the iron deposits are placed) now gives
every start city, directly (nothing is paid, nothing needs to be researched, as with the cities themselves):

- **A level**: a town (level 3, a core of radius 3) for every city, level 5 (radius 4) for the capital of a
  country (its first city). A city whose core has no room for its housing stays a village (level 2, needs no
  people): 13 of 2,680 in ten seeds.
- **Housing** on the core (2 in a town, 3 in the capital; housing gives the people a level needs: two per level
  and three per housing level), so that every city has the people its level needs (checked for 2,680 cities).
- **Farms** (2, outside every core, as the game's rule says), **lumber camps** (2, forest with wood first, then any
  forest) and **mines** (1, on stone or iron) in its countryside, on the nearest free tiles of the country of the
  city, everything outside the cores except the housing.
- Parameters are constants of the service (`cityLevel`, `capitalLevel`, `housing`, `capitalHousing`, `farms`,
  `lumberCamps`, `mines`): first values, not tuned.

Measured (seed 5): 268 cities with 1,883 buildings (568 housing, 520 farms, 321 lumber camps, 206 mines); the
start takes 0.2 to 0.5 s; Germany earns about 65 to 78 wood, 73 to 82 stone, 25 to 28 iron and 200 food a round
from the first round on (a computer country about 50 to 65 wood, 40 to 55 stone and 115 to 136 food). Over ten
seeds 29 of 2,680 cities have no farm in reach (1 %). 36 computer players, 100 rounds Easy and 60 rounds Hard:
no agent errors; the round time is about 30 % higher than with bare cities (Easy round 101: 740 ms against 529;
Hard round 61: 1,490 ms against 1,150), because there are 70 % more buildings. Tests: five new ones in
`europe_start_test.dart`.

## Real city names

Seen by the owner in the web build: the cities were called "Riverford 5", "Stonebridge" and so on (the free
game's names, picked by position), not Berlin or Paris. `CityNames` now takes, in the Europe scenario
only, the real name of the nearest free site of the nation table (`EuropeSite.name`, from Natural Earth) for a
city that stands within 26 steps of one (the capital is founded up to 24 tiles off its site). The nearest pairs
of city and site come first, so a site names one city at most. A city founded elsewhere later (by a player) is
named as in a free game. Names are shown only (no rule and no computer player reads them);
the free game's names are untouched (`city_area_test`). Tests: two new ones in `europe_start_test.dart`
(every start city carries a real name, all different, the capital the first site of its country; a far city
gets a free-game name).

A city keeps the name it got: it is saved with the city, so a new city only gets a name no standing city carries
(`rules/city_names.dart`).

## World overview made readable (owner's screenshot from the web build on a phone)

The overview drew every tile as a point of one pixel (gaps on a phone, where a tile is 0.6 pixels), every one
of 259 rival cities as a large white-edged square, and wrote the name of every country, the nearest cities and
eight march labels on top of each other; the "March" card lay over the land. Now (`world_overview.dart`):

- **The land is one picture** (`ui3d/render/world_image.dart`, a pixel per tile: terrain, the country's colour,
  gold for the own country, a darker pixel on borders), drawn scaled and smooth. It is made once when the
  overview opens (and kept for the same shown world), in the background (slices of 6 ms a frame, for the web has one
  thread and Europe is 300,000 tiles: 0.2 s on a desktop VM, more in a browser), so the land appears a moment
  after the window opens; the far view of the map uses the same class.
- **Marks and names are the same size on the screen at every zoom** of the viewer (they are drawn the other
  way round), and the zoom decides what is written: the own country and the own cities first, then the other
  countries from the largest, then the way to the nearest rival cities and their names; a name that would
  lie over another one is left out, so zooming in shows more. A country is named with its number of cities
  from zoom 1.6 (the own one always). With very many rival cities the marks are small (no white edge) and only
  three march labels are written; the dashed area round a rival city appears when it is 26 pixels wide.
- **On a phone** (narrower than 600 px) the title is smaller, "Close" is an icon, and the march and spacing
  cards sit at the bottom edge, not over the land; the land has less margin at the sides.

Tests: `world_image_test.dart` (the picture, its colours, borders and gold, made once), three in
`world_overview_test.dart` and `nation_view_test.dart` (names by zoom, phone layout, fixed mark size). The
Europe picture was looked at in a phone and a desktop size (real fonts, see the log).

## Zooming far out on the map (all game modes, on the owner's wish)

The map could only zoom out to 0.25 (a few thousand tiles), so Europe (592 x 517 tiles) was never in one picture.
Now the 3D map zooms out until **the whole shown world is on the screen** and the view goes over, without a jump,
into the world picture (`ui3d/camera/iso_camera.dart`, `ui3d/render/far_world_painter.dart`,
`ui3d/widgets/game_map_3d.dart`). It is the map's zoom, so it holds in every game mode (free game, scenario); the
game itself, the computer players and the rules are untouched.

- **The zoom floor** is where the shown world fits the screen (`IsoCamera.fitZoom`, with the upright turn below
  taken into account): the tiles explored with fog of war, the box of the world without it (see "Fog of war
  display"), all of Europe in the scenario. A world that fits at 0.25 keeps exactly the old range (a young free
  game looks as it always did), the lowest zoom is 0.01. The floor grows with the explored land.
- **Three steps, by zoom** (the constants are in `IsoCamera`; first values): from 0.22 to 0.15 the picture of the
  whole world (`WorldImage`, the same as the overview's: a pixel a tile, country colours, borders) fades in over
  the terrain while the terrain's things (units, buildings) fade out; at 0.15 the terrain is no longer drawn at
  all (so the far view costs one image, a few hundred small city marks and some names, not thousands of
  terrain chunks). From 0.12 to 0.06 the world **turns upright**: the isometric tilt is blended into a flat
  map with north up and square tiles, as the world overview shows it (the camera's projection is one blend of the
  two, so the picture, the marks and the mini map's frame all follow). At the floor of a large world it is flat.
- **Marks**: the own cities larger, the cities of the others (those the display shows) as small marks; in the
  Europe scenario the names of the countries, the own one in gold, once the map is upright (an overlapping name is
  left out). Units and the other buildings are not drawn in the far view.
- **Input**: drag, pinch, mouse wheel and the zoom buttons work as before (the world is kept in view: at most 15 %
  of a side stays empty, and a world smaller than the screen is centred); a **tap** on the far view (where nothing
  can be selected) flies to the place and zooms in to 0.35. Taps on the terrain are as before.
- **The picture is made in the background** (6 ms slices a frame, `WorldImage.ensure(background: true)`) as soon as
  the map is zoomed out below 0.5, so it is there when the far view fades in; the old picture stays until the
  new one is done (with fog of war it is made again when the explored land changes).

Tests: `camera_test.dart` (twelve: the blend of the projection, round trips at every zoom, zooming and dragging keep
the point under the finger, the fit and the floor, keeping the world in view), `far_view_test.dart` (ten: old range
for small worlds, the floor and the flat whole world, the fade, the marks, tap-to-zoom, a drag cannot lose the world,
the Europe names and picture). Looked at in rendered pictures (real fonts) at zoom 0.25, 0.19, 0.16, 0.13, 0.10,
0.08, 0.06 and the floor. **Not yet seen in a running game on a phone or in a browser**: how it feels (the steps
are first values), and how the web copes (the picture is built on one thread).

## Start cities by country (capital included; by GDP)

9: Germany, United Kingdom, France, Italy, Spain (GDP from 1,000 billion US dollars).
8: Netherlands, Turkey, Switzerland, Belgium, Poland, Sweden, Austria, Norway, Ireland, Denmark, Finland,
Czechia, Romania (from 250 billion).
7: Portugal, Greece, Hungary, Ukraine, Slovakia, Bulgaria, Belarus, Croatia, Lithuania, Slovenia, Serbia
(from 50 billion).
6: Latvia, Estonia, Western Balkans, Iceland, Bosnia and Herzegovina, Albania, Moldova (below 50 billion).
Planned in all: 268 cities in 36 countries. In 12 test starts every country got its planned number except
Serbia once.

## Review by Opus (WP6)

An Opus agent reviewed the whole topic against the rules above (files, not my conclusions). No critical
finding; rules 1 to 5 hold (free game unchanged, nothing under `agents/` touched, no new logic or interface
beyond the selection at the start, cities by GDP, the country list). Real findings, each checked and fixed
(the test of the fix fails without it):

- **Floods used the wrong map** (`TerrainEvents.scan` made its comparison map without the scenario, so it
  looked for rivers a generated world has and Europe does not, and many coast countries got no flood at
  all). Now it uses the scenario too, and the cache key has it. A free game is untouched (scenario null).
- **The map did not open on the player's capital** (`cameraPosition` stayed at the origin, 65 to 460 tiles
  away). The start now sets it to the capital of the human country.
- **A test was green only for one seed** (the capital is the first city and near the real one): now six
  seeds, and the reach of the capital was raised from 14 to 24 (see above).
- Small: no level, an unknown one or one that cannot be played fell back silently to a default profile
  (now Easy, set explicitly, also in the set-up screen); two tests did not compare the map (they do now);
  the plan said more than the code does (iron, the city numbers, the Serbia numbers, all corrected here); the
  generator's inputs are the master branch of Natural Earth, so their SHA-256 is recorded and a different
  file is reported.
- Not done on purpose: a test that pins the free game's start to a fixed checksum of the old code (it would
  break whenever someone else changes the start or the computer players; `determinism_check` is the guard).
  Known, not changed (the "Starting zoom" option, which had no effect on the way from the start screen, was
  removed later): the start runs in one go (on the web the screen will stand still for a moment after
  "Start game"), a double tap opens two menus (as in the free game).

## Open points and risks

- The AI starts with seven cities for the first time and plays 36 players on a 592 x 517 map: its
  behaviour and the round time (especially on the web, one thread) are measured in WP5 and reported to
  the owner, not tuned.
- Balance of the start resources and of the number of start cities is a first guess.
- Kosovo / Western Balkans is a political choice made for playability; it is one line in the nation table.
- Like the real map, the capital of Denmark lies on an island (Zealand), apart from Jutland, and the United
  Kingdom, Ireland, Iceland, Italy's islands and the Greek islands need boats.
- Small rivers and lakes, and hills, are not on the map (only the big rivers, the bigger lakes and real mountain ranges).

## Log

- 2026-12-19: plan written (WP0). Decisions above agreed with the owner.
- 2026-12-19: WP0 merged (#204), hourly check-in set up (19:36 to 21:36 Berlin). WP1: the tool, the
  generated data, the decoder and the data tests; the picture of the map is in `docs/pr-screenshots/europe/`.
- 2026-12-19: WP2 (in review): `WorldSource`, `EuropeWorld`, `TileMap(scenario:)`; a bug of the decoder fixed
  (`EuropeRaster.nationIndexAt` gave -2 for sea). The free game's checksums are unchanged.
- 2026-12-19: WP3 (in review): `GameSetup.scenario` and `.nation`, `EuropeStartService` and its hook, iron
  deposits where a country has none, tests (17). Finding: the generator's forest and mountain blocks leave
  some real city sites without grass; cities move to the nearest free grass tile.
- 2026-12-19: the number of start cities now follows the GDP of the country (owner's wish), not its area:
  the tool, `EuropeNation.gdp`, the data and a test for it changed. Full `dart test` of `game_core` before
  this change: 894 passed.
- 2026-12-19: WP3 merged (#209), merged on the owner's word before the slow builds had finished. WP4 (in
  review): "New free game", "Scenario Game", the scenario menu and the Europe set-up (15 widget tests).
  Measurements with 35 computer players are started (see WP5).
- 2026-12-19: WP4 merged (#210). WP5 (in review): `tool/europe_sim.dart` and the measurements above. The
  check of this file against the code (a Haiku agent, read afterwards) found three real slips, now fixed: a
  stale map size, a command without its directory, and the status of WP4.
- 2026-12-19: WP5 merged (#211). WP6 (in review): the findings of the Opus review fixed (floods, camera,
  capital reach, level fallback, tests, plan text, generator input check); the free game's checksums are
  unchanged (`determinism_check`).
- 2026-12-19: WP6 merged (#213). All work packages done; the hourly check-in is switched off.
- 2026-12-19: after the first try-out by the owner: without fog of war the display shows the whole world (see
  "Fog of war display"), free game included, on the owner's word; the pull request was merged at once.
- 2026-12-19: countries on the maps: colours, borders, names with the number of cities, the own country in
  gold (overview and mini map). Queued by the owner: rivers/lakes/mountains (Alps), then built-up start cities.

- 2026-12-19: real terrain: mountains from elevation, big rivers with fords, lakes (see "Real terrain"). Next on
  the owner's list: built-up start cities (a city with its land round it, farms, lumber camps, mines).
- 2026-12-19: built-up start cities (level, housing, farms, lumber camps, mines). Real terrain merged (#219).
- 2026-12-19: the owner's screenshot of the world overview (web, phone): the overview is hardly readable (259 rival
  squares, names and march labels on top of each other) and the city names are not those of the real cities.
  Real city names first (see "Real city names"), then a readable overview, then zooming far out on the map.
- 2026-12-19: real city names merged (#221). World overview made readable (see "World overview made readable"):
  the land as one picture, marks and names of fixed size by zoom without overlaps, a phone layout.
- 2026-12-19: zooming far out (see "Zooming far out on the map"), asked for by the owner for all modes; the
  overview readability (#222) is merged.
