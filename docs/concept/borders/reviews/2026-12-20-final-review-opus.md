# Final review of `ConceptBorder.md` (reviewer 1, raw report)

Independent, read-only review requested by the project owner with the focus: software architecture (clean, nothing broken, no chaos in
the existing system, DRY and coding best practice). Raw report as delivered on 2026-12-20; the handling of each finding is in section 18
of the concept. Line numbers in brackets refer to the concept as reviewed.

## Findings, ranked

**F-01 · BLOCKER · 11.6 ("The kit is unchanged"), 16.2 ("Europe ... can land before or after any stage")**
- **Problem:** The scenario kit founds every start city through the game rule. `scenario/start/city_founder.dart:42` calls
  `BuildRules.foundCity`. Stage 2 makes `foundCity` refuse foreign territory (D-25). Factions are founded one after another, so a later
  faction's site inside an earlier faction's level-1 claim (radius 5) is refused. The spiral then moves the city or drops it.
- **Effect:** Europe starts change in stage 2, not only in the scenario work.
- **Tests at risk:** `test/europe_start_test.dart:99` (each country has 6+ cities) and `:104` (capital within reach). Small countries
  (Benelux, Slovenia) are the likely failures. The start fingerprints move as well.
- **Recommendation:** Treat start placement as scenario data. `CityFounder` should place centres the way `CityBuilder` already does,
  directly, with today's core and gap checks inside the kit, not through `foundCity`. Do this in a byte-identical kit PR before stage 2.
  Otherwise PR 4 must own the Europe changes, and the scenario-engine work stream must be told. Correct 11.6 and 16.2 either way. Add a
  line to the Europe handover note.

**F-02 · MAJOR · Sections 4 and 9 (decision log broken)**
- D-18, D-19 and D-20 are rows of the requirements table [185-187] and are missing from section 9, which jumps from D-17 to D-21.
- R-18 [188] sits between them, out of order.
- The README rule says "decisions are never rewritten", so the log is the source of truth and it is incomplete.
- **Fix:** Move D-18 to D-20 into section 9 in order. Put R-18 after R-17.

**F-03 · MAJOR · 11.4, K-10: stale route memo after a war declaration or passage**
- `PathFinder._RouteKey` (`path_finder.dart:219-227`) keys a route by unit kind, owner, start, target, node limit and the identity of the
  buildings list. Diplomacy is not in the key.
- The memo lives for the whole AI turn (`rule_based_agent.dart:81-87`), and so does `_failedTargets`.
- The concept requires "declare war first, in the same round, then move" (6.5). Routes that came back `_noRoute` before the `DeclareWar`
  then stay "no route" for the rest of that turn. The same happens after a passage deal is accepted.
- The concept lists `_sameBuildingPlaces`, `_sameWars`, `_buildingsKept` and the reach/enter caches, but not `_memo` or `_failedTargets`.
- **Fix:** Add a border epoch to `_RouteKey`, for example the identity of the closed-owner set (F-04). Alternatively, call
  `PathFinder.clearMemo()` whenever an issued command changes `state.diplomacy`. Add both to 11.4 and K-10.

**F-04 · MAJOR · 11.1, 11.4, 12.2: PathFinder integration is heavier than needed and has no single source of truth**
- The concept proposes making `_sameBuildingPlaces` level-aware and `_sameWars` status-aware. That would throw away the building marks
  on every level-up and relation change, although building marks do not depend on territory. `TerritoryRules.mayEnter(GameState, Unit,
  Position)` as a per-tile call would also run on the hot path.
- **Cleaner design:**
  - (a) `Territory` depends only on buildings, map and terrain events, never on diplomacy.
  - (b) Add one function, `TerritoryRules.closedOwners(state, player)`: the owners whose land is closed to the player (peace, pact, no
    passage). Compute it once per `_Context`, like the `atWar` memo in `_Context(...)`.
  - (c) The gate goes into `_enterAt`. `_enterFor` already caches its result per tile and context, so each tile is looked up once.
  - (d) Context reuse (`path_finder.dart:929-940`, `993-999`) also requires the same `Territory` object and an equal closed set. Leave
    `_sameBuildingPlaces` and `_sameWars` unchanged.
- **Reuse:** `closedOwners` is then the single definition that PathFinder, disembark/landing, expulsion, the AI and the UI all read.
- **Doc updates:** Update 11.4 and the class diagram: `PathFinder --> Territory`, and `closedOwners` replaces per-tile `mayEnter`.

**F-05 · MAJOR · 6.2 "Expulsion", ADR-006, 12.7: scattered triggers, a duplicate mechanism, and undefined parts**
- **Scattered triggers:** Six trigger events in different rule functions (peace treaty, `EndDeal`, leaving an alliance, a city founded or
  grown, a building placed) would put special cases into several rules. `executeCommand` already has a post-command funnel
  (`command_executor.dart:27-33`: `EventRules.afterCommand`, `FogRules.afterCommand`).
  - **Fix:** Run one `TerritoryRules.afterCommand(before, after)` there, before the fog step, only when `diplomacy` or the claim sources
    changed. Add one call in `GameState.nextTurn` after `.withDiplomacyAged()`, for the natural end of a passage.
- **Duplicate mechanism:** `TerrainEvents._displace` and `_nearestDry` (`terrain_events.dart:590-640`) already do a deterministic "move
  units to the nearest valid tile". It is a ring search ordered by Manhattan distance, not a BFS over walkable tiles.
  - **Fix:** Extract one nearest-tile helper with an acceptance predicate and use it for both. Decide whether connectivity is required: a
    ring search can jump a strait.
- **Undefined:**
  - Rules per domain (land / water / air).
  - What happens when no tile is found.
  - A unit standing on its own enclave tile (R-05) inside a peace partner's land is "not foreign", so it is never expelled. Every
    neighbouring tile is closed, so it is stuck; in a pact, for 10 rounds. That conflicts with principle 6.
  - How the passage-overstay `borderViolation` is recorded. `_deepRound` removes expired deals in `DealRules.settle` before it computes
    incidents (`diplomacy_rules.dart:316-318`), so expulsion should return a report (unit, landowner, reason) that `DiplomacyRules`
    records.
- **Missing feedback:** No UI or round-report notice for expelled units.

**F-06 · MAJOR · 11.3, 16.1: "the AirRules drop" does not exist; landing funnels and boat spawns are missed**
- `rules/air_rules.dart` has no drop. Paratroopers drop through `NavalRules.disembark` with `dropRange` 4 (`naval_rules.dart:137`). This
  error was carried over from the earlier review.
- **Put the check in the existing landing funnels.** Add it to `NavalRules.canLandOn` and `NavalRules.landing`, not only to `disembark`.
  These are already used by `MovementRules.validMoves` (`movement_rules.dart:138`), `fleet_module.dart:179, 254`,
  `hunt_module.dart:999, 1049` and `air_module.dart:457, 509`. The rule-based AI then inherits the rule, and several rows of the AI
  table in 6.5 shrink to "check only".
- **Boat spawns:** `TrainingRules.trainUnit` places boats through `NavalRules.spawnTile`, up to 4 tiles from the harbour
  (`training_rules.dart:36-38`, `naval_rules.dart:28-39`). That tile can be foreign water. `spawnTile` must skip it; P-11 covers only the
  building tile.

**F-07 · MAJOR · C-02, N-05, 13, 16.3, 16.4: wrong model of "re-baselining determinism"**
- There is no stored baseline to update. CI runs `determinism_base_vs_head.sh` (`.github/workflows/tests.yml:87-100`), which requires
  byte-identical results on base and head.
- Every rule PR (3-9) will therefore turn this job red by design.
- **Rewrite the gates:** PRs 0-2 and all preparatory refactors (F-17) must keep the job green, which proves they change nothing. Rule
  PRs: the red result is expected and noted in the PR text. Determinism is shown by two runs of head with equal output. Agree with the
  owner how the red job is accepted.

**F-08 · MAJOR · 6.2 Diplomacy, D-24, Q-25: guarantee breach and incident constants**
- **Ambiguity:** "A breach ... counts twice" does not say which incident is recorded. `borderTension` is planned as symmetric (like
  `sharedWar`, `IncidentKind(..., symmetric: true)`). Recording it twice would cost the innocent side opinion as well.
- **Recommendation:** Keep today's breach branch unchanged (`diplomacy_rules.dart:336-347`: two `borderViolation` plus `treatyBroken`,
  asymmetric) and swap only the trigger test. Then `hasCause` keeps its input, and the open half of Q-25 ("is a breach a cause for
  war?") is answered "yes" without new code.
- **Constants:** `borderTroops = 2` and `borderCooldown = 8` already exist with the proposed values; reuse them. Replace `borderReach = 5`
  with a tension reach of 2. Define `borderTension('Troops at the border', -4, 10, symmetric: true)` in the enum, so the numbers live in
  one place.
- **Serialization:** `IncidentKind` is written by name (`diplomacy.dart:189-198`), so new values are safe.
- **UI:** `incidentText` (`diplomacy_details.dart:175-185`) is an exhaustive switch. The label must ship in the same PR or flutter will
  not compile.

**F-09 · MAJOR · R-03, ADR-002, 6.2 ("the only way..."), image 8: contradiction for cities**
- Cities are a tier, and countryside resolves by "nearest wins". A younger city founded on unclaimed land at the edge of an older foreign
  city's countryside takes every tile nearer to it. R-03 ("a younger source never takes land from an older one of the same tier") is
  therefore false for cities.
- The same city also takes foreign countryside, not only foreign tower and outpost land. That makes the "only way" sentence, ADR-002's
  "border pressure by building is impossible", and image 8's "flips only by conquest" wrong too. Foreign units on those tiles are then
  expelled.
- **Fix:** Limit R-03 to tiers 4 and 5. State the countryside effect explicitly and add a test vector. This is a wording fix, not a rule
  change.

**F-10 · MAJOR · 9, 16.4: the plan rests on rows that are still Proposed**
- P-02, P-04, P-05, P-08, P-11, P-12, P-17, P-20, P-21, P-23 and ADR-001/002/004/006/007 are all still "Proposed". History [1128] says only
  Q-03 and Q-25 stay open, and the header calls the review rules "Proposed ... need a decision".
- **Fix:** Add "confirm every Proposed P-row and ADR (or mark it Decided)" to 16.4 "Before the Go".

**F-11 · MAJOR · 2.1, 11.1: two notions of "whose land" stay in the code**
- **(a) The claim radius is copied in four places.** `radiusFor + countrysideReach` appears in `city_zones.dart:41`,
  `architect_sites.dart:37`, `world_overview.dart:40` and `scenario/start/city_builder.dart:84`. Territory would be the fifth. Add
  `CityArea.claimRadiusFor(level)` and use it everywhere.
- **(b) "The city whose countryside this is" has two meanings.** Territory uses the nearest city. `countrysideCityOf` uses the
  highest-level city in reach; it drives the yield bonus, `round_report.dart:78`, `action_panel_3d.dart:255` and `building_info.dart:78`.
  Decide explicitly which one the bonus follows, for example for a farm whose tile is now foreign.
- **(c) The countryside rule would be implemented twice.** "Nearest city, older on a tie" already exists in `CityArea._make`. Compute
  countryside ownership in `CityArea`, or in one shared function, rather than again in `Territory`.
- **(d) There would be two legacy predicates.** `CityArea.isLegacy` (foreign core) and "in foreign territory, cannot train" (P-11). Use
  one predicate for both `TrainingRules` and the UI badge.
- **(e) Two drawings of nearly the same land.** The dashed countryside ring in `city_zones.dart` would sit next to the territory layer.
  Retire or derive it in stage 1.

**F-12 · MAJOR · 11.4, N-03: the cache specification does not fit how CityArea works**
- `CityArea._reuse` returns a new object that shares `_owner`, so `Territory` cannot key on the identity of the `CityArea` it read. Expose
  something like `CityArea.sameLand(a, b)` (identical `_owner`).
- **Cache structure:** Use an `Expando` per buildings list plus a map-identity check, as `CityArea._kept` does. That handles 36
  perceived lists without counting slots. Riverpod `copyWith` copies keep the list identity and hit the cache. For reuse, use
  `ListChanges.between` hints, as PathFinder does, instead of an O(n) compare on every new list.
- **Rebuild cost:** "Recomputed only when the set of sources changes" still means a full rebuild on every farm, mine or camp built, which
  is the most common AI command. An appended outpost is youngest in its tier, so it only fills unclaimed tiles in its diamond. Specify
  that O(claim) incremental path.
- **Inputs:** List all of them: buildings, map site status, terrain events.
- **Benchmark:** Measure the AI pattern (perceived lists per player per command), not only one rebuild.
- **UI:** Derive territory through a provider that selects `(buildings, map)`.

**F-13 · MAJOR · 17, 16.3: no list of existing tests and consumers that encode the old rules**
- **Core tests:** `city_fall_test`, `diplomacy_deep_test`, `diplomacy_deals_test`, `research_test` (healing), `europe_start_test` (F-01),
  and AI behaviour tests around towers and siege (`city_breach_test`, `tower_breach_test`, `medium_next_test`).
- **CityFall consumers:** `flutter_app/lib/ui3d/hud/building_fall.dart:33-38` ("... demolished"), `round_report.dart`, `round_digest.dart`,
  `CityCapture.lost` in `game_events.dart`, and `docs/city-fall.md`. `CityFall.preview`'s `lostBuildings` becomes always empty.
- **New `ActionError` values** need entries in the switches at `send_build.dart:136` and `send_build.dart:151`, `action_panel_3d.dart:299`
  and `ui3d/plan/wall_plan.dart:120`, which compares against `foreignCityArea` and would silently miss a new value.
- **Fix:** Add this inventory per PR.

**F-14 · MINOR · ADR-004, 16.4 gates: refusals have no error of their own**
- `MovementRules.moveUnit` returns `noPath` when `reachable` lacks the target (`movement_rules.dart:51-55`), so a border refusal looks like
  terrain.
- **Fix:** Name the errors, for example `foreignTerritory` (build/found) and `borderClosed` (move into foreign land). The gate "the
  rejected-command and `noPath` counts must not rise" cannot be met: K-14 expects new refusals. Make it "within the agreed band, and no
  stalls".

**F-15 · MINOR · 6.4, 12.3, ADR-007: the what-if search belongs in rules**
- A UI copy of the state at war rebuilds and evicts PathFinder's two contexts per owner (`_Context.of`). The AI needs the same answer:
  `diplomacy_module` and `ai_plan` must know which owners must be at war before a target is reachable.
- **Fix:** Add one rules function, `TerritoryRules.ownersToCross(state, unit, target)`, implemented as one search that treats the closed
  owners as open and reports which of them it crossed. A route can cross two players' land; say whether the dialog handles that.

**F-16 · MINOR · D-18, 11.1: HealingRules wiring**
- `HealingRules.heal` is pure over lists plus callbacks (`game_state.dart:1057-1062`). Keep it that way: `nextTurn` passes a
  `tierOf(Unit)` callback built from `Territory` and `CityArea`, so HealingRules does not depend on GameState.
- "Next to an own centre" now exists twice (`HealingRules._healed` and `EventRules._atOwnCentre`, which the plague uses). Make the tier
  function the single definition.
- Define precedence for a barracks that stands in foreign land: the barracks rate or 0?

**F-17 · MINOR · 16.3: PR slicing**
- PR 6 (L) mixes plumbing and behaviour. Split off a behaviour-neutral PR first: `closedOwners` returning an empty set, the memo key (F-03),
  the `afterCommand` hook (F-05), the new `ActionError` values, the `canLandOn`/`spawnTile` seams. CI's determinism job proves it changes
  nothing. This is a refactor, not a flag, so D-16 holds.
- The same applies to `DealTerms.passage` with its JSON and the duplicate-check helper.
- Between PR 6 and PR 8, the old `borderViolation` ("within 5 tiles of a city") can no longer fire, because claims are at least 5.
  `hasCause` and `guarantee` are dead in that window. Put PR 8 together with PR 6, or right after it.

**F-18 · MINOR · 11.3, P-09: DealTerms**
- `rounds` is shared by all lasting terms of one deal (`deal.dart:30-31`). Bundling passage (exactly 10 rounds) forces any trade or sight
  in the same deal to 10 rounds, while `DealWeights.sightRounds` is 20 and `traderRounds` is 15. Rule: passage stands alone in its deal.
- The overlap check is duplicated in `check` and `accept` (`diplomacy_deals.dart`). Extract one `_overlaps(a, b)` helper before adding
  `passage` and the guarantee exclusion.
- Consumers missing from the list: `diplomacy_3d.dart:209, 509`, `tool/play.dart:487` (help text), the proposal construction at
  `diplomacy_module.dart:492-497`.
- Rejecting a passage deal between allies is worth stating.

**F-19 · MINOR · 6.5: AI items not listed**
- The AI must withdraw units before a passage ends. Without that, AIs will regularly overstay and earn `borderViolation`.
- Add `NavalRules.canLandOn` inheritance (F-06) to the "check only" row.

**F-20 · MINOR · 6.3, 6.9: the source table is not exhaustive**
- Flak tower, airfield, dam and the city-life buildings have no stated radius, and nothing says whether a flak tower counts as a "tower"
  for linking. Implement claims as an exhaustive `switch` over `BuildingType` (one function, also used by the build preview in image 5),
  so a new type forces a decision. Radii should use `effectiveLevel`.

**F-21 · NIT · stale statements and wrong references**
- [682] "Do not compute territory at all when borders are off" contradicts D-16.
- `world_image.dart` / `WorldImage` [640, 1148] do not exist: it is `flutter_app/lib/ui3d/render/world_picture.dart` (`WorldPicture`).
- `nation_view.dart` [1149] is now `faction_view.dart`.
- `ExploredArea` is in `flutter_app/lib/widgets/explored_area.dart`, not `mini_map.dart` [378].
- `autopilot/neural_agent.dart` [417] is `packages/game_core/lib/src/agents/neural/neural_agent.dart`.
- The tools live in `packages/game_core/tool/`.
- `build_helper.goAndBuild` does not call `zoneError` [408]; its callers do (`build_helper.dart:13-26`).
- Glossary "Core ... radius 2 to 6" should be 2 to 20 (max at level 63).
- Image 8: the stage boxes are in order 1-2-3-4, but the plan is 1, 4, 2, 3; "Settler needs unclaimed land" should be "unclaimed or
  own" (D-25); "flips only by conquest" is wrong (F-09).
- Ordering: Q-21 to Q-23 come before Q-18; Appendix C has item 15 before 14. The README says "Draft, reviewed" while the document says
  "Draft".
- C-04 "integer only": scope it to the derivation (healing already uses doubles).
- The web-safe tile-key formula is already written out about 38 times in `lib/src`. Territory should use one shared key helper.

## Verified correct
- **CityArea** (`city_area.dart`): cores use the nearest city, older on a tie with strict `<`, and the centre is forced onto its own
  core; four cache levels (identity, `Expando`, a ring of 8, and `_reuse` comparing id, owner, level, position and order); `_key`,
  `_tile` (base tile under terrain events), `countrysideReach = 3`, `countrysideCityOf` picks the highest level, `homeCityOf`,
  `isLegacy`.
- **Radius arithmetic:** `CityGrowth.radiusFor` gives claim radii 5...23 and tile counts 61...1,105, all correct. `maxLevel` 63,
  `maxRadius` 20.
- **HealingRules:** the centre or barracks at distance <=1 gets the full rate, elsewhere a quarter with research, `minHeal` 5. Plague
  blocks healing away from the centre. It runs in `nextTurn` on the true state.
- **DiplomacyRules:** war only from peace; peace lock; a declaration of war ends every deal and records `treatyBroken` (deep diplomacy
  only); the `_deepRound` border-violation logic and the guarantee breach (counted twice, deal ended); `hasCause` uses `borderViolation`
  and `cityTaken`; constants: pact 10, alliance 15, peace lock 2, `treatyRounds` 20.
- **DealTerms/DealRules:** every rebuild site listed in 11.3 is accurate. Rounds 3-30. Deep diplomacy only, no deal at war, no terms on
  a pact or alliance, `EndDeal` ends all deals with a `dealEnded` incident, expiry in `settle`. `guaranteePoints` 8,
  `guaranteeStrength` 0.8, Very easy and Easy behaviour as stated.
- **PathFinder:** `_enterAt` lets aircraft skip building marks; `_sameBuildingPlaces` ignores level; `_sameWars` compares war only;
  contexts are per owner and layer, enter caches per naval and capture flag.
- **CityFall:** the home-city demolition belt and the inside-new-core handover are as described. D-19 is already today's behaviour
  inside the new core.
- **Placement entry points:** `foundCity` does not use `zoneError`; `buildAt` has no unit; `buildOnWater` has no zone check; `trainUnit`
  spawns on the building tile; `disembark` does not use the path finder.
- **Building age:** builds append and captures/upgrades replace in place, so list order works as age (P-20 holds).
- **Infrastructure:** sight 12; allies share sight (`Vision.sideOf`); `IncidentKind` is serialized by name; the commands
  `DeclareWar`/`MoveUnit` and `BuildAt` exist in the codec; every agent command goes through `AgentSession.issue` into `executeCommand`.
- **AI modules:** the seven modules said to call `zoneError` do.
- **Scenario kit:** `CityBuilder` places directly, without rules.
- **Import graph:** `rules -> models` and `models -> rules` are already allowed edges, so `Territory` in `rules/` and a call from
  `GameState.nextTurn` add no new edge.

## Verdict
The direction is sound: the territory is derived and never stored; it lives in `rules/` and is pure; the rules sit in the existing
funnels; crossing is two recorded commands. It is not ready for a Go. Before the Go:
- **Stage 2:** fix F-01, the scenario kit's use of `foundCity`. As written it breaks main.
- **Decision log and Proposed rows:** repair the log (F-02) and confirm the Proposed rows (F-10).
- **Architecture text:** rewrite it around one `closedOwners` function and a separate territory gate in PathFinder (F-03, F-04).
- **Expulsion:** run it as one post-command hook plus one round-end call, reusing the existing displacement code (F-05).
- **References and gates:** correct the entry points (F-06) and the determinism process (F-07).

These are document changes. None of them reopens a product decision.
