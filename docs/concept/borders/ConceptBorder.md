# Concept: Territory and Borders

> **DRAFT**: this is a concept, not a specification. Nothing described here is implemented.
> **Implementation is unclear. Earliest start: 2027.** Numbers marked *(proposal)* are starting points for tuning.
> **Review findings are not yet incorporated** (see section 18): a review of the whole concept against the code was done
> and its findings are handled in a separate follow-up change. Until then, details about capturing, deals, healing and
> city fall in sections 2.1 and 6 are not fully verified.

| | |
|---|---|
| **Status** | Draft |
| **Created** | 2026-12-20 |
| **Last updated** | 2026-12-20 |
| **Implementation** | Not planned. Unclear. Earliest 2027. |
| **Scope** | Free game and Europe scenario (`packages/game_core`, `flutter_app`; the backend only through replay/command compatibility) |
| **Related** | [`docs/scenario-europe-plan.md`](../../scenario-europe-plan.md), [`docs/city-fall.md`](../../city-fall.md), [`STATUS_BUILDING_LEVELS.md`](../../../STATUS_BUILDING_LEVELS.md), [`concept_template.md`](../concept_template.md) |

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
begins. This concept adds a **territory layer**: every building is a *source* with a radius, a tile belongs to
the nearest source that reaches it, and the result is **derived from the buildings, never stored**, exactly like
the city cores in `CityArea` today. Cities claim their core plus the existing countryside (core radius + 3),
towers and fortresses claim land at the own edge, and mines, lumber camps and farms claim a small area on free
land so that the territory can be expanded cheaply and lost just as cheaply.

Borders get rules: crossing a border with troops means war, an alliance opens the border, a non-aggression pact
blocks it, and a mutual 10-round **right of passage** (a new lasting deal term) opens it for everybody. Civilians
and boats follow the same rule. Nobody builds in foreign territory. Every own land heals 10 % per round (a city 20 %).

The Europe scenario uses the same mechanism without a special base layer: the 36 nations get more buildings at
the start so that their buildings set their borders. The work is staged so that the first two stages do not change
how the computer players behave.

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

Facts checked in the code on 2026-12-20 (paths relative to `packages/game_core/lib/src/`).

| Piece | Where | What it does today |
|---|---|---|
| City core | `rules/city_area.dart` (`CityArea`) | Manhattan diamond around each city, radius `CityGrowth.radiusFor(level)` (2 up to level 2, 3 for 3-4, then +1 per 2 levels up to 10, +1 per 4 after, max 20), filled up to `minSitesFor`. The nearer city wins a tile, the older one on a tie. Derived from the buildings and the map, never saved, cached per building list (identity based, plus a small ring of earlier areas). Rules: nobody builds in a foreign core, `cityOnly` buildings need an own core, `outsideOnly` buildings (farm, fortress, airfield) not on a core, a settler cannot found a city in any core (`rules/build_rules.dart`, `zoneError`, `foundCity`). |
| Countryside | `rules/city_area.dart` (`countrysideReach = 3`) | Reach beyond the core radius. Only a yield bonus for farms, camps and mines (+5 % per city level above 1, cap 20 %). Not ownership. Drawn dashed in `flutter_app/lib/ui3d/render/city_zones.dart`, and only while a builder or city is selected. |
| Nation raster | `models/map/europe_raster.dart`, `europe_world.dart` | Which country a tile belongs to (`nationIndexAt`). Used for colours and borders in the overview and the minimap and for the start. No rule uses it. |
| Border violation | `rules/diplomacy_rules.dart` (`_deepRound`, `borderReach = 5`, `borderTroops = 2`) | Only in deep diplomacy: at least 2 combat units within 5 tiles of a foreign city at peace or in a pact create an incident. |
| Movement at peace | `rules/path_finder.dart` | At peace, in a pact or allied, units walk anywhere. Only foreign buildings keep them out. |
| Deals | `models/game/deal.dart` (`DealTerms`) | Lasting terms `tradeGive/tradeGet`, `sight` and `guarantee` (both keep troops off the land of the other's cities), each for `rounds` rounds. |
| Healing | `rules/healing_rules.dart` | 20 % of the maximum health per round, only in or right next to (Manhattan distance 1) an own city centre, or for combat units a barracks. A quarter of that (5 %) anywhere else, only with the "heals anywhere" research. |
| Capturing | `rules/combat_rules.dart` | Towers, fortresses, flak towers and cities fall by damage and are taken over in breach (`fallsByDamage`). Every other building is taken over directly by a melee unit (`captureBuilding` changes the owner). The exact command path is part of the review (section 18). |
| City fall | `rules/city_fall.dart`, [`docs/city-fall.md`](../../city-fall.md) | Level halves, buildings outside the new smaller core are demolished, buildings inside go to the taker. |
| Europe start | `services/controlService/europe_start_service.dart` | 36 nations, each with its capital (level 5) and 5 to 8 more cities (level 3), housing, and farms, lumber camps and mines in the countryside. |
| Building levels | `models/buildings/building.dart` (`maxBuildingLevels`) | Mine, farm and lumber camp have no level cap. Airfield (cap 10) already has a per-building radius that grows with the level and leaves with the building ([`STATUS_BUILDING_LEVELS.md`](../../../STATUS_BUILDING_LEVELS.md)). |

### 2.2 Problem

- On the map you cannot see where your land ends. The main map shows owner colours only on small building sprites
  and unit banners (see [image 0](images/00-source-main-map-real-screenshot.webp)). The only zone drawing is a dashed
  line that appears while a builder is selected.
- Peace has no spatial meaning: an army can stand in the core of a city at peace. War has no spatial meaning either.
- Nothing prevents building a tower, mine or wall directly in front of an enemy city, outside its core.
- The Europe scenario starts with real country shapes, but they exist only as colours. A neighbour could settle
  anywhere inside another nation.
- The wish: every nation has a rough territory from the start, and the same holds for the central free game, so this
  is a general topic and not only a scenario feature.

### 2.3 Why now

The Europe scenario is being built (36 nations) and needs nations with land. The free game feels "borderless" in
long games with 200 to 300 units per side. Wars are decided by stand-offs ([`STATUS.md`](../../../STATUS.md)); land,
supply and healing rules give them geography. The concept is written now so that the decisions are not lost, the
implementation is not scheduled.

## 3. Goals, non-goals, constraints and principles

**Goals**

- A clear notion of "my land", "unclaimed land" and "foreign land" that the player can see and the rules can use.
- One mechanism for the free game and for the Europe scenario.
- Borders that matter in play: crossing, building, settling and healing depend on whose land it is.
- Cheap expansion (farms, mines, camps) that is just as cheap to lose, and conquest that moves land.
- Derived data only: no new stored state, no save migration, replays stay valid.
- A staged delivery where the first stages do not change AI behaviour or checksums.

**Non-goals**

- No base land layer, no per-tile purchase or painting of land, no culture or influence points that grow per round.
- No hex geometry and no change of the Manhattan metric that `CityArea` uses.
- No change of the diplomacy model (war, peace, pact, alliance) beyond the new deal term.
- No new building type in the first version (a light "border post" is an open option, section 10).
- No fog-of-war redesign (borders only follow the existing vision and memory).
- No supply or food-upkeep system (the healing difference is the gentle form of supply).

**Hard constraints**

| ID | Constraint | Source |
|---|---|---|
| C-01 | Territory is a pure function of the buildings, the map and terrain events. Nothing about it is saved. | ADR-001 |
| C-02 | Games and saves without the feature behave and checksum exactly as today. | Repository practice (`determinism_check`), ADR-005 |
| C-03 | The computer players are not changed in stages 1 and 2. | [`docs/scenario-europe-plan.md`](../../scenario-europe-plan.md) |
| C-04 | Integer arithmetic only, web-safe keys as in `CityArea._key`. | Web build, `city_area.dart` |
| C-05 | The Manhattan metric of `CityArea` stays. | D-01 |
| C-06 | Nothing is built before an explicit Go (section 16). | Working agreement |

**Guiding principles**

1. **One mechanism.** The free game and Europe use the same territory rules. Only the start data differs.
2. **Land follows buildings.** Whoever holds a building holds its claim. Capture, destruction and demotion move land.
3. **Rules enforce, the UI asks.** The AI, replays and the backend never go through dialogs, so the rule layer refuses
   illegal moves and the UI only explains them.
4. **Cheap to gain, cheap to lose.** Small sources are cheap and easy to capture. Big sources are expensive and held.
5. **Same rule for everyone.** Civilians, boats and troops follow one crossing rule, owners and AI included.

## 4. Requirements

| ID | Requirement | Priority | Source |
|---|---|---|---|
| R-01 | A tile has at most one territory owner, derived from the buildings and the map alone. | MUST | D-01, ADR-001 |
| R-02 | Sources and radii follow the table in 6.3. The radius belongs to the building and grows with its level where stated. | MUST | D-06 |
| R-03 | The nearest source that reaches a tile wins, the older on a tie. Tiers: city, then fortress and tower, then outposts and harbour. | MUST | ADR-002 |
| R-04 | Towers and fortresses only claim unclaimed tiles and must touch own territory when built. Outposts only claim unclaimed tiles and need no link. | MUST | D-06, P-03 |
| R-05 | A building's own tile always belongs to its owner, even inside foreign territory. | MUST | P-04 |
| R-06 | Claims include water tiles in reach (coastal water). | MUST | D-08 |
| R-07 | A captured building changes its claim to the new owner at once. A destroyed building takes its claim along. | MUST | D-06 |
| R-08 | Nobody builds or founds a city in foreign territory. | MUST | D-01 |
| R-09 | Crossing rules: troops at peace: confirmation, then war. Pact: blocked. Alliance and war: free. Civilians and boats: blocked at peace and in a pact. | MUST | D-02, D-03, D-04, D-08 |
| R-10 | A right of passage is a lasting deal term: mutual, 10 rounds, excludes the border guarantee. | MUST | D-04 |
| R-11 | Healing: 20 % in the core, 10 % in every other own land, 0 % elsewhere (5 % with the existing research). | MUST | D-05, D-07 |
| R-12 | The map shows territory (tint, border line, owner and status), a tile info card and a crossing dialog. | MUST | D-01 |
| R-13 | The Europe start gets border buildings so that the nations' buildings set the borders. | SHOULD | D-09 |
| R-14 | A `GameSetup` switch keeps existing games and tuned AI modes unchanged. | SHOULD | ADR-005 |

| ID | Non-functional requirement | Priority |
|---|---|---|
| N-01 | Pure function of (buildings, map, terrain events). Deterministic on all platforms including the web build. | MUST |
| N-02 | Integer arithmetic only. Keys as in `CityArea._key`. | MUST |
| N-03 | Recomputed only when the set of sources changes (position, owner, type, level), cached like `CityArea`. | MUST |
| N-04 | Works with 3,000 sources and the 592 x 517 Europe map without a visible frame drop. | SHOULD |
| N-05 | Old saves load unchanged. Replays and `determinism_check` checksums stay identical while the feature is off. | MUST |

## 5. Glossary

| Term | Meaning |
|---|---|
| Source | A building that claims land: city, fortress, tower, harbour, mine, lumber camp, farm. |
| Claim | The set of tiles within a source's radius (Manhattan distance). |
| Territory | The tiles a player owns after all claims are resolved. |
| Core | The city tiles of `CityArea`. Always inside the territory of its city. |
| Countryside | Core radius + 3. Becomes the city's claim. |
| Outpost | Mine, lumber camp or farm (and the harbour) acting as a small source on free land. |
| Unclaimed land | Land and water that no source reaches. |
| Foreign territory | Territory of another player. |
| Enclave | A tile or small area of one owner inside the territory of another. |
| Right of passage | A mutual lasting deal: both sides may cross each other's borders for N rounds. |
| Tier | Priority class of a source: city, then fortress and tower, then outposts. |
| Base land | Rejected idea: an invisible nation raster under all buildings (section 10, A-02). |
| Border ring | The generated buildings that close a nation's border at the Europe start. |

## 6. The concept

### 6.1 Overview

Three nested layers, each with its own rules (D-01):

1. **City core:** the city tiles of `CityArea`, unchanged. City-only buildings, full healing.
2. **Territory:** everything claimed by an own source. Outside-core buildings, 10 % healing, crossing rules.
3. **World:** unclaimed land and water, and foreign territory.

The territory of a player is the union of the claims of its sources after resolution. It is never stored.

### 6.2 Rules

**Deriving the owner of a tile**

1. Collect all sources with their radius. A source claims a tile if the Manhattan distance is at most the radius.
   Claims include water tiles.
2. Tier 1: among the cities that reach the tile the nearest wins (the older city on a tie).
3. If no city reaches it, tier 2: fortresses and towers, nearest first.
4. If still none, tier 3: outposts (mine, lumber camp, farm) and harbours, nearest first.
5. A building's own tile always belongs to its owner (an enclave if it lies in foreign territory).
6. A tower or fortress only counts as a source if, when built, it touched own territory (tile adjacent or inside).
   Outposts need no link.

**Growing and losing land.** Found a city on unclaimed land (+61 tiles at once), level a city up (the core radius
grows at levels 3, 5, 7, 9, 11 ...), build a tower or fortress at the own edge, build outposts, or conquer. Land is
lost when a source is destroyed, captured or demoted. A captured city halves its level (`CityFall`), so its radius
shrinks: tiles beyond the new radius become unclaimed (mockup 6: 61 tiles flip to the taker, 24 become free).

**Building and settling.** Nobody builds in foreign territory (like in a foreign core today, only larger). A
settler founds cities on unclaimed land or own territory, never in foreign territory. A building that ends up in
foreign territory because a city grew over it stays and works (like `CityArea.isLegacy` today).

**Crossing a border**

| Land of | Troops | Civilians and boats |
|---|---|---|
| You, unclaimed land | free | free |
| Ally | free | free |
| Rival at war | free (their towers fire) | free |
| Rival at peace | confirmation, then war is declared | blocked, no war prompt |
| Rival in a pact | blocked (a pact cannot be broken) | blocked |
| Right of passage active | free | free |

**Right of passage.** A fourth lasting term in `DealTerms` (`passage`, running `rounds` rounds, default 10).
Mutual like `sight`. Excludes `guarantee`. Proposal for the end: a warning 2 rounds before, then units inside walk back
to the border automatically (no war by accident).

**Healing** (replaces the single 20 % / 5 % rule): the core and tiles next to an own city centre or a barracks heal 20 %,
every other own land 10 %, unclaimed land 0 % (5 % with the existing research), foreign land 0 %. Outposts count as own
land. Accepted side effect (D-07): a farm chain along a front is a cheap healing corridor, but it is easy to capture.

### 6.3 Numbers and tuning values

Manhattan radius `r`, tiles in a claim: `2r^2 + 2r + 1`.

| Source | Radius | Tiles |
|---|---|---|
| City, core radius + 3: level 1-2 / 3-4 / 5-6 / 7-8 / 9-10 / 11-14 | 5 / 6 / 7 / 8 / 9 / 10 | 61 / 85 / 113 / 145 / 181 / 221 |
| Fortress | 4 | 41 |
| Defensive tower | 2, +1 at level 5, +1 at level 10 (max 4) *(proposal)* | 13 to 41 |
| Harbour | 2 | 13 |
| Mine, lumber camp, farm: level 1-4 / 5-9 / 10 and up (cap) *(proposal)* | 1 / 2 / 3 | 5 / 13 / 25 |
| Barracks, warehouse, wall, housing, library, ... | none | none |

| Healing | Per round |
|---|---|
| City core and next to a city centre or barracks | 20 % (today) |
| Other own land | 10 % *(proposal)* |
| Unclaimed land | 0 % (5 % with the research, today) |
| Foreign land | 0 % |

### 6.4 User interface and interaction

- Territory tinted in the owner's colour, a stronger band and a line at the edge. Coasts get no line. Names with the
  diplomatic status. A layer switch under the globe button (default on). See images 1 and 4.
- A tile info card says whose land it is and what applies to the player there (images 2 and 4).
- A crossing dialog for troops: "Crossing the border means war", with "Declare war and march", "Propose right of
  passage" and "Cancel" (image 2).
- "Right of passage" appears as a chip under "Lasting terms" in the deal builder (image 3).
- Build preview for towers and fortresses shows the claim ring and the new tiles (image 5).
- The round report states land won and lost after a conquest (image 6).
- Fog of war: foreign territory is only shown where it has been seen (`FogMemory`).

### 6.5 Computer players and AI behaviour

Stages 1 and 2 do not change the AI. From stage 3 the AI must: declare war before marching into foreign territory,
never route civilians, settlers, workers or boats through foreign territory, and answer and make passage deals. The
worker autopilot must skip targets behind foreign land. The Europe plan rule "the computer players are not touched"
must be relaxed explicitly for this concept.

### 6.6 Special cases and edge cases

- A source is lost while units stand on its land: the tile becomes unclaimed or changes owner. Units stay.
- Peace is made while troops stand inside foreign territory: they get a grace period, then walk back (to be defined).
- A passage deal ends with units inside: see 6.2.
- Allied territory: free passage, no healing, no building.
- Terrain events (floods) change water tiles: claims use the base tile like `CityArea._tile` does.
- A nation is eliminated: its buildings are gone or captured, so its land is too.

### 6.7 Comparison matrix

| | Today | With this concept |
|---|---|---|
| Where is my land | Only the city cores, visible while a builder is selected | The union of all claims, always visible (layer switch) |
| What is foreign land | Nothing | Territory of another player, with owner and diplomatic status |
| Peace | Units walk anywhere | Troops: crossing asks and means war. Civilians and boats blocked. Pact blocked. |
| Alliance | Units walk anywhere | Open |
| Building near an enemy city | Allowed outside its core | Not allowed in foreign territory |
| Healing | 20 % next to a city or barracks, 5 % with research | 20 % next to a city or barracks, 10 % in every other own land |
| Cheap expansion | None | Farms, mines, camps and towers claim land |
| Capturing a farm | Changes the owner of the building | The owner and its land change |
| Capturing a city | Level halves, buildings outside the new core demolished | The same, and its land flips |
| Europe nations | Colours only | Real borders set by buildings |
| Border violation | Hidden incident in deep diplomacy | Replaced by the crossing rule |

### 6.8 Future scope (named, not forgotten)

- Coast and sea claims for the Europe border ring (D-10).
- A light "border post" building without combat (A-09).
- Supply and attrition outside own land (A-14).
- Land as a score or victory input.
- Ceding or trading land by deal.
- Shared vision or healing between allies (Q-08).
- Territorial waters with "innocent passage" for boats.

### 6.9 How to extend it later

- **A new source type** (for example a new building): add a row to the radius table in 6.3, choose its tier, add it to
  the list of sources, add a test vector. No other rule changes.
- **A new relationship rule** (for example a trade agreement that opens a border): add a row to the crossing table in
  6.2 and to the rule matrix (image 8), and one case in the crossing function.
- **A new scenario** (a new map with nations): generate its start buildings with a tool like the Europe analysis
  script, put them in the scenario data. No territory code changes.

## 7. Visuals: mockups and screenshots

All mockups were composed in the design conversation on top of real screenshots. They are illustrations of the
rules, not game output. Method and caveats are in appendix B. The images carry the label "MOCKUP".

| # | Image | What it shows | Based on |
|---|---|---|---|
| 0 | [`00-source-main-map-real-screenshot.webp`](images/00-source-main-map-real-screenshot.webp) | The real main map today. No territory visible. | real screenshot |
| 1 | [`01-main-map-territory.png`](images/01-main-map-territory.png) | The same map with territory, border lines, status labels, a layer switch and a legend. | image 0 + computed territory |
| 2 | [`02-border-crossing-war-vs-peace.png`](images/02-border-crossing-war-vs-peace.png) | Crossing a border at war (free, warning, info card) and at peace (dialog: crossing means war, or ask for passage). | image 0 |
| 3 | [`03-right-of-passage-deal.png`](images/03-right-of-passage-deal.png) | The real deal dialog with a new "Right of passage" chip, rules and the end-of-deal timeline. | `docs/pr-screenshots/03-deal-builder-relative-cap.png` |
| 4 | [`04-layers-and-healing.png`](images/04-layers-and-healing.png) | City core, own territory, unclaimed and foreign land with the healing value of each. | image 0 |
| 5 | [`05-building-and-expanding.png`](images/05-building-and-expanding.png) | A tower claims 2 tiles at the edge, the claim table and the ways to grow. | image 0 |
| 6 | [`06-conquest-flips-land.png`](images/06-conquest-flips-land.png) | A captured city flips 61 tiles, 24 become free; info card and round report. | image 0, style of `docs/pr-screenshots/buildings-fall-ui/` |
| 7 | [`07-europe-start-border-ring.png`](images/07-europe-start-border-ring.png) | Europe at the start: start cities alone claim 19 %; plus a computed border ring. | `docs/pr-screenshots/europe/europe_map.png`, `analysis/europe_border_analysis.py` |
| 8 | [`08-rule-matrix.png`](images/08-rule-matrix.png) | Whose land, what is allowed, how much heals, how land changes hands. | - |
| 9 | [`09-outposts-by-level.png`](images/09-outposts-by-level.png) | Lumber camps, a mine and a farm as outposts at level 1-4 and at higher levels. | image 0 |
| 10 | [`10-capture-of-outposts.png`](images/10-capture-of-outposts.png) | A melee unit takes a farm and its land changes owner. | image 0 |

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
| What reviewers found and what was done | 18 |
| What changed in this document and when | 19 |

## 9. Design decisions

Dates are the day of the design conversation, which ran across 2026-12-19 and 2026-12-20. **Decided** means it was
explicitly confirmed. **Proposed** means it was suggested in the conversation and not objected to, but not explicitly
confirmed.

| ID | Date | Decision | Rationale | Status |
|---|---|---|---|---|
| D-01 | 2026-12-19 | Territory comes from buildings and is its own layer next to the city core. Layers have their own rules (building, healing). First idea: a tower claims 2 tiles around it, a city about 10, scaling with level. | Same principle as "city-only" buildings. Borders become visible and rule-relevant. | Decided |
| D-02 | 2026-12-19 | Crossing a border means war. | Gives peace and war a spatial meaning. | Decided |
| D-03 | 2026-12-19 | In an alliance one may cross freely. | Allies are not enemies. | Decided |
| D-04 | 2026-12-19 | During a non-aggression pact one cannot cross, except through a trade: a mutual right of passage for 10 rounds. | A pact cannot be broken, so a deal is the only legal way. | Decided |
| D-05 | 2026-12-19 | Healing in own territory to a degree, lower than in a city. Territory is its own layer for this. | Home advantage, supply light. | Decided |
| D-06 | 2026-12-19 | Mine, lumber camp and farm claim land around them on free land. | Cheap expansion is intended. They are easy to capture, so land is cheap to lose. | Decided |
| D-07 | 2026-12-20 | Every own land heals (10 %), outposts included. No special rule for outposts. | Simpler. The healing corridor of a farm chain is accepted. | Decided |
| D-08 | 2026-12-20 | Civilians and boats may not cross a border without a right of passage or an alliance. | Same rule for everyone. Implies that claims include coastal water. | Decided |
| D-09 | 2026-12-20 | No base land in Europe. Buildings alone set the borders. The nations get more buildings at the start. | One rule for both modes. | Decided |
| D-10 | 2026-12-20 | Coast and sea claims for the Europe start are a later topic. Land borders first. | Scope. | Decided |
| D-11 | 2026-12-20 | Concepts are documented in `docs/concept/<topic>/Concept<Topic>.md` from a common template. | One structure for all concepts. | Decided |
| P-01 | 2026-12-19 | Owner of a tile: nearest reaching source wins, tiers city > fortress and tower > outposts. | Same rule as `CityArea` ("the nearer city wins"). | Proposed |
| P-02 | 2026-12-19 | City claim = core radius + 3 (the existing countryside). Table in 6.3. | Reuses an existing number. A fixed 10 would leave no free land at start distance "near" (10) or city spacing 9-16. | Proposed |
| P-03 | 2026-12-19 | Towers and fortresses must touch own territory and claim only unclaimed tiles. | Prevents claim chains through enemy land and border creeping. | Proposed |
| P-04 | 2026-12-19 | A building's own tile always belongs to its owner. | A captured farm stays an enclave. Nothing is demolished. | Proposed |
| P-05 | 2026-12-19 | Outposts need no link to own land, are the weakest tier, and their radius grows with the level (1/2/3). | Pioneers on free land. Cap because farms, mines and camps have no level cap. | Proposed |
| P-06 | 2026-12-20 | Right of passage: warning 2 rounds before the end, then units walk back. Crossing at peace asks for confirmation first. | No war by accident. | Proposed |
| P-07 | 2026-12-20 | The Europe border ring is generated offline into the Europe data, type by terrain, level 5. | Deterministic, reviewable, like the existing city sites. | Proposed |

## 10. Alternatives considered

| ID | Alternative | Why it was considered | Why it was not chosen |
|---|---|---|---|
| A-01 | Owner by strongest influence (`radius - distance`) instead of the nearest source. | First prototype of the mockups. Lets big cities win more. | `CityArea` already uses "the nearer wins". A new city could steal edge tiles from an older neighbour. Kept as a tuning option. |
| A-02 | Base land: the Europe raster as an invisible weakest claim under all buildings. | Gives every nation its real shape from round 1. Costs nothing and stores nothing. Asked back: "if the enemy has the buildings, does everything go to him?" Answer: yes, buildings would always win. | Rejected (D-09): a second mechanism and a second source of truth. The cost is that the Europe start needs many more buildings (appendix A). |
| A-03 | Store claimed tiles in `GameState`. | Allows "first come first served" without a build order. | More state, save migration, replay risk. Derivation is enough if a build order is available (open question Q-05). |
| A-04 | Towers and fortresses take enemy land by influence. | Border pressure. | Creeping, hard to defend, no clear event. Conquest is the only way land changes hands from an enemy. |
| A-05 | Farm claims land only when it touches own land, or not at all. | Farms are built on any grass for 30 wood and 10 stone: a chain could creep across the map. | Rejected (D-06): cheap expansion is intended and farms are easy to take. |
| A-06 | Only land of cities, towers and fortresses heals. | Avoids a cheap healing corridor. | Rejected (D-07): one simple rule. |
| A-07 | Keep the border violation incident (`borderViolation`) as the only consequence of crossing. | Exists already. | Replaced by the hard rule. The incident becomes redundant. |
| A-08 | Crossing a border declares war without asking. | Simple. | Accidents. The game asks first (P-06). |
| A-09 | A new light "border post" building for the Europe ring and for pure expansion. | 750 fortresses would be real military sites (a fortress can train units). | Not decided. Needs a new model and balance. Open option (Q-07). |
| A-10 | Higher start levels for Europe cities instead of more buildings. | No new buildings. | Level 5 start cities would still cover about 2 to 13 % of large nations. Not computed in full. |
| A-11 | Territory only on land. | Simpler. | Boats would pass along the coast (D-08). |
| A-12 | One-way right of passage. | Flexible. | A mutual deal was asked for. Mutual is also what `sight` does. |
| A-13 | A fixed city claim radius of 10 from the start. | The first idea. | At start distance "near" (10 tiles) or city spacing 9-16 it leaves no free land. Reached from level 11 with core + 3. |
| A-14 | Supply or food upkeep outside own land. | Natural limit for deep thrusts. | Heavier. The healing difference achieves a similar effect with one number. |

## 11. Software architecture

### 11.1 Components and responsibilities

| Component | Where (proposal) | Responsibility |
|---|---|---|
| `Territory` | `packages/game_core/lib/src/rules/territory.dart` | Derives the owner of a tile from the buildings and the map. Cached per building list like `CityArea`. Questions: `ownerAt`, `sourceAt`, `isOwn`, `edgeTiles`, `claimOf(player)`. |
| `TerritorySource` | same | A source: kind, owner, position, radius, tier, id. Built from `Building`s. |
| `TerritoryRules` | `rules/territory_rules.dart` | `mayEnter(state, unit, position)`, crossing outcome (free, ask, blocked), found/build checks. |
| `CityArea` | exists | The core. Stays the source of truth for the core. `Territory` uses its radius functions. |
| `HealingRules` | exists | Gets the 10 % own-land rule. |
| `DealTerms` / `DealRules` | exists | New lasting term `passage`. |
| `PathFinder` | exists | Treats forbidden foreign tiles as blocked for the unit's kind. |
| `BuildRules.zoneError` | exists | New error for foreign territory. |
| Territory layer renderer | `flutter_app/lib/ui3d/render/` | One image per view, like `WorldImage`. Tint, band, line. |
| Europe border sites | `models/map/europe_data.dart` (generated) + `europe_start_service.dart` | Static list per nation, built at the start. |

### 11.2 Data model and persistence

- **Not stored:** the territory, its owners and edges. Everything is derived.
- **Stored:** the right of passage as a `Deal` (the deal list is saved today). `GameSetup` gets a switch (for example
  `borders: off / display / closed`). Border sites for Europe are static generated data.
- Old saves: no territory data in them, the switch defaults to off.

### 11.3 Interfaces and commands

- The crossing dialog is a UI decision. The rule layer must still refuse an illegal move (for replays and AI).
  "Declare war and march" is two recorded commands (declare war, then move) or one new command (open question Q-09).
- A passage proposal uses the existing deal proposal flow.

### 11.4 Determinism, performance and platform constraints

- Pure function, integer keys, no floats, no `DateTime`, no randomness. Same pattern as `CityArea._key`
  ("plain arithmetic keeps the key exact on the web").
- Sparse maps: only claimed tiles are stored (Europe has about 300,000 tiles). Ball sizes are small (5 to 221 tiles).
  Rough size with 3,000 sources: below 300,000 entries.
- Invalidate only when the set of sources changes (position, owner, type, level, health state does not matter).
- The renderer must not draw per tile widgets: one raster image per view and zoom, redrawn on change.
- Europe: 1,300 to 2,900 extra buildings against about 260 cities today: vision, path finding and rendering iterate
  the building list and need an early measurement.

### 11.5 Architecture decision records (ADR)

#### ADR-001: Territory is derived, not stored

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** `CityArea` already derives city cores from the buildings and caches them. Saves, replays and the
  backend stay simple if no new state exists.
- **Decision:** `Territory` is a pure function of the building list, the map and terrain events.
- **Consequences:** No migration. Order of building is not available unless the buildings carry it (Q-05). Ties
  must be broken by data that exists (position, id).
- **Alternatives:** A-03.

#### ADR-002: Nearest reaching source wins, with tiers

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** Cities already follow "the nearer wins". Towers and outposts must not take enemy land.
- **Decision:** Tier 1 cities, tier 2 fortress and tower, tier 3 outposts and harbour. Nearest first inside a tier.
- **Consequences:** Border pressure by building is impossible. Only conquest moves land.
- **Alternatives:** A-01, A-04.

#### ADR-003: No base land layer

- **Status:** Accepted (decision D-09)
- **Date:** 2026-12-20
- **Context:** Start cities claim 17 % of Europe.
- **Decision:** The Europe start generates border buildings. No second mechanism.
- **Consequences:** Many more start buildings (appendix A), a generator tool and a performance check.
- **Alternatives:** A-02, A-09, A-10.

#### ADR-004: Rules enforce, the UI only asks

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** The AI, replays and the backend do not go through the UI.
- **Decision:** `TerritoryRules.mayEnter` is checked in the move rule and in the path finder. The UI shows the dialog
  before it sends the commands.
- **Consequences:** Illegal moves fail with a named `ActionError`, like other rules.

#### ADR-005: A `GameSetup` switch guards the feature

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** The AI is tuned with tournaments. Existing games and saves must not change.
- **Decision:** `borders: off / display / closed`. Off = today. Display = stage 1 only. Closed = all rules.
- **Consequences:** Two code paths until the feature is the default.

## 12. UML and other diagrams

### 12.1 Overview (block diagram)

```mermaid
flowchart LR
    subgraph Sources
        CITY[Cities]
        FORT[Fortresses and towers]
        OUT[Mines, camps, farms, harbours]
    end
    EU[Europe start data] --> OUT
    EU --> FORT
    CITY --> TERR[Territory: derived, never stored]
    FORT --> TERR
    OUT --> TERR
    TERR --> BUILD[Build and settle rules]
    TERR --> CROSS[Crossing rules]
    TERR --> HEAL[Healing]
    TERR --> MAP[Map layer and tile card]
    DEAL[Right of passage deal] --> CROSS
    DIPL[Diplomatic status] --> CROSS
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
    Territory ..> CityArea : uses core radius
    TerritoryRules --> Territory
    TerritoryRules --> DealTerms : reads passage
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
    UI->>Player: dialog (declare war, propose passage, cancel)
    alt declare war and march
        Player->>UI: confirm
        UI->>Dipl: declareWar(owner)
        UI->>Move: move(unit, target)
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
    Active --> Broken : war declared
    Warning --> Broken : war declared
    Ended --> [*] : units inside walk back
    Broken --> [*] : units inside are at war
```

### 12.5 Logic: who owns a tile

```mermaid
flowchart TD
    T[Tile] --> C{Reached by a city?}
    C -->|yes| C1[Nearest city wins, older on a tie]
    C -->|no| F{Reached by a fortress or tower?}
    F -->|yes| F1[Nearest wins]
    F -->|no| O{Reached by an outpost or harbour?}
    O -->|yes| O1[Nearest wins]
    O -->|no| U[Unclaimed]
    C1 --> E{Building stands on this tile?}
    F1 --> E
    O1 --> E
    E -->|yes, other owner| X[Owner of the building]
    E -->|no| R[Result]
    X --> R
    U --> R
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
    B -->|peace| K{Unit kind}
    K -->|troops| ASK[Ask, then declare war]
    K -->|civilian or boat| NO
```

## 13. Impact analysis

| Area | Impact | Action needed |
|---|---|---|
| Game rules (`packages/game_core`) | New `Territory`, `TerritoryRules`. Changes in `BuildRules`, `HealingRules`, `PathFinder`, `MovementRules`, `DealTerms`/`DealRules`, `GameSetup`. `borderViolation` becomes redundant. | Stage 1 to 4. |
| Computer players / AI | Stage 3 changes their play (war before marching, no routes through foreign land, passage deals). Stages 1 and 2 must not. | Adapt after stage 3, re-run the tournaments in `STATUS.md`. |
| Saves and migration | No new stored state except the setup switch and the deal. Old saves load with the switch off. | Add the switch to `GameSetup.toJson/fromJson`. |
| Replays, commands, determinism | Pure function. "Declare war and march" must be recorded. | Q-09. Extend `tool/determinism_check.dart` with territory checksums. |
| Backend / multiplayer | Rules run on the same core. Nothing server specific found yet. | Check `backend_service` for rule duplication. |
| UI and rendering | Territory layer, tile card, crossing dialog, deal chip, round report line, layer switch. | Stage 1 and 3. |
| Balance | Healing 10 %, outpost radii, tower levels. | Tune in play. |
| Performance | Europe start buildings and the territory rebuild. | Measure early (stage 5 prototype). |
| Documentation and tests | This concept. The Europe plan rule "computer players are not touched" needs a note. | Update `docs/scenario-europe-plan.md` when stage 3 or 5 starts. |

## 14. Risks and mitigations

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| K-01 | Determinism or checksum break. | Low | High | Pure integer function, feature switch, checksum test. |
| K-02 | Performance with thousands of sources and 300,000 tiles. | Medium | High | Sparse maps, cache, one raster image for drawing, early measurement. |
| K-03 | The AI plays badly with borders. | High | High | Stage 3 only after AI work. Tournaments. |
| K-04 | Units or workers get trapped or blocked by new borders (path finding returns no path). | Medium | Medium | Clear "no path" feedback, autopilot skips such targets. |
| K-05 | Farm and outpost chains create griefing (blocking a rival's city site) or cheap healing corridors. | Medium | Medium | Accepted (D-06, D-07). Easy capture. Tune radii and heal. |
| K-06 | Europe at peace is locked: 36 nations start at peace, no army crosses a border without war or passage. | High | Medium | Intended. UI must make the dialog and the passage deal easy. |
| K-07 | Coast gaps in Europe let boats land settlers in unclaimed gaps. | Medium | Medium | Coast ring later (D-10). Boats are blocked at borders anyway. |
| K-08 | The passage deal is used to scout or to park armies. | Medium | Low | Mutual, 10 rounds, units walk back at the end. |
| K-09 | Players cannot read territory on the map (clutter). | Medium | Medium | Layer switch, line and band, legend, tile card. |

## 15. Open questions

| ID | Question | Options | Recommendation | Needed by | Status |
|---|---|---|---|---|---|
| Q-01 | Europe coast and sea claims | Land borders first / both | Land first (D-10) | Stage 5 | Open |
| Q-02 | What happens to units inside when a passage deal ends or peace is made | Walk back / teleport / war | Warning, then walk back | Stage 3 | Open |
| Q-03 | Tower radius per level, outpost cap 3, harbour radius | Tune | Play-test | Stage 2 | Open |
| Q-04 | What is a "troop" and what is a civilian? (commander, scout, trader, transport, aircraft, siege) | Per unit capability | Decide per `UnitType` | Stage 3 | Open |
| Q-05 | Is there a build order for "older on a tie"? | Building id order / creation turn / position | Check `Building.id` and creation data | Stage 1 | Open |
| Q-06 | Does a captured outpost inside own land stay a one-tile enclave? | Yes (P-04) / flips the area | Yes | Stage 2 | Open |
| Q-07 | A light "border post" building for the Europe ring | New building / existing outposts and towers | Existing buildings first | Stage 5 | Open |
| Q-08 | Do allied territories share healing or vision? | No / yes | No | Stage 4 | Open |
| Q-09 | Is "declare war and march" one command or two? | One / two | Check the command log design | Stage 3 | Open |
| Q-10 | Fog of war: what does a player see of foreign borders? | Seen only / always | Seen only (`FogMemory`) | Stage 1 | Open |

## 16. Implementation plan

Earliest start 2027. Nothing is scheduled.

| Stage | Scope | Exit criteria | Must not change | Depends on |
|---|---|---|---|---|
| 1 | `Territory` derived from the buildings. Drawn on the map (tint, line, labels, tile card, layer switch). | Territory matches the rule on test maps. Rendering is smooth with Europe-sized maps. | AI behaviour, checksums, saves | - |
| 2 | Build and settle rules: no building or founding in foreign territory, towers, fortresses and outposts claim land. | Unit tests for the rule table. | Checksums with the switch off | Stage 1 |
| 3 | Crossing, civilians and boats, pact blocks, right of passage deal. | Illegal moves refused. AI updated. Tournaments re-run. | | Stage 2, AI work |
| 4 | Healing layer: 10 % in own land. | Tuned in play. | | Stage 1 |
| 5 | Europe border buildings (land borders first), generated by a tool. | Every nation's land border closed. Performance acceptable. | | Stages 1 to 3 |

**Approval gate.** Nothing is built before an explicit "Go". `Not approved yet.`

**Slicing into pull requests** (each slice small and behaviour-preserving until the first behaviour change):

1. `Territory` and its unit tests, not wired anywhere.
2. The map layer behind the `borders: display` switch.
3. Build and settle rules behind `borders: closed`.
4. Healing layer.
5. Crossing, deal term, expulsion rule, AI adaptation.
6. Europe border sites: tool, data, start service.

Feature flag: `GameSetup.borders` (ADR-005). Rollback: switch off, nothing stored.

## 17. Test and validation plan

- Unit tests: tile ownership on small maps (tiers, ties, enclaves, water), claim radii by level, crossing matrix,
  passage deal life cycle, healing table, found and build rules.
- Determinism and replay: extend `tool/determinism_check.dart`; identical checksums with the switch off.
- Balance and AI: `tool/ai_duel.dart` and the tournaments; measure how much land is contested in AI self-play before
  any rule is switched on (stage 1 data).
- Performance: Europe start with 3,000 sources, territory rebuild time, vision and path finding timing.
- UI: screenshots on desktop and phone for the territory layer, tile card, dialog and deal chip.
- Acceptance: a player can tell at a glance where the border is, and crossing, building and healing behave as in the
  matrix (image 8).

## 18. Review log

| Date | Reviewer | Scope | Finding | Resolution |
|---|---|---|---|---|
| 2026-12-20 | Independent AI review | Whole concept against the code (read only) | A detailed report with code corrections, 15 defects (claim algorithm, units inside foreign land, passage deal limits, surprise attack under passage, enclave bases, outpost and BuildAt loopholes, city-site denial, city fall wiping border belts, Europe border-site typing, water claims in straits, aircraft and landings, crossing mechanics, healing numbers, border violation redefinition, AI rule conflict) and an implementation checklist. | Deferred: handled in a separate follow-up change. Not incorporated in this version. |

## 19. History

| Date | Change |
|---|---|
| 2026-12-20 | Document created from the design conversation of 2026-12-19/20: all decisions, alternatives, numbers and mockups. Template `concept_template.md` added. |

## 20. References

- Code (relative to `packages/game_core/lib/src/`): `rules/city_area.dart`, `rules/city_growth.dart`, `rules/city_fall.dart`,
  `rules/build_rules.dart`, `rules/healing_rules.dart`, `rules/combat_rules.dart`, `rules/path_finder.dart`,
  `rules/movement_rules.dart`, `rules/diplomacy_rules.dart`, `rules/fog_of_war.dart`, `models/game/deal.dart`,
  `models/game/diplomacy.dart`, `models/game/game_setup.dart`, `models/buildings/building.dart`,
  `models/map/europe_raster.dart`, `models/map/europe_data.dart`, `services/controlService/europe_start_service.dart`.
- UI: `flutter_app/lib/ui3d/render/city_zones.dart`, `flutter_app/lib/ui3d/render/world_image.dart`,
  `flutter_app/lib/ui3d/hud/nation_view.dart`.
- Docs: [`docs/scenario-europe-plan.md`](../../scenario-europe-plan.md), [`docs/city-fall.md`](../../city-fall.md),
  [`docs/tower-breach.md`](../../tower-breach.md), [`STATUS_BUILDING_LEVELS.md`](../../../STATUS_BUILDING_LEVELS.md), [`STATUS.md`](../../../STATUS.md).
- Analysis: [`analysis/europe_border_analysis.py`](analysis/europe_border_analysis.py).

## 21. Appendix

### A. Europe numbers

Computed with [`analysis/europe_border_analysis.py`](analysis/europe_border_analysis.py) from `europe_data.dart`
(36 nations, 592 x 517 raster, 103,838 national land tiles, 153 free land tiles).

- Start cities (level 3 = radius 6, capital level 5 = radius 7) claim **17.3 %** of the national land on their own
  and 19.1 % when the nearest city wins across borders. Germany 13 %, France 8 %, Turkey 5 %, Belgium 80 %, Slovenia 89 %.
- Border tiles: 4,638 on land borders, 10,430 with the coast.
- Buildings needed to claim every border tile without a gap (greedy set cover):

| Radius | Land borders, all Europe | per nation (median) | Land + coast, all Europe | per nation (median) |
|---|---|---|---|---|
| 2 (farm, camp or mine at level 5, tower) | 1,324 | 34 | 2,874 | 53 |
| 4 (fortress) | 747 | 19 | 1,563 | 29 |
| 6 (city at level 3) | 527 | 14 | 1,081 | 21 |

### B. How the mockups were made

- Base: a real screenshot of the main map (image 0), 2000 x 1227 px. The tile grid was measured from the river corners:
  2:1 isometric tiles, half width about 12.73 px, half height about 6.43 px.
- A Manhattan diamond in tile space appears as an axis-aligned 2:1 rectangle on screen (the dashed zone lines in
  `02a-founding-rings-and-sites-3d-desktop.png` show the same). Territory shapes are therefore boxy. The mockups
  round them for display only (a blur and threshold of the tile mask); the rule itself is on tiles.
- City positions, owners and levels in the mockups were read from the sprites and are approximate. The territory was
  computed with the rule of section 6.2 on that grid. Counts in the images (61 tiles flipped, 24 freed, 13 tiles for
  a level 5 farm, 17 %, 19 %, 26 %) come from that computation.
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
    English only). The review findings are handled in a follow-up change.
11. A concept written earlier for the scenario engine (version 6.4 in its title, open pull request) was named as the
    counter-example: too thin and chaotic (decisions, questions to the author, reviews and map chapters interleaved).
    The template got fixed places for each kind of content and an "orderly concepts" checklist.
