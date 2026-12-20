# Independent AI review of the territory concept (2026-12-20)

Raw report, unedited. A second model reviewed [`ConceptBorder.md`](../ConceptBorder.md) as merged in the first version
against the real code (read only). The code references are the reviewer's; findings marked as not re-verified in the
concept were taken over as reported. Paths are relative to `packages/game_core/lib/src/` unless they say otherwise.
What was done with each finding is in section 18 (Review log) of the concept.

---

## Verdict
The concept fits the codebase: a pure function of buildings, keyed like `CityArea`, needs no saved state, and the Europe numbers check out. As written, though, it cannot be built as specified. "Claims only unclaimed tiles" and "foreign land never flips because of a tower or an outpost" describe a history, and a stateless nearest-wins function cannot produce one. It also gives no rule for units that end up inside foreign land: peace signed, passage ended, alliance left, a city growing or founded next to them. With a naive PathFinder check those units cannot move at all. Several code claims are imprecise in ways that matter: how farms are captured, what a city fall destroys (it wipes the outposts and towers far away too), what deals can do (deep diplomacy only, 3–30 rounds, `EndDeal` cuts every deal at once), and the "BuildAt anywhere" hole. The Europe plan to type border sites offline as farm, camp or mine is impossible, because forests and resources come from the game seed at runtime. Level-5 producer outposts would also multiply each nation's start economy several times over. Fix the claim algorithm, the trapped-unit rule and the Europe border-post type in the doc before stage 2.

(Paths below are relative to `packages/game_core/lib/src/` unless they say otherwise.)

## Code claims that are wrong or imprecise
1. **Capturing** (`rules/combat_rules.dart`). "Taken over by a melee unit directly" is incomplete. There are two paths, and both work only at war (`hostileBuildingAt` uses `atWar`, :211-220):
   - **(a) Attack command.** Needs a melee capturer (`attack` :368-380, `isMeleeCapturer` :339). The unit stays where it is and spends all its action points (:383-388). The level is kept (`b.copyWith(ownerID:)` :557), so a level-5 farm stays level 5 for the taker. Towers and fortresses are halved instead (`takenOver` :510-533).
   - **(b) MoveUnit ending on the tile.** Any non-air unit with `canCapture` can do it, ranged units included: archers, musketeers (range 2), paratroopers (`movement_rules.dart:44-45, 92-93`; path finder marks the tile goal-only for capturers, `path_finder.dart:1235-1237`; `captures` defaults to true, `models/units/unit_spec.dart:76`). Archers cannot capture by attack (`combat_rules.dart:373`) but can by stepping on. Rams, ships and aircraft have `captures: false`.
2. **City fall** (`rules/city_fall.dart:48-69`). "Buildings outside the new smaller core are demolished" covers only part of it. The rule takes every building of the victim whose home city is the fallen one, and home city means the core it stands on, or else the nearest own city (`city_area.dart:397-406`). So every tower, fortress, farm, mine and camp whose nearest own city is the captured one is demolished, however far away it stands. Territory effect: a captured city also deletes the victim's whole outpost and tower belt around it. Mockup 6 ("61 flip, 24 free") ignores this.
3. **Deals** (`rules/diplomacy_deals.dart`, `models/game/deal.dart`):
   - Deep diplomacy only (:99, :189).
   - `rounds` is free from 3 to 30 (:83-84, :120), not a fixed number.
   - No deal is possible at war (:103), and pacts and alliances cannot carry terms (:100).
   - At most one of each kind per pair, checked in `check` (:126-133) and again in `accept` (:157-165).
   - `EndDeal` ends **every** deal with that player at once, one-sided, costing only a `dealEnded` incident (:188-197).
   - A declaration of war ends all deals (`diplomacy_rules.dart:126-134`).
   - Deals expire at round end (`settle` :206-236).
   - The table also omits the one-off terms (payments, tech).
4. **Pact** "cannot be broken": it automatically becomes peace after 10 rounds (`models/game/diplomacy.dart:211`, `diplomacy_rules.dart:336-341`). After a peace treaty war is locked for 2 rounds (`peaceLockRounds`, `diplomacy.dart:217`; `declareWar` :49). War can only be declared from peace (:46).
5. **Border violation**:
   - Not invisible: it is listed as an incident ("X had troops on the land of Y", `flutter_app/lib/ui3d/hud/diplomacy_details.dart:181`).
   - It is the main input to `hasCause`, which halves the cost of a justified war (`diplomacy_rules.dart:97-107`).
   - It is what breaks the `guarantee` term (:386-397).
   - Commanders are excluded (:371).
   - "Becomes unnecessary" is therefore wrong: removing it changes the opinion and reputation logic of the deep-diplomacy AI.
6. **Healing** (`rules/healing_rules.dart`):
   - The base rate is per owner, `ResearchRules.healFraction` (0.2 or 0.3 with research, `rules/research_rules.dart:361-369`, `models/research/technology.dart:215`). "Away" is a quarter of that: 5 %, or 7.5 % with that research.
   - At least 5 HP (`minHeal` :13, :51).
   - Plague blocks healing away from the centre (`rules/event_rules.dart:414-415`).
   - Runs once per round in `GameState.nextTurn` (`models/game/game_state.dart:1041-1046`) on the true state.
   - Today 20 % applies only within Manhattan distance 1 of the centre, not the whole core. The new table's "core 20 %" is a large buff.
7. **CityArea cache** (`rules/city_area.dart:144-224`). The doc says "cached per building list". In fact there are four levels:
   - a one-entry identity cache (buildings and map identical, :148);
   - an `Expando` per building list, checked against the map (:160-161);
   - a ring of 8 earlier areas, reused when the map is identical or `TileMap.sameBy(..., _site)` holds (:173-181);
   - `_reuse`, which compares **only CityCenters** (id, owner, level, x, y, order) (:202-224).

   Terrain events use base tiles (:230-231). Territory cannot reuse `_reuse`: it must compare every source type, including level, because radius depends on level for towers and outposts. Under fog each of 36 AIs has its own perceived building list (`rules/fog_of_war.dart:215-236` appends remembered buildings at the end), so a ring of 8 will thrash. A cheap O(B) source-equality reuse check is mandatory.
8. **"Older on a tie"**:
   - Buildings have no creation turn (`models/buildings/building.dart:247-253`).
   - Ids are random UUID-shaped strings (`models/game_rng.dart:96`).
   - Age is only the list index. That works in the true state: builds append, captures and upgrades replace in place (`combat_rules.dart:557`, `build_rules.dart:442`, `city_fall.dart:103-112`).
   - Perceived lists reorder: remembered buildings go last. View and truth can therefore disagree on ties.
9. **Countryside** "no ownership": `countrysideCityOf` uses the highest-level own city in reach, with no nearest-wins (`city_area.dart:379-387`). Fine, but different from the proposed territory semantics.
10. **Radius table** stops at levels 11-14. It continues +1 every 4 levels up to core 20, so territory reaches 23 (1,105 tiles) (`rules/city_growth.dart:22-34`). Radius steps come at 3, 5, 7, 9, 11, 15, 19 … The doc's "11 …" is ambiguous.
11. **Europe start**:
    - Cities without room for housing stay level 2, so radius 5 (`services/controlService/europe_start_service.dart:192-204`).
    - The relevant comparison is total buildings, not 259 cities. Each city starts with centre, 2-3 housing, 2 farms, 2 camps and 1 mine (:38-40), about 8 buildings, so roughly 2,100 in total. The extra 1,300-2,900 is +60-135 %, not 5-11×.
    - `docs/scenario-europe-plan.md:204` says 268 cities at start.
12. **Farm cost**: 30 wood + 10 stone **plus a consumed Farmer** (50 food) (`build_rules.dart:57-62`, `models/units/unit_spec.dart:104`).
13. Verified, with figures:
    - Europe raster 592×517, 153 free-land tiles, 103,991 land tiles. The "300,000 tiles" is the raster including sea and is irrelevant to the cost: cost scales with claim area.
    - 4,638 land-border tiles; 10,430 with coast (5,860 coast tiles).
    - Coverage recomputed from the sites: 17.3 % (DEU 13.1, FRA 8.0, TUR 5.2, BEL 80.3, SVN 88.6).
    - Greedy cover with radius 2 needs 1,349 buildings; with radius 4, 748. This matches the doc.
    - 320 land-border tiles lie in mountain ranges and 415 carry river or lake water.

## Defects in the concept (most severe first)

**D1. The claim algorithm is self-contradictory and not stateless-implementable as worded. [DECISION NEEDED]**
"Claims only unclaimed tiles" and "foreign land never flips because of a tower or outpost" both need build history. "Within a tier the nearest wins" contradicts them.
- Failure: A's tower has radius 2. B builds a tower on unclaimed land one tile outside A's edge, which is legal. The edge tiles are nearer to B, so they flip to B. This is the "tower placed just touching the border" exploit.
- The same happens with outposts.
- City tier above tower tier means a newly founded or levelled city takes foreign tower and outpost land.
- Options:
  - (a) Keep nearest-wins honestly and delete "never flips".
  - (b) Within the tower tier and the outpost tier, process sources by list index (oldest first). Each claims only tiles still free, so a younger source never takes from an older one. Only a levelled-up older source can grow over a younger one.
  - (c) Store per-tile ownership in `GameState`, updated on build, capture, demolish and level-up. Exact, but it adds save and checksum state and must handle 36 fog views.
- Recommendation: (b) for towers and outposts, plus fixing the tower radius at build time (or growth only into free tiles, which (b) gives already). Cities keep nearest-wins, as `CityArea` does, and the doc states explicitly that founding or growing a city takes foreign tower and outpost land in reach (except building tiles).
- Also specify the order: building tiles first (always the owner's), then all **CityArea cores as computed** (not a diamond), then city countryside (nearest-wins), then towers and fortresses, then outposts. Without "cores first", a core tile of B that comes from `CityArea`'s grass filler (r+1..r+2) can land in a bigger neighbour C's r+3 diamond, where C is nearer, giving a B core tile inside C's territory.

**D2. No rule for units inside foreign land.** [FIX IN DOC, needs owner nod]
A PathFinder entry check, `_Context._enterAt` (`path_finder.dart:1220-1238`), makes every neighbour of a unit standing on foreign land non-enterable, so the unit is stuck forever. This happens when:
- a war ends with troops inside;
- a passage deal ends, or is cut by `EndDeal` with no warning;
- an alliance is left (`leaveAlliance` gives peace, :309-325);
- a foreign city is founded or levels up around the units;
- a foreign building appears next to them, which is griefing: drop a farm next to a rival's settler.

A per-unit exception ("may move within the land it stands on") does not fit the path finder, because its enter cache is shared per owner, kind (naval) and capturer flag (:1158, :1198-1218), not per unit.
- Recommendation: a deterministic expulsion. At those events, or at round end, units of a non-allied, non-passage, non-war owner on foreign land move to the nearest tile that is not foreign to them (BFS in fixed direction order, ties by position). Embarked units go with their boat. Document it as a rule. It changes checksums only with borders on.

**D3. Passage deal as written does not exist in the deal system. [DECISION NEEDED]**
- Deals are deep-only, so classic games would have no passage at all and pacts would block absolutely.
- `EndDeal` ends all deals with that player at once, so "warning 2 rounds before" cannot be guaranteed.
- Rounds are 3-30.
- Options: (a) passage only in deep diplomacy (state it); (b) allow a passage-only deal in classic too.
- Fix `rounds == 10` for passage in `DealRules.check`, or allow 3-30.
- Define `EndDeal` and war as an immediate end followed by D2 expulsion.
- Recommendation: (a) plus a fixed 10 rounds plus D2.

**D4. Passage, then a surprise attack. [DECISION NEEDED]**
An army walks to the partner's capital under passage, then sends `DeclareWar` (legal from peace). Today that costs only one `treatyBroken` incident (`diplomacy_rules.dart:126-134`), and nothing in classic.
- Options: (a) passage for civilians only; (b) on a war declaration the declarer's units inside the victim's land are expelled first (D2), or lose all action points; (c) accept it as is.
- Recommendation: (b).

**D5. Enclave staging bases.** [FIX IN DOC]
"A building's own tile is always its owner's" applies to barracks, harbours, airfields and city-life buildings too. `TrainUnit` spawns on the building tile (`rules/training_rules.dart` ~:34-46).
- Failure: A's barracks gets enclosed when B's city grows or B founds a city next to it. A then trains troops inside B's land at peace and declares war.
- Recommendation: buildings in foreign territory cannot train (or their units are expelled). Say so with the isLegacy-like rule.

**D6. The "tower must touch own territory" rule is circumvented by outposts and BuildAt.** [FIX IN DOC]
- Outposts need no link, and the outpost tile is own land, so: farm first, tower next to it, giving tower hopping anywhere.
- Worse, `BuildRules.buildAt` places a building with no unit and no distance check (`build_rules.dart:397-426`). It is reachable via the command codec and REST (`backend_service/lib/api/handlers/building_handlers.dart:40-44`), and a farm is placeable on any free plain grass (`models/map/tile.dart:66`). So: claim land anywhere on the map from home.
- Recommendation: towers and fortresses must touch land claimed by an own **city, tower or fortress**, not outpost land or a bare building tile. `BuildAt` must be limited to own territory (or own core) when borders are on.

**D7. City-site denial and cheap walls by outposts. [DECISION NEEDED]**
A farm (outpost tier, radius 1) next to a free site makes that site foreign, and settlers may not found in foreign territory. Two or three farms close a land bridge to every rival at peace: troops get a war prompt, civilians are simply blocked.
- Options: (a) accept, since capture is the counter, but capture needs war; (b) settlers may also found on land held only by a foreign outpost tier (the city then takes it; the outpost stays as a legacy enclave).
- Recommendation: (b), consistent with city > outpost.

**D8. City fall wipes border belts.** [FIX IN DOC]
See code claim 2. In Europe, "start cities could stand at the border" plus border buildings means one capture demolishes dozens of the victim's border posts.
- Options: (a) state it as intended; (b) change `CityFall` to demolish only the victim's buildings that lie inside the old core or inside the fallen city's old territory, and leave towers and outposts beyond it standing.
- Recommendation: (b) when borders are on.

**D9. The Europe border-site plan is unworkable as written. [FIX IN DOC] / [DECISION NEEDED]**
- **Typing cannot be done offline.** Forests and resources come from the game seed (`models/map/europe_world.dart:5-9`; `europe_start_service.dart:63`). A Python tool cannot know where a farm, camp or mine fits. The tool may only write positions; the start service must choose the type per seed, or use a type with no terrain constraint.
- **Level 5 conflicts with the radius table.** Outposts at level 5 have radius 2 as stated, but towers at level 5 have radius 3 by the doc's own table.
- **Economy.** Producer yield grows ×1.4 per level up to level 7 (`rules/economy_rules.dart:28-34, 56-59`). A level-5 farm makes about 38 food against 10 at level 1. A median of 34 posts per nation, roughly a third of them farms, adds on the order of +400 food a round per nation against 2 level-1 farms today. That would break the start economy and every AI tuning. Mines are only possible on stone or iron resource tiles, which are rare.
- 320 border tiles are mountain-range tiles where nothing stands.
- Recommendation: Europe border posts are **level-1 defensive towers** (radius 2). They stand on any walkable tile, including forest and resources (`tile.dart:62-70`, `models/units/civilian/architect.dart:102-103`), yield nothing, need no seed-dependent typing, and the greedy cover is ~1,350. Owner must accept that about 1,350 towers fire at war (range 5, `models/buildings/defensive_tower.dart:95`). The alternative is a non-producing radius override for start outposts.
- Also: a radius-2 claim reaches 2 tiles into the neighbour's raster country, so borders drift off `EuropeRaster` lines wherever only one side has a post. Either accept that, or place posts 2 tiles inside the border (the greedy tool should do this).

**D10. Water claims close straits for boats at peace. [DECISION NEEDED]**
A city or harbour by a 1-4-tile strait blocks every boat of everyone at peace, including fishing boats and transports. In Europe that means the Bosporus, the Danish straits and Gibraltar, decided by whoever holds the city.
- Options: (a) as decided; (b) boats may pass foreign water that is not adjacent to that owner's land ("innocent passage"); (c) claims cover water only within 1 tile of the owner's land.
- Recommendation: (c), or defer water blocking to "coast later" for the free game too.

**D11. Aircraft, paratroopers and landings are unspecified.** [FIX IN DOC]
- The table covers "troops, civilians, boats" only. Aircraft skip all building marks in the path finder (`path_finder.dart:1222`).
- Passengers and paratroopers leave boats and transport planes via `NavalRules.disembark` up to `dropRange` 4 (`rules/naval_rules.dart:125-150`), with no PathFinder involved.
- Decide: aircraft blocked like troops, or free overflight (scouting at peace). Disembark and drop onto foreign land follow the troop or civilian rule.
- State whether warships count as "troops" (war prompt) or "boats" (blocked). The table currently lumps boats with civilians.

**D12. "Crossing = war" mechanics.** [FIX IN DOC]
- Do not let `MoveUnit` declare war implicitly; that is how the AI and replays get accidental wars. The UI asks, then sends `DeclareWar`, then `MoveUnit`. Both commands already exist and are recorded (`commands/command_codec.dart:60-63`), so the open question "needs a command" resolves to no new command.
- Crossing is impossible during the peace lock and during a pact (`declareWar` requires peace and the lock to have passed). Say so.
- The UI needs a what-if path search on a copy of the state at war to offer the prompt.

**D13. Healing numbers are absolute and ignore research, the minimum heal and plague. [FIX IN DOC]**
- Recommendation: own land = `healFraction/2` (10 % or 15 %); city = `healFraction` within distance 1 of the centre as today, or the whole core if that buff is intended (decide); away with research = `/4`; `minHeal` 5 and plague as now.
- Note that "heals anywhere" (5 %) is worth almost nothing once own land gives 10 %.

**D14. Guarantee and borderViolation become dead or ambiguous. [DECISION NEEDED]**
With closed borders, peace partners cannot stand within 5 tiles of a city (always own land at territory radius ≥5), so the guarantee and the violation never fire, and `hasCause` loses its main input.
- Recommendation: with borders on, redefine `borderViolation` as "units inside my land without passage" (only reachable via passage or trapped units, so practically "after passage ended"), and hide the guarantee term. Keep both untouched with borders off.

**D15. Conflict with the Europe plan rule "computer players are not touched".** [DECISION NEEDED]
(`docs/scenario-europe-plan.md:30`.) Stages 3 and 5 need agent changes: settler and builder site filters, passage valuation in `agents/rule_based/deal_policy.dart`, and handling unreachable targets. The precedent is `cityGapKept` in the expansion module (`STATUS.md:671`). The owner must lift that rule for borders-on games.

## Missing pieces / implementation notes (prioritised)
1. **Exact claim spec with pseudo-code and test vectors**: order, tie-break, cores-first, building tiles, age = list index (D1). Claims should be terrain-independent (pure diamonds) so terrain events never move borders; only cores depend on the map, via `CityArea` base tiles. Ints only; key `(x+16384)*32768+(y+16384)` as in `city_area.dart:226` (web-safe).
2. **Settings flag**: a `GameState.borders` flag, plus `GameSetup`, written to JSON only when on (pattern at `game_state.dart:1316-1318`), so checksums for off-games stay identical. Every rule change goes behind `if (state.borders)`. A display-only stage 1 needs no `GameState` field at all.
3. **Every entry point that needs the check**:
   - `MovementRules.moveUnit` via `PathFinder.reachable` / `_enterAt`;
   - `NavalRules.disembark` (boats and planes), and `Embark` from a boat in foreign water;
   - `BuildRules.foundCity` (:301-326, does not use `zoneError`);
   - `buildWithUnit` and `buildAt` (via `zoneError` :196);
   - `EngineeringRules.buildOnWater` (no zone check at all today; dams and bridges anywhere);
   - `TrainingRules.trainUnit` spawn (D5);
   - the AirRules drop;
   - `LayMine` is covered by movement.
4. **PathFinder cache invalidation**: `_sameBuildingPlaces` (:1027-1044) ignores level, but radius depends on level. `_sameWars` (:1074-1088) compares only war, but blocking depends on peace, pact, alliance and passage. `_buildingsKept` (:993-999) and the reach and enter caches (:929-940) would serve stale answers otherwise. Do not compute territory at all when borders are off.
5. **`DealTerms.passage` in every field-by-field rebuild**:
   - constructor, `lasts`, `lastingPart` (:76-83; missing it there silently drops passage from the stored `Deal`), `mirrored`, `copyWith`, `withTrade`, `toJson`/`fromJson` (`'passage': true` only when set), `props`;
   - the duplicate checks in `check` and `accept`;
   - UI `flutter_app/lib/ui3d/hud/deal_builder.dart` and `diplomacy_details.dart`;
   - AI valuation in `deal_policy.dart`, otherwise the AI never grants passage.

   Codec and recorder need nothing beyond that (terms already go through `Propose`).
6. **Trapped-unit expulsion (D2)**: deterministic BFS, runs at round end and at peace, alliance-leave and deal end. Write tests.
7. **Territory cache**: compare sources (id, owner, type, level, x, y, order) for reuse, as `_reuse` does for cities. Keep separate slots for the true state and the perceived views. Measure with `tool/europe_sim.dart` (ms per round) before and after stage 5. Also watch save size: `FogMemory` stores every remembered building per player (`models/game/fog_memory.dart`), and 36 players × thousands of buildings adds up.
8. **Fog**: rules always use the true state. UI territory = territory of the perceived list (`Perception`, which includes `FogMemory`), masked by `ExploredArea`. That is UI-only, `flutter_app/lib/widgets/mini_map.dart`, not `FogMemory` as the doc says. AIs plan on perceived buildings (`agents/agent_session.dart`) and the hidden borders of big cities reach past the 12-tile sight, so expect failing moves (`noPath`). Agents must tolerate them without stalling, and repeated failed path searches cost time.
9. **CityFall rule change** for borders-on (D8), and a decision on what a captured city's territory does to the victim's posts.
10. **Diplomacy redefinition** with borders on (D14). **Healing formula** (D13).
11. **AI work for stage 2+**: filter founding and building sites with the territory, as with `cityGapKept`; request passage; treat a foreign-blocked target as unreachable early. Run tournaments with borders on. Prove borders-off identical with `tool/determinism_check.dart` (seeds 7, 11, 52; also `--fog`) and a control tournament game.
12. **UI**: crossing dialog (what-if path at war); round report "land won/lost" (diff the territory of the previous and the new state; both derivable); the worker autopilot reads `ExploredArea` and must respect blocking.
13. **Staging**: cheapest correct order:
    - S1: pure `Territory` in `rules/` with tests (cached result equals fresh result; no fog means view equals truth), wired only into the UI. Checksums identical by construction.
    - S2: flag plus build and settle rules.
    - S4 (healing) can come before S3, since it is independent.
    - S3: crossing plus expulsion.
    - S5 (Europe posts): put it behind the same flag. It changes Europe checksums and the AI economy even with border rules off.

## Checked and found fine
- Radius arithmetic: 2r²+2r+1, and core radius + 3 giving 5/6/7/8/9/10 for levels 1-2 … 11-14 (`city_growth.dart:22-34`).
- Europe facts and border counts, recomputed from `europe_data.dart`.
- `CityArea` rules: nearest-wins, older on a tie via strict `<` (:281-294), the centre always on its own core (:295-299), `cityOnly`/`outsideOnly`, settlers barred from any core (`build_rules.dart:310-313`).
- Path-finder statement: at peace, pact or alliance only foreign buildings block (`path_finder.dart:1013-1016, 1224`).
- Towers, fortresses, flak towers and city centres fall by damage and are taken over in breach (`combat_rules.dart:327-331, 429`).
- Nation raster is unused by rules (only the start service and UI).
- 36 nations start at peace (`Diplomacy.defaultStatus` is peace).
- Deterministic stateless derivation is compatible with the recorder, because the checksum hashes the state JSON without derived data (`commands/game_recorder.dart:83-99`).
- Tower range 5 (`defensive_tower.dart:95`).
- 85→61 tiles (24 freed) for a level-3/4 city halved to level 1.
