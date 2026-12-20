# Final review of `ConceptBorder.md` (reviewer 2, raw report)

Independent, read-only review requested by the project owner with the focus: software architecture (clean, nothing broken, no chaos in
the existing system, DRY and coding best practice). Raw report as delivered on 2026-12-20; the handling of each finding is in section 18
of the concept. Dart was not installed in the review environment, so nothing was run: every finding is from reading the code. Paths are
relative to `packages/game_core/lib/src/` unless stated otherwise.

**Verdict: not ready for a Go as written, but close.** The product rules are coherent. The gaps are in the architecture section (11), the
round-end order, and the bookkeeping of the document. F-01 to F-04 must be settled before PR 1 because they shape the `Territory` API.
The rest can be fixed as text.

## Findings, ranked

### F-01 (blocker for the PR 1 API): "a building's tile is always its owner's" collides with four other rules
- **Where:** R-05, 6.2 step 1, R-16/P-11, P-12, D-22, principle 6.
- **Problem:** With step 1, `ownerAt(b.position)` is always the building's owner, so "a building in foreign territory" (P-11, legacy
  buildings after a city fall) cannot be expressed. Three consequences are undefined:
  - Any foreign wall or enclave tile is "land owned by another player". Under D-13 the victim's legacy buildings sit inside the taker's
    city, so the taker's garrison is permanently within 2 tiles and fires `borderTension` or breaks a `guarantee`.
  - A unit standing on its own enclave tile is legal but cannot move, and expulsion skips it. That contradicts "no stranded units".
  - The "bare building tile does not count" clause of P-12 needs the same distinction.
- **Change:** Specify two layers in `Territory`. `claimOwnerAt(p)` is the result of steps 2 to 5. `ownerAt(p)` is the building owner if a
  building stands there, else `claimOwnerAt(p)`. Then define: a building is in foreign territory when `claimOwnerAt(b.position)` is
  another player; `borderTension`, the tower link and expulsion use `claimOwnerAt`; a unit on an own tile inside a foreign claim is
  treated as inside foreign land for expulsion.

### F-02 (major): the path finder integration in ADR-004 does not fit the code
- **Where:** 11.1, ADR-004, diagram 12.2 (`PathFinder --> TerritoryRules.mayEnter(state, unit, position)`).
- **Evidence:** `MovementRules.moveUnit` already enforces through `PathFinder.reachable(...)[target]` (`rules/movement_rules.dart:51`). A
  second check "in the move rule" is a parallel mechanism. `_Context` is cached per owner and layer; the enter answers are cached per
  (naval, captures) (`rules/path_finder.dart:880-942`, `1164`, `1232`). A per-unit, per-tile `mayEnter` with a status and deal lookup
  breaks that cache and the hot path.
- **Change:**
  - Split the rule into `TerritoryRules.accessOf(state, mover, landOwner)` returning open, needsWar or closed. It is a pure function of
    `state.diplomacy` only: deals live there, and `DealRules.settle` removes expired deals, so presence in the list means active.
  - `_Context` computes the set of closed owners once in its constructor, beside the existing `war` map, and keeps a reference to the
    `Territory`.
  - Put the tile check in `_enterAt` only, so it is covered by `enterCache`. It must come before the early return for aircraft at
    `path_finder.dart:1234`.
  - Reuse `reach` and `enterCache` only when the territory instance is identical and the diplomacy is identical. That replaces "extend
    `_sameBuildingPlaces` with levels".
  - `_baseFor` (the what-if copy with one building more, line 1135) must be refused when the added building is a source.
  - `PathFinder._memo` is keyed by the building list only (line 226). Call `clearMemo()` after an accepted `DeclareWar`, `Respond` or
    `EndDeal`.
  - The same closed-owner predicate serves `NavalRules.canLandOn` and `landing`, `ai_plan._landFlood`, the expulsion search and the UI.
  - Stealth aircraft (owner's request to foresee them): add a `UnitSpec` crossing capability and reserve a cache dimension now. Today all
    aircraft of an owner share one context.

### F-03 (major): the round-end order and the expulsion entry points are not specified
- **Where:** 6.2 expulsion, D-22, P-08, PR 6.
- **Evidence:** `nextTurn` heals, then sets `turn + 1`, then calls `withDiplomacyAged()` (`models/game/game_state.dart:1057-1070`).
  `_deepRound` first calls `DealRules.settle`, which silently drops expired deals, then counts border troops
  (`rules/diplomacy_rules.dart:359-406`). `endOfRound` returns early in games without deep diplomacy (line 338).
- **Problems:**
  - The overstay `borderViolation` needs to know which passage ended this round, and it must be counted before expulsion.
  - Expelled units land on the first tile outside the border, which is within 2 tiles of it. They trigger `borderTension` in the same
    round, also after a peace treaty that the text calls "nobody's fault".
  - Expulsion must run in every diplomacy mode (D-12), so it cannot live inside `_deepRound`.
  - "At each of these events" means calls from about seven rule sites (respond, end deal, leave alliance, found, upgrade, build,
    capture). That is scattered special-casing.
- **Change:**
  - Write the pipeline into 6.2: settle deals, record the overstay for passages that expired this round, expel, then count tension,
    excluding units expelled this round and pairs whose passage ended this round.
  - Use one entry point for expulsion, `TerritoryExpulsion.settle(state)`, called at two funnels only: in `executeCommand` beside
    `EventRules.afterCommand` (`commands/command_executor.dart:31`), guarded by "diplomacy or territory instance changed", and in
    `nextTurn` after `withDiplomacyAged()`.
  - Note that `PerceptionTracker._follow` then falls back to a full rebuild, because a unit outside the acting side moved
    (`rules/fog_of_war.dart:505`). That is correct but slower.
  - Specify the destination rules: stacking, a search per layer (land, water, air), and the fallback when no tile exists (a boat in an
    enclosed lake, an aircraft out of fuel range).

### F-04 (major): the cache design is under-specified and the key advice is wrong for this code base
- **Where:** N-02, N-03, C-04, 11.4.
- **Evidence and changes:**
  - **Keys.** `Position.hashKey` exists because the `CityArea._key` formula "piles up" in hash tables and "a look-up walks long chains"
    (`models/map/position.dart:9-14`). Prescribing "keys as in `CityArea._key`" for a map of 50,000 to 300,000 tiles repeats that. Use a
    chunked typed-data grid of owner indices, like `_EnterCache`, or `Position.hashKey`. Do not add another copy of the key formula:
    `city_area.dart:226`, `path_finder.dart:253` and `naval_rules.dart:60` already each have one.
  - **Slots.** "Separate slots for true and perceived" has no key, and `rules/` should not know about views. Use an identity fast path
    plus an `Expando` on the building list, as `CityArea` does. For reuse, use a bounded map keyed by a signature of the sources,
    computed in the same pass and verified by a full compare. Use `ListChanges.between` so that a list with only non-source changes
    costs the number of changes, not the number of buildings.
  - **Identity.** Reuse must return the identical `Territory` instance, so F-02 can key on it. `CityArea._reuse` allocates a new wrapper
    each time (line 223).
  - **Dependencies.** Claims ignore terrain, so state that `Territory = resolve(CityArea, buildings)`. It never reads the map or the
    events and never imports `game_world` (`CityArea` does, for names).
  - **Budget.** Stage 1 says "cheap enough, measured". Put numbers in: rebuild time at 2,100 and 10,000 sources, on native and on
    dart2js. `tool/web_bench` exists at the repository root.

### F-05 (major): D-18, D-19 and D-20 are in the wrong table
- **Where:** section 4, lines 185 to 187.
- **Problem:** The three decision rows sit inside the requirements table as five-cell rows in a four-column table. They are missing from
  the register in section 9, which jumps from D-17 to D-21. R-18 precedes R-14.
- **Change:** Move the three rows to section 9 and reorder.

### F-06 (major): "border pressure by building is impossible" is false for cities
- **Where:** ADR-002 consequences, A-04, 6.2 "the only way land ... changes owner", image 8 ("flips only by conquest").
- **Problem:** Step 3 is nearest-city-wins. A city founded on unclaimed land just outside a neighbour's countryside takes every
  countryside tile that is nearer to it. Example: A at level 1 at (0,0) with radius 5, B founded at (6,0); tile (4,0) flips to B.
  Levelling does the same. This is how `CityArea` already treats cores (`city_area.dart:283-293`). A-01 rejects influence for exactly
  this effect.
- **Change:** Either correct the four statements and add "units and outposts on flipped countryside" to 6.6, or make step 3 "oldest
  first on untaken tiles" like tiers 4 and 5. The owner should pick one.

### F-07 (major): `borderTension` and the rebound `guarantee` have undefined cases
- **Where:** D-22, D-24, Q-25.
- **Problems:**
  - Units standing on their own land count. With touching borders, every border-city garrison triggers the incident every 8 rounds and
    breaks any guarantee.
  - "Counts twice" does not say which kind. Today it is two `borderViolation` plus one `treatyBroken`, directed from actor to victim
    (`diplomacy_rules.dart:396-400`). `borderTension` is symmetric, so doubling it also punishes the victim.
  - After D-22, `borderViolation` can only fire in a game with a passage deal, so `hasCause` rarely has an input
    (`diplomacy_rules.dart:101-110`).
- **Change:** Decide whether units on own claimed land are exempt (I recommend yes). Record a guarantee breach as a directed incident.
  Fold both into Q-25.

### F-08 (major): the scenario kit calls the rule that stage 2 changes
- **Where:** 11.6 ("the kit is unchanged"), 16.2 ("Europe needs no change").
- **Evidence:** `CityFounder.foundNear` founds every start city through `BuildRules.foundCity` (`scenario/start/city_founder.dart:42`),
  one after another at level 1, where the claim radius is 5. In `europe_data.dart` no two sites of different nations are within 5 tiles,
  but BEL/NLD and MDA/ROU are at 6, and the founder shifts a city to the nearest free grass. A shifted or dropped start city changes
  `start_fingerprint_test`, `europe_start_test` and `scenario_start_test`.
- **Change:** State the dependency in 11.6. Add those three tests to the PR 4 gate. Note that `CityBuilder` places countryside buildings
  by raster country, not by nearest city, so some start farms will be enclaves from round 1 (scenario work, D-17).

### F-09 (major): build and settle checks should have one entry point
- **Where:** 11.1 (`TerritoryRules`: "found/build checks, `BuildAt` limit"), 6.5.
- **Evidence:** `foundCity` has its site check inline (`rules/build_rules.dart:310-316`), so the AI re-implements it in
  `expansion_module._freeLand` and inline in `hunt_module`. "Ask the territory" in each module would add a third copy.
- **Change:**
  - Extract `BuildRules.citySiteError(state, player, position)` and use it in `foundCity`, `expansion_module`, `hunt_module`,
    `settle_water` and the UI founding rings.
  - Put foreign territory and the tower link into `zoneError`, and call `zoneError` from `buildOnWater`. Keep `TerritoryRules` for
    crossing only.
  - Add `CityArea.claimRadiusFor(level)`: the expression `radiusFor + countrysideReach` already exists at `city_area.dart:383` and
    `scenario/start/city_builder.dart:84`.
  - Keep one radius table for the rules, the build preview and the AI.
  - Resolve the contradiction on `BuildAt`: R-08 says "not in foreign territory", 6.2 and P-12 say "own territory only". `BuildAt` is
    used only by the UI and REST (`services/controlService/game_action_service.dart:285`, `services/game/building_service.dart:19`), so
    either is safe for the AI and the kit.

### F-10 (major): gaps in the plan (section 16)
- **PR 6 is too big for "one reviewable theme".** Split it: 6a: `accessOf`, expulsion and the path finder support with tests, not
  reachable from commands (unused code, not a flag); 6b: wiring, AI and the prompt. Before PR 4, add a behaviour-neutral PR that makes
  the AI tolerate rejected commands, measured flat.
- **Between PR 6 and PR 8** the old `borderViolation` and `guarantee` are dead on main, because a unit at peace can no longer be within 5
  tiles of a foreign city. Say so, or move the redefinition into PR 6.
- **Not assigned to any PR:** the round report line and the tower build preview (6.4); new `ActionError` values and their texts;
  `docs/city-fall.md`; the fate of `CityFallPreview.lostBuildings`, `CityCapture.lost` and the fall UI in PR 5, which is larger than "S
  to M".
- **PR 8** must change `flutter_app/lib/ui3d/hud/diplomacy_details.dart:176` in the same PR: the switch over `IncidentKind` is exhaustive
  and will not compile otherwise.
- **`rules/` imports:** `test/structure/allowed_internal_edges.txt` "can only shrink". All needed edges exist. State that the new files
  import only `models/` and `rules/`.
- **Before the Go:** P-02, P-04, P-05, P-08, P-09, P-11, P-12, P-17, P-20, P-21 and P-23 are still "Proposed" while the plan depends on
  them. Confirm them in one decision row.

### F-11 (minor): wrong code references
- "The AirRules drop" (11.3, 16.1) does not exist. `rules/air_rules.dart` is fuel only; the drop is `NavalRules.disembark` with
  `dropRange`.
- `world_image.dart` and `WorldImage` are `world_picture.dart` and `WorldPicture`.
- `hud/nation_view.dart` is `faction_view.dart`.
- `ExploredArea` is in `flutter_app/lib/widgets/explored_area.dart`, not `mini_map.dart`.
- `autopilot/neural_agent.dart` does not exist in `flutter_app`.
- `tool/ai_duel.dart`, `determinism_check.dart` and `europe_sim.dart` are under `packages/game_core/tool/`.
- `determinism_check` stores no baseline; it prints checksums. "Re-baseline" means recording the lines in PR 0.
- 6.5 says the war declaration "may come after the army marches". `DiplomacyModule` already runs first in the turn
  (`agents/rule_based/rule_based_agent.dart:140`). The real change is not to stage inside foreign land in earlier rounds.
- `defence_module` builds towers through `goAndBuild` without `zoneError`. Add it to the stage 2 list.
- Client `MoveUnit` issuers missing from the list: `auto_harvest_service.dart`, `ui3d/troops/troop.dart`, `ui3d/plan/wall_plan.dart`,
  `ui3d/hud/plan_panel.dart`, `screens/game_screen_army.dart`.

### F-12 (minor): stale text
- 11.4: "Do not compute territory at all when borders are off."
- Header, lines 6 to 7: "several need a decision (section 15)". Only tuning is open.
- A-07 cites P-18 (now D-22). A-20 says "P-15 reaches the same" (superseded by D-14).
- K-07: "boats are blocked".
- Review log rows D4, D7, D11 and D14 still say "needs a decision".
- Glossary: "Core ... radius 2 to 6" (the maximum is 20). A harbour "on free land" is impossible: `zoneError` requires an own core beside it.
- "Excludes a passage deal as before" (6.2): nothing in the code does that.
- "Keep their land" (D-13): inside the taker's new claim a tower keeps only its tile.
- Appendix C: order 13, 15, 14, and it ends before D-21.
- Q table: Q-21 to Q-23 come before Q-18.

### F-13 (minor): smaller specification points
- `DealTerms.rounds` is shared by all lasting terms (`models/game/deal.dart:33`). "Exactly 10" forces 10 rounds on trade and sight in the
  same deal. Say so.
- The exclusion of passage and guarantee is needed across existing deals in `check` and `accept`, not only inside one set of terms.
- `NavalRules.spawnTile` reaches 4 tiles (`rules/naval_rules.dart:28`). A new boat can spawn in foreign water.
- Healing: precedence is undefined for a unit beside an own barracks that is an enclave; `minHeal = 5` collapses the 10 % and 5 % tiers
  for units with 50 health or less; `HealingRules.heal` takes no state today, so keep that and pass a zone callback, like
  `fractionFor`, and use the same zone enum for the tile card.
- P-11 has no war case. A captured enemy barracks inside enemy countryside cannot train.

## Verified correct
- The radius table, tile counts and growth levels match `CityGrowth.radiusFor` (maximum 20 at level 63; claim 23 gives 1,105 tiles). The
  core fill reaches at most radius + 2, so the core is always inside the claim.
- The `CityArea` cache description (identity, `Expando`, ring of 8, `_reuse` on city centres) and `countrysideCityOf` (highest level,
  not nearest).
- Diplomacy constants: `borderReach` 5, `borderTroops` 2, `borderCooldown` 8, `treatyRounds` 20, pact 10, alliance 15, peace lock 2.
  `hasCause` reads `borderViolation` and `cityTaken`.
- War ends all deals and records `treatyBroken`. `EndDeal` ends all deals with `dealEnded`. Deals are deep diplomacy only, 3 to 30
  rounds. `IncidentKind` has `symmetric` and tolerates unknown names in JSON.
- The 11.3 list of `DealTerms` rebuild sites is complete.
- `foundCity` does not use `zoneError`. `buildOnWater` has no zone check. `buildAt` has no unit and no distance check. `trainUnit`
  spawns on the building tile. `disembark` bypasses the path finder. Aircraft skip the building marks.
- `_sameBuildingPlaces` ignores levels and `_sameWars` compares only war.
- `CityFall` demolishes by home city and gives the taker what stands in the new core.
- Healing as described; the AI has no healing logic. `zoneError` is called by exactly the seven modules named. `_freeLand`, `siteOk`,
  `_declareWar`, `landReachable`, `_landFlood`, `guaranteePoints` 8 and `guaranteeStrength` 0.8 exist.
- No new command is needed. The neural features do not enumerate `IncidentKind`. Image 8 matches D-18 and D-23.
- The section structure follows `concept_template.md`. The Europe note agrees with D-14, D-17 and D-23.

## Order of fixes
1. F-01 and F-06: one owner decision each, then text.
2. F-02 to F-04: rewrite 11.1, 11.4, ADR-004 and ADR-006.
3. F-05, F-11, F-12: mechanical edits.
4. F-07 to F-10, F-13: additions to 6.2, 11.6 and 16.
