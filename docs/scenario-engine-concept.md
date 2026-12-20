# Scenario engine: concept (v6.4, planning only, nothing is implemented)

Status: **v6.4**, after six review rounds with Opus, an architecture review by Fable and the owner's decisions of Dec 2026. **No code of this concept exists and none is
written before the owner gives an explicit "go".** The log at the bottom says what each round changed.

## 1. Purpose

The free, endless game is the central gameplay. Scenarios (Europe today; later e.g. medieval Europe, the American Civil War, WW2
worldwide, WW1 Europe, Vietnam, Rome under Caesar, ...) and a campaign **reuse that gameplay as completely as possible**: the same rules,
units, buildings, economy, research, combat, diplomacy, victory and defeat, scoring, computer players and screens. They are not a second
implementation of it and never copy its code. What differs is the small set of things that make a scenario meaningful: **the map, the factions,
the start state (including the research, the era and the buildings each faction starts with), the start diplomacy, and which setup options are
fixed**. All of it lives in **one file per scenario**.

> A scenario is **one declarative file** (plus its generated map data). The free game is the game with no scenario.

## 2. Hard constraints and decisions of the owner

1. **`packages/game_core/lib/src/agents/` is not changed** (the owner and another agent work on the AI), nor `tool/train_es.dart`,
   `tool/saves/*`. A scenario reaches the AI only through `GameState`.
2. **The gameplay rules stay as they are for every scenario**: victory and defeat (last player / alliance standing), scoring, eliminations,
   research, economy, combat. **No bans** (a faction that starts far ahead, or an AI, can develop on and get an air force, whatever the age
   of the start). No scenario objectives, no time limits, no per-player defeat rules in v1.
3. **Units and buildings are central.** Scenarios never invent or add them; a new unit is added centrally and then exists in the free game too.
4. **Saves and replays of the test phase may break.** Nothing is published; no migration, no version bookkeeping, no checksum compatibility with
   old files. The free game's `determinism_check` stays as a **regression proof** that the free game itself is unchanged (it may be re-baselined
   on purpose when the free game is changed, never because of a scenario).
5. **Neutral land stays free land** (as in the Europe scenario today).
6. The flat 2D map (`widgets/game_map.dart`) is a relic: ignored. The realistic scene map (`ui_scene`) is someone else's work.
7. Coding practice: DRY, small modules, one-way dependencies, everything new is tested. **Performance is not a design criterion** of this concept.

## 3. Where we are (measured, Dec 2026; checked against the code in the reviews)

- Code base 102,700 lines (`game_core` 46,000, of which the AI 16,400; app 56,600); 15 scenario PRs.
- Europe-only code: 1,029 lines in 9 files + generated data (66 KB) + a Python generator (632 lines): about 1 %. Engine hooks: about 125 changed lines in
  8 core files; AI: 0 lines.

**The honest answer to "is it scattered?": today, yes.** The Europe scenario's configuration is spread over `EuropeStartService` (constants: levels,
reach, resource scaling), `europe_data.dart` (nations, cities by GDP), `scenario_menu_screen.dart` (`ScenarioInfo`), `europe_setup_screen.dart`
(which options are shown, their defaults), `settings_service.dart` (default nation), `tile_map.dart` (the id and the type test), `city_area.dart`
(city names) and the display (`NationView`). Adding a second scenario would touch all of them. That is what this concept removes.

Seams that already work: `TileMap` holds a `WorldSource`; `initGameForGuiService` dispatches to a start of its own (one `if`); `GameSetup.scenario` /
`.nation` are optional; `GameState` is immutable and `CityArea` is derived; `TurnOrchestrator` applies the AI levels from `state.aiLevels` each round.

What leaks: the scenario identity is a type test (`_world is EuropeWorld`, `fromJson` maps `'europe'`); `CityArea`, `ExploredArea.showWorld`, `GameMap3D`,
`MiniMap3D`, `WorldImage`, `WorldOverview`, `settings_service` know Europe; **faction identity is never stored** (`NationView` matches by display name, the map
finds "my country" by the first city's position); start helpers are private to `EuropeStartService`, which is driven by Riverpod; the Europe set-up screen
**duplicates** the option widgets of `new_game_screen.dart`.

## 4. What differs between scenarios (the matrix)

Legend: **=** exists today and is enough, **+** a field of the scenario file, **!** a central engine change that is not scenario-specific (10).

| Variation point | Europe 2020 | Medieval Europe | American Civil War | WW2 worldwide | WW1 Europe | Vietnam | Rome (Caesar) |
|---|---|---|---|---|---|---|---|
| Map and borders | = real raster, 8 km | + other borders | + states, rivers | + world map (maximum size, 10.5) | = other borders | + jungle, rivers | + Mediterranean |
| Factions (count, names, colours) | = 36 nations | + ~25 realms | + 2 sides, states | + ~20 powers | + 2 blocs | + 2 sides | + tribes, provinces |
| **Start research and era, per faction** | = none (era I) | + era II | + era IV | + era IV/V, differs by power | + era IV | + era V, differs by side | + era I/II |
| **Start buildings and cities, per faction** (libraries, universities, ...) | = built up (today's `buildUp`) | + libraries, ... | + | + | + | + | + |
| Start armies, fleets | none | + | + | + | + | + | + |
| Start diplomacy (alliances, wars) | = peace | + | + war from turn 1 | + Axis / Allies | + Entente / Central | + war | + |
| Alliances of any size | - | + | + | ! | ! | + | + |
| Fixed / default / hidden setup options | = | + | + | + | + | + | + |
| Victory, defeat, scoring | = as free game | = | = | = | = | = | = |
| Units, buildings, research tree | = central | = | = | = | = | = | = |
| Neutral land | = free land | = | = | = | = | = | = |
| Presentation (text keys, colours, theme) | = | + | + | + | + | + | + |
| Campaign role (carry-over) | none | later | later | later | later | later | later |

Reading the matrix: almost everything is **data in the scenario file**. The only central engine changes on the horizon are not scenario-specific: the
alliance size limit (10.1).

## 5. Principles and layering

**P1 The variation ladder.** A scenario uses the cheapest mechanism that works, in this order: (1) the **initial state** (map, players, diplomacy, researched technologies and with them the era, cities,
buildings, units, resources): no engine change; (2) the **existing setup options** (fog, city gap, events, deep diplomacy, AI level); (3) only if neither is enough, a small additive mechanism, decided with the owner.

**P2 One file per scenario.** The whole configuration of a scenario is **one immutable Dart value (a top-level `final`) in one file**. Its sections are const-constructible `Equatable` values, with **one top-level
`copyWith`** (no nested `copyWith` chains). The engine-facing start, the set-up screen, the menu, the display and the campaign read it; nothing outside the file (and its map data) is scenario-specific code.
Everything not set falls back to the free-game default. Strings are plain strings (no localisation exists, so no "text keys").

**P3 AI invariant and unchanged behaviour.** No file under `agents/` changes. The free game **also starts through `ScenarioStart`** (as `Scenario.free`, decision B in 10.8) with behaviour byte-identical to today (goldens incl. `GameRng.idCalls`, `determinism_check`); its `GameState.scenario` stays `null`, so the free game's checksums do not move. Hooks that read `GameState.scenario` are one null check.

**P4 Riverpod-free and deterministic start.** `ScenarioStart.build(...)` is a function of `(scenario, setup, worldSeed)` with no Riverpod and no notifier. It is **not "pure"**: unit, building and city ids are drawn from the global
`GameRng` stream, which the AI's own code draws from as well. We **do not inject an `IdGenerator`** (that would fork central code); we **pin the stream**: the golden tests record `GameRng.idCalls` and the full `toJson()` hash after the start.
Order is load-bearing for that stream (cities per faction, settler, resources, iron, build-up, handicap), so the start is **not** a generic step pipeline.

**P5 Layering with no exemption.** Maps are a layer *below* `TileMap`, scenarios a layer *above* the engine (the earlier plan routed both through one registry that `TileMap` had to reach, which closes the cycle
`tile_map -> registry -> scenario files -> kit -> GameSetup/GameState -> tile_map`).

```
world/         WorldSource (base class + capabilities), WorldFrame, ReliefLayer, SiteNames, RasterWorld, WorldCatalog      imports nothing of the engine
maps/europe/    INTERIM: Europe's data as Dart (raster, terrain, sites) until Phase M moves all maps to binary assets (assets/maps/, see 16)   imports world/ only
engine         models, rules, agents, commands:  TileMap -> world/ (by map id);  GameState -> models/game/scenario_state.dart
scenario/      kit: Scenario, SetupPolicy, StartProfile, Factions, RegionLayer, Alliance/War, presets, ScenarioStart       imports the engine and world/
scenarios/<id>/<id>.dart   one scenario                                                                                    imports the kit (and, interim, maps/europe)
scenarios/scenarios.dart   ScenarioCatalog value: the ONLY composition root                                                imports all scenarios
services/ (adapter), tools, app                                                                                            import everything
```

**Import tests (no exemption):** nothing under `models/ rules/ agents/ commands/` imports `scenario/` or `scenarios/`; nothing in `world/` or `maps/` imports the engine; in the app, `lib/ui3d/**` and `lib/widgets/**`
import kit types only (never scenario files or maps).

**Three library entry points, not separate packages.** `game_core.dart` (the engine, **without** today's `europe_*` exports in `models.dart`), `scenario.dart` (the kit), `scenarios.dart` (catalog and scenarios, imported by one app file).
Separate packages are not worth it now: there is no pub workspace (`game_core` is a path dependency), packaging does not fix web tree-shaking (a catalog that references every scenario keeps every scenario in the bundle; assets or
deferred imports do), and tests and tools need kit, scenarios and engine together. Revisit when binary map assets exist (they live in the app's asset bundle anyway).

**P6 One vocabulary.** **Region** = an area on the raster (a border layer); **Faction** = a playable side, a string id; **Player** = the runtime entity. `Nation*` is retired (`NationView` -> `FactionView`, `nationIndexAt` ->
`RegionLayer.regionIndexAt`, `GameSetup.nation` -> `faction`); `Europe*` names live only in `maps/europe` and `scenarios/europe_*`. Borders are **scenario data** (medieval Europe is the same land with other borders), so
`TileMap` knows terrain only.

**P7 Generic UI.** Set-up, menu and briefing are driven by the scenario value; a scenario ships data, not widgets. The display modules receive a `FactionView?` / `RegionLayer?` as a parameter.

## 6. Layout

```
packages/game_core/lib/
  game_core.dart             engine entry (no europe_* exports)       scenario.dart  kit entry       scenarios.dart  catalog + scenarios entry
  src/
    agents/                  untouched
    world/                   WorldSource (base class), WorldFrame, ReliefLayer, SiteNames, RasterWorld, WorldCatalog, MapBytesLoader
    (maps are data, not code: assets/maps/ at the repo root; src/world/ holds the loader and the RasterWorld that reads them)
    models/ rules/ services/ commands/    the engine; GameState holds ScenarioState (models/game/scenario_state.dart); TileMap holds a WorldSource by map id
    scenario/                the kit: scenario.dart, setup_policy.dart, start_profile.dart, factions.dart, region_layer.dart, presets/{era,city}.dart, scenario_start.dart,
                             start/{players,city_founder,city_builder,iron,research_seed,relations}.dart   (small files called in a fixed order)
    scenarios/europe_2020/   europe_2020.dart (THE file) ; later europe_medieval/ ... ; scenarios/scenarios.dart  (the catalog)
flutter_app/lib/
  providers (one file, the only importer of scenarios.dart): scenarioCatalogProvider, activeScenarioProvider, factionViewProvider
  screens/start/:  GameStarter (one start flow), ScenarioMenu (from the catalog), GameSetupScreen (ONE setup screen for the free game, scenarios and the in-game dialog), GameOptionsPanel (shared, stateless)
assets/maps/<mapId>/          terrain.bin, regions/<layerId>.bin, manifest.json, preview.png   (binary data, loaded on demand; see 16)
tool/scenario_maps/          the generic map pipeline + one small config per map and per region layer (see 16)
```

## 7. The scenario file

```dart
// scenarios/europe_medieval/europe_medieval.dart  -- the ONLY file that says what this scenario is
final europeMedieval = Scenario(
  id: 'europe_medieval', title: 'Europe, Middle Ages', blurb: '...', defaultFaction: 'DEU',
  mapId: 'europe',                                 // the terrain map (an asset, loaded on demand; frame and km per tile are in its header)
  regions: 'europe_modern',                        // the region layer (an asset): borders, regions with explicit ids, the start sites
  factions: Factions.perRegion(overrides: {        // default: one faction per region ...
    'TUR': StartProfile(era: 3),                   // ... or Factions.grouped({'USA': [...regions], 'CSA': [...]}) for sides made of many regions
    'ISL': StartProfile(era: 1, cities: CityPreset.village),
  }),
  setup: SetupPolicy(                              // GameSetup stays THE value carrier; the file only constrains it
    preset: GameSetup(citySpacing: CitySpacing.normal, events: EventFrequency.low),
    fixed:  {SetupOption.fog, SetupOption.diplomacy},      // value is set, shown read-only
    hidden: {SetupOption.opponents, SetupOption.distance, SetupOption.worldStyle},   // not applicable on a fixed map
  ),
  start: StartProfile(era: 2, cities: CityPreset.medieval, resourcesPerExtraCity: 0.5),   // the defaults; a faction's StartProfile is merged over it
  alliances: [Alliance(['FRA', 'ESP', 'PRT'])],    // any number of members
  wars: [],
);
```

- **`SetupPolicy`** is `preset: GameSetup` + `fixed` / `hidden` sets + one method `GameSetup enforce(GameSetup chosen)`. It does **not** mirror `GameSetup` field by field (that would cost edits in three places per new
  option). **The start calls `enforce`** (tools, tests and a stale remembered setup bypass the screen). Two remappings of today's `GameSetup` stay: the AI level is `levels[0]` for all computer players, and
  "start zoom" is the relabelled `mapSize`.
- **`StartProfile`** is one type (era, city preset, resources per extra city, ...) used for the scenario default and for a faction override; `over(base)` merges. The era is a plain `int` (era presets are a central table
  keyed by it). The link from faction to region is **explicit** (`Factions.perRegion` / `grouped`), not "raster byte minus 2 equals the list index" as today (`europe_raster.dart`).
- **`defaultFaction`** replaces `EuropeStartService.defaultNation` (read by `settings_service`).
- **Variants are `copyWith`** (one top-level `copyWith` on `Scenario`): `gaul58 = romeBase.copyWith(start: ...)`. A campaign node can override the same way.
- **Where the file stops.** Decisions and differences are in the file. **Bulk data** (hundreds of historical start armies, fleets and cities with coordinates) is a data module next to the map, referenced by name.
- **A campaign** is also one file: `Campaign(id, nodes: [...])`; progress is stored by the app next to the settings.
- **City counts.** Today `EuropeNation.cities` (count by GDP) is computed in the generator and sits in the map data. The cut is made **in PR 3**: the region data carries a `strength` (the GDP) and enough ordered sites, and **the scenario file decides the count** (for Europe 2020 a `CityCount.byStrength(tiers: [(1000000, 8), (250000, 7), (50000, 6)], otherwise: 5)` that reproduces today's numbers, so the goldens stay identical).
  (behaviour-preserving) and the cut is made with the second map.

`ScenarioState` (the only new `GameState` field, optional, JSON only when set) lives in **`models/game/scenario_state.dart`** (the engine must be able to hold it): `{'id': ..., 'factions': {playerId: factionId}}`, keys sorted.
The definition itself is never saved.

## 8. Engine integration (small, behaviour-preserving, protected by goldens)

| # | Place | Change |
|---|---|---|
| H1 | `GameState` | one optional field `scenario` (`ScenarioState`); `copyWith`, equality, JSON only when set. It cannot be cleared by `copyWith` (a new game starts from `GameState.empty()`) |
| H2 | `TileMap`, `CityArea`, `models.dart` (**early, deliberately**) | `TileMap(seed, style, mapId)` holds a `WorldSource` from `WorldCatalog.byId(mapId)`; `TileMap.scenario` stays as a getter returning the map id (the `ui_scene` contract); `_world is EuropeWorld` and `europeScenario` / `nationIndexAt` go; real mountains come from `world.relief` (the 0.3-iron rule stays in `TileMap`); `CityArea._realNames` reads `world.siteNames` instead of importing `europe_data`; the `europe_*` exports leave `models.dart`. **This reverses the earlier "the engine is touched in two places only"**: it is the price of avoiding the cycle, and it is protected by the goldens and `determinism_check` |
| H3 | start dispatch | `initGameForGuiService` and the app's three start call sites (`start_flow.dart`, `game_3d_screen.dart`, `game_screen.dart`) fold into one app-side `GameStarter`; the notifier gets **`adoptGame(state)`** (reset the orchestrator **and apply `aiLevels` to the profiles eagerly**) |
| H4 (later, central, not scenario-specific) | `Diplomacy` | the alliance size limit becomes a game setting (10.1) |

**The start: `static GameState ScenarioStart.build(Scenario s, GameSetup setup, {required int worldSeed})`, throwing `ScenarioStartError`.** "`seed`" is the **world seed only**. Where each side effect of today's `EuropeStartService.start` belongs:

| Side effect | Where |
|---|---|
| `policy.enforce(setup)` (first line), the map (`TileMap(seed, mapId)`), players (`PlayerManager.addHumanPlayer/addAIPlayer` called directly), ids and names | core |
| `aiLevels`; the handicap via `AiDifficulty.byName(...).profile.handicap` + `AiHandicap.applyAtStart` | core |
| `currentPlayerId`; city founding, build-up, iron overrides (`map.withTiles`); the camera; research seed, units, relations | core |
| fog, city gap, deep diplomacy, events, sky as plain fields (optionally one shared `applySetupOptions(GameState, GameSetup)` for the setters duplicated in `init_game_for_gui_service` and `europe_start_service`); `ScenarioState` | core |
| `GameRng.nextWorldSeed()`; `notifier.adoptGame(state)` (the extra `startNewGame()` of the old plan is redundant); try/catch to `bool`; later `await WorldCatalog.ensureLoaded(mapId)` | adapter |

The earlier claim that "`aiLevels` alone is enough" was true only for the AI's first move: the UI reads `notifier.aiProfileOf` before the first round ends (the level label in `game_screen.dart`, the diplomacy memory in
`diplomacy_3d.dart`), so the profiles must be applied eagerly (`adoptGame`).

**The world seam (replaces the separate optional interfaces).** `WorldSource` becomes a **base class with nullable capability getters** (no `is` checks, nothing breaks under decorators): `int kindAt(x, y)`, `WorldFrame? frame`
(used by `isValidPosition`, the `ExploredArea` box and the zoom floor), `ReliefLayer? relief` (real mountains), `SiteNames? siteNames`. A free `TileAdjuster` hook is dropped (relief is one generic behaviour).
`EuropeRaster` loses its `instance` singleton and becomes the generic `RasterWorld`. A large binary map is loaded by `await WorldCatalog.ensureLoaded(mapId, loader: ...)` with
`typedef MapBytesLoader = Future<Uint8List> Function(String mapId)` (the app passes `rootBundle`, tools and tests a file reader or in-memory bytes); it is called in the start adapter, in `SaveGameService.loadGame` before
`GameState.fromJson` (peek the map id) and by any replay caller (`GameRecorder` replay is synchronous). Loaded worlds stay process-wide, only chunks are evicted. One codec, in Dart (encode and decode, round-trip tested); region ids 16-bit.

## 9. What a scenario file can set

**9.1 Start research and era (per faction).** A faction's era is **derived** from its completed technologies (`EraRules.eraOf`: the highest era whose unlocking
is met: 60 % of the era plus its key technology), so a seeded set *is* the era and everything that depends on the era works as in the free game (cost factors and
time bands, catch-up, the defence of the one behind, technology trade, the AI's reading of the research).
- `ScenarioStart` (the file `start/research_seed.dart`) builds, once per faction, `PlayerResearch(completed: preset, giftEra: startEra)` (not a `grant` per technology: it copies the sets every call).
  `giftEra` must be the start era, else `MasteryRules.settleGifts` hands a faction seeded into era IV three free mastery levels at the end of round 1.
- Start units are created **after the seed through `ResearchRules.shapeNewUnit`** (`grant` only upgrades units that already exist).
- **Era presets** (a central table, DRY): "start in era III" = all techs of the lower eras (the unlock test counts all techs of the previous era, unimplemented ones
  too: same denominator), the start era's share taken in tree order, closed under `requires`, the key technology always included. The free game has no such
  option (everyone starts in era I); the presets live in the kit and change nothing there.
- **No validation layer for scenario authors** (owner: "if I define it badly, so be it"). Tests exist only for **our own central tables**: every era preset is closed under `requires` and `EraRules.eraOf` of a preset equals its era.
- Existing rules a scenario simply inherits, unchanged: catch-up (30 % faster on what a visible rival knows, 50 % on what an ally knows), the defence of the one
  behind (up to +3 in its own city area per era behind), the AI buys technologies from those ahead, the AI turns to sea and air from 40 technologies, and the score counts
  research (15 per technology + 50 per era). Everyone is scored the same way, so no scoring change.

**9.2 Start buildings and cities (per faction).** Which buildings a start city has differs per scenario: a medieval start has, say, three libraries (and a university)
among its cities, so a faction is in the Middle Ages by its research *and* by its buildings. The kit has a central table of **city presets** (which buildings a start city of
a given level and role gets; today's `buildUp` becomes its first row, `CityPreset.modern`) and a file can pick another preset per scenario, per faction or per city.
**The existing library rule is kept on purpose**: `ResearchRules.advance` forgets all completed research of a player without a library at the end of every round
(and `canTrain` / `canBuild` read `completed` only). A seeded faction lives with its libraries; if the last one is destroyed it falls back in research ("c'est la vie").
A scenario that seeds research should give the faction its libraries (and a university if it should go on researching), else the seed is forgotten at the end of round 1: that is up to the scenario author, nothing checks it.

**9.3 Start diplomacy.** `Alliance([...])` with **any number of members** and `Wars([...])`, written into the start state (all pairs, since `Diplomacy.groupOf` is a player plus its direct allies, not transitive). `Diplomacy.maxAlliance = 3` is enforced only when a pact is *proposed* (`diplomacy_rules.dart:181`, `:287`), not by the data, so a larger start alliance is representable today and the file simply says what it says. **Nothing is validated or limited**; what a badly defined alliance does in play is the author's business.

**9.4 Fixed and hidden options.** `SetupPolicy` = `preset` (a `GameSetup`) + `fixed` and `hidden` sets over the existing `GameSetup` fields (fog of war, city spacing, diplomacy mode, events, sky, AI level, start zoom, opponents, distance, world style); one generic set-up screen and one shared `GameOptionsPanel` with the free-game dialog; `enforce` is applied by the start (7).

**9.5 Presentation.** Title, blurb, briefing, colours; plain strings (no localisation exists). Units are not renamed.

## 10. Beyond v1 (named, not forgotten)

1. **Alliance size** (owner: alliances will be implemented differently later, and the scenario engine must already allow any number of partners): the limit
   `Diplomacy.maxAlliance = 3` exists for AI training. The central change is one switch at the end of the central gameplay: a game setting `allianceLimit`
   (default 3, so the free game and the training are unchanged); a scenario file may set it. Not scenario-specific code.
2. **Neutral / passive factions**: free land stays (no passive AI level exists; war needs known players).
3. **Scripted events (a timeline)** do not exist and are not planned (owner). Nothing in the concept needs a hook in the turn loop.
4. **A different tech tree or era table per scenario**: `TechTree.standard` and `EraRules.eras` are static and read in 3 places by the AI: not needed (start era and
   seeded research cover the ages).
5. **Scale: the maximum the map engine can do** (owner: no artificial limit; crossing times, a slow or local AI and performance do not matter). The scenario format has **no
   size limit of its own**; the only ceiling is the engine's: coordinates in **[-16,383, 16,383] per axis (32,767 tiles)**, because the AI packs coordinates as
   `(x + 16384) * 32768 + (y + 16384)` (`TileMap._inKeyRange` is `abs() < 16384`) and the AI is not changed. Physical scale: the Earth's width of 40,075 km over 32,767 tiles is
   about **1.22 km per tile** (a whole-Earth map of about 32,767 x 16,384 = 537 million tiles); at Europe's 8 km per tile the whole Earth is about 5,000 tiles wide. The scenario picks
   its scale; the format and the code must not be the limit. What stands in the way of a maximum-size world (checked in review round 6, in the order it bites):
   1. **The map data format.** `EuropeRaster` unpacks the whole grid into two `Uint8List` of width x height (about 2 GiB at 32,767 squared). The format becomes a **binary asset with the raster
      in 256 x 256 chunks, each RLE-compressed, decoded lazily into a bounded cache** (the region and site tables alongside). The asset is loaded asynchronously *before* the start;
      afterwards `WorldSource.kindAt` decodes a chunk on first use, synchronously (`WorldGen` already works this way), so the synchronous engine is unaffected.
   2. **`TileMap.isValidPosition` caps at +-1,000** (`maxSize = 1000`; used by the AI's ring planner, the neural features, the start search and the app's march and autopilot): it must
      come from the world's frame (the generated world keeps +-1,000, so the free game does not change; `determinism_check` proves it).
   3. **The world picture** (`WorldImage`, mini map, overview) is built straight from the raster at reduced resolution (N tiles per pixel), never through `TileMap.getTile`, whose cache
      (`_generated`, no limit) would hold every tile ever read (12.5 million `Tile` objects already at 5,000 x 2,500); the 4,096 cap goes.
   4. **`ExploredArea`** (key `(x + 5000) * 10001`, one `Set<int>` entry per explored tile): a 32,768-wide key and bit sets per chunk, for fog of war on a big world.
   5. **The camera's zoom floor** (`IsoCamera.farMinZoom = 0.01`; a 32,767-tile world needs about 0.0005): derived from the world size.
   Slow but working, accepted: the `TileMap` fast grid covers +-1,024 (outside it an integer-keyed path, beyond +-16,383 a string path), the path finder searches a 256-tile window with a
   node cap (`_packedLimit = 32000`), so the AI acts locally. Fine as is: `Position.hashKey`, `tile_area`, `terrain_events`, the fog cells (about +-65k), `FogMemory`, the map JSON (seed plus overrides).
6. **Campaign** (one file, 7): progress in the app; carry-over of research, resources and a veteran pool placed at named sites of the next scenario.
7. **A general map pipeline** (`tool/scenario_maps/`, configured per scenario) once a second real map exists.
8. **DECIDED (owner, Dec 2026): the free game is `Scenario.free` and starts through the same `ScenarioStart` (variant B).** One start function, two kinds of data; every scenario feature (a start era, a quick start with built cities, presets) is then also available to the free game, and there is no second start implementation to keep in step. Many scenarios are coming, so the two small abstractions this needs are paid for many times over.
   What it needs (and nothing else): a **placement strategy** (`SettlerCircle`: today's one settler per player on a circle, the existing `_generateStartPositions` algorithm moved unchanged; `SiteCities`: cities and buildings at sites), a **player source** (`Rivals`: the human plus n AI from `GameSetup.levels` / `styles`, ids `human_player_1` / `ai_player_i`; `Factions`: one per faction), a **world spec** as a union (`GeneratedWorld(style from the setup)` | `FixedWorld(mapId, regions)`), and `Scenario` sections that may be absent. `Scenario.free.setup` is `SetupPolicy.free` (nothing fixed or hidden) and it is what the unified `GameSetupScreen` uses for the free game.
   What stays true: `GameState.scenario` is `null` for the free game (checksums and the regression proof do not move); the order of the id stream is pinned per kind (free: players, settlers, handicap, options; Europe: cities per faction, settler, resources, iron, build-up, handicap), so **`ScenarioStart` is the shared steps with each placement strategy's own order**, not one fixed pipeline.
   The risk is the one thing that touches the free start; it is why PR 1 contains **free-start goldens** and why B is its own PR (4) right after the Europe port, while the goldens are fresh.


## 11. Shared modules, dead code and hygiene

- **`ScenarioStart`** with small files in a fixed order: `start/players.dart`, `start/city_founder.dart` (the spiral and `_foundNear`), `start/city_builder.dart` (the preset is data, the placement order stays code),
  `start/iron.dart`, `start/research_seed.dart`, `start/relations.dart`; a ~60-line `scenario_start.dart` calls them. **Europe's start is rewritten onto it** (not wrapped), with the same result (goldens).
- **`StartSteps`** (Riverpod-free, shared by BOTH starts; consolidation A, decided by the owner): new state and seed handling, players with AI levels / doctrine, the handicap (`AiHandicap.applyAtStart`), the setup options as plain fields
  (`applySetupOptions`: fog, city gap, deep diplomacy, events, sky), current player, camera. Today these steps exist twice (`initSinglePlayerGame` and `EuropeStartService`). **The free start is rebuilt on `StartSteps` in PR 3 with identical behaviour**
  (goldens incl. `GameRng.idCalls`, `determinism_check`); only the placement differs (the free start: one settler per player on a circle; `ScenarioStart`: cities and buildings at sites). With decision B (10.8) the free start then becomes a data set (`Scenario.free`) on top of these steps in PR 4.
- **ONE setup screen, `GameSetupScreen`** (owner: the UI can practically be the same). Today there are **three** setup UIs that each rebuild the options: `NewGameScreen` (609 lines), `NewGameDialog` (280, the must-answer dialog when no game exists) and `EuropeSetupScreen` (263).
  One screen with: a **"who plays" slot** (free game: the rivals list with level and play style per rival, plus start distance; scenario: the country list sorted A-Z + one AI level), the shared **`GameOptionsPanel({GameSetup value, ValueChanged<GameSetup> onChanged, SetupPolicy policy = SetupPolicy.free})`**
  (stateless; `fixed` options read-only, `hidden` ones not shown) and one summary and Start button. Parameters: `policy` (`SetupPolicy.free` for the free game = nothing fixed or hidden, or the scenario's), `cancellable` (the dialog variant) and `runningRound` (the "running game ends" warning). The start screen keeps its two buttons
  (New free game / Scenario Game, owner decision); both open this screen. Remembered setups stay per kind (separate settings keys). Test keys of the three screens are kept. Removes the duplicated `_Seg`, `_panel`, `_label` and every option twice.
  Removes the duplicated `_Seg`, `_panel`, `_label` and options (`new_game_screen.dart` shrinks, `europe_setup_screen.dart` goes). `NewGameDialog` must use the same panel (to be checked).
- **App providers** (one file, the only importer of `scenarios.dart`): `scenarioCatalogProvider`, `activeScenarioProvider = Provider<Scenario?>` (the catalog entry for `gameState.scenario?.id`), `factionViewProvider`.
  The catalog is an **immutable `ScenarioCatalog` value** exposed through Riverpod so tests can override it with a fixture scenario. `ScenarioStart` takes a `Scenario`, never an id.
  `SettingsService.loadScenarioSetup(Scenario)`: default = `scenario.setup.preset` + `defaultFaction`; `enforce` is applied to what was stored. `ExploredArea.showWorld` reads `state.map.frame` and knows no scenario (signature unchanged for `ui_scene`).
- **Delete / fix (hygiene PR, any time):** `europe_start_service.dart`, `europe_setup_screen.dart`, `ScenarioInfo`; the `europe_*` exports in `models.dart`; the empty `providers/providers.dart` (exported at `game_core.dart`); the empty
  `example_game_screen_integration.dart`; the `print` in `GameState.empty()`; the undeclared `package:collection` import in `init_game_for_gui_service.dart`; candidates to verify first: `game_screen_migration_helper.dart`,
  `terminal_game_example.dart`, `initMultiPlayerGame`.
- **Separate clean-up track** (not part of the engine): extract the far-view labels from `GameMap3DState` (about 1,400 lines), `MiniMap3D` onto `WorldImage`, `ExploredArea` split.

## 12. Migration: PR slicing (each behaviour-preserving until the proof scenario)

| PR | Content | Proof |
|---|---|---|
| 1 | **Tests only** (below) | green on `main` |
| 2 | **The world seam (H2)**: `world/` with the capabilities, `RasterWorld` (built **`RasterWorld.fromBytes(...)`**: Europe's Dart constant is just one byte source for now), a 16-bit-capable region API, `WorldCatalog` with `ensureLoaded` as a no-op for now; `maps/europe/` stays Dart (interim); `TileMap(mapId:)` with the `scenario` getter kept; `CityArea` via `siteNames`; the barrel split; the import tests | goldens identical; `determinism_check` |
| 3 | **`ScenarioState` + `GameState.scenario` (H1); a minimal `Scenario` / `ScenarioCatalog`; `StartSteps` extracted; `ScenarioStart.build` porting Europe 1:1 in the small files with the placement strategy `SiteCities`; the adapter with `adoptGame` (the start adapter and the save-load path are already **async** and call `ensureLoaded`); the city count moves from the data to the scenario file (7); `scenarios/europe_2020/europe_2020.dart`; delete `EuropeStartService`** (no kit-only PR: the kit grows with its first user) | goldens identical (incl. `idCalls`) |
| 4 | **Variant B: the free game becomes `Scenario.free`** and starts through `ScenarioStart` (`SettlerCircle`, `Rivals`, `GeneratedWorld`); the old `initSinglePlayerGame` body and `_giveSettlers` / `_generateStartPositions` move or go; `scenario` stays `null` for the free game | **free-start goldens identical** (several seeds x opponents x distance x handicap level x both world styles, `toJson` hash + `idCalls`); `determinism_check`; the AI plays as before |
| 5 | Providers + `FactionView` on `factionOf` (the display matches by faction id, not by name or position); the menu from the catalog | widget tests |
| 6 | Extract `GameOptionsPanel` out of `NewGameScreen` (a pure refactor; the free-game screen and the dialog use it first) | widget tests (`new_game_dialog_test`, start tests) |
| 7 | **`GameSetupScreen` + `SetupPolicy`**: the free-game screen, the in-game dialog and the Europe screen become one (`GameStarter` folds the three start call sites; the free game uses `Scenario.free.setup`) | the three screens' tests ported with the same keys; `scenario_flow_test` |
| 8 | `StartProfile`, era presets, city presets, research seed (now available to every scenario, and to the free game through `Scenario.free` if the owner ever wants it); tests of the central tables | goldens for Europe 2020 and the free game unchanged |
| 9 | **The technical proof scenario** "Europe, Middle Ages" on the Europe map | the AI plays it without errors; measurements |
| **M** | **The map phase (before the first scenario that needs a second map; see 16):** the Dart packer / codec with a round-trip test, `MapBytesLoader` + `FileMapLoader` (`maps_io.dart`), the flat `assets/maps/` folder, the generic pipeline with **Europe as config no. 1** (proof: decoded rasters and site lists identical to today's), pinned inputs and `requirements.txt`, `ScenarioMeta.group`, per-layer previews, the catalog smoke test, the CI path filters. Phase M only swaps the byte source and the generator, because PR 2 and 3 are already shaped for it | regenerated Europe = today's; goldens unchanged |
| later | the maximum-scale work items of 10.5 (`WorldFrame` for `isValidPosition`, the world picture from the raster, `ExploredArea` keys, the zoom floor), the central alliance setting, the campaign | |

**Characterisation tests for PR 1** (beyond the world image hash and the city names; **including the free start**: `toJson` hash + `GameRng.idCalls` after `initSinglePlayerGame` for several seeds x 1-3 opponents x start distances x a level with a handicap x both world styles x fog on/off, plus the settler start positions): the full `state.toJson()` hash **plus `GameRng.idCalls`** after the Europe start for seeds 5 and 7 x DEU/FRA x one level with a non-empty
handicap; the checksum after about 10 AI rounds (proves the eager level application is equivalent); Europe save -> load -> identical JSON; `aiProfileOf` and the level label before round 1; the `ExploredArea.showWorld` box on Europe;
the exact `GameSetup` the Europe screen pops (port `scenario_flow_test.dart` with the same keys); the import-rule tests; `determinism_check` for the free game.
**Where an intermediate state can break** (watch list): any reordering inside the start shifts unit ids; lazy AI profiles in round 1; `_realNames` keyed by `map.scenario == 'europe'`: if the scenario id (`europe_2020`) and the map id (`europe`) diverge, the real city names vanish silently
(they come from the map's `siteNames` now); remembered setups carry the old `nation` key; a fixed option enforced only in the UI.

## 13. Decisions (all taken by the owner, Dec 2026)

No bans of any kind. Victory, defeat and scoring exactly as in the free game, **permanently** (a campaign's goal is always to defeat the others); no per-player defeat rule, no objectives, no time
limit. **No scripted events** (no timeline). No migration or compatibility for saves and replays. Neutral land stays free land. Units and buildings stay central. Alliances of any size in the file, **no
validation and no limits** ("if I define it badly, so be it"). **Maximum scale** (10.5). The first proof runs on the Europe map. One file per scenario (7). The only thing still open is the owner's
**The free game starts through the same `ScenarioStart` (variant B) and the three setup UIs become one `GameSetupScreen`.** The only thing still open is the owner's explicit **"go"** to implement; **nothing is implemented before it.**

## 14. My verdict on the one-file idea, and where I questioned the owner

**Is one file per scenario sensible? Yes.** Today a second scenario would mean edits in about 7 places (start service, data, menu, set-up screen, settings, `TileMap`, `CityArea`, plus the display). With one
immutable value per scenario it is one new file and one line in the catalog; the set-up screen, the start and the display read it; variants are `copyWith`; the AI and the rules are not touched.
It is also the easiest thing for a human to review (the whole difference of a scenario on one screen).
**Two limits, so that it stays sensible:** the generated map and bulk start data (hundreds of historical armies) are separate modules referenced by name; and no field without an existing mechanism
behind it (else it becomes a god config with a field for every wish). It pays off fully from the third scenario; the cost now is small because Europe's start has to be ported to the kit anyway.

Where I questioned the owner, and what came of it: **no bans** (agreed, it removes the AI stall risk); **victory/scoring unchanged** (agreed, a campaign always means "defeat the others"); **old saves** (agreed; free-game saves
and `tool/saves/*` still load because the new field is optional); **alliances** (agreed, no checks); **maximum scale** (agreed; the format has no limit of its own, and the five work items of 10.5 say what the engine and the
display must learn). Where the owner's decisions removed things I had proposed: bans, objectives, per-player defeat, the migration of old saves, locked blocs, the timeline, the validation layer.

## 15. Architecture review by Fable (software design only) and what changed

Verdict of the review: direction right, will carry 6+ scenarios and a campaign, **but not as drawn**. Biggest flaw: map and scenario were conflated and resolved through one registry that `TileMap` had to reach (a cycle, then "sanctioned" as an exempt import).
Adopted (v6): maps below `TileMap` and scenarios above the engine, no exempt import, import tests (P5); `ScenarioState` in `models/game/`; borders as scenario data (`RegionLayer`); `SetupPolicy` as `preset: GameSetup` + `fixed` / `hidden` + `enforce`; one `StartProfile`
(no `StartEra` wrapper); explicit faction-region grouping; `build(scenario, setup, {worldSeed})`, "Riverpod-free and deterministic" instead of "pure", ids pinned by `idCalls`, no `IdGenerator`; eager AI profiles via `adoptGame`; `WorldSource` as a base class with capabilities, `RasterWorld`,
`MapBytesLoader` + `ensureLoaded`; PR order tests -> world seam -> port with a minimal kit; one vocabulary; three entry points instead of packages; the catalog through Riverpod; dead-code deletion.
Not adopted now: moving `strength` out of the map data (with the second map); the optional `applySetupOptions` stays optional. Verified against the code in this review: no pub workspace; `models.dart` exports `europe_*`; `aiProfileOf` is read by the UI before round 1; the empty `providers.dart`; the undeclared `collection` import.

## 16. Maps at scale (the owner expects 20+ scenarios, most with a map of their own)

**Where the concept stood (honest):** it had `maps/<id>/` generated Dart data and a "general map pipeline later". That does not scale to 20+ maps: the generator (`tool/europe_map/build_europe.py`) is Europe-hardcoded (frame, projection centre, km per tile,
the `NATIONS` list, free land, straits, the **start policy** `GDP_TIERS`, the site snapping per nation and the capital overrides all live in the script), the output is Dart source (every map referenced by the catalog lands in the web bundle and in compile time), and nothing said how a new map is added.
Reviewed by Fable (software design). Planned now, built when the second map is needed (Phase M), with the seams prepared earlier (PR 2 and 3):

**1. Three kinds of data, three owners.**
| Kind | What | Lives in | Shared? |
|---|---|---|---|
| **Terrain map** (geography) | terrain raster (sea / river / lake / ford / land), relief (mountains), frame, km per tile, the **gazetteer** (real places: name, position, population, capital flag) | `assets/maps/<mapId>.terrain.bin` | by every scenario on the same land (Europe 2020, medieval, WW1 share `europe`) |
| **Region layer** (politics) | border raster (region ids, 16-bit capable) + region table (id, name, label anchor, colour hint, `strength`) + **the start sites** (per region: capital, ordered sites, spares, the minimum gap; snapped onto the region's own land) + an optional per-scenario **name override** (Constantinople / Istanbul) | `assets/maps/<mapId>.<layerId>.regions.bin` | per scenario or date (modern borders, 1914, 1250) |
| **Start data** (bulk) | historical armies, fleets, start cities with coordinates | a data module next to the scenario file | per scenario |
A region layer has **exactly the terrain's frame and resolution** and is bound to one terrain map (its header holds the terrain id and hash). "One map per scenario" therefore costs one new region layer when the land exists and a terrain map only for a new land.
A **different resolution or a sub-frame** is a **new terrain map id**, produced by the pipeline with `"extends": "europe"` plus a frame or km override. Never crop at runtime: tile coordinates are baked into saves, the AI's keys and `TileMap._cellSeed`.

**2. Only ids are Dart; all bulk data is binary and self-describing.** A scenario names its map and layer by id (`mapId: 'europe'`, `regions: 'europe_1914'`); there is **no Dart `MapDef` and no separate manifest**: the binary header holds the frame, km per tile, the format version, the content hash (and for a layer the bound terrain id), so there is one source of truth.
The catalog stays a handful of small values, so 20+ scenarios do not grow the bundle. Bytes come through `MapBytesLoader` (the app: `rootBundle`; tools and tests: **`FileMapLoader`**, which walks up from `Directory.current` to the first folder containing `assets/maps`, with an environment override; it sits behind its own entry point
`package:game_core/maps_io.dart`, because a `dart:io` import reachable from `game_core.dart` breaks the web build). Europe's current Dart data moves to the same format in Phase M.
**Asset location:** `assets/maps/` at the repo root, **one flat folder** (`europe.terrain.bin`, `europe.europe_1914.regions.bin`, `europe.europe_1914.preview.png`): Flutter asset folders are not recursive, so a nested layout would need a `pubspec.yaml` line per map; the flat folder is declared once, like the existing `../assets/images/`.
**Delivery:** the web fetches an asset when it is first read (on demand); **Android and iOS bundle every asset** (20 maps at about 5 MB is about 100 MB of app): an open point (a)).

**3. One generic pipeline, configured by data.** `tool/scenario_maps/` replaces `build_europe.py`: shared steps (projection, rasterise, mountains from elevation, rivers, lakes, fords, the gazetteer, region rasters, start sites, preview, hashes) and **one small config file per terrain map and per region layer**. It stays **Python**
(numpy and PIL do the real work; no rewrite in Dart): Python emits raw arrays plus JSON, **one Dart packer** (the codec, with a round-trip test) writes the binary, behind one wrapper command.
- `maps/<mapId>.json`: projection and centre, frame (lon/lat bounds) or `extends`, km per tile, which Natural Earth layers, elevation zoom, switches (relief, rivers, lakes), minimum land patch, straits to carve, free-land areas.
- `regions/<layerId>.json`: the border source (modern Natural Earth, a historical dataset for a year, or **hand-made GeoJSON** for what no dataset has: Roman provinces, the 1861 states), which polygons become which region, **the merge rules** (micro-states join the neighbour, Kosovo + Montenegro + North Macedonia, Russia out), free land, **capital overrides and the site rules**
  (`RESERVE`, `MIN_GAP`), and a `strength` per region (e.g. GDP). The number of start sites per region is **region-config data** (for Europe: what today's GDP tiers produce), so the site selection, which depends on it globally, stays identical.
- **Start policy leaves the generator:** the scenario decides how many start cities a faction gets from `strength`; the region data carries enough ordered sites for any count it may ask.
- **Pinned and recorded:** the Natural Earth source is pinned to a commit (today `BASE` fetches `.../master/`, so the input SHA check fails as soon as upstream moves); Pillow and numpy are pinned in a `requirements.txt` (polygon rasterisation is not guaranteed stable across Pillow versions); the output header records the config hash, the input hashes, the tool versions and `schema: 1`.
- **Europe is config no. 1, and the proof is defined as "the decoded rasters and the site lists are identical to today's"**, not "the same file". Assets are **committed**; the pipeline is **not** run in CI (network, 11 MB of elevation tiles, pinning).

**4. Adding things (the checklist the design is judged by).**
- *A scenario on an existing land:* a region config (if the borders differ) -> run the generator -> `scenarios/<id>/<id>.dart` -> one line in `scenarios.dart`.
- *A scenario on a new land:* additionally a terrain config. **No engine code, no app code, no `pubspec.yaml` change in either case.**

**5. The menu and the catalog with 20+ entries.** `ScenarioMeta` gets one small field, `group` (an era or theme), for the menu; **the list order in `scenarios.dart` is the order** (no `order` field). The thumbnail is the pipeline's **per region layer** `preview.png` (it shows borders). One **catalog smoke test**, parametrised over the catalog: every referenced map and layer exists and decodes, the
layer's bound terrain id matches the scenario's map, the header hash verifies, the frame is inside the engine's ceiling. It is a test of our own build, not a validation of authors; the owner may veto it. **CI:** `tests.yml` triggers only on `packages/game_core/**`; add `assets/maps/**` and `tool/scenario_maps/**`, or the smoke test never runs on an asset change.
No cache busting is planned (no save compatibility); the header hash covers integrity.

**6. Open points, not blocking.** (a) **Size:** assets are committed, budget about 5 MB per map compressed; on mobile every asset is in the app (20+ maps and maximum-size worlds make this large): Git LFS for the repository, and for the apps a download-on-first-use mechanism or fewer / coarser maps must be decided when the total passes roughly 50 MB.
A map is fetched whole before the start (the engine is synchronous), so very large maps cost download time; coarser resolution is the lever. (b) **Licensing and accuracy of historical border data** gates the content, not the code. (c) Loaded maps stay in memory for the session (only chunks are evicted); an optional `release(mapId)` when a game ends. (d) Each map has its own frame (tile (0, 0) in the middle, inside the engine's +-16,383);
km per tile is per map and is not an engine constant.

## Review log

- **Rounds 1 to 4 (Opus, v1 -> v4.2).** Verified against the code. Kept: pure start with a thin adapter; the registry as the one composition root; faction identity stored (`factionOf`);
  start research as a once-built `PlayerResearch` with `giftEra`; start units through `shapeNewUnit`; era presets in tree order, closed under `requires`; the library rule
  (`ResearchRules.advance` forgets research without a library); coordinate and scale limits. **Dropped in v5 on the owner's decisions:** technology / unit / building bans (and
  the AI pre-check audit that existed for them), the checksum-neutral migration of old saves (`withView` gating, `contentHash`, versions), objectives / time limit / ranking by score
  gained / per-player defeat / the game-over text change, locked blocs.
- **Owner decisions after v4.2 (v5).** Everything in section 13, plus the request for **one file per scenario** (section 7) and the question what "locked blocs" meant
  (answered: a bloc whose members the AI diplomacy may not break up; dropped, since alliances will be reworked centrally).
- **Round 5 (Opus, v5 -> v5.1; the owner asked to question everything, also the one-file idea).** The decisions hold against the code; caveats written down: a start alliance must not contain all players (the game would end at round 2) and the start bloc can be left from round 16; the coordinate ceiling is +-16,384 and `ExploredArea` already fits 5,000 x 2,500 (`WorldImage` at 4,096 binds); the AI searches are capped, so a huge map is played locally; `tool/saves/*` and free-game saves keep loading (optional field). The one-file shape is right **but not `const`** (`copyWith` variants are not const): immutable `final` values and a `final` registry; `SetupPolicy` needs a third state (`notApplicable`) and two remappings are named (AI level = `levels[0]`, start zoom = `mapSize`); the first slice needs the nine start side effects listed; `TileMap.scenario` becomes a map id.
- **Owner decisions after v5.1 (v5.2).** Victory / defeat / scoring stay as in the free game permanently; **no timeline**; **no validation or limits for alliances** (and none for scenario authors in general); **maximum scale**: round 6 (Opus) found the real ceiling (+-16,383 per axis) and five work items (chunked lazy raster, `isValidPosition` from the world's frame, the world picture straight from the raster, `ExploredArea` keys and bit sets, the zoom floor from the world size); the verdict on the one-file structure: yes, with the data modules separate.
- **Architecture review (Fable) -> v6.** See section 15: the map/scenario split (no exempt import), `ScenarioState` in the engine's model folder, `SetupPolicy` over `GameSetup`, one `StartProfile`, a Riverpod-free (not pure) start with pinned ids, eager AI profiles, `WorldSource` capabilities, the PR slicing starting with tests and the world seam. **This reverses "the engine is touched in two places only"**: `tile_map.dart`, `city_area.dart` and the barrel are touched early, behaviour-preserving, under goldens.
- **Owner question: many maps (v6.1; reviewed by Fable).** The concept covered maps only in outline. Added section 16: terrain map / region layer / start data as three kinds of data; only metadata in Dart, everything bulky as binary assets fetched on demand; one generic pipeline configured by one small file per map and per region layer, Europe as config no. 1; start policy leaves the generator; a menu with groups; the checklist "a new scenario = data, no code"; Phase M in the PR plan; open points (repository size, licensing).
- **Fable on section 16 (v6.2).** Right shape, five details corrected: start sites belong to the **region layer** (they snap onto a region's own land and depend on the start policy), only the gazetteer is terrain-level, plus an optional per-scenario name override; a **flat** asset folder (Flutter asset folders are not recursive), mobile bundles every asset (open point), and the CI path filters for `assets/maps/**` and `tool/scenario_maps/**`; **self-describing binaries** (no Dart `MapDef`, no manifest duplicate); pinned Natural Earth commit and Python dependencies, and the Europe proof redefined as decoded rasters and site lists identical; the async seams (`fromBytes`, `ensureLoaded`, `maps_io.dart` with `FileMapLoader`) pulled into PR 2 and 3; `order` and "build the assets in CI" cut.
- **Owner: consolidation A and B, one UI (v6.3).** A (`StartSteps`, the free start rebuilt on it) is in PR 3. B (free game as `Scenario.free`) is recorded as 10.8 with its pros and cons and decided after the proof scenario. The UI is unified now: one `GameSetupScreen` replaces `NewGameScreen`, `NewGameDialog` and `EuropeSetupScreen` (PR 5 and 6).
- **Owner decision: variant B (v6.4).** The free game is `Scenario.free` and starts through `ScenarioStart`: less duplication (one start, one place for every start feature) and a cleaner architecture; the earlier objection (only two users for the new abstractions) falls away because many scenarios are coming. It is its own PR (4) right after the Europe port, protected by free-start goldens added to PR 1. The PR table is renumbered (the UI PRs are 5 to 7, presets 8, the proof scenario 9).

