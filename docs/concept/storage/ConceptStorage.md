# Storage limit and warehouses

> **DRAFT**: this is a concept, not a specification. Nothing described here is implemented. Topic for 2027.

| | |
|---|---|
| **Status** | Draft |
| **Created** | 2026-12-24 |
| **Last updated** | 2026-12-25 |
| **Implementation** | topic for 2027; not planned until a "Go" (section 16) |
| **Scope** | game rules, computer players, auto-upgrade, HUD; free game and scenarios |
| **Related** | [encyclopedia.md](../../encyclopedia.md), [city-fall.md](../../city-fall.md), [ai/measuring.md](../../ai/measuring.md) |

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

Stores of wood, stone, iron and food grow without end today. Every player gets a limit per resource that depends on the
era, and warehouses raise it. There is no maximum number of warehouses, so the free game stays open-ended; every level a
player owns makes the next one dearer, which slows the growth. The architect builds warehouses, they have levels, and
they get their own switch in the auto-upgrade menu. In computer games with a throwaway prototype (section 21) the stores
up to round 300 are a sixth to a third of today's, about half by round 400; the computer players advance later and games
last longer.

### 1.2 In plain words

You can only keep so much. When a store is full, what would come on top is gone. To keep more, build a warehouse or
raise one. You can do that as often as you like, but it gets dearer every time. A later age needs much more room, and
the store grows with the age.

## 2. Background and motivation

### 2.1 Current state

Read in the code on 2026-12-24 (main at `01165f5f`).

| Piece | Where | What it does today |
|---|---|---|
| Limit of a store | `models/resource/resource.dart` | only the technical 999,999,999 |
| Warehouse | `models/buildings/warehouse.dart` | has a capacity (100, +40 % per level) that no rule reads |
| Building it | `rules/build_rules.dart`, `models/units/civilian/architect.dart` | nobody can; it is in neither list |
| Levels | `maxBuildingLevels` in `building.dart` | 1 |
| Cost | `baseBuildingCosts` | 50 wood, 50 stone, 20 iron |
| Artwork | `flutter_app/lib/ui3d/render/era_economy.dart`, `assets/models/warehouse.glb` | drawn for all six eras; one 3D model (status "draft") |
| Ways to gain resources | `GameState.nextTurn` (buildings), `harvest_rules.dart` (workers), `trade_rules.dart` (market), `diplomacy_deals.dart`, `city_fall.dart` (loot), `event_rules.dart` (finds), `rules/objectives/effects.dart` | none has a limit (the market checks the technical one) |
| Auto-upgrade | `flutter_app/lib/services/auto_upgrade/` | farm, mine, lumber camp; by payback time; keeps 25 % of each store |

### 2.2 Problem

Costs stay small while income grows with every upgrade. In the measured games without a limit a single store reaches
hundreds of thousands in era III, where the dearest technology costs 3,600 (section 21). The numbers in the top bar stop meaning anything.

### 2.3 Why now

The warehouse exists with artwork and texts but does nothing, which the encyclopedia now says on its page.

## 3. Goals, non-goals, constraints and principles

**Goals**

- Stores grow much slower than today, without a point where they stop for good (free game).
- The warehouse has a purpose that the player can see.
- Nothing the game asks for becomes impossible to buy.

**Non-goals**

- Separate stores per city or moving goods between cities.
- Protecting stores from looting (section 10, A-01).
- Changing what things cost or what buildings yield.

**Hard constraints**

| ID | Constraint | Source |
|---|---|---|
| C-01 | Every purchase needed to go on (research, buildings, units, mastery) fits under a reachable limit. | otherwise the game is stuck |
| C-02 | Same state, same result (replays, multiplayer). | determinism job in CI |
| C-03 | Old saves load. | repository practice |

**Guiding principles**

1. Nothing is taken away: a limit stops new income, it never removes stock.
2. One formula for the limit and one for the price, both from the era's step.
3. The computer players follow the same rule as the player.

## 4. Requirements

| ID | Requirement | Priority | Source / decision |
|---|---|---|---|
| R-01 | Each resource has the limit `step(era) × (1 + warehouse levels)`. | MUST | D-01 |
| R-02 | Income above the limit is lost; stock already above it stays. | MUST | D-05 |
| R-03 | Every way of gaining resources respects the limit. | MUST | D-05 |
| R-04 | With the allowed warehouses every technology of the era can be paid. | MUST | C-01 |
| R-05 | The architect builds warehouses; they can be upgraded. | MUST | D-03 |
| R-06 | The auto-upgrade menu has a switch for warehouses. | MUST | D-02 |
| R-07 | Computer players build and raise warehouses. | MUST | principle 3 |
| R-08 | The HUD shows stock and limit and marks a full store. | SHOULD | |
| R-09 | Auto-harvest does not send workers to a resource whose store is full, and says so. | SHOULD | Q-03 |
| R-10 | The number of warehouses is not limited. | MUST | D-09 |
| R-11 | Every warehouse level a player owns makes the next one dearer, and a full store can always pay it. | MUST | D-10 |

| ID | Requirement | Priority |
|---|---|---|
| N-01 | The limit is a pure function of the state. | MUST |
| N-02 | A running game from an old save keeps playing without a limit. | SHOULD |
| N-03 | The limit is worked out once per player and change of buildings, not per inflow. | SHOULD |

## 5. Glossary

| Term | Meaning in this concept |
|---|---|
| Step | what the base store holds in an era, and what every warehouse level adds |
| Limit | `step × (1 + levels of all own warehouses)`, the same for each of the four resources |
| Full store | a resource at or above its limit |

## 6. The concept

### 6.1 Overview

One limit per player for each resource. Warehouses are not containers with their own content; their levels raise the
limit of the realm.

### 6.2 Rules

- The limit follows the highest era the player has ever reached. Losing a library lowers the knowledge, not the stores.
- Whatever would raise a store above the limit is lost: building income, harvest, trade deals, loot, finds. The market
  refuses a trade into a full store, as it already does at the technical limit.
- Stock above the limit (a lost warehouse) stays and can be spent.
- There is no maximum number of warehouses (D-09).
- A conquered warehouse belongs to the conqueror and counts: more room, and a dearer next level.

### 6.3 Numbers and tuning values

All numbers are proposals.

| Era | Step (room of the base store and of each level) | Limit with 10 levels | Dearest technology (wood) |
|---|---|---|---|
| I | 300 | 3,300 | 90 |
| II | 600 | 6,600 | 600 |
| III | 1,500 | 16,500 | 3,600 |
| IV | 10,000 | 110,000 | 52,000 |
| V | 12,000 | 132,000 | 48,000 |
| VI | 250,000 | 2,750,000 | 1,785,000 |

- Warehouses go up to **level 10** each, like barracks; for more, build another. Their number is not limited.
- The next level, the first of a new warehouse too, costs `10 % of the step × (1 + 0.5 × levels already owned)` in wood
  and stone, and 4 % with the same factor in iron.

| Levels owned | Price of the next level (share of the step, wood and stone) | Share of the current limit |
|---|---|---|
| 0 | 10 % | 10 % |
| 10 | 60 % | 5 % |
| 50 | 260 % | 5 % |
| 200 | 1,010 % | 5 % |

The price is never more than 10 % of the limit, so a full store can always pay it and nothing is out of reach for good.
The room a player gains grows only with the square root of what is spent, so so on paper the brake gets stronger the longer a game
lasts (up to round 500 the measurement does not show this, 21.3). City upgrades, which grow exponentially, stay possible: they only ask for many warehouse levels first.

### 6.4 User interface and interaction

- The top bar shows `1,200 / 2,000`; a full store is marked. Tapping it opens the income view, which says what is lost.
- The warehouse panel shows the limit now and after the next level, and the price.
- Auto-upgrade: a fourth switch "Warehouses". They bring no yield, so payback time does not apply: a warehouse is raised
  when any store is at least **90 %** full (proposal), the lowest level first. The cap per round and the 25 % reserve
  apply as for the other buildings. When all are at the highest level, the round report says that a new one is needed.
- A game option "Storage limit" (on for new games, Q-04).

### 6.5 Computer players and AI behaviour

The prototype does the minimum: when a store is 90 % full it raises its lowest warehouse, and when none can be raised an
architect builds another one. A real version also has to

- sell a full resource at the market instead of losing it,
- not save up for more than the limit (the reserve for the last technologies, `AiPlan.agiReserve`, must be capped by
  it, or the player stops buying anything else),
- not send workers to a full resource.

### 6.6 Special cases and edge cases

| Case | Behaviour |
|---|---|
| Library destroyed, era falls back | the step stays at the highest era reached |
| Warehouse destroyed or conquered | stock stays, only new income stops; the next level gets cheaper for the loser |
| Old save | no limit (the option is off in it) |
| Scenario with a large start stock | kept; income stops until it is spent down |
| Loot larger than the room | the rest is lost; the victim still loses its share |

### 6.7 Comparison matrix

| | Today | With this concept |
|---|---|---|
| Stores | endless | limited by era and warehouses |
| Warehouse | cannot be built, does nothing | built by the architect, levels 1 to 10, any number, each level dearer |
| Auto-upgrade | farm, mine, lumber camp | also warehouses, when stores fill |

### 6.8 Future scope (named, not forgotten)

- Loot protection for what warehouses hold.
- Per-resource warehouses (granary, stone yard).

### 6.9 How to extend it later

A new era needs one more step value. A new way of gaining resources has to go through the same clipping function.

## 7. Visuals: mockups and screenshots

| # | Image | What it shows | Based on |
|---|---|---|---|
| 1 | ![Warehouse in eras I to VI](images/01-warehouse-eras.png) | the existing warehouse drawing in the six eras (German sheet labels) | real render of `test/ui3d/era_gallery_test.dart` |

There are no UI mockups yet.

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
| D-01 | 2026-12-24 | Stores get a limit that warehouses raise. | owner's idea: solves endless resources and gives the warehouse a purpose | Proposed |
| D-02 | 2026-12-24 | Warehouses have a switch in the auto-upgrade menu. | owner: important for warehouses | Decided |
| D-03 | 2026-12-24 | Warehouses have levels; a price is a share of what a level adds. | price grows with the era by itself | Proposed |
| D-04 | 2026-12-24 | At most 3 warehouses, level 5. | measured: compared era by era, stores without a maximum were not smaller than without a limit | Superseded by D-09 |
| D-05 | 2026-12-24 | Income above the limit is lost; stock stays. | nothing is taken away | Proposed |
| D-06 | 2026-12-24 | The limit follows the highest era reached. | a lost library would otherwise cut the stores | Proposed |
| D-07 | 2026-12-24 | Only the three highest warehouses count. | measured: conquest gave up to 8 warehouses and 40 levels | Superseded by D-09 |
| D-08 | 2026-12-24 | Steps of 6.3 (the tighter of the two measured sets). | smaller stores, not slower than the wider set in this sample | Proposed |
| D-09 | 2026-12-24 | No maximum number of warehouses; the limit only slows. | owner: the free game must be able to go on for ever | Decided |
| D-10 | 2026-12-24 | The price rises with every level owned (factor 0.5 per level); replaces the price of D-03. | brakes harder than a flat price around round 300 and holds back the largest realms (21.3) | Proposed |
| D-11 | 2026-12-25 | Topic for 2027: the concept stays a draft, nothing is built before then. | owner | Decided |

## 10. Alternatives considered

| ID | Alternative | Why it was considered | Why it was not chosen |
|---|---|---|---|
| A-01 | Warehouse halves the loot when its city falls, no limit | small change, fits "Stores goods" | does not solve endless stores; can be added later |
| A-02 | Any number of warehouses, level 10 (the first draft) | simple | measured: with a flat price players keep building (up to 408 levels); a rising price instead (D-10) |
| A-03 | A flat limit per warehouse, the same in every era | simple | costs span 90 to 1,785,000; either useless early or blocking late |
| A-04 | Destroy what is above the limit | hard limit | takes away what the player has; breaks old saves |
| A-05 | At most 3 warehouses of level 5 | holds stores down hardest and costs the fewest rounds (21.2) | the free game must be able to go on for ever (D-09); it also ended city growth |

## 11. Software architecture

### 11.1 Components and responsibilities

| Component | New or changed | Responsibility |
|---|---|---|
| `rules/storage_rules.dart` | new | step, limit, price, clipping of an inflow |
| inflow sites (2.1) | changed | pass every gain through the clipping |
| `ResearchRules.buildCost/upgradeCost` | changed | warehouse price from the step |
| `BuildRules`, `Architect` | changed | the architect builds it, maximum level |
| AI: research and storage module, reserve | changed | build, raise, sell surplus |
| auto-upgrade settings and runner | changed | fourth kind with its own trigger |
| HUD, panel, encyclopedia, translations | changed | show the limit |

### 11.2 Data model and persistence

New in `GameState`: the option (on or off) and the highest era per player. The limit itself is derived from the
buildings. The warehouse's unused own content (`_currentStorage`) is not needed. Units are rebuilt from their type on
load (`unit_factory.dart`), so existing architects get the new entry; a save test must confirm it.

### 11.3 Interfaces and commands

No new command: building and upgrading use the existing ones. The market's `storeFull` answer uses the limit.

### 11.4 Determinism, performance and platform constraints

Integers only; the largest limit (a few millions) is far from the web's precision limit. The limit needs the player's
warehouse levels; it should be cached like other per-player values, because the AI asks often.

### 11.5 Architecture decision records (ADR)

#### ADR-001: Clip at each inflow, not at the end of the round

- **Status:** Proposed
- **Date:** 2026-12-24
- **Context:** resources arrive at several places and are spent during the round.
- **Decision:** every gain goes through one function of `StorageRules`.
- **Consequences:** the player sees at once what fits; a new source of income has to use the function (a test lists them).
- **Alternatives:** clip once at the end of the round: simpler, but lets a turn use more than the limit.

#### ADR-002: Store the highest era

- **Status:** Proposed
- **Date:** 2026-12-24
- **Context:** the era is derived from research, and research can be lost.
- **Decision:** keep the highest era per player in the state.
- **Consequences:** one new saved value.
- **Alternatives:** follow the current era (rejected, see 6.6).

## 12. UML and other diagrams

```mermaid
flowchart TD
    Gain[Income, harvest, trade, loot, find] --> Room{fits under the limit?}
    Room -->|yes| Store[added to the store]
    Room -->|partly or no| Lost[the rest is lost and reported]
```

*Every inflow.*

```mermaid
flowchart TD
    Start[End of round, auto-upgrade on] --> Full{a store at 90 % or more?}
    Full -->|no| Stop[nothing]
    Full -->|yes| Low{a warehouse below level 10?}
    Low -->|yes| Raise[raise the lowest, if paid and within the cap]
    Low -->|no| Tell[round report: build another or all are full]
```

*Auto-upgrade of warehouses.*

## 13. Impact analysis

| Area | Impact | Action needed |
|---|---|---|
| Game rules (`packages/game_core`) | new rule at every inflow | stages 1 and 2 |
| Computer players / AI | must build, raise and trade | stage 3, tournaments |
| Saves and migration | option and highest era | default off and era 1 |
| Replays, commands, determinism | results change when the option is on | new determinism baseline |
| Backend / multiplayer | same rules on both sides | none beyond the version |
| UI and rendering | limit in the top bar, panel, auto menu | stage 4 |
| Balance | hoarding ends; late purchases need warehouses first | measure |
| Performance | one more lookup per inflow | cache the limit |
| Documentation and tests | encyclopedia text, rules article | stage 4 |

## 14. Risks and mitigations

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| K-01 | Computer players advance later (era V about 40 rounds) and games last longer (measured, 21.3) | high | high | stage 3 with tournaments before the option is on by default |
| K-02 | An AI reserve larger than the limit freezes its spending | high if unchanged | high | cap the reserve by the limit |
| K-03 | The limit feels like a punishment | medium | medium | show it early, say what is lost, option to switch off |
| K-04 | A source of income is forgotten | medium | low | a test that fills every store and runs each source |
| K-05 | "Store full" warnings every round annoy (income is lost in more than half of the rounds) | high | medium | a quiet mark in the top bar, no notice per round |

## 15. Open questions

| ID | Question | Options | Recommendation | Needed by | Status |
|---|---|---|---|---|---|
| Q-01 | How tight are the steps? | 300 to 250,000 (6.3) or 500 to 300,000 | 6.3; confirm with a larger run | stage 1 | Open |
| Q-08 | How strong is the brake? | factor 0.25 or 0.5 (measured); price as half of the current limit (not measured; by a rough estimate about three times harder late) | 0.5 | stage 2 | Open |
| Q-02 | Loot protection as well? | yes, no | not in the first version | stage 2 | Open |
| Q-03 | What do workers do with a full store? | waste it, stop and tell, go elsewhere | go elsewhere and tell | stage 4 | Open |
| Q-04 | Limit in running games too? | all games, new games only | new games only, as an option | stage 1 | Open |
| Q-05 | Do conquered warehouses count beyond 3? | yes, no | there is no maximum (D-09) | stage 2 | Closed |
| Q-06 | Is it right that cities stop growing at about level 21? | accept; exempt city upgrades (paid over several rounds); flatten their price | no hard stop without a maximum (D-09) | stage 1 | Closed |
| Q-07 | Is ending the hoarding enough? Income still outruns costs. | leave it; lower yields; dearer late upgrades | this concept first, then judge in play | after stage 4 | Open |

## 16. Implementation plan

| Stage | Scope | Exit criteria | Must not change | Depends on |
|---|---|---|---|---|
| 1 | `StorageRules`, option and highest era in the state, clipping at every inflow, option off | tests for every inflow; determinism unchanged | behaviour with the option off | Go |
| 2 | warehouse buildable, levels, prices | build and upgrade tests, save round trip | behaviour with the option off | 1 |
| 3 | computer players | tournaments: not weaker than today with the option on | AI with the option off | 2 |
| 4 | HUD, auto-upgrade switch, auto-harvest, encyclopedia, option on for new games | screenshots on desktop and phone | | 3 |

**Approval gate.** Not approved yet; topic for 2027 (D-11).

**Slicing into pull requests:** one per stage; stages 1 and 2 keep behaviour while the option is off.

Feature flags and compatibility: the game option. Rollback: switch the default off.

## 17. Test and validation plan

- Unit tests: limit and price per era; each inflow clips; stock above the limit stays; maximum level; the price per level owned.
- Determinism and replay checks: unchanged with the option off; new baseline with it on.
- Balance and AI tournaments: `acceptance_sim` paired games, option on against off, as in `docs/ai/measuring.md`.
- UI checks: top bar, warehouse panel and auto menu on desktop and phone.
- Acceptance criteria: in AI games no income goes past the limit, stores at rounds 100 to 300 are a third of today's or
  less, and era VI is still reached.

## 18. Review log

| Date | Reviewer | Scope | Finding | Resolution |
|---|---|---|---|---|
| - | - | - | not reviewed yet | - |

## 19. History

| Date | Change |
|---|---|
| 2026-12-25 | Kept as a draft and parked as a topic for 2027 (owner). |
| 2026-12-24 | No maximum number of warehouses (owner); price rises with every level; second measurement (21.3). |
| 2026-12-24 | Document created, with a first measurement. |

## 20. References

- Code: see 2.1
- Related docs: [measuring computer players](../../ai/measuring.md), [city fall](../../city-fall.md)
- External: none

## 21. Appendix

### 21.1 Method

`analysis/prototype.patch` is a throwaway prototype on main `01165f5f`: the limit at building income, harvest, market,
trade deals, loot and finds; warehouse prices and levels; building by the architect; the minimal computer player of 6.5.
`analysis/run.sh` plays four "mediumEnhanced" computer players on 8 maps (seeds 40001 to 40008), with and without fog of
war, up to round 500: 16 games per variant.

| Variant | Warehouses | Steps by era I to VI |
|---|---|---|
| off | no limit (today) | - |
| open | any number, level 10 | 500 / 1,000 / 2,000 / 15,000 / 20,000 / 300,000 |
| cap | at most 3, level 5 | the same |
| tight | at most 3, level 5 | 300 / 600 / 1,500 / 10,000 / 12,000 / 250,000 |

The second run (21.3) has no maximum: **brake25** and **brake50** use the steps of 6.3 and the rising price with factor
0.25 and 0.5 (`--brake`), next to **off** and **open** again.

To repeat it: apply the patch, `dart compile exe tool/acceptance_sim.dart -o <bin>` in `packages/game_core`, then
`analysis/run.sh <bin> <dir>` (the second run: `ARMS="off open brake25 brake50" analysis/run.sh <bin> <dir>`) and `python3 analysis/summarise.py <dir>`. The raw lines of the run reported here are in `analysis/results.jsonl`
(`python3 analysis/summarise.py analysis/results.jsonl`). Raw lines: `analysis/results.jsonl`.

### 21.2 Results

Run on 2026-12-24, 16 games per variant. "tight" is the set of steps proposed in 6.3, "cap" the wider one.

| | off | open | cap | tight |
|---|---|---|---|---|
| median largest store, era III | 495,956 | 202,000 | 32,000 | 24,000 |
| median largest store, era IV | 1,416,685 | 1,919,061 | 240,000 | 160,000 |
| median largest store, era V | 3,962,376 | 3,651,029 | 321,712 | 192,000 |
| median largest store, era VI | 15,664,706 | 22,040,547 | 4,902,268 | 4,000,000 |
| era III reached, rounds later than off (same map, median) | - | +4 | +12 | +7 |
| era IV reached, rounds later | - | +20 | +18 | +11 |
| era V reached, rounds later | - | +30 | +16 | +14 |
| players who reached era VI (of 64) | 26 | 32 | 37 | 43 |
| technologies at round 200 (median) | 56 | 42 | 49 | 50 |
| games decided before round 500 (of 16) | 16 | 11 | 16 | 16 |
| median last round | 214 | 412 | 408 | 404 |
| rounds in which income was lost (median player) | 0 % | 50 % | 67 % | 71 % |
| warehouse levels (median player) | 0 | 105 | 15 | 15 |

What follows from it:

- Today hoarding is real: the median largest store in era VI is 15.7 million, nine times the dearest technology.
- Any number of warehouses at a flat price holds stores down far less than three of level 5, where the medians sit at
  the limit. Compared era by era it even looks like no limit at all, because these games last longer; compared at the same
  round it does brake (21.3).
- The limit is reached most of the time, so much income is simply lost. It bounds the stores; it does not make
  resources scarce.
- Players advance a little later (7 to 18 rounds up to era V), yet more of them reach era VI, because games last about
  twice as long. Fewer games are decided in the first 200 rounds (8 without a limit, 4 with it). Sixteen games are too
  few to be sure of that; it has to be measured again with more.
- The largest store of any single player can lie above the limit: conquered warehouses counted in this run (not so with
  D-07, which was not measured), and a player who lost the library shows up under the earlier era with its old stores.

### 21.3 Second run: no maximum, rising price

Run on 2026-12-24 on the same maps, 16 games per variant; raw lines in `analysis/results-brake.jsonl`.

| median largest store of a player still in the game | off | open | brake25 | brake50 |
|---|---|---|---|---|
| round 100 | 181,066 | 48,276 | 30,902 | 29,727 |
| round 200 | 2,053,638 | 626,160 | 682,162 | 610,000 |
| round 300 | 6,724,287 | 3,175,686 | 1,932,983 | 1,553,952 |
| round 400 | 17,788,948 | 10,482,518 | 7,294,188 | 11,410,363 |

| | off | open | brake25 | brake50 |
|---|---|---|---|---|
| era IV reached, rounds later than off (same map, median) | - | +20 | +26 | +29 |
| era V reached, rounds later | - | +30 | +49 | +39 |
| era VI reached, rounds later | - | +85 | +72 | +42 |
| rounds in which income was lost (median player) | 0 % | 50 % | 52 % | 60 % |
| warehouse levels, median / most | 0 | 105 / 408 | 110 / 350 | 104 / 201 |
| games decided before round 500 (of 16) | 16 | 11 | 14 | 13 |
| median last round | 214 | 412 | 444 | 436 |

- Up to round 300 the stores are a sixth to a third of today's. Later income has grown so much that the brake weakens;
  a stronger one is Q-08.
- Much of this comes from the limit itself, the flat price (**open**) brakes too. The rising price is clearly better only
  around round 300 (about half of open), equal at round 200, and mixed at round 400.
- Era by era there is no gain in the last era: median largest store in era VI 18 to 23 million, without a limit 15.7
  million. Players there have had longer to fill their stores.
- Factors 0.25 and 0.5 give stores alike. With 0.5 the largest realm stops at 201 levels instead of 350 and era VI comes
  sooner, so it is proposed.
- The computer players lose more rounds than with a maximum of three. The likely reason, not checked: the prototype
  raises a warehouse whenever a store is nearly full, needed or not.
- Rounds 400 and up rest on few games without a limit, which mostly end earlier.

### 21.4 What the measurement does not show

- One computer level, and it is not tuned for the rule. The network player ("hard") was not measured.
- No human play, no autopilots of the player, no UI.
- 16 games per variant show the size of stores well, but not reliably who plays stronger.
