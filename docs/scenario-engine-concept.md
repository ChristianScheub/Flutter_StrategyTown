# Scenario engine: concept (v5.2, planning only, nothing is implemented)

Status: **v5.2**, after six review rounds with Opus and the owner's decisions of Dec 2026. **No code of this concept exists and none is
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

## 5. Principles

**P1 The variation ladder.** A scenario uses the cheapest mechanism that works, in this order: (1) the **initial state** (map, players, diplomacy,
researched technologies and with them the era, cities, buildings, units, resources): no engine change; (2) the **existing setup options** (fog, city gap,
events, deep diplomacy, AI level); (3) only if neither is enough, a small additive mechanism, decided with the owner.

**P2 One file per scenario.** The whole configuration of a scenario is **one immutable Dart value (a top-level `final`) in one file**. The engine, the set-up screen, the menu, the
display and the campaign read it; nothing outside the file (and its generated map data) is scenario-specific code. Everything not set falls back to the
free-game default.

**P3 AI invariant and off means unchanged.** No file under `agents/` changes. Without a scenario every hook is one null check and the free game
behaves exactly as before.

**P4 Pure and deterministic.** A scenario start is a pure function `(scenario file, setup, seed) -> GameState`; randomness only from `GameRng` in a fixed
order; sets and maps in `ScenarioState` serialise sorted, enums as names.

**P5 One-way dependencies, one composition root.** engine <- scenario kit <- scenario files. The engine never imports a scenario file, with one exception:
the registry (a `final` map `id -> scenario`; `const` does not mix with `copyWith` variants), the composition root, exempt from a grep test that enforces the rule. `TileMap` gets its world resolver passed
in through the registry; city names come from an optional interface of the world (`CityNameSource`).

**P6 Generic UI.** Set-up, menu, briefing are driven by the scenario file; a scenario ships data and assets, not widgets.

## 6. Layout

```
game_core/lib/src/
  agents/                  untouched
  rules/ models/ ...       the engine (hardly changed, see 8)
  scenario/                the kit (new, small): Scenario, ScenarioState, ScenarioOptions, StartSpec, FactionSpec, EraPresets, CityPresets,
                           ScenarioStart (pure), ScenarioRegistry (final map)
  scenarios/<id>/
    <id>.dart              THE scenario file (one immutable Scenario)
    map.dart | map.bin     generated map data (raster, regions, sites), produced by tool/scenario_maps
app (Flutter)
  screens: start flow, ScenarioMenu (from the registry), ScenarioSetup (one generic screen, from the file), shared GameOptionsPanel
```

## 7. The scenario file

One immutable value (`final`, built from const-constructible parts where possible). Sections are optional; unset means the free-game default. This is a sketch of the shape, not final code.

```dart
// scenarios/europe_medieval/europe_medieval.dart  -- the ONLY file that says what this scenario is
final europeMedieval = Scenario(
  id: 'europe_medieval',                       // stable key (menu, registry, JSON)
  title: 'Europe, Middle Ages',  blurb: 'Real map, every realm leads a computer player; you pick one.',

  map: europeMap,                              // generated data module: raster, regions, city sites (strength per region)
  setup: SetupPolicy(                          // GameSetup stays THE container of chosen values; the file only constrains it, per field:
    fogOfWar:    Opt.fixed(true),               //   fixed  = this value, shown read-only (or not shown)
    diplomacy:   Opt.fixed(DiplomacyMode.classic),
    citySpacing: Opt.preset(CitySpacing.normal),   //   preset = this default, the player may change it (a field not mentioned = free-game default)
    events:      Opt.preset(EventFrequency.low),
    // opponents, distance, worldStyle: notApplicable on a fixed map (not written: the default)
  ),                                             // (the AI level is always picked by the player, as in the free game)

  start: StartSpec(
    era: StartEra(2),                          // research: all factions (a central preset turns "era II" into a technology set)
    cities: CityPreset.medieval,               // start buildings by city role and level (a central table; libraries, farms, ...)
    resourcesPerExtraCity: 0.5,                // existing rule of the Europe start
  ),
  factions: const FactionsFromMap(              // the factions come from the map's region table (id, name, sites, strength), resolved at the start ...
    overrides: {                               // ... and only the differences are written down:
      'TUR': FactionStart(era: StartEra(3)),
      'ISL': FactionStart(era: StartEra(1), cities: CityPreset.village),
    },
  ),
  alliances: [Alliance(['FRA', 'ESP', 'PRT'])],   // any number of members; wars likewise: Wars([...])
);
```

- **`setup`** replaces the Europe-only set-up screen and the duplicated option widgets: one generic screen shows the free-game options, with the fixed ones read-only. It does not
  redefine the options: `GameSetup` already holds fog, spacing, diplomacy, events, sky, levels, distance, map size, scenario and nation; the file only says which are `fixed`.
- **`start`** and **`factions`** are initial state: nothing here needs an engine rule. See 9.
- **Variants are `copyWith`** (DRY): `gaul58 = romeBase.copyWith(start: ...)`, so two scenarios on one map share the map, the factions and the presets and the file of the second states only the difference. A campaign node can do the same with `overrides:`.
- **Where the file stops.** Decisions and differences (era, presets, alliances, setup policy, overrides) are in the file. **Bulk data** (hundreds of historical start armies, fleets and cities with coordinates, as WW2 would need) is a data module next to the map and is referenced by name: a file that lists 400 units is no longer readable.
- **A campaign** is also one file: `Campaign(id, nodes: [Node(scenario: 'gaul_58bc'), Node(scenario: 'civil_war_49bc', requires: ['gaul_58bc'], carryOver: ...)])`;
  progress is stored by the app next to the settings. The engine only needs `ScenarioStart.build(...)` with an optional carry-over.
- **The map data is separate** (generated, large) and referenced from the file by one name. It is the only other per-scenario file.

`ScenarioState` (the only new `GameState` field, optional, JSON only when set) holds just `id` and `factionOf` (player id -> faction id, the identity that is
missing today). The definition itself is never saved.

## 8. Engine integration (small, and the first slice needs only two of them)

| # | Place | Change |
|---|---|---|
| H1 | `initGameForGuiService` | dispatch through `ScenarioRegistry.byId(setup.scenario)` replaces the Europe `if`; the start is **pure** (`ScenarioStart.build(...) -> GameState`) and a thin Riverpod adapter does `startNewGame(); loadGameState(state)`; AI levels go into `state.aiLevels`; unit ids come from the global `GameRng`, so golden tests seed it |
| H2 | `GameState` | one optional field `scenario` (`id`, `factionOf`); `copyWith`, equality, JSON only when set |
| H3 (later, with a second map) | `TileMap`, `CityArea` | the world resolver comes from the registry; `europeScenario` / `nationIndexAt` go away; real mountains and passes become world behaviour taking the map seed; city names through `CityNameSource` |
| H4 (later, central, not scenario-specific) | `Diplomacy` | the alliance size limit becomes a game setting (10.1) |

Nothing in `ResearchRules`, victory, scoring or the turn loop changes. **The pure start must reproduce all nine side effects of today's `EuropeStartService.start`**
(a checklist for phase 2, pinned by the golden tests): (1) `startNewGame`: `TurnService.reset()` + `GameState.empty()`; (2) the map seed from the global `GameRng.nextWorldSeed()`;
(3) player ids and names (`human_player_1`, `ai_player_N`); (4) the AI levels: `aiLevels` alone is enough (the orchestrator applies them before the first AI move; the
`GameRecorder.levels` event of the notifier is not needed); (5) the handicap via `AiDifficulty.byName(level).profile.handicap`; (6) `currentPlayerId` (`switchToPlayer`);
(7) unit ids from the global `GameRng` (temporary settlers for `foundCity`, the start settler); (8) the iron deposits as `TileMap` overrides; (9) the camera, and fog, city gap,
diplomacy, events and sky as `copyWith`. Two couplings stay until H3: the start uses `TileMap.nationIndexAt` as it is, and the display matches factions by name, so **the proof
scenario keeps the 36 modern country names** (or the app's switch to `factionOf` joins the slice). `TileMap.scenario` becomes a **map id** (one map, several scenarios).

## 9. What a scenario file can set

**9.1 Start research and era (per faction).** A faction's era is **derived** from its completed technologies (`EraRules.eraOf`: the highest era whose unlocking
is met: 60 % of the era plus its key technology), so a seeded set *is* the era and everything that depends on the era works as in the free game (cost factors and
time bands, catch-up, the defence of the one behind, technology trade, the AI's reading of the research).
- `ScenarioStart` builds, once per faction, `PlayerResearch(completed: preset, giftEra: startEra)` (not a `grant` per technology: it copies the sets every call).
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

**9.4 Fixed and preset options.** `fixed` / `preset` / `notApplicable` per `GameSetup` field (fog of war, city spacing, diplomacy mode, events, sky, AI level, start
zoom): one generic set-up screen, one shared `GameOptionsPanel` with the free-game dialog. Three states: `fixed`, `preset`, and `notApplicable` (on a fixed map the opponent count, start distance and world style mean nothing: the Europe screen simply leaves them out). Two remappings of today's `GameSetup` stay as they are: the **AI level is `levels[0]`** for all computer players, and **"start zoom" is the relabelled `mapSize`** (`europe_setup_screen.dart`).

**9.5 Presentation.** Text keys, colours, theme, briefing; texts by keys, never display names as keys. Units are not renamed.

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

## 11. Shared modules that remove today's duplication

- **`ScenarioStart`** (pure): found a city near a site, apply a city preset, ensure iron, scale resources, seed research (9.1), place units, write relations. **Europe's start is
  rewritten onto it** (not merely "shrunk"), with the same result (golden tests).
- **`GameOptionsPanel`** (app): the option segments of `new_game_screen.dart` used by the free-game dialog and the generic `ScenarioSetupScreen`; removes the duplicated `_Seg`.
- **Faction identity**: the display matches players to countries by `ScenarioState.factionOf`.
- **Separate clean-up track** (not part of the engine): `ExploredArea` split, `MiniMap3D` onto `WorldImage`, `NationView` out of `ui3d/hud` into a neutral place.

## 12. Migration plan (each phase merges alone) and the first slice

| Phase | Content | Proof |
|---|---|---|
| 0 | Golden tests before touching anything: the Europe start state for seeds 5 and 7 (with `GameRng` seeded), the Europe city names, a pixel hash of the Europe `WorldImage`; the free game's `determinism_check` | green on `main` |
| 1 | The kit (`Scenario`, `SetupPolicy`, `StartSpec`, registry) and `GameState.scenario` (H2) | free-game checksums identical |
| 2 | Pure `ScenarioStart` + thin adapter; **Europe 2020 ported to its scenario file** (H1) | golden start state and city names |
| 3 | Era presets, city presets, per-faction start research; tests of the central tables | unit tests; golden unchanged for Europe 2020 |
| 4 | The generic `ScenarioSetupScreen` + `GameOptionsPanel` (removes the duplicated options) | widget tests of both screens |
| 5 | **Technical proof scenario on the existing Europe map: "Europe, Middle Ages"** (it proves the mechanism, it is not historical content: modern borders) (all realms start in era II with libraries, a few ahead or behind, one small alliance, fog fixed): no engine rule changes | play-through (the AI plays it without errors), measurements |
| 6 | World / regions generalisation (H3) once a second map exists; then the world scenario's map pipeline and the scale work (10.5) | goldens |
| 7 | Alliance size switch (H4), campaign file and screen | later |

**The first slice (phases 0-5) touches the engine in two places only:** `game_state.dart` (the optional `scenario` field and its JSON) and `init_game_for_gui_service.dart`
(the dispatch). `ResearchRules`, victory, scoring, `TurnService`, `TileMap`, `CityArea` and the AI are untouched.

## 13. Decisions (all taken by the owner, Dec 2026)

No bans of any kind. Victory, defeat and scoring exactly as in the free game, **permanently** (a campaign's goal is always to defeat the others); no per-player defeat rule, no objectives, no time
limit. **No scripted events** (no timeline). No migration or compatibility for saves and replays. Neutral land stays free land. Units and buildings stay central. Alliances of any size in the file, **no
validation and no limits** ("if I define it badly, so be it"). **Maximum scale** (10.5). The first proof runs on the Europe map. One file per scenario (7). The only thing still open is the owner's
explicit **"go"** to implement; **nothing is implemented before it.**

## 14. My verdict on the one-file idea, and where I questioned the owner

**Is one file per scenario sensible? Yes.** Today a second scenario would mean edits in about 7 places (start service, data, menu, set-up screen, settings, `TileMap`, `CityArea`, plus the display). With one
immutable value per scenario it is one new file and one line in the registry; the set-up screen, the start and the display read it; variants are `copyWith`; the AI and the rules are not touched.
It is also the easiest thing for a human to review (the whole difference of a scenario on one screen).
**Two limits, so that it stays sensible:** the generated map and bulk start data (hundreds of historical armies) are separate modules referenced by name; and no field without an existing mechanism
behind it (else it becomes a god config with a field for every wish). It pays off fully from the third scenario; the cost now is small because Europe's start has to be ported to the kit anyway.

Where I questioned the owner, and what came of it: **no bans** (agreed, it removes the AI stall risk); **victory/scoring unchanged** (agreed, a campaign always means "defeat the others"); **old saves** (agreed; free-game saves
and `tool/saves/*` still load because the new field is optional); **alliances** (agreed, no checks); **maximum scale** (agreed; the format has no limit of its own, and the five work items of 10.5 say what the engine and the
display must learn). Where the owner's decisions removed things I had proposed: bans, objectives, per-player defeat, the migration of old saves, locked blocs, the timeline, the validation layer.

## Review log

- **Rounds 1 to 4 (Opus, v1 -> v4.2).** Verified against the code. Kept: pure start with a thin adapter; the registry as the one composition root; faction identity stored (`factionOf`);
  start research as a once-built `PlayerResearch` with `giftEra`; start units through `shapeNewUnit`; era presets in tree order, closed under `requires`; the library rule
  (`ResearchRules.advance` forgets research without a library); coordinate and scale limits. **Dropped in v5 on the owner's decisions:** technology / unit / building bans (and
  the AI pre-check audit that existed for them), the checksum-neutral migration of old saves (`withView` gating, `contentHash`, versions), objectives / time limit / ranking by score
  gained / per-player defeat / the game-over text change, locked blocs.
- **Owner decisions after v4.2 (v5).** Everything under "Decided" in section 13, plus the request for **one file per scenario** (section 7) and the question what "locked blocs" meant
  (answered: a bloc whose members the AI diplomacy may not break up; dropped, since alliances will be reworked centrally).
- **Round 5 (Opus, v5 -> v5.1; the owner asked to question everything, also the one-file idea).** The decisions hold against the code; caveats written down: a start alliance must not contain all players (the game would end at round 2) and the start bloc can be left from round 16; the coordinate ceiling is +-16,384 and `ExploredArea` already fits 5,000 x 2,500 (`WorldImage` at 4,096 binds); the AI searches are capped, so a huge map is played locally; `tool/saves/*` and free-game saves keep loading (optional field). The one-file shape is right **but not `const`** (`copyWith` variants are not const): immutable `final` values and a `final` registry; `SetupPolicy` needs a third state (`notApplicable`) and two remappings are named (AI level = `levels[0]`, start zoom = `mapSize`); the first slice needs the nine start side effects listed; `TileMap.scenario` becomes a map id.
- **Owner decisions after v5.1 (v5.2).** Victory / defeat / scoring stay as in the free game permanently; **no timeline**; **no validation or limits for alliances** (and none for scenario authors in general); **maximum scale**: round 6 (Opus) found the real ceiling (+-16,383 per axis) and five work items (chunked lazy raster, `isValidPosition` from the world's frame, the world picture straight from the raster, `ExploredArea` keys and bit sets, the zoom floor from the world size); the verdict on the one-file structure: yes, with the data modules separate.
