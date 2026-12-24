# Concept: Europe scenarios and their borders (handover note)

> **DRAFT, quick and dirty.** A handover note, not a decision document. It collects what was found, computed and decided about the
> start borders of the Europe scenarios while the [borders concept](../borders/ConceptBorder.md) was written. That concept does
> **not** cover Europe (its decision D-17); the scenario work decides here. Nothing described here is implemented.
> **Implementation is unclear and not scheduled.**

| | |
|---|---|
| **Status** | Draft (handover note) |
| **Created** | 2026-12-20 |
| **Last updated** | 2026-12-20 |
| **Implementation** | Not planned. Unclear. |
| **Scope** | The scenarios Europe 2020 and Europe, Middle Ages, and later scenarios on the same map |
| **Related** | [Borders concept](../borders/ConceptBorder.md), [Scenario engine concept](../scenario_engine/ConceptScenarioEngine.md), [`docs/scenario-europe-plan.md`](../../scenario-europe-plan.md), [`concept_template.md`](../concept_template.md) |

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

With the territory rules of the borders concept, land is exactly what buildings claim, in every game and scenario (borders concept D-09,
D-16). A Europe scenario therefore has the borders its start buildings give it. Today the start cities of Europe 2020 claim only
**17 % of the national land** (Germany 13 %, France 8 %, Turkey 5 %; small countries such as Belgium or Slovenia 80 to 90 %). The rest
would be nobody's land, and a neighbour could settle in the middle of Germany. To give the factions recognisable borders from round 1,
the start needs **more buildings along the borders**. The project owner's direction so far: fill the borders and the land mainly with
outposts (lumber camps, mines, farms) instead of towers ("or so", the details are open). This page collects the numbers, the
considerations, the alternatives that were weighed and the open questions, so that the scenario work does not start from zero.

### 1.2 In plain words

Every building holds a few tiles around it. A start city holds a big patch, a farm a small one. In Europe the start cities are few and
far apart, so most land is not held by anybody. To draw each country's border we place many small buildings along it, each holding a
few tiles, until the border is closed. The inside of the country may stay unclaimed: nobody can get in there without crossing the
border, so it is the faction's own room to grow. The price is many extra buildings, and buildings like farms produce food every round.

## 2. Background and motivation

### 2.1 Current state

Checked in the code on 2026-12-20 (paths relative to `packages/game_core/lib/src/` unless noted).

| Piece | Where | What it does today |
|---|---|---|
| Scenarios | `packages/game_scenarios/lib/src/europe_2020/`, `europe_medieval/` | Europe 2020: every country is a faction and a player (36). Europe, Middle Ages: 12 realms, each made of several countries, with start alliances (FRA, ESP, PRT) and wars (FRA-ENG, OTT-BYZ). |
| Start kit | `scenario/` (`ScenarioStart`, `SiteStart`, `CityPreset`, `FactionTerritory`, `StartProfile`) | Builds the start from data. `CityPreset.modern`: city level 3, capital level 5, housing 2 to 3, 2 farms, 2 lumber camps, 1 mine per city. |
| City builder | `scenario/start/city_builder.dart` (`CityBuilder.buildUp`) | Places the buildings of the preset directly: no resources spent, no research needed, on tiles that fit and are free, in the country of the city. A border fill would be a sibling step with the same conventions. |
| Region layer | `packages/game_world/lib/src/maps/europe/` | Raster of regions (tile to region), region table, start sites (capital, ordered sites, spares). `FactionTerritory` maps a region to its faction (several regions per faction in the Middle Ages). |
| Start order | `docs/concept/scenario_engine/ConceptScenarioEngine.md` (6.6) | The order of the start steps is load-bearing: it shifts ids and the `GameRng` misc stream, and is pinned by tests. |
| Relations at start | `models/game/diplomacy.dart`, scenario `alliances`, `wars` | Everybody starts at peace unless the scenario sets alliances and wars. |
| Producer yield | `models/buildings/farm.dart`, `lumber_camp.dart`, `mine.dart`, `rules/economy_rules.dart` | A farm yields 10 food, a lumber camp 12 wood, a mine 8 stone and 3 iron (on an iron deposit 8 iron and 3 stone) per round at level 1. Yield x1.4 per level up to level 7, x1.2 after. Income is automatic every round. The factories take `productionValues`. |
| Placement | `models/map/tile.dart` | A farm stands on grass, a lumber camp on forest, a mine on a stone or iron tile. Forests and resources come from the game seed, the raster only knows land, water and mountain ranges. |

### 2.2 Problem

- Only 17 % of the national land is claimed by the start cities, so most of every large country is unclaimed.
- A border exists only where buildings of two factions reach each other. Elsewhere it is open, and a neighbour can settle in the gap.
- 36 nations start at peace; with closed borders no army, settler or boat crosses a border without war or a passage deal. How much room a
  faction has to grow depends on how many of its tiles are claimed and enclosed.

### 2.3 Why now

The borders concept needed an answer for Europe and the project owner moved it to the scenario work (D-17). The numbers and arguments
were already worked out; this page keeps them.

## 3. Goals, non-goals, constraints and principles

**Goals**

- Every faction has a recognisable territory from round 1, set by its buildings (borders concept D-09).
- The same territory rules as everywhere (borders concept D-16): no special mechanism for Europe.
- A start that is affordable: the economy and the performance of the start stay sane.

**Non-goals**

- No base land layer (rejected, D-09). No change of the territory rules (they live in the borders concept).
- No AI rule changes here (the scenario AI adapts separately).

**Hard constraints**

| ID | Constraint | Source |
|---|---|---|
| C-01 | No scenario code in `rules/`, `agents/` or the display. A scenario only changes the start. | Scenario engine concept, import tests |
| C-02 | The start order is load-bearing and pinned by tests; a new step must find its place there. | Scenario engine concept 6.6 |
| C-03 | The start places buildings without cost and without research. | `CityBuilder` |
| C-04 | The game is in alpha; old saves and recordings may break. | Borders concept D-20 |
| C-05 | The kit founds every start city through `BuildRules.foundCity`, which the build and settle rules of the borders concept change (no founding in foreign territory). A byte-identical kit PR decouples the founder first (borders concept 11.6, PR 4); a border fill step must not rely on `foundCity` either. | Borders concept 11.6, 16.3 |

**Guiding principles**

1. Buildings alone set the borders.
2. Start buildings are data of the scenario, not code of the engine.
3. Compute per faction, not per region (grouped realms).

## 4. Requirements

| ID | Requirement | Priority | Source / decision |
|---|---|---|---|
| R-01 | The land border of each faction is closed (every border tile claimed) or nearly so. | SHOULD | D-09 |
| R-02 | The ring is computed per faction from the region layer and `FactionTerritory`. | SHOULD | Principle 3 |
| R-03 | The type of each border building is chosen from the terrain at the start. | SHOULD | 2.1 (placement) |
| R-04 | The start economy stays in a sane range. | SHOULD | 6.3 |
| R-05 | The extra buildings do not make the game slow. | SHOULD | 6.3 |

| ID | Non-functional requirement | Priority |
|---|---|---|
| N-01 | Deterministic: the greedy cover uses no randomness, ties are broken by position. | MUST |
| N-02 | Integer arithmetic only (web build). | MUST |

## 5. Glossary

| Term | Meaning |
|---|---|
| Faction | A player side of a scenario. One or several regions. |
| Region | A country of the region layer (a tile belongs to at most one). |
| Border tile | A tile of a faction that touches (up, down, left, right) land of another faction (or free land; or the sea for the coast). |
| Border fill / ring | The buildings placed at the start so that the claims of a faction cover its border tiles. |
| Outpost | A mine, lumber camp or farm acting as a small claim (borders concept 6.3). |
| Radius | Manhattan reach of a claim. An outpost has radius 1 at level 1-4, 2 at level 5-9, 3 from level 10. |

## 6. The concept

### 6.1 Overview

A start step, a sibling of `CityBuilder`, that runs after the cities and their build-up: for each faction take the border tiles from the
region layer and `FactionTerritory`, cover them with claims by a greedy set cover, and place a building at each chosen centre, of a type
that fits the tile. The ring can use any radius the scenario chooses. The inside of the faction stays unclaimed and is reachable only
through its own territory.

### 6.2 Rules

What a scenario author can rely on (the rules themselves are in the borders concept, sections 6.2 and 6.3):

- A building claims the tiles within its radius. Cities first, then fortresses and towers, then outposts; a younger source never takes
  land from an older one of the same tier. A building's own tile is always its owner's.
- Outposts claim only unclaimed tiles and need no link to own land. Towers and fortresses must touch land claimed by an own city, tower
  or fortress when built (whether the start must respect that is open, Q-E7).
- Water claims reach as far as land claims (borders concept D-14): coastal water near a claim is claimed too.
- Crossing: war and alliance are free; at peace every unit is asked for a declaration of war (borders concept D-23); a pact blocks all; a
  right of passage (deep diplomacy only) opens it. So at the start of Europe 2020 (all at peace) every border is closed.

### 6.3 Numbers and tuning values

All computed from the real data, script in appendix A.

**What the start cities claim on their own** (level 3 = radius 6, capital level 5 = radius 7):

| | Share of the land |
|---|---|
| All 36 countries together | 17.3 % (19.1 % when the nearest city wins across borders) |
| Turkey / France / Spain | 5 % / 8 % / 9 % |
| Germany / Poland / Greece | 13 % / 13 % / 22 % |
| Switzerland / Belgium / Slovenia | 68 % / 80 % / 89 % |

**Buildings needed to claim every border tile without a gap** (greedy cover; the first number is all of Europe, in brackets the
median per faction):

| Radius (outpost level) | Europe 2020, land borders (4,638 tiles) | Europe 2020, land + coast (10,430 tiles) | Middle Ages, land borders (2,314 tiles) |
|---|---|---|---|
| 1 (level 1-4) | 2,081 (55) | 4,590 (89) | 1,046 (83) |
| 2 (level 5-9) | 1,324 (34) | 2,874 (53) | 668 (54) |
| 3 (level 10 and up) | 962 (25) | 2,044 (38) | 487 (40) |
| 4 (fortress) | 747 (19) | 1,563 (29) | 379 (31) |
| 6 (city at level 3) | 527 (14) | 1,081 (21) | 262 (20) |

Reading: bigger radius needs fewer buildings but they are more expensive to level; grouped realms have half the border (the borders
inside a realm do not count) but more per realm.

**Size of the start today:** about 2,100 buildings in Europe 2020 (268 cities according to `docs/scenario-europe-plan.md`, each about 8
buildings: centre, 2 to 3 housing, 2 farms, 2 camps, 1 mine; an estimate from the review). The ring adds +50 % (Middle Ages, radius 2, land) up to +220 % (Europe 2020, radius 1, with
the coast).

**Economy (estimate, not measured).** A city of the preset yields about 20 food + 24 wood + 8 stone = 52 per round before the
countryside bonus, so a faction with 6 to 9 cities about 300 to 500 per round. A radius-1 ring of about 55 outposts (the median) at
about 10 per round adds about 550 per round: roughly as much again as the whole start economy. At level 5 (radius 2, about 34 outposts)
a farm yields about 38, so about 1,200 per round. Border outposts are therefore not free; see Q-E1.

### 6.4 User interface and interaction

Not part of this note. The overview, minimap and far view showed the static faction tables (`FactionView`); since scenario engine
D-92 they show the live territory (what the buildings claim), the same land as the map close up; the factions give the colours there.

### 6.5 Computer players and AI behaviour

The scenario AI sees the ring as ordinary buildings of the faction. Things to check: the upgrade module upgrades producers by payback
(more yield), the economy module and the settlers read the territory (borders concept 6.5), and the AI may find itself walled in at
peace (no crossing without war or passage).

### 6.6 Special cases and edge cases

- **Mountains and water.** 320 land-border tiles lie in mountain ranges and 415 carry river or lake water; nothing stands there.
- **Drift.** A radius-2 claim reaches two tiles into the neighbour's raster country. Where only one side has a building the border moves
  off the raster line. Placing the buildings inside the border (at least the radius) avoids it.
- **Grouped realms.** The borders inside a realm do not count; the ring is computed from the union of its regions.
- **Neutral land.** A region that no faction owns stays free land (scenario engine concept), and counts as a border for the faction next to it.
- **Enclaves from round 1.** `CityBuilder` places the countryside buildings by raster country, not by nearest city, so some start farms
  are enclaves of their faction inside another faction's claim from round 1.
- **Interior.** Unclaimed land inside a closed ring is reachable only through the faction's own territory: its own room to expand.
- **Start relations.** Alliances and wars set at the start decide where the border is open at round 1 (Middle Ages).
- **Coast.** Boats are blocked at borders like troops; coastal gaps let boats land. The coast roughly doubles the numbers.

### 6.7 Comparison matrix

| | Start cities only (today) | With a border fill |
|---|---|---|
| Claimed land of the large countries | 5 to 13 % | the border band plus the city patches |
| Settling inside another country | possible in the gaps | blocked (the gaps are enclosed) |
| Start buildings | about 2,100 | +50 % to +220 % |
| Start economy | the preset's | more, if the border buildings produce |

### 6.8 Future scope (named, not forgotten)

- A coast ring (borders concept D-10). A border-post building without production (borders concept A-09). Other years of Europe with
  their own region layer.

### 6.9 How to extend it later

A new scenario on the same map names its fill preset (radius, level, building types, how much yield) next to its `CityPreset`; the
step computes the ring from its own factions. No territory code changes.

## 7. Visuals: mockups and screenshots

| # | Image | What it shows | Based on |
|---|---|---|---|
| 1 | [`../borders/images/07-europe-start-border-ring.png`](../borders/images/07-europe-start-border-ring.png) | Start cities alone (19 % claimed) against an illustrative computed ring of radius-2 buildings. An illustration, not a plan. | `docs/pr-screenshots/europe/europe_map.png`, computed |

## 8. Where the content of this document lives

| Looking for | Section |
|---|---|
| What was decided | 9 |
| What was considered and rejected | 10 |
| How a start step could be built | 11 |
| What is unclear | 15 |
| The numbers | 6.3 and appendix A |

## 9. Design decisions

Decisions of the borders concept that touch Europe, copied here (the originals are in its section 9). **Decided** = explicitly confirmed.

| ID | Date | Decision | Rationale | Status |
|---|---|---|---|---|
| D-01 | 2026-12-20 | No base land layer in Europe: buildings alone set the borders; the nations get more buildings at the start (borders D-09). | One mechanism for all scenarios. | Decided |
| D-02 | 2026-12-20 | The coast and sea claims of the Europe start are a later topic; land borders first (borders D-10). | Scope. | Decided |
| D-03 | 2026-12-20 | Towers that fire at war are accepted in general. The Europe borders and land are to be filled mainly with lumber camps, mines and similar outposts rather than towers ("or so"; borders D-15). | Cheap, capturable outposts fit the expansion idea. | Decided in principle, details open |
| D-04 | 2026-12-20 | Europe and the start buildings of scenarios are not part of the borders concept; the scenario work decides (borders D-17). | The only difference between scenarios is the number of start buildings. | Decided |

## 10. Alternatives considered

| ID | Alternative | Why it was considered | Why it was not chosen |
|---|---|---|---|
| A-01 | **Base land:** the nation raster as an invisible weakest claim under all buildings. | Every nation has its real shape from round 1, at no cost. Asked back: "if the enemy has the buildings, does everything go to him?" Answer: yes, buildings would always win. | Rejected (D-01): a second mechanism and a second source of truth. |
| A-02 | Border posts as **level-5 farms, camps and mines**, typed and placed by an offline tool. | Producers are capturable and economic. | Types cannot be chosen offline (forests and resources come from the seed); level-5 producers multiply the start economy (a level-5 farm about 38 against 10); mines need rare tiles; 320 border tiles lie in mountains. |
| A-03 | Border posts as **level-1 defensive towers** (radius 2). | No production, so no effect on the economy; stand on any buildable tile; about 1,324 of them. | Not chosen (D-03): the borders are to be filled with outposts. The price is that about 1,350 towers would fire at war. |
| A-04 | **Higher start levels** for the start cities instead of more buildings. | No new buildings. | Level 5 start cities would still cover only 2 to 13 % of large countries. Not computed in full. |
| A-05 | A new **light border-post building** without combat and without production. | Pure claim, no side effects. | Needs a new model and balance. Open option (Q-E1). |
| A-06 | A bigger **start radius per faction** (fewer, higher-level buildings). | Fewer buildings. | Higher levels yield more (x1.4 per level), so the economy problem grows. |

## 11. Software architecture

### 11.1 Components and responsibilities

| Component | Where (proposal) | Responsibility |
|---|---|---|
| Border fill step | `scenario/start/` next to `city_builder.dart` | Per faction: border tiles, greedy cover, type by terrain, place buildings. |
| Fill preset | `scenario/presets/` next to `city_preset.dart`, referenced from `StartProfile` | Radius or level, building types and weights, yield factor, which factions get a fill. |
| Faction border tiles | uses `FactionTerritory` and `RegionLayer` | Tile to faction lookup that already exists. |

### 11.2 Data model and persistence

Nothing new is stored: the placed buildings are ordinary buildings of the saved state. The preset is scenario data.

### 11.3 Interfaces and commands

A pure function `state -> state`, like `CityBuilder.buildUp`; no command.

### 11.4 Determinism, performance and platform constraints

- The greedy cover has no randomness; ties by position (N-01). Building ids come from the `GameRng` id stream, so the step must sit at a
  pinned place in the start order (C-02) and the differential tests change at that point.
- Cost: computing the ring is a few seconds in Python (appendix A); the Dart step should be linear in the border tiles. The territory
  rebuild and path finder scale with the number of sources (borders concept 11.4); measure with `tool/europe_sim.dart`.

### 11.5 Architecture decision records (ADR)

#### ADR-001: The border fill is a start step of the kit, computed at the start

- **Status:** Proposed
- **Date:** 2026-12-20
- **Context:** The types depend on forests and resources, which come from the seed; the borders of grouped realms depend on the scenario.
- **Decision:** Compute the ring at the start from the region layer and `FactionTerritory`, not as an offline table per region.
- **Consequences:** One generic step for all scenarios; no generated border table; the start gets slower by the cover computation.
- **Alternatives:** A-02 (offline table).

## 12. UML and other diagrams

### 12.1 The border fill step

```mermaid
flowchart TD
    L[Region layer and FactionTerritory] --> B[Border tiles per faction]
    B --> G[Greedy cover with the radius of the preset]
    G --> T{Tile fits a farm, camp or mine?}
    T -->|yes| P[Place the outpost]
    T -->|no| X{Anything else may stand here?}
    X -->|yes| Q[Place a tower or leave a gap]
    X -->|no| N[Leave a gap]
```

## 13. Impact analysis

| Area | Impact | Action needed |
|---|---|---|
| Scenario files | A fill preset per scenario. | Scenario work. |
| Start kit | A new start step, a new place in the pinned start order. | Tests. |
| Economy | Producers at the start (6.3). | Decide Q-E1. |
| Computer players | More buildings to upgrade and defend; walled in at peace. | Scenario AI. |
| Performance | +50 % to +220 % buildings. | Measure. |
| Display | None. | - |

## 14. Risks and mitigations

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| K-01 | The border outposts multiply the start economy. | High | High | Q-E1: reduced start yield, claim-only, fewer at a higher radius. |
| K-02 | The start becomes slow with thousands of extra buildings. | Medium | High | Measure early; choose the radius by budget. |
| K-03 | Nothing fits on some border tiles (mountains, water). | Certain | Low | Towers there, or leave a gap (Q-E4). |
| K-04 | A closed border at peace locks the factions in. | High | Medium | Intended; start relations and passage deals are the way out. |
| K-05 | Borders drift off the raster lines. | Medium | Low | Place buildings inside the border. |
| K-06 | Coast gaps let boats land. | Medium | Medium | Coast ring later (D-02). |

## 15. Open questions

| ID | Question | Options | Recommendation | Needed by | Status |
|---|---|---|---|---|---|
| Q-E1 | **Decision:** border outposts are producers. What about their yield? | Normal yield and rebalance / reduced start yield (the factories take `productionValues`; note a stored yield of 0 stays 0 when upgraded) / claim-only outposts / fewer outposts at a higher radius / a new border-post building | Reduced start yield | Before the step is built | Open |
| Q-E2 | Which type where, which level, which radius? | Level 1 radius 1 (about 2,081 buildings, 55 per country) / level 5 radius 2 (about 1,324, 34 per country, 38 food per farm) | By budget (Q-E1) | Before the step is built | Open |
| Q-E3 | Computed at the start (ADR-001) or offline per scenario? | Start step / generated table | Start step | Design | Open |
| Q-E4 | Border tiles where nothing can stand (320 mountain, 415 water) | Towers / leave gaps | Gaps first, towers if a gap is too big | Design | Open |
| Q-E5 | Coast ring and water claims at the start | Later (D-02) / now | Later | - | Deferred |
| Q-E6 | Place buildings inside the border (drift)? | Inside by the radius / on the border | Inside | Design | Open |
| Q-E7 | Must start towers and fortresses respect the link rule (touch own land)? | Yes / no (they are placed, not built) | No for the start | Design | Open |
| Q-E8 | Which factions get a fill? Small countries are already 70 to 90 % covered. | All / only where coverage is low | Only where low | Design | Open |
| Q-E9 | Is a cap per faction needed (budget)? | Cap / no cap | Cap | Design | Open |

## 16. Implementation plan

Not scheduled. Suggested order for the scenario work: (1) compute the ring in the start without placing anything and print counts per
faction; (2) place it at level 1 with a reduced yield behind a scenario preset; (3) measure the economy and the performance with
`tool/europe_sim.dart`; (4) tune. **Approval gate:** `Not approved yet.`

## 17. Test and validation plan

- A test that the ring covers the border tiles of each faction (grouped realms included) and that the result is deterministic.
- The start-order tests move at the new step.
- Economy: compare the start income per faction with and without the fill. Performance: start time and round time.

## 18. Review log

No review yet.

## 19. History

| Date | Change |
|---|---|
| 2026-12-20 | Created as a handover note from the borders concept (its D-17): numbers, considerations, alternatives and open questions. |
| 2026-12-22 | Europe 2020 now starts built up (scenario engine concept D-86): about 6,700 buildings instead of about 1,900 (3,108 walls, 124 harbours, more farms, lumber camps, mines and housing), by the strength of the country. The numbers of 6.3 ("about 2,100 buildings", the economy estimate) are from before. The claimed land hardly changed (22,364 to 22,838 tiles of about 100,000), so what this note is about, the start borders, is still open. |
| 2026-12-22 | **The start borders are decided and built for Europe 2020** (scenario engine concept D-90): no base land (the owner: it would be inconsistent with the free game), the land is built up with buildings: a wall along every border and level-5 outposts on a grid inside the countries (the countries hold 89 % of their land through their buildings, 18 % before). The 'border fill' of this note is a start step `LandFiller`; the open questions Q-E1 (the yield: normal, a very strong economy is fine), Q-E2 (level 5, radius 2), Q-E4 (gaps where nothing fits: accepted), Q-E6 (inside the border) are answered. The coast ring and Europe, Middle Ages are still open. |
| 2026-12-22 | **The far map shows the live land** (scenario engine D-92): the picture of the world, the mini map and the overview are tinted by the territory the buildings hold (`TerritoryView.ownerAt`), not by the static tables of the factions; the names are the signs of the map close up. |
| 2026-12-23 | **One map at every zoom** (scenario engine D-94): the far map of D-92 is removed; the normal map zooms out with less on it, and far out the land of the owners is part of the ground. |

## 20. References

- [Borders concept](../borders/ConceptBorder.md), sections 6.2, 6.3, 9 (D-09, D-10, D-15, D-17) and 10 (A-02, A-09, A-10, A-19, A-24).
- [Scenario engine concept](../scenario_engine/ConceptScenarioEngine.md), section 6.6 (start order).
- Code: `packages/game_core/lib/src/scenario/` (`city_builder.dart`, `faction.dart`, `presets/city_preset.dart`),
  `packages/game_scenarios/lib/src/`, `packages/game_world/lib/src/maps/europe/`, `models/map/tile.dart`, `rules/economy_rules.dart`.
- Review report of the borders concept: [`../borders/reviews/2026-12-20-independent-ai-review.md`](../borders/reviews/2026-12-20-independent-ai-review.md) (item D9).

## 21. Appendix

### A. How the numbers were computed

[`analysis/europe_faction_border_analysis.py`](analysis/europe_faction_border_analysis.py) reads the raster and the region table from
`europe_data.dart`. Output on 2026-12-20:

```
36 regions, 103838 national land tiles, 153 free land tiles
start cities alone: 17.3 % of the national land (19.1 % when the nearest city wins across borders)
Europe 2020, land borders: 4,638 border tiles; radius 1: 2,081 (median 55), radius 2: 1,324 (median 34), radius 3: 962 (median 25), radius 4: 747 (median 19), radius 6: 527 (median 14)
Europe 2020, land + coast: 10,430 border tiles; radius 1: 4,590 (median 89), radius 2: 2,874 (median 53), radius 3: 2,044 (median 38), radius 4: 1,563 (median 29), radius 6: 1,081 (median 21)
Middle Ages, land borders: 2,314 border tiles; radius 1: 1,046 (median 83), radius 2: 668 (median 54), radius 3: 487 (median 40), radius 4: 379 (median 31), radius 6: 262 (median 20)
```

The review of the borders concept got 1,349 buildings for radius 2 and 748 for radius 4 on Europe 2020, which matches within the variance of
the greedy choice. The grouping of the realms is copied from `europe_medieval.dart`; update the script if that scenario changes.

### B. What was said (summary)

- The idea of start borders came from the Europe scenario: every nation should have its rough territory from the start.
- A base land layer was explained with these numbers and **rejected**: buildings must set the borders, so the nations get more buildings.
- Later: "in general towers that fire are fine, but in Europe we will rather fill the borders and the land with lumberjacks, mines and
  so on". The borders concept does not cover Europe; the project owner and the scenario work correct the borders there at that time.
