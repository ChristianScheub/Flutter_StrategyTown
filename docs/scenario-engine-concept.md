# Scenario engine: concept (v4.2, ready for the owner's decision)

Status: **v4.2** (after four review rounds with Opus). No code of this concept exists. The concept is reviewed by Opus in
rounds against the real code; the log at the bottom says what each round changed. **Nothing is implemented before the
owner has seen and agreed to the concept.**

## 1. Purpose

The free, endless game is the central gameplay. Scenarios (Europe today; later e.g. medieval Europe, the American Civil War,
WW2 worldwide, WW1 Europe, Vietnam, Rome under Caesar, ...) and a campaign **reuse that gameplay as completely as possible**: the same
rules, the same units and buildings, the same economy, research, combat and diplomacy, the same computer players, the same screens.
They are **not** a second implementation of it and never copy its code. What differs is only the small set of things that make a scenario
meaningful (the map, the factions, the start state **including the research and the era each faction starts with**, the victory rules,
restrictions, scripted events), kept in one thin layer on top of one shared engine:

> A scenario is **declarative data plus a few small, closed mechanisms**. The free game is the game with no scenario.

Goals: DRY (one implementation of every rule, screen and tool); a new scenario costs content and a configuration, not
engine code; the free game and the computer players stay exactly as they are.

## 2. Hard constraints (from the owner)

1. **`packages/game_core/lib/src/agents/` is not changed** (the owner and another agent work on the AI), nor
   `tool/train_es.dart`, `tool/saves/*`. A scenario reaches the AI only through `GameState` and the rule functions it
   already calls: never through new AI code or AI parameters.
2. **The central gameplay is careful ground**: it finally works. Every engine change is small, additive and a no-op without
   a scenario. `dart run tool/determinism_check.dart` stays byte-identical for the free game; old saves load; recorded Europe
   replays keep their checksums.
3. The flat 2D map (`widgets/game_map.dart`) is a relic, to be removed before release: **ignored**. The realistic scene map
   (`ui_scene`) is someone else's work: only its use of `TileMap` / `ExploredArea` is a contract.
4. Coding practice: DRY, small modules, one-way dependencies, everything new is tested.

## 3. Where we are (measured, Dec 2026; checked against the code in the reviews)

- Code base 102,700 lines (`game_core` 46,000, of which the AI 16,400; app 56,600); 15 scenario PRs.
- Europe-only code: 1,029 lines in 9 files + generated data (66 KB) + a Python generator (632 lines): about 1 %.
- Engine hooks: about 125 changed lines in 8 core files; AI: 0 lines.
- Scenario tests: 56 in `game_core` (data 18, start 26, world 12) + the app's scenario flow / overview / far-view tests
  (about 2,150 lines of test code in 9 files).

Seams that already work:

| Seam | Where |
|---|---|
| A world behind a `TileMap` | `TileMap` already holds a `WorldSource` (`_world`); `WorldGen` and `EuropeWorld` implement the 7-line interface |
| A start of its own | `initGameForGuiService` dispatches to `EuropeStartService` (one `if`) |
| Setup data | `GameSetup.scenario` / `.nation`: optional, in JSON only when set |
| The checksum | `GameRecorder` hashes `toJson(withMap: false, withView: false, ...)`: keys written only when non-null, or only `withView`, leave the checksum unchanged |
| The fog view | `Perception` builds its view with `copyWith`: a new `GameState` field passes through to the AI's view |
| Replays | `GameRecorder` replays through `TurnService.finishRound`, so a hook in it replays too |
| AI profiles | `TurnOrchestrator` applies the AI profiles from `state.aiLevels` at the start of every round |

What leaks (Europe knowledge in generic modules; 14 files outside the Europe files):

1. The scenario identity is a type test: `scenario` is `_world is EuropeWorld`; `fromJson` maps `'europe'` to
   `EuropeWorld.instance`; `TileMap` has Europe-only behaviour (`nationIndexAt`, `_generateTile`: real mountains, 3 in 10
   with iron, rolled with `TileMap._cellSeed`).
2. `CityArea` imports `europe_data` (real names, derived at run time from the site table); `ExploredArea.showWorld` knows
   `EuropeRaster`; `GameMap3D`, `MiniMap3D`, `WorldImage`, `WorldOverview` use `europeNations` / `NationView`;
   `settings_service` uses `EuropeStartService.defaultNation`; `EuropeRaster.instance` is a singleton.
3. **Faction identity is never stored.** `NationView` matches players to countries by *display name*, `GameMap3D` finds "my
   country" by the position of the first own city, the player ids are `ai_player_N` in alphabetical order.
4. Start helpers any scenario needs are private to `EuropeStartService`, which is also driven by Riverpod, not pure.
5. The set-up screen is Europe-only and **duplicates** the option widgets of `new_game_screen.dart` (`_Seg`, fog, spacing,
   diplomacy): a DRY debt of this work.
6. Display layering (`world_image` imports `ui3d/hud/nation_view`; `ExploredArea` has two meanings; `MiniMap3D` builds its own
   picture; `GameMap3DState` grew): a **separate clean-up track**, not part of the engine (12).

## 4. What differs between scenarios (the matrix)

Legend: **=** exists today and is enough, **+** needs a new additive mechanism of this concept, **!** engine gap, later and
coordinated (see 10).

| Variation point | Europe 2020 | Medieval Europe | American Civil War | WW2 worldwide | WW1 Europe | Vietnam | Rome (Caesar) |
|---|---|---|---|---|---|---|---|
| Map, scale, borders (`WorldSource`) | = raster, 8 km | + other borders | + states, rivers | ! scale (25-40 km/tile) | = other borders | + jungle, rivers | + Mediterranean |
| Factions (count, colours, blocs) | = 36 nations | + ~25 realms | + 2 sides, states | + ~20 powers | + 2 blocs | + 2 sides, asymmetric | + tribes, provinces |
| **Start research and era (per faction)** | = none (era I) | + era II | + era IV | + era IV/V, differs by power | + era IV | + era V, differs by side | + era I/II |
| Per-faction technologies / restrictions | none | + | + no air | + | + limited air | + US air, other side none | + |
| Start state (cities, **buildings by era**, armies, fleets) | = capital + cities, built up | + historical cities, libraries | + armies at forts | + armies, fleets, air | + fronts | + bases | + legions |
| Initial diplomacy, locked blocs | = peace | + feudal ties | + war from turn 1 (`withEveryoneAtWar`) | + Axis / Allies (>3 members) | + Entente / Central (>3) | + war | + wars |
| Victory / defeat | = last standing | + capital, N cities | + capture capital | + points, time limit | + survive, hold | + hold, attrition | + conquer, survive |
| Per-player defeat (capital lost) | none | + | + | + | + | + | + |
| Region control, victory points | none | + | + | + | + | + | + |
| Timeline (scripted events) | none | + dynasties, plague | + battles | + declarations, entries | + mobilisation | + escalation | + reinforcements |
| Fog defaults, known map at start | = option | + | + | + | + | + | + |
| Neutral / passive factions | none | ! | ! | ! | ! | ! | ! |
| Roster (unit / building types) | = central | = central | = central | = central | = central | = central | = central |
| Asymmetry (handicaps) | = AI levels | + | + | + | + | + strong | + |
| Presentation (names, icons, texts, theme) | = | + | + | + | + | + | + |
| Campaign role (carry-over) | none | + | + | + | + | + | + |

Reading the matrix: mostly **start state, factions and content** (cheap), plus a few small closed mechanisms (**restrictions,
objectives, timeline, locked diplomacy, presentation**). Real engine gaps are neutral factions (no passive AI level; war can
only be declared on known players), the global rule tables (`TechTree.standard`, `EraRules.eras`: 44 uses outside the AI, 3 inside). Out of scope for v1 (10).

## 5. Principles

**P1 The variation ladder.** A scenario uses the cheapest mechanism that works, in this order:
1. the **initial state** (map, players, diplomacy, **researched technologies and with them the era**, cities, units, resources): zero engine change;
2. **existing setup parameters** (fog, city gap, events, deep diplomacy, AI levels, handicaps);
3. a **new additive mechanism**, a no-op without a scenario (restrictions, objectives, timeline, locked diplomacy);
4. **data injected into a global rule table**: last resort, only after a review with the AI owners.

**P2 AI invariant.** No file under `agents/` changes. The AI researches only what `ResearchRules.available` offers, and asks
`canTrain` / `canBuild` where it pre-checks (14 call sites in 9 modules). **v1 restrictions are therefore technology bans only:**
what a unit or building needs is already gated by technologies (`canTrain` through `unlocksUnits`, `canBuild` through
`buildingRequiresTech`), so banning a technology removes its units and buildings **through rules the AI already obeys**, and the AI only ever
sees *fewer options*. Bans on units or buildings directly are **not** offered in v1: the AI does not pre-check everything (it builds farms,
camps, mines, barracks, housing, library, university and cities and trains civilians without asking; `research_module._buildHome` always
retries the same top project, so one refused building blocks everything below it for the whole game). The audit of what the AI pre-checks
is in the appendix, as the baseline for a later, AI-owner-reviewed step.

**P3 Off means unchanged.** `GameState.scenario == null` makes every hook one null check; the free game's checksum does not move.

**P4 Pure and deterministic.** Hooks are pure functions of the state (the frozen scenario data is *in* the state); no wall
clock; randomness only from `GameRng` in a fixed order (the recorder checks `GameRng.idCalls`); sets and maps in
`ScenarioState` iterate and serialise in a **sorted** order, enums as **names** (never indexes: an inserted enum value must not break old saves).

**P5 Self-contained saves, with an honest boundary.** Everything the **engine enforces** is frozen into `ScenarioState` when the
game starts (banned sets, declarative objectives, the remaining timeline, locked blocs). The pack definition is used **only to
build the start and for presentation**. The one thing a save still needs from a pack is its **world** (map data, regions, city
names): content must exist to load, and a missing or different pack gives a clear message. A save never depends on registry
*rules*, test order or pack *versions* for enforcement.

**P6 One-way dependencies, one composition root.** engine <- scenario kit <- packs. The engine never imports a pack, with
**one exception**: the registry file, a `const` map `id -> (world factory, definition)`, which is the composition root. The grep
test enforces the rule and exempts exactly that file. `TileMap` gets its world resolver **passed in through the registry**, so
the map code itself never imports a pack; city names come from an optional interface on the world (`CityNameSource`), reached
through the map, not through the registry.

**P7 Generic UI.** Set-up, briefing, objectives, debrief are driven by metadata; a pack ships data and assets, not widgets.

**P8 Closed vocabulary, no closures.** Objectives and timeline effects are declarative, serialisable, testable values from a
fixed set. A new kind is a small engine addition with a test, not a lambda in a pack.

## 6. Target architecture

```
game_core/lib/src/
  agents/                 untouched
  rules/ models/ ...      the engine; gains small ScenarioRules guards (no-ops without a scenario)
  scenario/               the kit (new): Scenario, ScenarioState, Restrictions, ObjectiveSpec, TimelineEntry,
                          ScenarioStart (pure), ScenarioRegistry (const map, the composition root), ScenarioRules
  scenarios/<id>/         packs (content only): europe_2020/, later a proof pack, europe_1914/, caesar/ ...
app (Flutter)
  screens: start flow, ScenarioMenu, ScenarioSetup (generic), Briefing, Debrief
  hud:     ObjectivesPanel, RegionView
tool/scenario_maps/       map generator (later: when a second map exists)
```

## 7. The definition and the frozen state

**Definition** (const, declarative, in a pack; used at the start and for presentation):

```dart
class Scenario {
  final ScenarioMeta meta;             // id (stable; 'europe' stays: it is already the TileMap JSON key), version, text keys
  final WorldSpec? world;              // null = generated world (later: RegionSource, CityNameSource, TileAdjuster)
  final List<FactionSpec> factions;    // generalised EuropeNation
  final StartSpec start;               // per faction: start era / researched technologies (first-class, 9.5), resources, placements
  final DiplomacySpec diplomacy;       // start relations (e.g. everyone at war)
  final Restrictions restrictions;     // global + per faction: banned technologies (v1), from-round gates
  final List<ObjectiveSpec> objectives;// default none: today's last-standing rule is GameState._gameOver itself
  final List<TimelineEntry> timeline;  // round -> declarative effects
  final Presentation presentation;     // text keys, theme, region colours
}

class FactionSpec {
  final String id;                     // stable key ('DEU'): the faction's identity in saves, rules and text
  final List<Site> sites;              // ordered: capital first
  final bool playable;
  final StartOverride? override;       // own start era / techs / army: asymmetry between factions
  final AiHandicap? handicap;          // an existing mechanism
}
```

**Frozen state** (the only new `GameState` field, `scenario`, an optional named parameter, null in a free game):

```dart
class ScenarioState extends Equatable {
  // identity and presentation: written to JSON only `if (withView)`, so the checksum of a migrated Europe replay is unchanged;
  // when every always-written part is empty the whole `scenario` key is omitted (`"scenario":{}` would change the checksum too)
  final String id;  final int version;
  final Map<String, String> factionOf;      // player id -> faction id ('DEU'): the missing identity
  // enforcement: each key written only when non-empty, sorted
  final Map<String, Set<String>> bans;      // per player: banned technology ids (JSON: sorted lists of ids)
  final Map<String, int> startScore;        // player id -> score at the start (for a ranking of the gain)
  final List<ObjectiveSpec> objectives;  final Map<String, int> progress;  // CaptureCity frozen as the building id of the city founded at the site
  final List<TimelineEntry> pending;        // the not yet fired entries
  final ScenarioOutcome? outcome;           // null while running; only ever goes from null to set
}
```

Definitions are never saved; **enforcement data always is**. `copyWith` cannot clear `scenario`: a new game starts from
`GameState.empty()`. About 29 `GameState(` constructor calls (mostly tests) keep compiling because the field is optional.

## 8. Engine integration: the only generic code that changes

| # | Place | Change | Free game |
|---|---|---|---|
| H1 | `initGameForGuiService` | dispatch through `ScenarioRegistry.byId(setup.scenario)` replaces the Europe `if`; the start is **pure**: `ScenarioStart.build(scenario, setup, seed) -> GameState`; a **thin Riverpod adapter** does `notifier.startNewGame(); notifier.loadGameState(state)`; AI levels are written into `state.aiLevels` (the orchestrator applies them each round); unit ids come from the global `GameRng`, so golden tests seed it | one null check; the free-game path after the dispatch is untouched |
| H2 | `TurnService.finishRound` | `ScenarioRules.endOfRound(next, round: state.turn)` **after `GameEventLog.recordChanges(afterTowers, next, ...)`** (with its own log label) and **before `FogRules.endOfRound` / `withRoundStats`** (so spawned units get fog memory and statistics); inside: timeline effects first, then objectives; events keyed by the round that just ended; fixed order (units draw ids from `GameRng`); `nextTurn`, `nextTurnAsync`, the recorder replay and the neural environment all reach it; `playSide` does not end a round | returns `next` |
| H3 | `GameState.isGameOver` / `winnerIds` / `winnerId` | **`if (scenario?.outcome != null) return true;` before the cache**; `_lastGameOver` and `_gameOver()` stay untouched (valid because `outcome` only ever goes null -> set); `winnerIds` reads `outcome` (a time-limit ranking; the neural environment reads `winnerIds`) | one null test |
| H4 | `ResearchRules.available`, **`startResearch`**; later `TechTradeRules.problem`, `EventRules.pickFind` | one guard `sc.bans(player, techId)` (a set lookup); `grant` is **not** guarded (the timeline and the seeds use it); `canTrain` / `canBuild` need no guard in v1 (they follow the technologies), which also avoids the `_standardUnlockers` cache (keyed by unit type, not player) | one field load |
| H5 | `TileMap` | keeps its `WorldSource`; the scenario id is stored with it; `fromJson` resolves the world through the resolver the registry passes in; `europeScenario` / `nationIndexAt` go away; real mountains / passes become world behaviour taking the map seed | same |
| H6 | `CityArea._nameAll` | asks the world's `CityNameSource` through the map instead of importing `europe_data` | same |
| H7 | `GameState.toJson/fromJson` | optional `scenario` key (identity part `if (withView)` only, enforcement keys only when non-empty); **old Europe saves** (no key, `map.scenario == 'europe'`) are migrated in `fromJson` to `ScenarioState(id 'europe', factionOf derived once by name from `europeNations`, no bans, no objectives, no pending, no outcome)`: checksum-neutral; a fixture test from today's `main` | absent |
| H8 | `DiplomacyRules` (proposals, leaving, peace) | a scenario guard for locked blocs and alliances larger than `Diplomacy.maxAlliance = 3` (`groupOf` is a player plus direct allies, not transitive); **only when a scenario needs blocs larger than 3 (WW1, WW2), and after the AI owners have seen it**: the AI meets more refusals | absent |

`WorldSource` stays an `abstract interface class`: `implements` inherits no method bodies, so optional behaviour is a separate
interface checked with `is` (`RegionSource.regionAt`, `CityNameSource`, `TileAdjuster.adjust(tile, seed)`).

## 9. The small mechanisms (closed vocabularies)

**9.1 Restrictions (v1: technologies only).** Bans per faction on technologies, optional `fromRound` gates; enforced in H4. Units and
buildings follow because they are gated by technologies. Banning interacts with **era unlocking** (the next era needs 60 % of the era plus its
key technology: `bronze_weapons`, `ironworking`, `engineering`, `electricity`, `radar`; `EraRules.eraOf` and catch-up feed the AI): a validation
test per pack computes the **closure of the banned technologies** (everything that requires a banned one) and checks that every era stays
unlockable; the era maths is not changed. Limits, accepted for v1: units that no technology unlocks (`knight`, `soldierTroop`, `archer`)
and buildings that need none cannot be banned. Technology trade and event finds must not hand out a banned technology (added to H4 before
content that seeds factions asymmetrically).

**9.2 Objectives (v1: only what is needed).** `TimeLimit(round)` with a ranking by points (`VictoryPoints`), `HoldCities(n, byRound)`,
`CaptureCity(site)` (frozen to a building id at the start), `SurviveRounds(n)`. The ranking is the **score gained since the start**: `StatsService.of(next).total` minus the faction's start score, computed **inside the hook** (the round statistics are added after it), ties broken by player id. A seeded faction would otherwise lead from round 1 (research counts 15 per technology + 50 per era), so each faction's start score is frozen in `ScenarioState.startScore`. `LastStanding` is **not an objective**: it is
`GameState._gameOver` itself and is never evaluated twice. `ControlRegions` waits for `RegionSource` (phase 7). Per-player defeat
(capital lost, attrition) is an **effect that removes the player's assets**, so elimination happens through the existing
`isEliminated` logic the AI relies on (that code is not touched).

**9.3 Timeline (v1: only what is needed).** `TimelineEntry(round, [effect])`; effects: `DeclareWar` (through
`DiplomacyRules.declareWar` where it exists, since deep diplomacy records incidents and breaks deals), `GrantTech` (uses `grant`),
`GrantResources`, `SpawnUnits(site, type, n)` (placement: nearest free walkable tile of an occupied site; skipped for an
eliminated player, who it would bring back), `RemoveAssets(player)`. `MakePeace` / `Ally` wait for H8; a `Message` effect waits
until a round-report hook is shown to exist. Fixed order, no randomness.

**9.4 Locked diplomacy** (H8): `lockedBlocs` until a round, `maxAllianceSize`, no separate peace. Only when needed; check by
reading `diplomacy_module` that refusals cannot make it loop. **v1 scenarios use `withEveryoneAtWar` or plain start relations,
and no bloc larger than 3.**

**9.5 Start research and era (first-class, per faction).** Scenarios start in different ages and factions within one scenario start with
different research (WW2: the great powers ahead, others behind; Vietnam: two sides). This is **initial state**, not a new rule: a faction's start
era is its set of *completed technologies* (`GameState.research`), and the era is **derived** from it (`EraRules.eraOf`: the highest era whose
unlocking is met: 60 % of the era plus its key technology), so a seeded set *is* the era and everything that depends on the era keeps working as
in the free game (research cost factors and time bands, catch-up for the one who is behind, the defence of the one who is behind, technology
trade, the AI's reading of the research state). No era rule is changed.
- **Seeding mechanics.** `ScenarioStart` builds, once per faction, `PlayerResearch(completed: preset, giftEra: startEra)` and puts it into `GameState.research`
  (no per-technology `ResearchRules.grant`: it copies the sets every call and fills the era caches with intermediate sets). `giftEra` must be the start era: else
  `MasteryRules.settleGifts` gives a faction seeded into era IV three free mastery levels at the end of round 1, which the AI spends at once (unless the pack grants them on purpose).
- **Start units after the seed, through `ResearchRules.shapeNewUnit`.** `grant` only upgrades units that already exist; a unit created later gets the researched health
  bonuses only through `shapeNewUnit`. So: seed first, then create the start units through it.
- **The start buildings differ per scenario and faction, and they carry the research.** A medieval start has, say, three libraries (and a university) among its
  built-up cities, so the faction is in the Middle Ages by its research *and* by its buildings; Europe 2020 has housing, farms, camps and mines (`buildUp`). The kit
  has a central table of **city presets by era** (which buildings a start city of a given level and role gets; DRY: today's `buildUp` becomes its first row) and a pack
  can override them per faction or per city. The existing rule stays as it is, **on purpose**: `ResearchRules.advance` forgets *all* completed research of a player
  without a library at the end of every round (and `canTrain` / `canBuild` read `completed` only). So a seeded set lives with its libraries: if the last library is
  destroyed, the faction falls back in research (the owner: "c'est la vie"); a scenario neither softens nor changes this. The **validation** only catches pack mistakes: a faction
  with seeded research owns a library (and a university if it should go on researching) when the first round ends, else its seed would vanish at round 1.
- **Era presets** (DRY): a central table in the kit turns "start in era III" into a tech set: all techs of the lower eras (the unlock test counts *all* techs of the
  previous era, unimplemented ones too: the preset uses the same denominator), the start era's share taken **in tree order**, **closed under `requires`**
  (the share is not closed by itself), the era's key technology always included, optionally plus or minus named techs per faction. Scenarios say
  `StartEra(3, extra: [...], without: [...])`, they do not list 40 ids. The free game has no such option (everyone starts in era I); the presets live in the kit and change nothing there.
- **Validation per pack**: every seeded set is closed under `requires`; every start unit's unlocking technology and every start building's `buildingRequiresTech` is in the
  faction's set; `EraRules.eraOf` equals the declared era; banned technologies are not seeded; every seeded faction owns a library at the end of round 1.
- Research and bans interact only forward: seeds bypass bans, bans limit what is researched afterwards. Units with no unlocking technology (`knight`, `soldierTroop`,
  `archer`) and the civilians cannot be kept out; "no cannons / tanks / air in this age" is a start era below the technology plus a ban on it (each such unit has exactly
  one unlocking technology).
- **Existing rules a scenario inherits (named, not changed)**: catch-up (a faction researches 30 % faster what a visible rival knows, 50 % what an ally knows), the defence of
  the one behind (up to +3 defence in its own city area per era behind: fine for Vietnam, a surprise for a strong attacker), the AI buys technologies from those ahead,
  the AI turns to sea and air from 40 completed technologies (a seeded faction at once), and the score counts research (15 per technology + 50 per era).

**9.6 Presentation.** Texts by **keys**, never display names as keys. No unit renaming in v1 (units are central).

## 10. Beyond v1 (named, not forgotten)

1. **Neutral / passive factions**: no passive AI level exists and war needs known players. v1 uses **free land** (the Europe
   scenario already has it); a weak computer player is the later option. Decide before Rome or Vietnam.
2. **Units and buildings are central, never scenario content.** A scenario does not invent or add units or buildings. If a new unit type
   (helicopter, carrier, ...) is wanted, it is added **centrally** (enum value + spec row, coordinated with the AI owners) and then exists in the
   free game too; scenarios only get it by researching or being seeded with the technology that unlocks it. Renaming for flavour (a "legionary")
   would be presentation only and is **not** part of v1.
3. **A different tech tree or era table per scenario** (`TechTree.standard`, `EraRules.eras` are static, read in 3 places by the AI):
   until then a scenario seeds techs and bans.
4. **Supply** does not exist as a mechanic; out of scope.
5. **Scale**: km per tile is cosmetic (movement and city gap count tiles). A world at 8 km per tile would be 5000 x 2500 tiles, far
   beyond `TileMap`'s fast grid (about +-1024) and a one-pixel-a-tile `WorldImage`; WW2 needs 25-40 km per tile (at most about 2,000
   tiles wide) and its own balance pass.
6. **Campaign** and a **general map pipeline** wait until two scenarios ship / a second real map exists (rule of three). Carry-over
   (technologies, resources, a "veteran pool" placed at named sites) is part of the campaign step.
7. **Versioning**: the pack id and version go into the save and the `GameRecorder` header (identity part, `withView`); a missing or
   different pack gives a clear message; city names derived from a site table can change with data.

## 11. Shared modules that remove today's duplication

- **`ScenarioStart`** (pure, no Riverpod): found a city near a site, build up a city, ensure iron, scale resources, seed research,
  place units, set relations. **Europe's start is rewritten onto it** (not merely "shrunk"), with the same result (golden tests).
- **`GameOptionsPanel`** (app): the option segments of `new_game_screen.dart` used by the free-game dialog and the generic
  `ScenarioSetupScreen` (removes the duplicated `_Seg`). Pure app DRY work, independent of the engine, any time.
- **Faction identity**: the display matches players to countries by `ScenarioState.factionOf`, not by name or position.

## 12. Separate clean-up track (not part of the engine)

`ExploredArea` split (what the automatic orders know / what the display shows), `MiniMap3D` onto `WorldImage`, `FarViewController` out
of `GameMap3DState`, `NationView` out of `ui3d/hud` into a neutral place. Valuable, independent, scheduled by themselves.

## 13. Migration plan (each phase merges alone, behaviour-preserving) and the first slice

| Phase | Content | Proof |
|---|---|---|
| 0 | **Golden tests before touching anything**: (a) the Europe start-state checksum for seeds 5 and 7 (with `GameRng` seeded); (b) a fixture Europe save written by today's `main` that must load; (c) a 10-round Europe replay through the recorder, checksums equal; (d) the Europe city names at the start; (e) a pixel hash of the Europe `WorldImage`; (f) the `ExploredArea` API (used by `ui_scene`); (g) a null `ScenarioState` leaves `GameRecorder` checksum and `Perception` unchanged | tests green on `main` |
| 1 | `Scenario`, `ScenarioState`, registry; `GameState.scenario` (**its own PR**: field, `copyWith`, JSON gated as in H7, equality); the old-save migration; H3 early return | `determinism_check` identical; fixture loads; golden (c) |
| 2 | Pure `ScenarioStart` + thin adapter; Europe's start ported onto it (H1) | golden (a), (d) |
| 3 | Technology bans: the two guards in `research_rules.dart` (`available`, `startResearch`); the closure / era-reachability validation | free-game checksum identical; the AI plays a game with banned technologies without errors **and** without stalls (failed AI commands and idle universities counted per round) |
| 4 | `TimeLimit` / `VictoryPoints` objectives, `RemoveAssets`; H2 hook, H3 `winnerIds` | unit tests per objective; recorder replay |
| 5 | **Proof scenario on the existing Europe map** (no new map data): about 8 countries, `withEveryoneAtWar` (not locked: the AI may make peace, fine for v1), an **early** technology banned (`horseback_riding`, era I, unlocks the rider: a ban on air would never take effect in 60 rounds from era I), time limit at round 60 ranked by points, one reinforcement at round 10; **an outcome-aware game-over text** (`GameOverText.of` assumes last-standing: it would say "All opponents are eliminated" at a time limit; it needs a reason plus the ranking) and **the objective with a countdown of rounds left in the HUD** (else the end at round 60 looks like a crash); the briefing says that the countries not playing are free land | play-through + measurements |
| 6 | H5 / H6 / `RegionSource` generalisation, core and app as **separate PRs**, once a second map exists; `ControlRegions` | golden (e) |
| 7 | `GameOptionsPanel` (any time, independent) | widget tests of both screens |
| 8 | H8 locked blocs (when WW1 / WW2 need them), campaign layer, general map pipeline | deferred |

**The first shippable slice (phases 0-5) touches the engine in only these places:** `game_state.dart` (field, `copyWith`, JSON gated,
`isGameOver` early return, `winnerIds`), `turn_service.dart` (one line), `init_game_for_gui_service.dart` (the dispatch),
`research_rules.dart` (2 guards). App side: the game-over text and the objective chip. `tile_map.dart`, `city_area.dart`, `DiplomacyRules` and the AI are untouched.

## 14. Decisions the owner is asked for (with the recommendation)

1. **Self-contained saves**: freeze enforced rules into `ScenarioState`; the identity part is written only `withView` so old Europe replays keep their checksums. *Yes.*
2. **v1 restrictions are technology bans only**; bans on units or buildings directly wait for an AI-owner-reviewed step (appendix). *Yes.*
3. **Per-player defeat as an asset-removing effect**, not new elimination rules. *Yes.*
4. **Neutral territory = free land in v1**; a weak computer player later. *Yes.*
5. **The first proof scenario runs on the Europe map** with no new map data. *Yes.*
6. **H8 (locked blocs, alliances larger than 3) only when a scenario needs it**, after the AI owners have seen it. *Yes.*
7. **World scale for WW2**: 25-40 km per tile, at most about 2,000 tiles wide. *Yes.*
8. **Units and buildings stay central** (owner, Dec 2026): scenarios never add or define them; a new unit is added centrally and then also exists in the free game. *Decided.*
9a. **Start research and era differ per faction** (first-class mechanism, 9.5). *Decided.*
9. **Content format**: declarative Dart `const` now, JSON only if an editor ever exists. *Dart const.*

## Review log

- **Round 1 (Opus, v1 -> v2).** Saves self-contained (P5); const registry inside `game_core`; guards in `ResearchRules.canTrain/canBuild/available`
  + `startResearch` + trade + finds (the AI asks those); H3 cache care; H2 before the fog end-of-round; optional world behaviour via
  separate interfaces; old Europe saves migrated; faction identity stored; diplomacy is not cheap (maxAlliance 3): H8; bans vs era
  unlocking validated per pack; per-faction restrictions; per-player defeat as an effect; objectives declarative; StartKit is a rewrite
  onto pure state; matrix and test-count facts corrected; scale and versioning named; YAGNI cuts; golden tests first.
- **Round 2 (Opus, v2 -> v3).** Closed: the round-1 factual errors, B4, B5, B6. Changed: the migration would have changed the checksum
  and broken recorded Europe replays -> the identity part is written only `withView`, enforcement keys only when non-empty (B7);
  H3 is an early return before the cache, the tuple stays untouched (simpler and safe: the other caches are keyed by `Diplomacy` /
  lists); H2 exact place and signature (`round: state.turn`), `SpawnUnits` skips eliminated players; H4 guard before
  `unlockers.isEmpty`, bitmask bans; **bans only on AI-pre-checked types** (B9: the AI builds farms, camps, mines, barracks, housing,
  library, university, cities and trains civilians without asking); the registry is the single composition root and `TileMap` gets its
  resolver passed in (B10); the pure start with a thin Riverpod adapter (B8); `ControlRegions` and `CaptureCity` fixed; neutral
  factions named as a gap (free land); first slice cut down to a proof on the Europe map; YAGNI: `contentHash`, skin accessor (later removed altogether: units are central),
  `MakePeace` / `Ally` / `Message`; H8 only when needed.
- **Round 3 (Opus, v3 -> v4).** Verdict: ready to present, with five edits, made here: bans in JSON as sorted *names* (no index bitmasks: an inserted enum value would break old saves, and the web has 32-bit bit operations), the `scenario` key omitted when everything always-written is empty; **v1 restrictions are technology-only** (devil's advocate: it deletes the whitelist, the bitmasks and the `_buildHome` stall risk, and H4 shrinks to two guards); the proof bans `horseback_riding` instead of air; the game-over text and the HUD countdown added to the proof; the ranking computed inside the hook.

## Appendix: what the AI pre-checks (audit of round 3, baseline for a later step on unit / building bans)

Read from `agents/rule_based/*.dart` (the AI is not changed; this is only the list).

- **Units the AI asks `canTrain` about and skips when refused** (safe to ban later): land fighters (`training_module:185`): unlocked by no technology: `knight`, `soldierTroop`, `archer`; each unlocked by one technology: `rider`, `mercenary`, `ram`, `musketeer`, `dragoon`, `cannon`, `tank`. Air: `fighter`, `bomber`, `patrolBomber` (`air_module:101`), `transportPlane`, `paratrooper` (`:363`), `scoutPlane` (`:373`). Naval: `galleon`, `warship` (`fleet_module:57`), `fishingBoat` (`:74`), `cruiser`, `scoutBoat` (`hunt_module:877`, call `:916`). The AI never trains `minelayer`, `minesweeper`, `flakCruiser` (a ban affects only the human).
- **Units not safe to ban:** `farmer`, `lumberjack`, `miner` (trained without a check, `training_module:71-81`, `:335`), `settler`, `architect` (`hunt_module:783`, `:852`, but economy-critical), `commander`.
- **Buildings pre-checked with `canBuild`:** `defensiveTower` (`defence_module:79`), `wall` only in `fortify_module:84-98` (`defence_module:170` and `front_builder:113` build walls unchecked), `harbour` (`hunt_module:698`), every project of `research_module._buildHome` (`:402`). **Trap:** a refused `_buildHome` project simply returns, and `_nextProject` (`research_module:92-145`) picks the same top type again, so one ban blocks everything below it for the whole game; a building is only safe to ban when the AI's *own selection* is gated by a banned technology (`mill`, `sawmill`, `masonsLodge`, `market`, `airfield`, `flakTower`; `harbour` is chosen on `fishing` but needs `shipbuilding`, so `fishing` must be banned too).
- **Buildings not safe to ban:** not tech-gated: `university`, `library`, `housing`, `granary`, `greatLibrary`, `arena`, `lighthouse`; built without a check: `farm`, `lumberCamp`, `mine` (`economy_module:101-142`), `barracks` (`front_builder:64`), `cityCenter`.
- **Technologies:** always safe (the AI picks only from `available`, `research_module:548`); the validation bans the whole closure.
- **Owner feedback after v4 (Dec 2026), made in v4.1.** (1) The purpose sentence "must not copy that gameplay" was badly worded (it meant *do not copy the code*): rewritten so that scenarios and the campaign **reuse the gameplay as completely as possible** and differ only by the discussed changes. (2) **Start research and era differ per game and per faction**: now a first-class mechanism (9.5): the era is derived from the completed technologies, so a seeded set *is* the era; era presets in the kit; validation per pack. (3) **Units are never invented for scenarios**: they are central; "new unit types" and skins are removed from the scenario scope.
- **Round 4 (Opus, v4.1 -> v4.2).** Verified the new 9.5 against the code: the era is derived from the completed technologies (nothing else stores it, except the free-mastery
  `giftEra`); **blocking find: `ResearchRules.advance` wipes all research of a player without a library at the end of every round**, so a seeded faction needs a library (the kit
  builds it, the validation checks it); seeding is one `PlayerResearch(completed, giftEra)` per faction, not a `grant` per tech, and start units are created through
  `shapeNewUnit` after the seed (my "seed before placing units" had the order backwards); era presets in tree order, closed under `requires`, same denominator as the unlock test,
  `eraOf` checked; the time-limit ranking uses the score gained since the start; the inherited rules (catch-up, defence of the one behind, AI tech buying, the AI's sea/air
  doctrine at 40 techs) are named. Units central, the wording of section 1 and the tech-only bans (a start era plus a ban expresses "no cannons / tanks / air in this age"): confirmed.
- **Owner feedback after v4.2 (Dec 2026).** The built-up start cities and buildings differ per scenario (e.g. three libraries at a medieval start, so the research matches the age); a destroyed library sends the faction back in research: that existing rule is **kept on purpose** ("c'est la vie"), not worked around. The kit therefore does not "build a library" as a special case: **city presets by era** (a central table; today's `buildUp` is its first row) plus per-faction overrides define the start buildings, and the validation only checks the pack.
