# Concept: Territory and Borders

> **DRAFT**: this is a concept, not a specification. Nothing described here is implemented.
> **Implementation is unclear. Earliest start: 2027.** Numbers marked *(proposal)* are starting points for tuning.
> **Reviewed on 2026-12-20 against the code.** The findings are incorporated (section 18, raw report in
> [`reviews/`](reviews/2026-12-20-independent-ai-review.md)). The rules that came out of the review are **Proposed**
> (section 9) and several of them need a decision (section 15). Decisions on Q-11, Q-13 and Q-14 are recorded (D-12 to D-14), and on Q-04, Q-16, Q-18, Q-20 and Q-24 (D-22 to D-24), Q-06, Q-08 and Q-12 (D-25).
> **There is no on/off switch.** Every game, mode and scenario gets the identical implementation (D-16). **Europe and the start
> buildings of scenarios are not part of this concept** (D-17). A handover note with the numbers and open questions for the scenario
> work is in [`../europe_borders/ConceptEuropeBorders.md`](../europe_borders/ConceptEuropeBorders.md).

| | |
|---|---|
| **Status** | Draft |
| **Created** | 2026-12-20 |
| **Last updated** | 2026-12-20 |
| **Implementation** | Not planned. Unclear. Earliest 2027. |
| **Scope** | Every game, mode and scenario, identical (`packages/game_core`, `flutter_app`; the backend only through replay/command compatibility) |
| **Related** | [`docs/scenario-europe-plan.md`](../../scenario-europe-plan.md), [`docs/city-fall.md`](../../city-fall.md), [`STATUS_BUILDING_LEVELS.md`](../../../STATUS_BUILDING_LEVELS.md), [`concept_template.md`](../concept_template.md), [review report](reviews/2026-12-20-independent-ai-review.md) |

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

The game has cities, units, towers and diplomacy, but no land that is "mine" and no border where enemy land
begins. This concept adds a **territory layer**: every building is a *source* with a radius, the land of all
sources is resolved by a fixed order (cities first, then fortresses and towers, then outposts), and the result is
**derived from the buildings, never stored**, like the city cores in `CityArea` today. Cities claim their core plus
the existing countryside (core radius + 3), towers and fortresses claim land at the own edge, and mines, lumber camps
and farms claim a small area on free land so that the territory can be expanded cheaply and lost just as cheaply.

Borders get rules: crossing a border with any unit means war, an alliance opens the border, a non-aggression pact
blocks it, and a mutual 10-round **right of passage** (a new lasting deal term, deep diplomacy only) opens it for
everybody. Every unit follows the same rule: at peace the game asks first and the crossing means war (D-23). Nobody builds in foreign territory. Units that end up in foreign
land (a passage ended, peace was signed) are moved out by a fixed rule, so nothing gets stuck. Every own land heals,
the more the nearer to a city centre.

There is no on/off switch and no special case: every game, every mode and every scenario gets exactly the same territory
rules (D-16). Scenarios differ only in the buildings they start with, so only their initial borders differ. Designing those
start buildings is the job of the scenario work, not of this concept (D-17). The implementation is staged; the first stage
only displays the territory.

### 1.2 In plain words

Today you cannot tell where "your country" ends. We want the map to show it, and the rules to care about it.
Every building holds a bit of land around it: a city a lot, a tower a little, a farm or a mine a few tiles. Put
together, the land of all your buildings is your territory, and where it meets someone else's land is a border.

You cannot walk an army over a border without a war. You cannot build in foreign land. Your wounded units heal
a little in your own land and more next to a city. If you capture an enemy city, its land becomes yours. A farm
on free land is a cheap way to grab a few tiles, and just as cheap for an enemy to take back. Nothing about the
land is stored in the save: the game recomputes it from the buildings whenever they change.

## 2. Background and motivation

### 2.1 Current state

Facts checked in the code on 2026-12-20 (paths relative to `packages/game_core/lib/src/`). Rows or details marked
*(review)* were found or corrected by the independent review and were not all re-verified by us; the deal rules were
verified by us as well.

| Piece | Where | What it does today |
|---|---|---|
| City core | `rules/city_area.dart` (`CityArea`) | Manhattan diamond around each city, radius `CityGrowth.radiusFor(level)` (2 up to level 2, 3 for 3-4, then +1 per 2 levels up to 10, +1 per 4 after, max 20), filled up to `minSitesFor`. The nearer city wins a tile, the older one on a tie (strict `<`). Derived from the buildings and the map, never saved. Cached at four levels *(review)*: a one-entry identity cache, an `Expando` per building list, a ring of 8 earlier areas, and `_reuse`, which compares only the city centres (id, owner, level, position, order). Terrain events use the base tiles (`_tile`). Rules: nobody builds in a foreign core, `cityOnly` buildings need an own core, `outsideOnly` buildings (farm, fortress, airfield) not on a core, a settler cannot found a city in any core (`rules/build_rules.dart`, `zoneError`, `foundCity`). |
| Countryside | `rules/city_area.dart` (`countrysideReach = 3`) | Reach beyond the core radius. Only a yield bonus for farms, camps and mines (+5 % per city level above 1, cap 20 %). Not ownership: `countrysideCityOf` takes the highest-level own city in reach, not the nearest *(review)*. Drawn dashed in `flutter_app/lib/ui3d/render/city_zones.dart`, and only while a builder or city is selected. |
| Nation raster | `game_world` `maps/europe/europe_raster.dart`, `europe_world.dart` | Which country a tile belongs to (`nationIndexAt`). Used for colours and borders in the overview and the minimap and for the start. No rule uses it. *Terminology since the scenario engine (its concept, D-60): `nationIndexAt` is `RegionLayer.regionIndexAt` (tile to region) and `FactionTerritory.factionIndexAt` (tile to faction), `NationView` is `FactionView`.* |
| Border violation | `rules/diplomacy_rules.dart` (`_deepRound`, `borderReach = 5`, `borderTroops = 2`) | Only in deep diplomacy: at least 2 combat units (commanders excluded) within 5 tiles of a foreign city at peace or in a pact create an incident *(review)*. It is listed in the diplomacy panel ("had troops on the land of ..."), it is the main input of `hasCause` (a justified war costs half), and it breaks a border `guarantee` deal. |
| Diplomatic statuses | `models/game/diplomacy.dart`, `rules/diplomacy_rules.dart` | War can only be declared from peace. A pact is peace that cannot be ended for `pactRounds = 10` rounds, after which it turns into plain peace. An alliance cannot be left for `allianceRounds = 15` rounds, leaving gives peace. After a peace treaty war is locked for `peaceLockRounds = 2` rounds. A declaration of war ends all deals with that player *(review, constants verified by us)*. |
| Movement at peace | `rules/path_finder.dart` | At peace, in a pact or allied, units walk anywhere. Only foreign buildings keep them out. The entry check is `_Context._enterAt`; its cache is shared per owner, kind (naval) and capturer flag, not per unit, and `_sameBuildingPlaces` ignores levels and `_sameWars` compares only war *(review)*. |
| Deals | `models/game/deal.dart`, `rules/diplomacy_deals.dart` | **Deep diplomacy only** (verified). Lasting terms `tradeGive/tradeGet`, `sight` and `guarantee`, plus one-off terms (payments, technology). `rounds` must be 3 to 30 (`minRounds`, `maxRounds`). No deal at war. A pact or alliance proposal cannot carry terms. At most one of each lasting kind per pair. `EndDeal` ends **every** deal with that player at once and costs a `dealEnded` incident (all verified). Deals expire at the end of a round *(review)*. |
| Healing | `rules/healing_rules.dart` | The base rate is per owner, `ResearchRules.healFraction` (0.2, or 0.3 with research), at least `minHeal = 5` health. It applies only in or right next to (Manhattan distance 1) an own city centre, or for combat units a barracks, not in the whole core. A quarter of the rate (5 %, or 7.5 %) anywhere else, only with the "heals anywhere" research. Plague blocks healing away from the centre. Runs once per round in `GameState.nextTurn` on the true state *(review)*. |
| Capturing | `rules/combat_rules.dart`, `rules/movement_rules.dart` | Towers, fortresses, flak towers and cities fall by damage and are taken over in breach (`fallsByDamage`); towers and fortresses come over with half the levels. Every other building is taken over **at war only** by a unit that can capture, in two ways *(review)*: (a) an attack by a melee capturer, which keeps the unit in place and spends all its action points; (b) a move that ends on the tile, by any non-air unit with `canCapture`, ranged units included (archers cannot capture by attack but can by stepping on). The level is kept. Rams, ships and aircraft cannot capture. |
| City fall | `rules/city_fall.dart`, [`docs/city-fall.md`](../../city-fall.md) | Level halves. The rule takes **every building of the victim whose home city is the fallen city** and demolishes it unless it lies inside the new smaller core (those go to the taker). The home city is the core a building stands on, else the nearest own city (`CityArea.homeCityOf`). So every tower, fortress, farm, mine and camp whose nearest city is the fallen one is demolished, however far away *(review)*. |
| Placement entry points | `rules/build_rules.dart`, `rules/engineering_rules.dart`, `rules/training_rules.dart`, `rules/naval_rules.dart` | `BuildRules.buildAt` places a building with no unit and no distance check; it is reachable through the command codec and the REST handler, and a farm may stand on any free plain grass. `foundCity` does not use `zoneError`. `EngineeringRules.buildOnWater` has no zone check. `TrainingRules.trainUnit` spawns on the building tile. `NavalRules.disembark` (boats, transport planes, paratroopers up to `dropRange` 4) does not use the path finder *(review)*. |
| Europe start | `scenario/` of `game_core` (`ScenarioStart`, `SiteStart`, `CityPreset`, `FactionTerritory`) and the scenarios in `packages/game_scenarios` (the old `EuropeStartService` is gone since the scenario engine) | Two scenarios: Europe 2020 (36 countries) and Europe, Middle Ages (12 realms, each made of several countries). Each faction starts with its capital (level 5) and 5 to 8 more cities (level 3, or level 2 where the core has no room for the housing), housing, and farms, lumber camps and mines in the countryside. One city has about 8 buildings, so the start has about 2,100 buildings *(review)*. [`docs/scenario-europe-plan.md`](../../scenario-europe-plan.md) counts 268 cities at the start. |
| Building levels and economy | `models/buildings/building.dart`, `rules/economy_rules.dart`, `rules/build_rules.dart` | Mine, farm and lumber camp have no level cap. Producer yield grows by about x1.4 per level up to level 7 *(review)*. A farm costs 30 wood, 10 stone and a consumed Farmer (50 food) *(review)*. The airfield (cap 10) already has a per-building radius that grows with the level and leaves with the building ([`STATUS_BUILDING_LEVELS.md`](../../../STATUS_BUILDING_LEVELS.md)). |
| Age of buildings | `models/buildings/building.dart`, `models/game_rng.dart` | A building has no creation turn and its id is random. Age is only the position in the building list: in the true state builds append, captures and upgrades replace in place. Perceived lists (fog of war) reorder, remembered buildings go last *(review)*. |
| Fog of war | `rules/fog_of_war.dart`, `models/game/fog_memory.dart` | Sight is 12 tiles. Each computer player plans on its perceived buildings, rules run on the true state *(review)*. |

### 2.2 Problem

- On the map you cannot see where your land ends. The main map shows owner colours only on small building sprites
  and unit banners (see [image 0](images/00-source-main-map-real-screenshot.webp)). The only zone drawing is a dashed
  line that appears while a builder is selected.
- Peace has no spatial meaning: an army can stand in the core of a city at peace. War has no spatial meaning either.
- Nothing prevents building a tower, mine or wall directly in front of an enemy city, outside its core.
- Scenarios such as Europe start with real country shapes, but today they exist only as colours. A neighbour could settle
  anywhere inside another nation.
- The wish: every nation has a rough territory from the start, and the same holds for the central free game, so this
  is a general topic and not only a scenario feature.

### 2.3 Why now

Scenarios with nations, Europe first, need nations with land. The free game feels "borderless" in
long games with 200 to 300 units per side. Wars are decided by stand-offs ([`STATUS.md`](../../../STATUS.md)); land,
supply and healing rules give them geography. The concept is written now so that the decisions are not lost, the
implementation is not scheduled.

## 3. Goals, non-goals, constraints and principles

**Goals**

- A clear notion of "my land", "unclaimed land" and "foreign land" that the player can see and the rules can use.
- One mechanism for every game, mode and scenario, with no switch and no special case (D-16).
- Borders that matter in play: crossing, building, settling and healing depend on whose land it is.
- Cheap expansion (farms, mines, camps) that is just as cheap to lose, and conquest that moves land.
- Derived data only: no new stored state about land and no save migration.
- A staged delivery: stage 1 only displays; the rule stages change the AI together with the rules (6.5).

**Non-goals**

- No base land layer, no per-tile purchase or painting of land, no culture or influence points that grow per round.
- No hex geometry and no change of the Manhattan metric that `CityArea` uses.
- No change of the diplomacy model (war, peace, pact, alliance) beyond the new deal term and the rules in 6.2.
- No new building type in the first version (a light "border post" is an open option, section 10).
- No fog-of-war redesign (borders only follow the existing vision and memory).
- No supply or food-upkeep system (the healing difference is the gentle form of supply).
- No on/off switch for borders and no per-mode variant (D-16).
- No Europe-specific design and no scenario start data in this concept (D-17).
- No work on the neural network (the adaptive AI): its correction is the project owner's own task (D-26).

**Hard constraints**

| ID | Constraint | Source |
|---|---|---|
| C-01 | Territory is a pure function of the buildings, the map and terrain events. Nothing about it is saved. | ADR-001 |
| C-02 | The game is in alpha (D-20): old saves and recordings may be discarded or stop working, and nobody spends effort on migrating them. Stage 1 (display only) changes no rule, no AI behaviour and no checksum. From the first rule stage on, `determinism_check` is re-baselined, as for any rule change. | D-20, repository practice (`determinism_check`) |
| C-03 | There is no switch, so the AI is adapted in the same change as each rule that affects it (6.5), and the tournaments are re-run before and after. The Europe plan rule "the computer players are not touched" was written for the scenario work and does not apply here. | D-16, [`docs/scenario-europe-plan.md`](../../scenario-europe-plan.md) |
| C-04 | Integer arithmetic only, web-safe keys as in `CityArea._key`. | Web build, `city_area.dart` |
| C-05 | The Manhattan metric of `CityArea` stays. | D-01 |
| C-06 | Nothing is built before an explicit Go (section 16). | Working agreement |
| C-07 | Rules always run on the true state. The UI shows the territory of the player's perceived buildings. | Fog of war design |

**Guiding principles**

1. **One mechanism.** Every game, mode and scenario uses the same territory rules (D-16). Only the start buildings of a scenario differ.
2. **Land follows buildings.** Whoever holds a building holds its claim. Capture, destruction and demotion move land.
3. **Rules enforce, the UI asks.** The AI, replays and the backend never go through dialogs, so the rule layer refuses
   illegal moves and the UI only explains them.
4. **Cheap to gain, cheap to lose.** Small sources are cheap and easy to capture. Big sources are expensive and held.
5. **Same rule for everyone.** Every unit follows one crossing rule (D-23), human and AI alike.
6. **No stranded units.** Every rule that can leave units inside foreign land has a defined way out.

## 4. Requirements

| ID | Requirement | Priority | Source |
|---|---|---|---|
| R-01 | A tile has at most one territory owner, derived from the buildings and the map alone. | MUST | D-01, ADR-001 |
| R-02 | Sources and radii follow the table in 6.3. The radius belongs to the building and grows with its level where stated. | MUST | D-06 |
| R-03 | Claims are resolved in the order of 6.2: building tiles, city cores, city countryside (nearest city wins), fortresses and towers (oldest first), outposts and harbours (oldest first). Age is the position in the building list of the true state. A younger source never takes land from an older one of the same tier. | MUST | ADR-002, P-20 |
| R-04 | A tower or fortress must touch land claimed by an own city, tower or fortress when built. Outposts need no link. | MUST | D-06, P-12 |
| R-05 | A building's own tile always belongs to its owner, even inside foreign territory. | MUST | P-04 |
| R-06 | Claims include water tiles in reach, as far as on land. Straits narrower than the claims are closed to boats at peace. | MUST | D-08, D-14 |
| R-07 | A captured building changes its claim to the new owner at once. A destroyed building takes its claim along. | MUST | D-06 |
| R-08 | Nobody builds in foreign territory, by a unit or by `BuildAt`. Settlers found cities on unclaimed land or own territory only. | MUST | D-01, P-12, D-25 |
| R-09 | Crossing rules: any unit at peace: confirmation, then war. Pact: blocked. Alliance and war: free. | MUST | D-02, D-03, D-04, D-23 |
| R-10 | A right of passage is a lasting deal term: mutual, exactly 10 rounds, excludes the border guarantee. It exists in deep diplomacy only; the border rules themselves work in every diplomacy mode. | MUST | D-04, D-12, P-09 |
| R-11 | Healing in three tiers (D-18), in terms of the owner's `healFraction`: next to an own city centre or barracks (as today) `healFraction`, on the rest of the city core half of it, on other own land a quarter of it; unclaimed land only with the existing research (a quarter, as today); 0 in foreign land. | MUST | D-05, D-07, D-18 |
| R-12 | The map shows territory (tint, border line, owner and status), a tile info card and a crossing dialog. | MUST | D-01 |
| R-13 | (Removed.) The start buildings of a scenario are scenario data and not part of this concept. | - | D-17 |
| D-18 | 2026-12-20 | **Healing has three tiers.** Next to an own city centre (the centre tile and its four neighbours; a barracks for combat units) `healFraction` as today (20 %, 30 % with research). On the rest of the city core `healFraction / 2` (10 %). On other own land outside the core `healFraction / 4` (5 %). Unclaimed land: the "heals anywhere" research gives `healFraction / 4` as today, else 0. Foreign land 0. Supersedes the 10 % of D-07 and P-19; the rest of D-07 (every own land heals, outposts included) stands. Resolves Q-15. | The core is worth more than the countryside, the centre zone stays as it is, and the rate outside the core is the quarter rate the game already knows. | Decided |
| D-19 | 2026-12-20 | **Towers and fortresses that stand inside the city core go to the conqueror** when the city falls, like everything else inside the new core. Refines D-13. Resolves Q-21 (its first part; walls, barracks and warehouses outside the new core stay with their owner as legacy buildings, P-23). | Otherwise enemy towers would stand in the middle of the captured city. | Decided |
| D-20 | 2026-12-20 | **The game is in alpha: old saves and recordings may be discarded or stop working.** No migration, no compatibility work and no special handling for them (for example no expulsion on load). | Only the project owner tests the game, together with the assistant. | Decided |
| R-18 | A city fall changes the owner of the city things only: the centre and everything inside the new core, towers and fortresses included (D-19). Buildings outside the new core that carry their own claim (outposts, towers, fortresses, harbours) keep their owner and their land; nothing is demolished because its home city fell. | MUST | D-13, D-19, P-23 |
| R-14 | There is no switch: every game, mode and scenario uses the same implementation. | MUST | D-16, ADR-008 |
| R-15 | Units on foreign land they have no right to be on are moved out by a deterministic rule at defined events. | MUST | P-08 |
| R-16 | A building in foreign territory cannot train units. | MUST | P-11 |
| R-17 | `MoveUnit` never declares war. The UI sends `DeclareWar` and then `MoveUnit`. | MUST | P-17 |

| ID | Non-functional requirement | Priority |
|---|---|---|
| N-01 | Pure function of (buildings, map, terrain events). Deterministic on all platforms including the web build. | MUST |
| N-02 | Integer arithmetic only. Keys as in `CityArea._key`. | MUST |
| N-03 | Recomputed only when the set of sources changes. Reuse compares every source (id, owner, type, level, position, order) in O(buildings), with separate slots for the true state and the perceived views. `CityArea._reuse` compares only city centres and is not enough. | MUST |
| N-04 | Works with scenario starts of about 2,100 buildings (Europe 2020 today) and more without a visible frame drop. The cost scales with claim area, not with the map size. | SHOULD |
| N-05 | Old saves and recordings are not kept compatible (D-20). The derivation stores nothing, so there is nothing to migrate anyway; `determinism_check` is re-baselined at the first rule stage. | MUST |

## 5. Glossary

| Term | Meaning |
|---|---|
| Source | A building that claims land: city, fortress, tower, harbour, mine, lumber camp, farm. |
| Claim | The set of tiles within a source's radius (Manhattan distance, terrain independent). |
| Territory | The tiles a player owns after all claims are resolved. |
| Core | The city tiles of `CityArea`: the whole area around the city centre where city buildings stand, a diamond of radius 2 to 6 by level (13 tiles at level 1-2, 25 at 3-4, 41 at 5-6, 61 at 7-8, 85 at 9-10), filled up with the nearest grass tiles. Always inside the territory of its city. |
| City centre zone | The centre tile and its four neighbours (Manhattan distance 1), 5 tiles: the only place where units heal at the full rate today (and at a barracks for combat units). |
| Countryside | Core radius + 3. Becomes the city's claim. |
| Outpost | Mine, lumber camp or farm (and the harbour) acting as a small source on free land. |
| Unclaimed land | Land and water that no source reaches. |
| Foreign territory | Territory of another player. |
| Enclave | A tile or small area of one owner inside the territory of another. |
| Right of passage | A mutual lasting deal: both sides may cross each other's borders for 10 rounds. |
| Tier | Priority class of a source: city, then fortress and tower, then outposts. |
| Expulsion | The deterministic move of units from foreign land they have no right to be on to the nearest tile that is not foreign to them. |
| True state | The real game state on which rules run. |
| Perceived state | What a player sees under fog of war: its own buildings plus remembered ones. |
| Peace lock | The 2 rounds after a peace treaty in which war cannot be declared. |
| Home city | The city a building belongs to: the core it stands on, else the nearest own city. |
| Base land | Rejected idea: an invisible nation raster under all buildings (section 10, A-02). |
| Border ring | Background only (D-17): a set of buildings that closes a faction's border at a scenario start. Scenario data, not part of this concept. |

## 6. The concept

### 6.1 Overview

Three nested layers, each with its own rules (D-01):

1. **City core:** the city tiles of `CityArea`, unchanged. City-only buildings. Healing 20 % next to the centre (as today), 10 % on the rest of the core.
2. **Territory:** everything claimed by an own source. Outside-core buildings, healing at a quarter rate (5 %), crossing rules.
3. **World:** unclaimed land and water, and foreign territory.

The territory of a player is the union of the claims of its sources after resolution. It is never stored.

### 6.2 Rules

**Deriving the owner of a tile** (P-20, P-21)

Claims are pure Manhattan diamonds on the tile grid and do not depend on terrain, so terrain events never move
borders. Only the city cores depend on the map, through `CityArea`. The resolution order is fixed:

1. **Building tiles:** the tile a building stands on belongs to its owner (an enclave if it lies in foreign territory).
2. **City cores:** the cores as `CityArea` computes them (not a plain diamond: the core is filled up with the nearest
   grass tiles beyond the radius).
3. **City countryside:** the diamond of radius core + 3 of each city on the tiles not yet taken. The nearest city wins,
   the older (earlier in the building list) on a tie.
4. **Fortresses and towers:** processed in building-list order (oldest first). Each claims the tiles of its diamond
   that are not yet taken.
5. **Outposts and harbours:** the same, in building-list order.
6. **Otherwise** the tile is unclaimed.

Consequences: a younger tower or outpost never takes land from an older one of the same tier. A newly founded or levelled
city takes the land of foreign towers and outposts in its reach (except their building tiles), because cities come first.
That is the only way land of towers and outposts changes owner without capture, and it is paid for with an expensive upgrade.

**Linking.** A tower or fortress may only be built where its tile touches (is inside or next to) land claimed by an own
city, tower or fortress. Outpost land and a bare building tile do not count, otherwise farm, tower, farm, tower would
hop across the map (P-12). Outposts need no link. `BuildAt` (building without a unit) is limited to own territory.

**Growing and losing land.** Found a city on unclaimed land (+61 tiles at once), level a city up (the core radius grows at
levels 3, 5, 7, 9, 11, 15, 19 ...), build a tower or fortress at the own edge, build outposts, or conquer. Land is lost when a
source is destroyed, captured or demoted. A captured city halves its level (`CityFall`), so its radius shrinks: tiles beyond
the new radius become unclaimed (image 6: 61 tiles flip to the taker, 24 become free).

**City fall** (D-13, P-23). Today a city fall demolishes every building of the victim whose home city it is, however far
away, unless it lies inside the new smaller core (those go to the taker). That changes: only the city things change
owner, that is the centre and what stands inside the new core. Buildings that carry their own claim (fortresses, towers, harbours,
mines, lumber camps, farms) keep their owner and their land, and nothing is demolished because its home city fell. The exception is
what stands inside the new core: that goes to the taker, towers and fortresses included (D-19), otherwise enemy towers would stand in
the middle of the captured city. Buildings outside the new core stay with their owner; those without a claim (walls, barracks,
warehouses) become legacy buildings in the taker's land and cannot train units (P-11).

**Building and settling.** Nobody builds in foreign territory (like in a foreign core today, only larger). A settler founds
cities on unclaimed land or own territory only (D-25): a border is a border, whether a farm or a city sets it. A farm can
therefore close a land bridge at peace; the answers are war, or founding on the unclaimed land beside it (a new city takes the
land of foreign outposts in its reach, because cities come first). A
building that ends up in foreign territory because a city grew over it stays and works (like `CityArea.isLegacy` today) but
**cannot train units** (P-11), because its units would spawn as a staging army inside foreign land.

**Units inside foreign land (expulsion)** (P-08). The path finder treats every neighbour of a unit standing on foreign land
as not enterable, so such a unit would be stuck for good. Therefore, at round end and at each of these events, units of an
owner with no right to be on the land (not at war, not allied, no passage deal) move to the nearest tile that is not foreign
to them: a war ended by a peace treaty, a passage deal that ended or was cut by `EndDeal`, an alliance that was left, a foreign
city that was founded or grew around the units, a foreign building that appeared next to them. The search is a breadth-first
search in a fixed direction order, ties broken by position. Embarked units go with their boat.

**Crossing a border** (D-23, P-17)

| Land of | Any unit |
|---|---|
| You, unclaimed land | free |
| Ally | free |
| Rival at war | free (their towers fire) |
| Rival at peace | the UI asks; on confirmation it sends `DeclareWar`, then the move |
| Rival in a pact | blocked (a pact cannot be ended for 10 rounds) |
| Right of passage active | free |

`MoveUnit` never declares war by itself (that is how accidental wars happen in the AI and in replays). Crossing is impossible
during the peace lock and during a pact, because war can only be declared from peace. The UI offers the war prompt only after
a what-if path search on a copy of the state at war.

There is **one rule for every unit** (D-23): settlers, scouts, transports, ships and aircraft are asked like troops. Starting a
war with a settler is odd, and it is allowed on purpose: one rule has no special cases to keep in step in the rules, the UI and
the AI. Landing from a boat and a paratrooper drop onto foreign land are crossings like any other: at peace the declaration of
war comes first, so a drop onto foreign land means war. A later unit such as a stealth aircraft is an exception per unit type
(crosses at peace without declaring war, 6.8); the rule itself does not change.

**Right of passage** (P-09). A fourth lasting term in `DealTerms` (`passage`). Mutual like `sight`. Exactly 10 rounds (the deal
check enforces it; deals allow 3 to 30 today). Deals exist in deep diplomacy only, so without it there is no right of passage and a
pact blocks absolutely. The border rules themselves work the same in every diplomacy mode (D-12). Excludes `guarantee`. At the natural end: a warning 2 rounds before, then expulsion. `EndDeal`
ends it at once and triggers the same expulsion. A declaration of war also ends it, but war makes the border free, so nobody is
expelled: the declarer's army stays where it stands. That is betrayal and it is accepted (D-22): the victim sees the foreign troops
in its land and must always reckon with it. The price is the `treatyBroken` incident and the reputation loss, as today.

**Healing** (D-18). In terms of the owner's `healFraction` (0.2, 0.3 with research), in three tiers: next to an own city centre (the
centre tile and its four neighbours), or at a barracks for combat units, `healFraction` as today (20 %); on the rest of the city core
`healFraction / 2` (10 %); on other own land outside the core `healFraction / 4` (5 %). On unclaimed land the "heals anywhere" research
gives `healFraction / 4` as today, otherwise 0; in foreign land 0. At least `minHeal`, plague as today. Outposts count as own land.
Accepted side effect (D-07): a farm chain along a front heals a little, which is cheap, but it is easy to capture. The "heals anywhere"
research now only matters outside own land, because own land already heals at that rate.

**Diplomacy** (D-22). Two incidents, both in deep diplomacy only (incidents exist only there). The numbers are proposals to tune (Q-25).

- `borderViolation` means "units in my land without a right to be there": at the natural end of a passage deal at least 2 combat
  units (commanders excluded) of the other player are still inside and have to be expelled, so they ignored the warning. An expulsion
  for another reason (peace treaty, alliance left, a city founded around them) is nobody's fault and records nothing. The incident
  keeps feeding `hasCause`.
- `borderTension` (new, "Troops at the border"): at the end of a round, at least 2 combat units (commanders excluded) of a player
  within 2 tiles (Manhattan distance) of land owned by another player it is at peace or in a pact with worsen the relationship of
  the pair, because it is a sign that either side may attack. It counts for both players of the pair (like "Common war"), weight -4,
  fading over 10 rounds, at most one per pair every 8 rounds. It does not apply between allies, at war, or while a passage deal runs
  between the two. It is not a cause for war (`hasCause` ignores it): nobody was harmed.
- The `guarantee` term (D-24) is kept and rebound: both sides promise to keep their troops 2 tiles off the other's border. A breach
  (the same count rule as `borderTension`) counts twice, ends the deal and is a broken treaty (`treatyBroken`), as today. It excludes
  a passage deal as before. The old test "within 5 tiles of a foreign city" is gone.

### 6.3 Numbers and tuning values

Manhattan radius `r`, tiles in a claim: `2r^2 + 2r + 1`. The core radius of a city is `CityGrowth.radiusFor(level)`; the claim radius is
that plus 3.

| Source | Radius | Tiles |
|---|---|---|
| City, level 1-2 / 3-4 / 5-6 / 7-8 / 9-10 | 5 / 6 / 7 / 8 / 9 | 61 / 85 / 113 / 145 / 181 |
| City, level 11-14 / 15-18 / 19-22 / ... up to the cap (level 63) | 10 / 11 / 12 / ... 23 | 221 / 265 / 313 / ... 1,105 |
| Fortress | 4 | 41 |
| Defensive tower | 2, +1 at level 5, +1 at level 10 (max 4) *(proposal)* | 13 to 41 |
| Harbour | 2 | 13 |
| Mine, lumber camp, farm: level 1-4 / 5-9 / 10 and up (cap) *(proposal)* | 1 / 2 / 3 | 5 / 13 / 25 |
| Barracks, warehouse, wall, housing, library, ... | none | none |

The radius of a city grows at levels 3, 5, 7, 9, 11, 15, 19, ...

| Healing | Per round |
|---|---|
| Next to an own city centre or barracks | `healFraction` (20 %, 30 % with research), as today |
| Rest of the city core | `healFraction / 2` (10 %, 15 %) |
| Other own land | `healFraction / 4` (5 %, 7.5 %) |
| Unclaimed land | `healFraction / 4` only with the research (5 %, 7.5 %), else 0, as today |
| Foreign land | 0 |

### 6.4 User interface and interaction

- Territory tinted in the owner's colour, a stronger band and a line at the edge. Coasts get no line. Names with the
  diplomatic status. A layer switch under the globe button (default on; it only hides the drawing, no rule depends on it). See images 1 and 4.
- A tile info card says whose land it is and what applies to the player there (images 2 and 4).
- A crossing dialog for any unit: "Crossing the border means war", with "Declare war and march", "Propose right of
  passage" and "Cancel" (image 2). It is shown after a what-if path search on a copy of the state at war.
- "Right of passage" appears as a chip under "Lasting terms" in the deal builder (image 3).
- The diplomacy panel lists the new incident ("<a> had troops at the border of <b>").
- Build preview for towers and fortresses shows the claim ring and the new tiles (image 5).
- The round report states land won and lost, from the difference between the territory of the previous and the new state
  (image 6).
- Fog of war: the territory the player sees is that of its perceived buildings (including remembered ones), masked by
  `ExploredArea` (UI only, `flutter_app/lib/widgets/mini_map.dart`; not `FogMemory`). Rules use the true state.
- The worker autopilot reads `ExploredArea` and must respect blocking.

### 6.5 Computer players and AI behaviour

There is no switch, so the AI is adapted together with the rules, not later (C-03). Stage 1 changes nothing for the AI. The rule
stages 2 (building and settling) and 3 (crossing) need agent changes:

- Filter founding and building sites with the territory, as `cityGapKept` does today in the expansion module.
- Declare war before marching into foreign territory, and treat a target behind foreign land as unreachable early. Every unit is
  asked (D-23), but the AI keeps civilians, settlers, scouts and transports out of foreign land by itself: a war for a settler is
  legal and never what it wants. The fleet, explore, air, landing and drop code (`fleet_module`, `explore_module`, `air_module`,
  `hunt_module`) must not plan across foreign water, land or air without war, alliance or passage.
- Troops at a neighbour's border now cost opinion (`borderTension`, D-22): the staging code (`front_builder`, `siege_module`) and the
  opinion thresholds of the deep-diplomacy AI have to be re-tuned by duels, and the panel text
  (`flutter_app/lib/ui3d/hud/diplomacy_details.dart`) needs the new label.
- Value, answer and propose passage deals (`agents/rule_based/deal_policy.dart`); without that the AI never grants passage.
- Tolerate failed moves (`noPath`) without stalling: agents plan on perceived buildings, and the hidden borders of big cities
  reach past the 12-tile sight.

**AI module list** (checked against the code on 2026-12-20; `zoneError` is already asked by `economy_module`, `fortify_module`,
`front_builder`, `map_scan`, `research_module`, `ring_planner` and `siege_module`, and every command goes through
`AgentSession.issue`, so what runs through those funnels follows the new rules by itself; the list is what bypasses them or needs a
decision):

| Stage | Module (function) | Today | Change |
|---|---|---|---|
| 2 | `expansion_module` (`_freeLand`, `siteOk`) | Founding sites checked with `CityArea.ownerAt` (city areas only) and `cityGapKept`. | Ask the territory: found on unclaimed or own land only (D-25). |
| 2 | `hunt_module` and `settle_water.dart` (settler goals, overseas cities) | Goals chosen from terrain and city areas. | Sites in foreign land are invalid; the overseas goal must be unclaimed. |
| 2 | `siege_module` (tower beside the target city, `zoneError` check) and `front_builder` (front towers, walls) | Builds towers next to the enemy city. | Next to a big city that is foreign land (radius up to 23): pick the nearest legal site at the border edge or outside, or build nothing. This is the change most likely to weaken the AI; measure by duels. |
| 2 | `economy_module`, `fortify_module`, `ring_planner`, `research_module`, `map_scan`, `build_helper.goAndBuild` | Already filter with `BuildRules.zoneError`. | Check only: a rejected candidate must not stall the module. |
| 2 | `ai_memory`, `fort_memory` | Remember sites and targets by position. | Drop remembered sites that turned foreign. |
| 3 | `diplomacy_module` (`_declareWar`, which issues `DeclareWar`) | Declares war when it has decided, the army may already be marching. | War is declared first, in the same round before the first `MoveUnit`; respect the peace lock (2 rounds) and the `treatyBroken` window (20 rounds). |
| 3 | `military_module`, `hunt_module`, `defence_module`, `tactics`, `event_response` | Move towards targets over terrain. | No move into foreign land at peace; targets behind foreign land wait for the war. |
| 3 | `ai_plan` (`landReachable`, `_landFlood`) | Reachability by terrain only. | Foreign land is not passable at peace (passable at war, in an alliance, under a passage): otherwise the AI plans landings and marches that are refused. |
| 3 | `fleet_module`, `air_module` (transport planes, paratroopers), `explore_module` (scouts) | Boats, planes and scouts cross freely. | Every unit is asked (D-23): none crosses at peace by itself; paratroopers drop only after the war is declared; scouts stay out of foreign land. |
| 3 | `deal_policy`, deal part of `diplomacy_module` | Values sight, trade and `guarantee` (`guaranteePoints` 8, `guaranteeStrength` 0.8); Very easy makes no deals, Easy only payments. | Value, answer and propose passage deals; value `guarantee` as "I keep my troops 2 tiles off your border" (D-24): the staging code must then not breach it. |
| 3 | `front_builder`, `siege_module` (staging near an enemy border) | Mass troops at the border before the attack. | At peace that now costs opinion (`borderTension`) and breaks a `guarantee`; re-tune with the opinion thresholds by duels. |
| 3 | `agent_session.issue` | Counts rejected commands only. | No change, but the rejected count per game becomes a metric: a rise means the AI walks into a border. |
| 3 | Client autopilots (`flutter_app/lib/services/autopilot/architect_*`, `auto_harvest/`: `march_service`, `auto_travel_service`, `worker_autopilot`, `send_build`, `auto_explore_service`) | Written for the old rules; they issue `MoveUnit` and builds. | Handle refusals (`noPath`, the war prompt) without stalling. The neural network (`agents/neural`, `autopilot/neural_agent.dart`) is not part of this plan (D-26). |
| 4 | Healing (`healing_rules.dart`) | The AI does not plan around healing. | No AI change expected; checked by duels. |

The Europe plan rule "the computer players are not touched" was written for the scenario work and does not apply here: the AI
changes belong to the borders work (D-16). Tournaments (`tool/ai_duel.dart`) are re-run before and after each rule stage, and
`tool/determinism_check.dart` is re-baselined at the first rule stage.

### 6.6 Special cases and edge cases

- A source is lost while units stand on its land: the tile becomes unclaimed or changes owner. Units stay unless they now stand on
  foreign land they have no right to be on; then expulsion applies.
- Peace is made while troops stand inside foreign territory: expulsion at that event.
- A passage deal ends with units inside: by time (warning, then expulsion) or by `EndDeal` (expulsion at once). A declaration of war
  ends it too but expels nobody (D-22).
- An alliance is left: peace follows, units inside are expelled.
- Allied territory: free passage, no healing, no building.
- Terrain events (floods) change water tiles: claims are terrain independent, only cores use the base tile like `CityArea._tile`.
- A nation is eliminated: its buildings are gone or captured, so its land is too.
- A captured outpost keeps its own tile (R-05) and otherwise claims like any outpost, by the order in 6.2 (D-25): it is a one-tile
  enclave where the claims of other buildings cover its surroundings, and it claims the free tiles in its reach where they do not.
  You take it back by stepping onto it.
- Perceived lists reorder, so a tie in the UI may differ from the true state. Rules always use the true state (C-07).

### 6.7 Comparison matrix

| | Today | With this concept |
|---|---|---|
| Where is my land | Only the city cores, visible while a builder is selected | The union of all claims, always visible (layer switch) |
| What is foreign land | Nothing | Territory of another player, with owner and diplomatic status |
| Peace | Units walk anywhere | Any unit: crossing asks and means war. Pact blocked. |
| Alliance | Units walk anywhere | Open |
| Building near an enemy city | Allowed outside its core | Not allowed in foreign territory |
| Healing | `healFraction` next to a city or barracks, a quarter with research | The same, half of it on the rest of the core and a quarter of it on other own land |
| Cheap expansion | None | Farms, mines, camps and towers claim land |
| Capturing a farm | Changes the owner of the building (war only) | The owner and its land change |
| Capturing a city | Level halves, the home city's buildings outside the new core demolished | The same, and its land flips; outposts, towers and fortresses keep their owner and their land (D-13), what stands inside the new core goes to the taker (D-19) |
| Scenario nations (for example Europe) | Colours only | Borders set by the buildings a scenario starts with |
| Troops near a foreign border | Incident `borderViolation` for 2 or more soldiers within 5 tiles of a foreign city (deep diplomacy) | `borderViolation` only for units that overstay a passage; new incident `borderTension` for 2 or more soldiers within 2 tiles of a border (D-22) |
| Units in foreign land | Walk freely | Expelled when they lose the right (P-08) |

### 6.8 Future scope (named, not forgotten)

- A light "border post" building without combat (A-09).
- Supply and attrition outside own land (A-14).
- Land as a score or victory input.
- Ceding or trading land by deal.
- Shared vision or healing between allies (Q-08).
- Territorial waters with "innocent passage" for boats (A-20).
- Stealth aircraft: an exception per unit type that crosses at peace without declaring war (D-23). What detects them and what an
  incident does to opinion is designed with the unit; the crossing rule itself does not change.

### 6.9 How to extend it later

- **A new source type** (for example a new building): add a row to the radius table in 6.3, choose its tier, add it to
  the list of sources, add a test vector. No other rule changes.
- **A new relationship rule** (for example a trade agreement that opens a border): add a row to the crossing table in
  6.2 and to the rule matrix (image 8), and one case in the crossing function.
- **A new scenario:** choose its start buildings; its borders follow from them. No territory code changes (D-16, D-17).

## 7. Visuals: mockups and screenshots

All mockups were composed in the design conversation on top of real screenshots. They are illustrations of the
rules, not game output. Method and caveats are in appendix B. The images carry the label "MOCKUP". After the review
the images 3, 4, 5, 6, 7, 8 and 10 were updated to the corrected facts.

| # | Image | What it shows | Based on |
|---|---|---|---|
| 0 | [`00-source-main-map-real-screenshot.webp`](images/00-source-main-map-real-screenshot.webp) | The real main map today. No territory visible. | real screenshot |
| 1 | [`01-main-map-territory.png`](images/01-main-map-territory.png) | The same map with territory, border lines, status labels, a layer switch and a legend. | image 0 + computed territory |
| 2 | [`02-border-crossing-war-vs-peace.png`](images/02-border-crossing-war-vs-peace.png) | Crossing a border at war (free, warning, info card) and at peace (dialog: crossing means war, or ask for passage). | image 0 |
| 3 | [`03-right-of-passage-deal.png`](images/03-right-of-passage-deal.png) | The real deal dialog with a new "Right of passage" chip, rules (deep diplomacy, fixed 10 rounds, ends at once on "End deal" or war) and the end-of-deal timeline. | `docs/pr-screenshots/03-deal-builder-relative-cap.png` |
| 4 | [`04-layers-and-healing.png`](images/04-layers-and-healing.png) | City, own territory, unclaimed and foreign land with the healing of each (20 % next to the city centre, 10 % on the rest of the core, 5 % on other own land). | image 0 |
| 5 | [`05-building-and-expanding.png`](images/05-building-and-expanding.png) | A tower claims 2 tiles at the edge, the claim table and the ways to grow. | image 0 |
| 6 | [`06-conquest-flips-land.png`](images/06-conquest-flips-land.png) | A captured city flips 61 tiles, 24 become free; info card and round report. A city fall demolishes no outposts or towers (D-13). | image 0, style of `docs/pr-screenshots/buildings-fall-ui/` |
| 7 | [`07-europe-start-border-ring.png`](images/07-europe-start-border-ring.png) | Background only (D-17): what the start cities of Europe 2020 claim on their own (19 %), and an illustrative computed ring of radius-2 buildings. | `docs/pr-screenshots/europe/europe_map.png`, `analysis/europe_border_analysis.py` |
| 8 | [`08-rule-matrix.png`](images/08-rule-matrix.png) | Whose land, what is allowed, how much heals, how land changes hands. | - |
| 9 | [`09-outposts-by-level.png`](images/09-outposts-by-level.png) | Lumber camps, a mine and a farm as outposts at level 1-4 and at higher levels. | image 0 |
| 10 | [`10-capture-of-outposts.png`](images/10-capture-of-outposts.png) | A unit takes a farm (at war, by attack or by stepping on it) and its land changes owner. | image 0 |

![Image 0: the real main map today](images/00-source-main-map-real-screenshot.webp)

![Image 1: the main map with territory](images/01-main-map-territory.png)

![Image 2: crossing a border at war and at peace](images/02-border-crossing-war-vs-peace.png)

![Image 3: right of passage deal](images/03-right-of-passage-deal.png)

![Image 4: layers and healing](images/04-layers-and-healing.png)

![Image 5: building and expanding](images/05-building-and-expanding.png)

![Image 6: conquest flips land](images/06-conquest-flips-land.png)

![Image 7: Europe at the start](images/07-europe-start-border-ring.png)

![Image 8: rule matrix](images/08-rule-matrix.png)

![Image 9: outposts by level](images/09-outposts-by-level.png)

![Image 10: capture of outposts](images/10-capture-of-outposts.png)

Existing screenshots in the repository that informed the concept (not copied): `docs/pr-screenshots/02a-founding-rings-and-sites-3d-desktop.png`
(zone lines), `02b-founding-too-close-note-3d-desktop.png` (tile strip and toast), `03-world-overview-desktop.png`
(city cores in the overview), `07-diplomacy-overview-desktop.png`, `08-diplomacy-reasons-desktop.png` (diplomacy panel),
`buildings-fall-ui/10-foreign-card-city-phone.png`, `11-round-report-city-taken-phone.png` (info card, round report).

## 8. Where the content of this document lives

| Looking for | Section |
|---|---|
| What was decided, when and why | 9 |
| What was considered and rejected | 10 |
| Why the software is built this way | 11 (ADRs in 11.5) |
| Pictures of structure and flow | 12 |
| What is unclear | 15 |
| What reviewers found and what was done | 18 (raw report in `reviews/`) |
| What changed in this document and when | 19 |

## 9. Design decisions

Dates are the day of the design conversation (2026-12-19 and 2026-12-20) or the day of the review (2026-12-20).
**Decided** means it was explicitly confirmed. **Proposed** means it was suggested and not yet confirmed. A row is never
edited: a changed decision becomes a new row and the old one is marked superseded.

| ID | Date | Decision | Rationale | Status |
|---|---|---|---|---|
| D-01 | 2026-12-19 | Territory comes from buildings and is its own layer next to the city core. Layers have their own rules (building, healing). First idea: a tower claims 2 tiles around it, a city about 10, scaling with level. | Same principle as "city-only" buildings. Borders become visible and rule-relevant. | Decided |
| D-02 | 2026-12-19 | Crossing a border means war. | Gives peace and war a spatial meaning. | Decided |
| D-03 | 2026-12-19 | In an alliance one may cross freely. | Allies are not enemies. | Decided |
| D-04 | 2026-12-19 | During a non-aggression pact one cannot cross, except through a trade: a mutual right of passage for 10 rounds. | A pact cannot be broken, so a deal is the only legal way. | Decided |
| D-05 | 2026-12-19 | Healing in own territory to a degree, lower than in a city. Territory is its own layer for this. | Home advantage, supply light. | Decided |
| D-06 | 2026-12-19 | Mine, lumber camp and farm claim land around them on free land. | Cheap expansion is intended. They are easy to capture, so land is cheap to lose. | Decided |
| D-07 | 2026-12-20 | Every own land heals, outposts included. No special rule for outposts. | Simpler. The healing corridor of a farm chain is accepted. | Decided |
| D-08 | 2026-12-20 | Civilians and boats may not cross a border without a right of passage or an alliance. | Same rule for everyone. Implies that claims include coastal water. | Decided; superseded in part by D-23 (they get the war question like every unit) |
| D-09 | 2026-12-20 | No base land in Europe. Buildings alone set the borders. The nations get more buildings at the start. | One rule for both modes. | Decided |
| D-10 | 2026-12-20 | Coast and sea claims for the Europe start are a later topic. Land borders first. | Scope. | Handed over to the scenario work (D-17) |
| D-11 | 2026-12-20 | Concepts are documented in `docs/concept/<topic>/Concept<Topic>.md` from a common template. | One structure for all concepts. | Decided |
| D-12 | 2026-12-20 | Closed borders work in every diplomacy mode. Right-of-passage deals exist only in deep diplomacy; without it a pact blocks absolutely. Resolves Q-11. | The deal system is deep only (review D3); the crossing rules do not depend on it. | Decided |
| D-13 | 2026-12-20 | A city fall changes only the owner of the city things. Mines, lumber camps, farms, fortresses, towers and outposts create their own claims, so they stay with their owner and are not demolished. Resolves Q-13. | Land follows buildings: what carries its own claim does not depend on a home city. | Decided |
| D-14 | 2026-12-20 | Water claims reach as far as land claims. Straits can be closed to boats at peace. Supersedes P-15. Resolves Q-14. | One rule for land and water. | Decided |
| D-15 | 2026-12-20 | Towers that fire at war are accepted in general. In the Europe scenario the borders and the land are filled mainly with lumber camps, mines and similar outposts instead of towers. Supersedes P-14. Resolves Q-17. | Cheap, capturable outposts fit the expansion idea (D-06). | Decided (the general part); the Europe part is handed over (D-17) |
| D-16 | 2026-12-20 | **There is no on/off switch for borders.** Every game, every mode and every scenario gets exactly the same implementation. Scenarios differ only in how many buildings they start with. Wherever earlier rows or sections say "with borders on", "borders off", "flag" or "switch", read: always, or does not exist. Supersedes P-22 and ADR-005. | One implementation is one behaviour to test and to balance; a switch would keep a second code path for good. | Decided |
| D-17 | 2026-12-20 | **Europe and the start buildings of scenarios are not part of this concept.** How a scenario sets its initial borders is decided later by the scenario work. The Europe-specific items D-10, D-15 (its Europe part), P-07, P-14 and P-24 and the questions Q-01, Q-07, Q-22 and Q-23 are handed over to that work. | The only difference between scenarios is the number of start buildings; the territory rules are the same. | Decided |
| D-21 | 2026-12-20 | **The border is closed to every unit, in two classes at peace.** (1) War class: every land unit that can fight (commanders, rams and cannons included), combat aircraft and paratroopers. Crossing, landing or dropping onto foreign land means war; the game asks, then sends `DeclareWar` and the move. (2) Closed class: all other units, scouts (boat and plane), transports, fishing boats and all ships, warships included: blocked with no war question. A pact blocks both classes; alliance, war and an active passage deal open both. The class is one table by unit type, so that a future stealth aircraft (crosses without a declaration of war) is a new row. Supersedes P-16. Resolves Q-04 and Q-16. Extends D-08. | One rule for every unit; the classes differ only in whether a crossing can be bought with a war. | Superseded by D-23 the same day (one rule for every unit is simpler) |
| D-22 | 2026-12-20 | **Betrayal under a passage is accepted; the border incidents are redefined.** (1) A declaration of war under a passage deal ends the deal and nothing else: the declarer's units stay where they are, nobody is expelled (war makes the border free). The victim sees the foreign troops and must always reckon with betrayal; the price is the existing `treatyBroken` incident. Supersedes P-10 and the war part of P-09. Resolves Q-18. (2) `borderViolation` means "units in my land without a right": units still inside at the natural end of a passage. It keeps feeding `hasCause`. (3) New incident `borderTension`: soldiers within 2 tiles of another player's border worsen the relationship of the pair, as a sign that either side may attack. Supersedes P-18. Resolves Q-20. Opens Q-24 and Q-25. | A passage is trust and betrayal is a risk the player takes; a special rule would add a case to keep in step. Troops at a closed border are the new signal because the old test (soldiers near a city) can no longer fire. | Decided (the numbers are proposals to tune, Q-25) |
| D-23 | 2026-12-20 | **Every unit gets the war question at peace.** Settlers, scouts, transports, ships, aircraft and paratrooper drops are asked like troops: the game asks, then sends `DeclareWar` and the move. A pact blocks all, alliance, war and a passage deal open all. There are no crossing classes. Supersedes D-21 and, in part, D-08. Resolves Q-04 and Q-16. A later stealth aircraft is an exception per unit type. | One rule is simpler for the rules, the UI and the AI. A war for a settler is odd, but harmless and allowed. | Decided |
| D-24 | 2026-12-20 | **The `guarantee` deal term is kept and rebound to border tension:** both sides keep their troops 2 tiles off the other's border; a breach counts twice, ends the deal and is a broken treaty, as today. Supersedes the "hide `guarantee`" part of P-18. Resolves Q-24. | The code exists, and the term gets a purpose again; it stays exclusive with a passage deal (troops let in against troops kept away). | Decided |
| D-25 | 2026-12-20 | **Three small answers.** (1) Settlers may not found a city on land held by a foreign outpost: a border is a border, whether a farm or a city sets it (Q-12; supersedes P-13). (2) A captured outpost needs no special rule: it keeps its own tile and claims by the normal order, so it is an enclave only where other buildings' claims cover its surroundings (Q-06). (3) Allies do not share healing; their sight is already shared (Q-08). | One rule for every border; no exception for cheap buildings. | Decided |
| D-26 | 2026-12-20 | **The neural network (adaptive AI) is out of scope:** correcting it for the new rules is the project owner's own task. This concept and its plan only cover the rule-based AI and the client autopilots. | Separate work with its own tooling and training. | Decided |
| P-01 | 2026-12-19 | Owner of a tile: nearest reaching source wins, tiers city > fortress and tower > outposts. | Same rule as `CityArea` ("the nearer city wins"). | Superseded in part by P-20 |
| P-02 | 2026-12-19 | City claim = core radius + 3 (the existing countryside). Table in 6.3. | Reuses an existing number. A fixed 10 would leave no free land at start distance "near" (10) or city spacing 9-16. | Proposed |
| P-03 | 2026-12-19 | Towers and fortresses must touch own territory and claim only unclaimed tiles. | Prevents claim chains through enemy land and border creeping. | Superseded by P-12 |
| P-04 | 2026-12-19 | A building's own tile always belongs to its owner. | A captured farm stays an enclave. Nothing is demolished. | Proposed |
| P-05 | 2026-12-19 | Outposts need no link to own land, are the weakest tier, and their radius grows with the level (1/2/3). | Pioneers on free land. Cap because farms, mines and camps have no level cap. | Proposed |
| P-06 | 2026-12-20 | Right of passage: warning 2 rounds before the end, then units walk back. Crossing at peace asks for confirmation first. | No war by accident. | Proposed (refined by P-09) |
| P-07 | 2026-12-20 | The Europe border ring is generated offline into the Europe data, type by terrain, level 5. | Deterministic, reviewable, like the existing city sites. | Superseded; Europe is out of scope (D-17) |
| P-08 | 2026-12-20 | Expulsion: at round end and at defined events, units on foreign land they have no right to be on move to the nearest tile not foreign to them (BFS, fixed direction order, ties by position). | The path finder blocks every neighbour of such a unit, so it would be stuck for good (review D2). | Proposed |
| P-09 | 2026-12-20 | The right of passage is a deep-diplomacy deal of exactly 10 rounds. `EndDeal` and war end it at once, followed by expulsion. The warning applies to the natural end only. | Deals are deep only, allow 3 to 30 rounds, and `EndDeal` cuts all at once (review D3, verified). | Proposed; the war part is superseded by D-22 (no expulsion at a declaration of war) |
| P-10 | 2026-12-20 | A declaration of war under a passage deal first expels the declarer's units from the victim's land. | Otherwise passage allows an army to reach the capital and then declare war (review D4). | Superseded by D-22 (accepted as betrayal) |
| P-11 | 2026-12-20 | A building in foreign territory cannot train units. | An enclosed barracks would be a staging base (review D5). | Proposed |
| P-12 | 2026-12-20 | A tower or fortress must touch land claimed by an own city, tower or fortress, not outpost land or a bare building tile. `BuildAt` is limited to own territory with borders on. | Outposts plus towers would hop across the map, and `BuildAt` places buildings from home (review D6). Replaces P-03. | Proposed |
| P-13 | 2026-12-20 | Settlers may found a city on land held only by a foreign outpost tier. The outpost stays as an enclave. | Two farms would close a land bridge against every rival (review D7). | Superseded by D-25 (a border is a border) |
| P-14 | 2026-12-20 | The Europe border posts are level-1 defensive towers (radius 2) at offline-generated positions placed inside the border. Replaces P-07. | Types cannot be chosen offline (forests and resources come from the seed), level-5 producers would multiply the start economy, 320 border tiles lie in mountains (review D9). | Superseded by D-15, P-24 |
| P-15 | 2026-12-20 | Water claims reach only water tiles within 1 tile of the owner's land. | Full water claims would close straits for every boat at peace (review D10). | Superseded by D-14 |
| P-16 | 2026-12-20 | Troops are all fighting units including warships and combat aircraft. Civilians are builders, settlers, workers, scouts, traders, transports and fishing boats. Landing and drops follow the landing unit. | The table must be complete (review D11). | Superseded by D-23 (every unit gets the war question, no troop and civilian split) |
| P-17 | 2026-12-20 | `MoveUnit` never declares war. The UI sends `DeclareWar`, then `MoveUnit` (both commands exist and are recorded). Crossing is impossible during the peace lock and in a pact. | No accidental wars in the AI and in replays (review D12). | Proposed |
| P-18 | 2026-12-20 | With borders on, `borderViolation` means "units in my land without a right", the `guarantee` term is hidden. With borders off both stay as today. | Both would never fire with closed borders, and `hasCause` would lose its input (review D14). | Superseded by D-22 (redefined, plus the new border tension; the on/off wording is moot, D-16) |
| P-19 | 2026-12-20 | Healing in terms of `healFraction`: full next to a city centre or barracks (as today), half in other own land, a quarter elsewhere with the research, 0 in foreign land. | The rates are per owner and depend on research (review D13). | Superseded by D-18 |
| P-20 | 2026-12-20 | Claim resolution order: building tiles, city cores, city countryside (nearest city), fortresses and towers (oldest first), outposts and harbours (oldest first). Age = position in the building list of the true state. | "Claims only unclaimed tiles" needs a history that a nearest-wins function cannot give (review D1, option b). | Proposed |
| P-21 | 2026-12-20 | Claims are terrain independent diamonds. Only the city cores depend on the map. | Terrain events must not move borders. | Proposed |
| P-22 | 2026-12-20 | A `GameState.borders` flag (and `GameSetup`), written to JSON only when on. Stage 1 (display) needs no state field. | Checksums of games without borders stay identical (review). | Superseded by D-16 |
| P-23 | 2026-12-20 | City fall details: what stands inside the new core goes to the taker as today; buildings outside it stay with their owner, those without a claim as legacy buildings that cannot train. | Follows D-13, D-19 and P-11. | Proposed |
| P-24 | 2026-12-20 | The Europe border fill is a start step of the scenario kit (not a table in the Europe data): per faction, outposts along its land border, the type chosen from the terrain at the start (farm on grass, lumber camp in forest, mine on a resource tile), the radius from the level, towers only where nothing else can stand. | Follows D-15. The kit builds with the real map, so the type can be chosen there (review D9). | Handed over to the scenario work (D-17) |

## 10. Alternatives considered

| ID | Alternative | Why it was considered | Why it was not chosen |
|---|---|---|---|
| A-01 | Owner by strongest influence (`radius - distance`) instead of the nearest source. | First prototype of the mockups. Lets big cities win more. | `CityArea` already uses "the nearer wins". A new city could steal edge tiles from an older neighbour. Kept as a tuning option. |
| A-02 | Base land: the Europe raster as an invisible weakest claim under all buildings. | Gives every nation its real shape from round 1. Costs nothing and stores nothing. Asked back: "if the enemy has the buildings, does everything go to him?" Answer: yes, buildings would always win. | Rejected (D-09): a second mechanism and a second source of truth. The cost is that the Europe start needs many more buildings (appendix A). |
| A-03 | Store claimed tiles in `GameState`. | Allows "first come first served" without a build order. | More state, save migration, replay risk, and one view per player under fog. Derivation with the list order as age is enough (P-20). |
| A-04 | Towers and fortresses take enemy land by influence. | Border pressure. | Creeping, hard to defend, no clear event. Conquest is the only way land changes hands from an enemy. |
| A-05 | Farm claims land only when it touches own land, or not at all. | Farms are built on any grass for 30 wood, 10 stone and a farmer: a chain could creep across the map. | Rejected (D-06): cheap expansion is intended and farms are easy to take. |
| A-06 | Only land of cities, towers and fortresses heals. | Avoids a cheap healing corridor. | Rejected (D-07): one simple rule. |
| A-07 | Keep the border violation incident (`borderViolation`) as the only consequence of crossing. | Exists already. | Replaced by the hard rule. The incident is redefined (P-18), not removed, because it feeds `hasCause`. |
| A-08 | Crossing a border declares war without asking. | Simple. | Accidents. The game asks first (P-17). |
| A-09 | A new light "border post" building for the Europe ring and for pure expansion. | 750 fortresses would be real military sites (a fortress can train units). | Not decided. Needs a new model and balance. Open option (Q-22). |
| A-10 | Higher start levels for Europe cities instead of more buildings. | No new buildings. | Level 5 start cities would still cover about 2 to 13 % of large nations. Not computed in full. |
| A-11 | Territory only on land. | Simpler. | Boats would pass along the coast (D-08). |
| A-12 | One-way right of passage. | Flexible. | A mutual deal was asked for. Mutual is also what `sight` does. |
| A-13 | A fixed city claim radius of 10 from the start. | The first idea. | At start distance "near" (10 tiles) or city spacing 9-16 it leaves no free land. Reached from level 11 with core + 3. |
| A-14 | Supply or food upkeep outside own land. | Natural limit for deep thrusts. | Heavier. The healing difference achieves a similar effect with one number. |
| A-15 | Keep nearest-wins for towers and outposts too and drop "never takes foreign land" (review D1, option a). | Honest and simple to implement. | A tower built just outside an edge would take the edge tiles by distance. P-20 keeps the promise by list order. |
| A-16 | Per-tile ownership stored in `GameState`, updated on build, capture, demolish and level-up (review D1, option c). | Exact. | Adds save and checksum state and must handle 36 fog views. |
| A-17 | A per-unit exception: a unit may move within the land it stands on. | Avoids expulsion. | The path finder cache is shared per owner, kind and capturer flag, not per unit. Expulsion is deterministic and simple (P-08). |
| A-18 | Right of passage for civilians only, as the answer to the surprise attack. | Removes the attack path. | Armies are the point of the deal. A surprise attack from inside is accepted as betrayal (D-22). |
| A-19 | Europe border posts as level-5 farms, camps and mines (P-07). | They are economic and capturable. | Types cannot be decided offline, level-5 producers multiply the start economy (yield x1.4 per level), mines need rare tiles, 320 border tiles lie in mountains. |
| A-20 | Boats may pass foreign water not next to that owner's land ("innocent passage"). | Keeps straits open. | P-15 reaches the same with one number. Kept as future scope. |
| A-21 | Keep `borderViolation` and `guarantee` unchanged with borders on. | No work. | Peace partners can never stand within 5 tiles of a city (always own land), so both would never fire. |
| A-22 | Water claims only within 1 tile of the owner's land (P-15). | Keeps straits open for boats. | Rejected (D-14): water claims reach as far as land claims. |
| A-23 | A city fall demolishes the buildings of its home city as today, also with borders on. | No change to `CityFall`. | Rejected (D-13): it would wipe the outposts and towers that carry their own land, and in Europe whole border belts. |
| A-24 | Europe border posts as level-1 defensive towers (P-14). | No production, so no effect on the start economy. | Not chosen (D-15): the borders and the land are filled with outposts. The economy of the producers is the open price (Q-22). |
| A-25 | A `borders` setting with the values off, display and closed, and a `GameState` flag (ADR-005, P-22). | The tuned AI and old games would stay unchanged until switched on. | Rejected (D-16): two code paths for good. Every game, mode and scenario gets the same implementation. |
| A-26 | Two crossing classes: troops and combat aircraft get the war question, everything else is blocked without one (D-21). | Settlers, scouts and ships cannot start a war by accident. | Rejected (D-23): every unit gets the question; one rule is simpler for the rules, the UI and the AI, and a war for a settler is odd but harmless. |
| A-27 | Expel the declarer's units from the victim's land before a war under a passage deal (P-10), or let them lose their action points. | Removes the surprise attack from inside. | Rejected (D-22): it is betrayal and part of the game; the foreign army is visible. |
| A-28 | Settlers may found a city on land held only by a foreign outpost (P-13). | Two farms could close a land bridge against every rival at peace. | Rejected (D-25): a border is a border; the answers are war or founding beside it. |

## 11. Software architecture

### 11.1 Components and responsibilities

| Component | Where (proposal) | Responsibility |
|---|---|---|
| `Territory` | `packages/game_core/lib/src/rules/territory.dart` | Derives the owner of a tile from the buildings and the map in the order of 6.2. Cached; reuse compares every source in O(buildings). Questions: `ownerAt`, `sourceAt`, `isOwn`, `edgeTiles`, `claimOf(player)`. |
| `TerritorySource` | same | A source: kind, owner, position, radius, tier, id, order. Built from `Building`s. |
| `TerritoryRules` | `rules/territory_rules.dart` | `mayEnter(state, unit, position)`, crossing outcome (free, ask, blocked), found/build checks, `BuildAt` limit. |
| `TerritoryExpulsion` | `rules/territory_expulsion.dart` | The deterministic move of stranded units (P-08). |
| `CityArea` | exists | The core. Stays the source of truth for the core. `Territory` uses its radius functions and its cores. |
| `HealingRules` | exists | The healing tiers of D-18. |
| `DealTerms` / `DealRules` | exists | New lasting term `passage` (fixed 10 rounds). |
| `PathFinder` | exists | Treats forbidden foreign tiles as blocked for the unit's kind. Its caches must learn levels, relations and passage. |
| `BuildRules.zoneError`, `foundCity`, `buildAt` | exists | Foreign territory error and the entry points of 11.3. |
| `CityFall` | exists | No demolition of buildings with their own claim (D-13, P-23). |
| Territory layer renderer | `flutter_app/lib/ui3d/render/` | One image per view, like `WorldImage`. Tint, band, line. |

### 11.2 Data model and persistence

- **Not stored:** the territory, its owners and edges. Everything is derived.
- **Stored:** the right of passage as a `Deal` (the deal list is saved today). Nothing else: no flag, no switch and no
  territory data (D-16). Stage 1 needs no state at all.
- Old saves: not kept compatible (alpha, D-20). The territory is derived, so there is nothing in a save to migrate.
- Watch the save size: `FogMemory` stores every remembered building per player, and 36 players times thousands of
  buildings adds up.

### 11.3 Interfaces and commands

- "Declare war and march" is two existing, recorded commands (`DeclareWar`, then `MoveUnit`, see `commands/command_codec.dart`).
  No new command is needed (P-17).
- A passage proposal uses the existing deal proposal flow.
- Every entry point that needs the territory check:
  - `MovementRules.moveUnit` via `PathFinder.reachable` and `_enterAt` (aircraft skip the building marks in the path finder, so the
    crossing check has to run for air movement as well);
  - `NavalRules.disembark` (boats and planes) and embarking from a boat in foreign water, which do not use the path finder; a
    landing or drop onto foreign land is a crossing like any other (D-23);
  - `BuildRules.foundCity` (it does not use `zoneError`);
  - `buildWithUnit` and `buildAt`, both through `zoneError`;
  - `EngineeringRules.buildOnWater` (no zone check at all today: dams and bridges anywhere);
  - `TrainingRules.trainUnit` (the spawn on the building tile, P-11);
  - the AirRules drop; `LayMine` is covered by movement.
- `DealTerms.passage` must be added in every field-by-field rebuild: the constructor, `lasts`, `lastingPart` (missing it there
  silently drops it from the stored `Deal`), `mirrored`, `copyWith`, `withTrade`, `toJson`/`fromJson` (`'passage': true` only when
  set) and `props`; in the duplicate checks in `check` and `accept`; in the deal builder UI (`flutter_app/lib/ui3d/hud/deal_builder.dart`,
  `diplomacy_details.dart`); and in the AI valuation (`deal_policy.dart`). The codec and the recorder need nothing more.

### 11.4 Determinism, performance and platform constraints

- Pure function, integer keys, no floats, no `DateTime`, no randomness. Same pattern as `CityArea._key`
  ("plain arithmetic keeps the key exact on the web").
- The checksum hashes the state JSON without derived data, so a stateless derivation is compatible with the recorder.
- Sparse maps: only claimed tiles are stored. Claims are small (5 to 1,105 tiles). Cost scales with claim area and the number
  of sources, not with the map size.
- Cache: compare every source (id, owner, type, level, position, order) for reuse, O(buildings). Keep separate slots for the true
  state and the perceived views; each of 36 computer players has its own perceived list and a ring of 8 would thrash.
- `PathFinder` caches: `_sameBuildingPlaces` ignores the level, but radius depends on it; `_sameWars` compares only war, but blocking
  depends on peace, pact, alliance and passage; `_buildingsKept` and the reach and enter caches would serve stale answers. Do not
  compute territory at all when borders are off.
- The renderer must not draw per tile widgets: one raster image per view and zoom, redrawn on change.
- Scenario starts: about 2,100 buildings today in Europe 2020, more in later scenarios. Vision, path finding and rendering iterate
  the building list, so measure with `tool/europe_sim.dart` before and after stage 2.

### 11.5 Architecture decision records (ADR)

#### ADR-001: Territory is derived, not stored

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** `CityArea` already derives city cores from the buildings and caches them. Saves, replays and the
  backend stay simple if no new state exists.
- **Decision:** `Territory` is a pure function of the building list, the map and terrain events.
- **Consequences:** No migration. The only age is the position in the building list of the true state (P-20). Perceived lists
  reorder, so ties in the UI may differ from the truth.
- **Alternatives:** A-03, A-16.

#### ADR-002: Fixed resolution order with tiers

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** Cities follow "the nearer wins". Towers and outposts must not take enemy land, which a stateless nearest-wins
  function cannot promise (review D1).
- **Decision:** Building tiles, cores, city countryside (nearest city), then fortresses and towers and then outposts, each oldest
  first by list position (P-20).
- **Consequences:** A younger source never takes land from an older one of its tier. A city that is founded or grows takes land from
  foreign towers and outposts in reach. Border pressure by building is impossible.
- **Alternatives:** A-01, A-04, A-15.

#### ADR-003: No base land layer

- **Status:** Accepted (decision D-09)
- **Date:** 2026-12-20
- **Context:** Start cities claim 17 % of Europe.
- **Decision:** No base land layer. The start buildings of a scenario set its borders (D-17). No second mechanism.
- **Consequences:** A scenario that wants full borders needs many start buildings (background in appendix A). Designing them is scenario work (D-17).
- **Alternatives:** A-02, A-09, A-10.

#### ADR-004: Rules enforce, the UI only asks

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** The AI, replays and the backend do not go through the UI.
- **Decision:** `TerritoryRules.mayEnter` is checked in the move rule and in the path finder. The UI shows the dialog
  before it sends the commands.
- **Consequences:** Illegal moves fail with a named `ActionError`, like other rules.

#### ADR-005: A flag guards the feature

- **Status:** Superseded by ADR-008
- **Date:** 2026-12-20
- **Context:** The AI is tuned with tournaments. Existing games and saves must not change.
- **Decision:** A `GameSetup` switch `borders: off / display / closed` and a `GameState.borders` flag written only when on (P-22).
  Off = today. Display = stage 1 only. Closed = all rules. Every rule change sits behind `if (state.borders)`.
- **Consequences:** Two code paths until the feature is the default.

#### ADR-006: Stranded units are expelled by a deterministic rule

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** A unit on foreign land it has no right to be on cannot move at all with a plain path finder check, and the enter
  cache is not per unit.
- **Decision:** P-08: breadth-first search to the nearest tile not foreign to the owner, fixed direction order, ties by position,
  at round end and at the listed events.
- **Consequences:** A rule to document and test. It changes checksums from the first rule stage on.
- **Alternatives:** A-17.

#### ADR-007: Crossing is two recorded commands

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** An implicit war inside `MoveUnit` would create accidental wars in the AI and in replays.
- **Decision:** The UI asks, then sends `DeclareWar` and `MoveUnit`. The rules refuse a move that crosses without the right.
- **Consequences:** No new command. A what-if path search at war on a copy of the state is needed for the prompt.
- **Alternatives:** A-08.


#### ADR-008: No switch, one implementation

- **Status:** Accepted (decision D-16)
- **Date:** 2026-12-20
- **Context:** A flag would keep the tuned AI and old games unchanged but leave two code paths for good. Every game, mode and scenario is meant to have the same borders.
- **Decision:** No `borders` setting and no `GameState` flag. The territory rules apply everywhere. Scenarios differ only in their start buildings.
- **Consequences:** Every rule stage changes the behaviour of all games, so the AI is adapted in the same change, and checksums are re-baselined. Old saves and recordings may be discarded (alpha, D-20).
- **Alternatives:** A-25.

### 11.6 Interaction with the scenario engine (after its rebuild)

- **Scenario code never in rules, agents or display** (import tests of the scenario engine). `Territory` lives in `rules/` and reads
  only buildings and the map: it never imports the scenario kit, `FactionTerritory` or the raster of `game_world`.
- **The kit is unchanged.** `ScenarioStart` and `CityBuilder` place the start buildings without cost; the claims follow from them
  by themselves (D-16, D-17). The order of the start steps and the `GameRng` id stream stay as pinned by the tests: `Territory`
  draws no random numbers and creates no ids.
- **Display.** `FactionView`, `FactionTables` and `WorldPicture` are static tables of regions. Stage 1 draws the live territory; the
  static tables stay the source of names and colours for scenarios.
- **State.** No new state field: land is derived. The only persisted additions are `DealTerms.passage` and new `IncidentKind`
  values, written only when used (the optional-field pattern of `GameState` JSON); old saves may break (D-20).
- **Terminology.** "Player" owns land. "Faction" and "region" are scenario words (D-60 note of the scenario concept); they appear only
  in the Europe handover note.

## 12. UML and other diagrams

### 12.1 Overview (block diagram)

```mermaid
flowchart LR
    subgraph Sources
        CITY[Cities]
        FORT[Fortresses and towers]
        OUT[Mines, camps, farms, harbours]
    end
    CITY --> TERR[Territory: derived, never stored]
    FORT --> TERR
    OUT --> TERR
    TERR --> BUILD[Build and settle rules]
    TERR --> CROSS[Crossing rules]
    TERR --> HEAL[Healing]
    TERR --> MAP[Map layer and tile card]
    DEAL[Right of passage deal] --> CROSS
    DIPL[Diplomatic status] --> CROSS
    CROSS --> EXP[Expulsion of stranded units]
```

### 12.2 Structure (class diagram)

```mermaid
classDiagram
    class Territory {
        +of(GameState) Territory
        +ownerAt(Position) String
        +sourceAt(Position) TerritorySource
        +isOwn(String, Position) bool
        +edgeTiles(String) List
    }
    class TerritorySource {
        +String id
        +String ownerId
        +Position position
        +int radius
        +int tier
        +int order
        +kind SourceKind
    }
    class CityArea {
        +radiusFor(int) int
        +coreOf(String) List
        +ownerAt(Position) String
    }
    class TerritoryRules {
        +mayEnter(GameState, Unit, Position) CrossingResult
        +canBuildAt(GameState, String, Position) ActionError
    }
    class TerritoryExpulsion {
        +expel(GameState) GameState
    }
    class HealingRules {
        +heal(units, buildings, territory) List
    }
    class DealTerms {
        +bool sight
        +bool guarantee
        +bool passage
        +int rounds
    }
    class PathFinder {
        +blocked(GameState, Unit, Position) bool
    }
    Territory --> TerritorySource : resolves
    Territory ..> CityArea : uses cores
    TerritoryRules --> Territory
    TerritoryRules --> DealTerms : reads passage
    TerritoryExpulsion --> TerritoryRules
    PathFinder --> TerritoryRules
    HealingRules --> Territory
```

### 12.3 Behaviour: troops marching into foreign territory at peace

```mermaid
sequenceDiagram
    actor Player
    participant UI
    participant Rules as TerritoryRules
    participant Dipl as DiplomacyRules
    participant Move as MovementRules
    Player->>UI: order a march into the neighbour's land
    UI->>Rules: mayEnter(unit, target)
    Rules->>Dipl: status(player, owner)
    Dipl-->>Rules: peace
    Rules-->>UI: ask (crossing means war)
    UI->>UI: what-if path search at war on a copy
    UI->>Player: dialog (declare war, propose passage, cancel)
    alt declare war and march
        Player->>UI: confirm
        UI->>Dipl: DeclareWar(owner)
        UI->>Move: MoveUnit(unit, target)
        Move->>Rules: mayEnter(unit, target)
        Rules-->>Move: free (at war)
    else propose passage
        Player->>UI: propose
        UI->>Dipl: propose deal with passage
    else cancel
        Player->>UI: cancel
    end
```

### 12.4 Life cycle: right of passage

```mermaid
stateDiagram-v2
    [*] --> Proposed
    Proposed --> Active : both accept
    Proposed --> [*] : declined or expired
    Active --> Warning : 2 rounds left
    Warning --> Ended : round limit reached
    Active --> Cut : end deal
    Warning --> Cut : end deal
    Active --> Betrayed : war declared
    Warning --> Betrayed : war declared
    Ended --> Expelled : units inside walk out
    Cut --> Expelled : units inside are expelled at once
    Betrayed --> [*] : units stay, the border is free at war
    Expelled --> [*]
```

### 12.5 Logic: who owns a tile

```mermaid
flowchart TD
    T[Tile] --> B{A building stands here?}
    B -->|yes| BO[Owner of the building]
    B -->|no| K{Inside a city core?}
    K -->|yes| KO[Owner of that core]
    K -->|no| C{Reached by a city countryside?}
    C -->|yes| CO[Nearest city wins, older on a tie]
    C -->|no| F{Reached by a fortress or tower?}
    F -->|yes| FO[Oldest source that reaches it]
    F -->|no| O{Reached by an outpost or harbour?}
    O -->|yes| OO[Oldest source that reaches it]
    O -->|no| U[Unclaimed]
```

### 12.6 Logic: may this unit enter a tile?

```mermaid
flowchart TD
    S[Unit wants to enter a tile] --> A{Tile owner}
    A -->|none or own| OK[Allowed]
    A -->|other player| B{Relation}
    B -->|war or alliance| OK
    B -->|passage deal active| OK
    B -->|pact| NO[Blocked]
    B -->|peace| L{Peace lock over?}
    L -->|yes| ASK[Ask, then DeclareWar and MoveUnit]
    L -->|no| NO
```

### 12.7 Logic: expulsion of stranded units

```mermaid
flowchart TD
    E[Event or round end] --> U{Unit on foreign land?}
    U -->|no| N[Nothing]
    U -->|yes| R{Right to be there?}
    R -->|war, alliance or passage| N
    R -->|no| S[Breadth-first search to the nearest tile not foreign to the owner]
    S --> M[Move there, with the boat if embarked]
```

## 13. Impact analysis

| Area | Impact | Action needed |
|---|---|---|
| Game rules (`packages/game_core`) | New `Territory`, `TerritoryRules`, `TerritoryExpulsion`. Changes in `BuildRules` (`zoneError`, `foundCity`, `buildAt`), `EngineeringRules`, `TrainingRules`, `NavalRules`, `HealingRules`, `PathFinder`, `MovementRules`, `DealTerms`/`DealRules`, `DiplomacyRules`, `CityFall`. No setup option and no `GameState` field (D-16). | Stage 1 to 4. |
| Diplomacy | `borderViolation` is redefined and the incident `borderTension` is new (D-22); `hasCause` keeps its input. Passage deals are deep diplomacy only (D-12). `guarantee` is rebound to border tension (D-24). | Implement with stage 3. |
| Computer players / AI | The rule stages 2 and 3 change their play for every game (building sites, siege towers, war before marching, no routes through foreign land, passage deals, failed moves). Stage 1 does not. | Adapt in the same change as each rule stage; re-run the tournaments in `STATUS.md` before and after. |
| Saves and migration | Nothing about land is stored. Old saves may be discarded (alpha, D-20). | None. |
| Replays, commands, determinism | Pure function; `DeclareWar` and `MoveUnit` already exist. The rules change behaviour for every game. | Re-baseline `tool/determinism_check.dart` (seeds 7, 11, 52, also `--fog`) at the first rule stage; old recordings may be discarded (D-20). |
| Backend / multiplayer | Rules run on the same core. `BuildAt` is reachable through the REST handler and must be limited (R-08). | Check `backend_service` handlers. |
| UI and rendering | Territory layer, tile card, crossing dialog with a what-if search, deal chip, round report line, layer switch; the worker autopilot. | Stage 1 and 3. |
| Balance | Healing rates, outpost radii, tower levels. | Tune in play. |
| Performance | The territory rebuild, path finder caches, scenarios with thousands of start buildings, `FogMemory` save size. | Measure early (stage 1 prototype). |
| Documentation and tests | This concept. The scenario work and this concept must be kept in step (D-17). | Review the Europe plan rule "computer players are not touched" when stage 2 starts. |

## 14. Risks and mitigations

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| K-01 | Determinism or checksum break. | Low | High | Pure integer function; checksums re-baselined at the first rule stage; a replay test. |
| K-02 | Performance with thousands of sources. | Medium | High | Sparse maps, O(buildings) reuse check, one raster image for drawing, early measurement. |
| K-03 | The AI plays badly with borders. | High | High | The AI is adapted in the same change as each rule stage; tournaments before and after (there is no switch to hide behind, D-16). |
| K-04 | Units or workers get blocked by new borders (no path). | Medium | Medium | Clear "no path" feedback, autopilot skips such targets, expulsion for stranded units. |
| K-05 | Farm and outpost chains create griefing (blocking a rival's city site) or cheap healing corridors. | Medium | Medium | Accepted (D-06, D-07). Easy capture. A farm blocks a city site in its land like any border (D-25). Tune radii and heal. |
| K-06 | A scenario with many factions at peace is locked: no army crosses a border without war or passage. | High | Medium | Intended. The UI must make the dialog and the passage deal easy; a scenario decides its start relations (alliances, wars). |
| K-07 | Coast gaps in scenarios let boats land settlers in unclaimed gaps. | Medium | Medium | Scenario work (D-17). Boats are blocked at borders anyway. |
| K-08 | The passage deal is used to scout, park armies or to prepare a surprise attack. | Medium | Medium | Mutual, 10 rounds, expulsion at the end. A surprise attack from inside is accepted as betrayal (D-22); the foreign army is visible. |
| K-09 | Players cannot read territory on the map (clutter). | Medium | Medium | Layer switch, line and band, legend, tile card. |
| K-10 | Stale `PathFinder` caches serve wrong answers after level, relation or passage changes. | Medium | High | Extend the cache keys (11.4), tests. |
| K-11 | A city fall wipes the victim's outposts and towers far away, and in scenarios whole border belts. | High | High | Resolved by D-13: nothing with its own claim is demolished. `CityFall` needs the change. |
| K-12 | The start economy of scenarios that fill their borders with producers. | Medium | Medium | Scenario work (D-17). |
| K-13 | Water claims close straits (Bosporus, Danish straits, Gibraltar) for boats at peace. | Medium | Medium | Accepted (D-14): whoever holds the cities controls the strait; open water beyond the claims stays free. |
| K-14 | Computer players plan on perceived buildings and hit hidden borders. | High | Medium | Tolerate failed moves, treat blocked targets as unreachable early. |
| K-15 | Towers that fire at war change fighting. | Low | Low | Accepted in general (D-15). |

## 15. Open questions

Items marked **Decision** need an explicit choice; the others are tuning or details.

| ID | Question | Options | Recommendation | Needed by | Status |
|---|---|---|---|---|---|
| Q-01 | Europe coast and sea claims | - | Handed over to the scenario work | - | Handed over (D-17) |
| Q-02 | What happens to units inside when a passage deal ends or peace is made | Walk back / teleport / war | Expulsion (P-08, P-09) | Stage 3 | Resolved, proposed |
| Q-03 | Tower radius per level, outpost cap 3, harbour radius | Tune | Play-test | Stage 2 | Open |
| Q-04 | What is a "troop" and what is a civilian? | Per unit capability | D-23 | Stage 3 | Resolved (D-23) |
| Q-05 | Is there a build order for "older on a tie"? | List position / creation turn / id | List position of the true state (P-20) | Stage 1 | Resolved, proposed |
| Q-06 | Does a captured outpost inside own land stay a one-tile enclave? | Always / only where other claims cover it | No special rule: it claims by the normal order (D-25) | Stage 2 | Resolved (D-25) |
| Q-07 | A light "border post" building for scenario start borders | New building / existing outposts | Existing outposts | - | Handed over (D-17) |
| Q-08 | Do allied territories share healing or vision? | No / yes | No healing (D-25). Vision already follows the shared sight and memory of allies (`FogOfWar`) | Stage 4 | Resolved (D-25) |
| Q-09 | Is "declare war and march" one command or two? | One / two | Two, both exist (P-17) | Stage 3 | Resolved, proposed |
| Q-10 | Fog of war: what does a player see of foreign borders? | Seen only / always | Perceived territory masked by `ExploredArea`; rules on the true state | Stage 1 | Resolved, proposed |
| Q-11 | Do closed borders require deep diplomacy? Passage deals exist only there. | No: borders work in every mode, passage deals only in deep diplomacy | D-12 | Stage 3 | Resolved (D-12) |
| Q-12 | May settlers found on land held only by a foreign outpost tier (P-13)? | Yes, the city takes it / no | No, a border is a border (D-25) | Stage 2 | Resolved (D-25) |
| Q-13 | What does a city fall do to the victim's outposts and towers belonging to that city? | Only the city things change owner, buildings with their own claim stay | D-13 | Stage 2 | Resolved (D-13) |
| Q-14 | Extent of water claims | Full reach, as far as on land | D-14 | Stage 2 | Resolved (D-14) |
| Q-15 | Which tiles heal at the full rate? | (A) as today, the centre zone only; (B) the whole core | A (D-18) | Stage 4 | Resolved (D-18) |
| Q-16 | Aircraft, paratroopers, warships and landings | Aircraft blocked like troops or free overflight; warships as troops or boats | D-23: every unit, aircraft, ships and drops included, gets the war question | Stage 3 | Resolved (D-23) |
| Q-17 | Do border towers that fire at war have to be avoided? | Accept in general | D-15 | Stage 2 | Resolved (D-15) |
| Q-21 | Towers and fortresses that stand on the fallen city's own tiles after a city fall | They go to the taker (D-19) / they stay with the victim | To the taker | Stage 2 | Resolved (D-19) |
| Q-22 | Yield of the border outposts a scenario places at its start | - | Scenario work | - | Handed over (D-17) |
| Q-23 | Types, levels and gaps (mountains, water) of the border outposts of a scenario | - | Scenario work | - | Handed over (D-17) |
| Q-18 | A declaration of war under a passage deal | Expel the declarer's units first / they lose all action points / accept | Accept, it is betrayal (D-22) | Stage 3 | Resolved (D-22) |
| Q-19 | Lift the Europe plan rule "computer players are not touched"? | - | The AI is adapted as part of this work (D-16, 6.5) | Stage 2 | Resolved (D-16) |
| Q-20 | Redefine `borderViolation` (P-18) | Redefine / keep | Redefine, plus the new `borderTension` (D-22) | Stage 3 | Resolved (D-22) |
| Q-24 | What happens to the `guarantee` deal term now | Hide it (P-18) / rebind it to border tension | Rebind (D-24) | Stage 3 | Resolved (D-24) |
| Q-25 | Values of the two incidents: distance 2, at least 2 units, weight -4, fade 10 rounds, cooldown 8 rounds. Also: does breaking a `guarantee` give the victim a cause for war (today it does, through `borderViolation`, which no longer fires for it)? | Tune / yes or no | Play-test with the deep-diplomacy AI; cause for war: yes | Stage 3 | Open |

## 16. Implementation plan

Earliest start 2027. Nothing is scheduled. **Approval gate.** Nothing is built before an explicit "Go". `Not approved yet.`

### 16.1 Principles

1. **Rules go into the funnels that exist, so every caller inherits them:** `BuildRules.zoneError` (and `foundCity`, `buildAt`,
   `buildOnWater`, `trainUnit`) for building; `MovementRules`, `PathFinder`, `NavalRules.disembark` and the AirRules drop for
   crossing; `DiplomacyRules` and `DealRules` for incidents and deals. Human, AI, backend and autopilots then follow. The AI work is
   what bypasses them (6.5).
2. **One source of truth:** a pure, cached, never stored `Territory`. Everything else reads it.
3. **No flag (D-16):** every rule change ships with the AI changes it needs and is judged by duels. Rollback is a revert.
4. **Display first, then the smallest rule, then the big ones.** Stage 1 changes only the map. The healing tiers (stage 4) are the
   first rule that reads the territory: small, independent, and a safe first run of the process (baseline, re-baseline, duels).
5. **One reviewable theme per pull request.** Merged only on the user's word.

### 16.2 Stages

Recommended order: **1, 4, 2, 3** (stage 4 does not depend on stages 2 and 3).

| Stage | Scope | AI work in the same change | Exit criteria | Depends on |
|---|---|---|---|---|
| 1 | `Territory` (pure, cached) with tests; the map layer: tint, line, labels, tile card, layer switch. | None. | Territory matches the rule on test maps (cached equals fresh; without fog the view equals the truth). Rebuild at scenario size (thousands of buildings) is cheap enough, measured. Screenshots on desktop and phone. No rule, AI, checksum or save changes. | Step 0 |
| 4 | Healing tiers (D-18) in `HealingRules`. | None expected. | Table test; duels flat or better. First checksum re-baseline. | Stage 1 |
| 2 | Build and settle: no building or founding in foreign land (D-25), `BuildAt` limit, tower and fortress link (P-12), no training in foreign land (P-11), the `CityFall` change (D-13, D-19). | `expansion_module`, `hunt_module`, `settle_water`, `siege_module`, `front_builder`, `ai_memory`, `fort_memory` (6.5). | Unit tests for the rule table and the city fall cases. Duels before and after not worse beyond the noise band. No stalled AI. | Stage 1 |
| 3 | Crossing for every unit (D-23), pact block, peace lock, war prompt, expulsion, the passage deal (D-22), the incidents `borderTension` and `borderViolation`, `guarantee` rebound (D-24), UI for prompt, chip and labels. | `diplomacy_module`, `military_module`, `hunt_module`, `defence_module`, `ai_plan` reachability, `fleet_module`, `air_module`, `explore_module`, `deal_policy`, staging code, autopilots (6.5). | Illegal moves refused by every entry point (11.3). Duels not worse beyond the noise band; the rejected-command count per game does not rise. Checksums re-baselined. | Stage 2 |

The start buildings of scenarios are scenario work and not a stage of this concept (D-17). Europe fills its borders in the scenario
files (handover note) and needs no change here; it can land before or after any stage.

### 16.3 Slicing into pull requests

| # | Pull request | Stage | Size | Notes |
|---|---|---|---|---|
| 0 | Baseline numbers: duels, `determinism_check` (seeds 7, 11, 52, also `--fog`), `europe_sim` timings. Docs and analysis only. | - | S | The noise band of the duels is agreed here. |
| 1 | `Territory` and its unit tests, plus a benchmark. Not wired anywhere. | 1 | M | Property test: cached equals fresh. |
| 2 | The map layer (display only), with the live territory next to the static faction tables. | 1 | M | Screenshots. |
| 3 | Healing tiers. | 4 | S | First re-baseline. |
| 4 | Build and settle rules with the AI changes for sites. | 2 | M to L | The siege and front towers are the risk. |
| 5 | The `CityFall` change (D-13, D-19) with tests. | 2 | S to M | Own PR so the review can focus on `rules/city_fall.dart`. |
| 6 | Crossing core: movement, naval, air drop, pact, peace lock, war prompt, expulsion at round end and at the events, with the AI changes for war before march, reachability, fleet, air, explore. | 3 | L | The biggest AI change. |
| 7 | The passage deal (`DealTerms.passage`, JSON, deal builder chip) with the AI deal policy. | 3 | M | |
| 8 | The incidents `borderTension`, `borderViolation`, `guarantee` rebound, UI labels, with the AI staging and valuation changes. | 3 | M | |
| 9 | Tuning pass for Q-03 and Q-25 with play-test numbers. | 3 | M | |

Expulsion ships in PR 6 and not later: a unit can be stranded in enemy land as soon as peace follows a war.

### 16.4 Gates and process

- **Before any rule PR (PR 0):** record the baseline of the duels with fixed seeds, the determinism results and the Europe timings, and
  agree the noise band. Without it "not worse" cannot be judged.
- **Every rule PR:** duels before and after with the same seeds; determinism equal on two runs; checksums re-baselined where the rules
  changed (alpha, D-20); the rejected-command count and the `noPath` count per game must not rise; the PR text names the decisions
  it implements (D-xx) and the AI files it touches.
- **Coordination:** the project owner and the scenario AI work on the AI too (Europe plan). Before each AI change, check which AI
  branches are open and base on fresh main.
- **Before the Go:** agree the noise band, which AI branches are open, and the order 1, 4, 2, 3. The neural network is the project owner's own task
  and not a gate (D-26). PR 259 (this concept) should be merged so the concept is the baseline.

There is no feature flag (D-16). Rollback is a revert of the change; nothing about land is stored.

## 17. Test and validation plan

- Unit tests: tile ownership on small maps (tiers, ties, enclaves, water, list order), claim radii by level, the crossing matrix,
  the passage deal life cycle (including `EndDeal` and war: no expulsion at a declaration of war), expulsion cases, the two incidents (overstay at a passage end; border tension: yes for peace and pact, no for alliance, war and passage; cooldown), the healing table, found and build rules, the
  `BuildAt` limit, `DealTerms.passage` in every rebuild and in JSON.
- Cache: a cached result equals a fresh result; without fog the perceived view equals the truth; reuse across perceived lists.
- Determinism and replay: extend `tool/determinism_check.dart` (seeds 7, 11, 52; also `--fog`) and re-baseline it at the first rule stage;
  check that stranded units are expelled.
- Balance and AI: `tool/ai_duel.dart` and the tournaments; measure how much land is contested in AI self-play before the first rule stage
  (stage 1 data); tournaments before and after each rule stage.
- Performance: a scenario start with thousands of buildings, territory rebuild time, path finder timing (`tool/europe_sim.dart`), save size.
- UI: screenshots on desktop and phone for the territory layer, tile card, dialog and deal chip.
- Acceptance: a player can tell at a glance where the border is, and crossing, building and healing behave as in the
  matrix (image 8).

## 18. Review log

The raw report is in [`reviews/2026-12-20-independent-ai-review.md`](reviews/2026-12-20-independent-ai-review.md). The review
checked the first version of this concept against the code (read only). "Accepted" means the finding changed this document.
Rules that come from findings are **Proposed**, not Decided (section 9).

| Date | Reviewer | Scope | Finding | Resolution |
|---|---|---|---|---|
| 2026-12-20 | Independent AI review | Code claims 1-13 | Corrections to capturing (two paths, war only), city fall (home city belts), deals (deep only, 3-30 rounds, `EndDeal`), pact, border violation, healing, the cache, "older on a tie", the radius table beyond level 14, the Europe start totals, the farm cost, the verified Europe figures. | Accepted: section 2.1, 6.3, 11.4, appendix A. The deal facts were verified by us. |
| 2026-12-20 | Independent AI review | D1 claim algorithm | "Claims only unclaimed tiles" needs a history a stateless nearest-wins function cannot give. | Accepted as P-20 (list order), A-15, A-16, ADR-002. |
| 2026-12-20 | Independent AI review | D2 units inside foreign land | Stranded units cannot move. | Accepted as P-08, ADR-006, 6.2, 12.7. |
| 2026-12-20 | Independent AI review | D3 passage deal | Deep only, 3-30 rounds, `EndDeal` cuts all. | Accepted as P-09. Decided: D-12 (borders work in every mode, passage deals only in deep diplomacy). |
| 2026-12-20 | Independent AI review | D4 surprise attack under passage | Army walks in, then declares war. | Accepted as P-10; Q-18 needs a decision. |
| 2026-12-20 | Independent AI review | D5 enclave staging bases | A barracks in foreign land trains units. | Accepted as P-11. |
| 2026-12-20 | Independent AI review | D6 tower link and `BuildAt` | Outposts plus towers hop; `BuildAt` works from home. | Accepted as P-12 (replaces P-03). |
| 2026-12-20 | Independent AI review | D7 city-site denial | Two farms close a land bridge. | Accepted as P-13; Q-12 needs a decision. |
| 2026-12-20 | Independent AI review | D8 city fall wipes belts | Every building of the home city is demolished. | Decided: D-13 (nothing with its own claim is demolished); towers and fortresses inside the new core go to the taker (D-19, Q-21). |
| 2026-12-20 | Independent AI review | D9 Europe border sites | Types cannot be chosen offline, level 5 breaks the economy, mountains. | Accepted as P-14, then handed over: Europe is out of scope (D-17). |
| 2026-12-20 | Independent AI review | D10 water claims | Straits are closed for boats at peace. | Accepted as P-15, then overruled by D-14: water claims reach as far as land claims, straits can be closed. |
| 2026-12-20 | Independent AI review | D11 aircraft, landings, warships | Unspecified. | Accepted as P-16; Q-16 needs a decision. |
| 2026-12-20 | Independent AI review | D12 crossing mechanics | `MoveUnit` must not declare war. | Accepted as P-17, ADR-007; resolves the old Q-09. |
| 2026-12-20 | Independent AI review | D13 healing numbers | Absolute numbers ignore research, `minHeal`, plague; the whole-core 20 % is a buff. | Accepted as P-19, then refined by D-18 (three tiers). |
| 2026-12-20 | Independent AI review | D14 border violation and guarantee | Both become dead with closed borders. | Accepted as P-18; Q-20 needs a decision. |
| 2026-12-20 | Independent AI review | D15 Europe plan rule | Stages 3 and 5 need agent changes. | Accepted: C-03, 6.5. Decided: D-16, the AI is adapted as part of this work (Q-19). |
| 2026-12-20 | Independent AI review | Missing pieces 1-13 | Claim spec, flag, entry points, cache keys, `DealTerms.passage`, expulsion, fog, staging, tests. | Accepted, except the flag (D-16): sections 6.2, 11.2 to 11.4, 16, 17. |
| 2026-12-20 | Independent AI review | Checked and found fine | Radius arithmetic, Europe figures, `CityArea` rules, path finder statement, fall by damage, raster unused by rules, 36 nations at peace, stateless derivation compatible with the recorder, tower range 5. | No action. |

## 19. History

| Date | Change |
|---|---|
| 2026-12-20 | **D-26:** the neural network is the project owner's task and not part of this plan. |
| 2026-12-20 | Plan completed: AI module list (6.5), interaction with the scenario engine (11.6), stages with order 1, 4, 2, 3, PR slicing with sizes, gates (16). |
| 2026-12-20 | **D-25:** Q-12 no (a border is a border, P-13 superseded), Q-06 no special rule, Q-08 no shared healing. Only Q-03 and Q-25 (tuning) stay open. |
| 2026-12-20 | **D-24:** the `guarantee` deal term is kept and rebound to border tension (Q-24 resolved); Q-25 also asks whether a breach is a cause for war; Q-08 notes that allies already share sight. |
| 2026-12-20 | **D-22:** betrayal under a passage is accepted (Q-18, P-10 superseded); `borderViolation` redefined and the new incident `borderTension` added (Q-20); Q-24 and Q-25 opened. **D-23:** every unit gets the war question at peace, the two crossing classes of D-21 are gone (Q-04, Q-16). Images 2 and 8 updated again. |
| 2026-12-20 | **D-21 crossing classes (Q-04, Q-16 resolved):** the border is closed to every unit; troops, combat aircraft and drops can cross by declaring war, everything else (scouts, transports, all ships) is blocked; stealth aircraft named as a future third class. Images 2 and 8 updated; image 8 also lost the stale Europe stage and the "AI untouched" note (D-16, D-17). |
| 2026-12-20 | Handover note for the scenario work added: [`../europe_borders/ConceptEuropeBorders.md`](../europe_borders/ConceptEuropeBorders.md) (numbers, alternatives, open questions of the Europe start borders, with its own analysis script for grouped realms). |
| 2026-12-20 | **D-19** towers and fortresses inside the city core go to the conqueror (Q-21 resolved). **D-20** alpha: old saves and recordings may be discarded; the save and migration special cases are removed from constraints, requirements, impact, ADR-008 and tests. Image 6 updated. |
| 2026-12-20 | **Healing decided (D-18):** three tiers 20 % next to the city centre, 10 % on the rest of the core, 5 % on other own land; Q-15 resolved. Images 4 and 8 updated. |
| 2026-12-20 | Decisions on Q-11, Q-13 and Q-14 recorded (D-12 to D-14); Q-15 explained and still open. **D-16: no on/off switch, one implementation for every game, mode and scenario** (supersedes ADR-005 and P-22; ADR-008 added). **D-17: Europe and scenario start buildings are out of scope** (Europe-specific rows handed over). Stages, constraints, impact, risks and tests rewritten without the flag. Images 6 and 7 updated. |
| 2026-12-20 | Review incorporated: corrected facts in 2.1, resolution order (P-20), expulsion (P-08), deal limits (P-09), tower link and `BuildAt` (P-12), Europe border towers (P-14), healing formula (P-19), entry points, cache and test notes, new open questions Q-11 to Q-20. Images 3, 4, 5, 6, 7, 8 and 10 updated. Raw review report added. |
| 2026-12-20 | Document created from the design conversation of 2026-12-19/20: all decisions, alternatives, numbers and mockups. Template `concept_template.md` added. |

## 20. References

- Code (relative to `packages/game_core/lib/src/`): `rules/city_area.dart`, `rules/city_growth.dart`, `rules/city_fall.dart`,
  `rules/build_rules.dart`, `rules/healing_rules.dart`, `rules/combat_rules.dart`, `rules/path_finder.dart`,
  `rules/movement_rules.dart`, `rules/diplomacy_rules.dart`, `rules/diplomacy_deals.dart`, `rules/fog_of_war.dart`,
  `rules/economy_rules.dart`, `rules/engineering_rules.dart`, `rules/training_rules.dart`, `rules/naval_rules.dart`,
  `models/game/deal.dart`, `models/game/diplomacy.dart`, `models/game/game_setup.dart`, `models/game/game_state.dart`,
  `models/game/fog_memory.dart`, `models/buildings/building.dart`, `game_world` `maps/europe/europe_raster.dart`, `maps/europe/europe_data.dart`,
  `commands/command_codec.dart`, `scenario/` (the scenario kit), `agents/rule_based/deal_policy.dart`.
- UI: `flutter_app/lib/ui3d/render/city_zones.dart`, `flutter_app/lib/ui3d/render/world_image.dart`,
  `flutter_app/lib/ui3d/hud/nation_view.dart`, `flutter_app/lib/ui3d/hud/deal_builder.dart`, `flutter_app/lib/widgets/mini_map.dart`.
- Docs: [`docs/scenario-europe-plan.md`](../../scenario-europe-plan.md), [`docs/city-fall.md`](../../city-fall.md),
  [`docs/tower-breach.md`](../../tower-breach.md), [`STATUS_BUILDING_LEVELS.md`](../../../STATUS_BUILDING_LEVELS.md), [`STATUS.md`](../../../STATUS.md).
- Europe handover note: [`../europe_borders/ConceptEuropeBorders.md`](../europe_borders/ConceptEuropeBorders.md).
- Analysis: [`analysis/europe_border_analysis.py`](analysis/europe_border_analysis.py). Review: [`reviews/2026-12-20-independent-ai-review.md`](reviews/2026-12-20-independent-ai-review.md).

## 21. Appendix

### A. Europe numbers (background only)

Not a decision of this concept (D-17): data for the scenario work. Computed with
[`analysis/europe_border_analysis.py`](analysis/europe_border_analysis.py) from `europe_data.dart` (36 nations, 592 x 517 raster,
103,838 national land tiles, 153 free land tiles; the raster has 306,000 cells including sea).

- Start cities (level 3 = radius 6, capital level 5 = radius 7) claim **17.3 %** of the national land on their own
  and 19.1 % when the nearest city wins across borders. Germany 13 %, France 8 %, Turkey 5 %, Belgium 80 %, Slovenia 89 %.
- Border tiles: 4,638 on land borders, 10,430 with the coast (5,860 coast tiles). 320 land-border tiles lie in mountain ranges
  and 415 carry river or lake water (review).
- Buildings needed to claim every border tile without a gap (greedy set cover; the review got 1,349 for radius 2 and 748 for
  radius 4, which matches within the variance of the greedy choice):

| Radius | Land borders, all Europe | per nation (median) | Land + coast, all Europe | per nation (median) |
|---|---|---|---|---|
| 2 | 1,324 | 34 | 2,874 | 53 |
| 4 (fortress) | 747 | 19 | 1,563 | 29 |
| 6 (city at level 3) | 527 | 14 | 1,081 | 21 |

- Today about 2,100 buildings in the Europe 2020 start: 36 nations x (1 capital + 5 to 8 cities) x about 8 buildings (centre, 2 to 3
  housing, 2 farms, 2 camps, 1 mine).
- A radius-2 claim reaches 2 tiles into the neighbour's raster country, so borders drift off the raster lines wherever only one
  side has a building.

### B. How the mockups were made

- Base: a real screenshot of the main map (image 0), 2000 x 1227 px. The tile grid was measured from the river corners:
  2:1 isometric tiles, half width about 12.73 px, half height about 6.43 px.
- A Manhattan diamond in tile space appears as an axis-aligned 2:1 rectangle on screen (the dashed zone lines in
  `02a-founding-rings-and-sites-3d-desktop.png` show the same). Territory shapes are therefore boxy. The mockups
  round them for display only (a blur and threshold of the tile mask); the rule itself is on tiles.
- City positions, owners and levels in the mockups were read from the sprites and are approximate. The territory was
  computed with the nearest-city / lower-tier rule on that grid (the first version of the mockups did not yet use the order
  of P-20; the pictures are illustrations). Counts in the images (61 tiles flipped, 24 freed, 13 tiles for a level 5 farm, 17 %,
  19 %, 26 %) come from that computation.
- Image 3 is the real deal dialog with one chip painted in. Image 7's left panel and the percentages are computed
  from the real Europe data; the ring is a greedy cover with radius-2 buildings. All other UI was drawn in HTML to match
  the look of the real screens.
- The image generator scripts were throwaway and are not kept. The analysis script for the Europe numbers is kept.

### C. Conversation timeline (what was discussed, in order)

1. We observed that cities and units exist but there are no real borders ("my land, here the enemy land begins").
   Idea: a tower makes 2 tiles around it mine, a city about 10. Context: the Europe scenario should give every nation
   a rough territory, and the same wish holds for the central free game.
2. The code was analysed: city cores and countryside, the nation raster used only for colours, the `borderViolation`
   incident, peace without spatial meaning. Proposal: a derived territory layer, a stage plan, and the point that
   crossing, building and healing must be tied to it.
3. Mockups on real screenshots were requested to imagine the consequences. Ten mockups and a rule matrix were made.
4. Rules: crossing a border means war; alliance may cross; in a pact one cannot cross unless both trade a mutual
   right of passage for 10 rounds. Healing in own territory, lower than in a city, as its own layer.
5. How territory is defined, which building gives how many tiles and how to expand: sources with radii, nearest source
   wins, the table in 6.3, the five ways to grow.
6. Mines, lumber camps and farms claim land on free land for cheap expansion, and farms claim too (easy to capture).
   Proposal: radius by level 1/2/3.
7. Healing: the simplest rule was chosen, every own land heals.
8. Civilians and boats may not cross without passage right or alliance. Consequence: claims include coastal water.
9. A "base land" idea for Europe (the nation raster as the weakest claim) was explained with numbers (start cities
   claim 17 %). It was rejected: buildings must set the borders, the nations get more buildings. What that means was
   computed (appendix A). Coast and performance are a later topic.
10. An independent AI review of the concept was requested, and a documentation structure (this folder, the template,
    English only). The first version of the concept and the template were merged first.
11. A concept written earlier for the scenario engine (version 6.4 in its title, open pull request) was named as the
    counter-example: too thin and chaotic (decisions, questions to the author, reviews and map chapters interleaved).
    The template got fixed places for each kind of content and an "orderly concepts" checklist.
12. The review findings were incorporated in a follow-up change: corrected facts, a fixed resolution order, an expulsion
    rule, limits of the deal system, level-1 border towers for Europe, a healing formula and ten new decisions to take
    (Q-11 to Q-20).
13. First answers to those questions: closed borders work in every diplomacy mode (passage deals only in deep diplomacy);
    a city fall changes only the city things and leaves outposts, towers and fortresses with their owner; water claims reach
    as far as land claims; towers that fire are accepted in general. The healing question was asked back (what is the core,
    how is it today) and is explained in 6.2. It was then decided: three healing tiers, 20 % next to the city centre as today,
    10 % on the rest of the core, 5 % on other own land (D-18).
15. Towers and fortresses inside the city core go to the conqueror at a city fall (D-19). The game is in alpha, so old saves and
    recordings may be discarded and nothing is done for them (D-20).
14. Two scope corrections: there is no on/off switch (every game, mode and scenario gets the same implementation, D-16), and
    Europe is not part of this concept (the scenario work decides how a scenario sets its initial borders, D-17). The Europe
    extensions that had been drafted (a second scenario, radius 1 to 4, outposts as border fill) were taken out again.
