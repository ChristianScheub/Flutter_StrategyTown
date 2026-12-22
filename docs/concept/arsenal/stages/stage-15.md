# Stage 15: AGI and the research victory

Gameplay merged in #403 and #404. Dependencies from section 12.7: 4, 6, 8, 14 (L, risk Medium).

`Technology.chapterCostShare` and `tradable`; the share rule of `EraRules.costOf`; `agi_1` and `agi_2` in `techs_digital_age.dart` (they close the science branch; `agi_1` requires the 39 other technologies of era VI); `ResearchRules.victoryTech`, `victors` and `raceOf`; `GameState.researchVictory` (written only when false), the `_gameOver` branch, `winnerIds`, `victoryKind` and the wider cache key of `isGameOver`; `TechTradeRules.problem` with `notTradable` and `EventRules.pickFind` skipping both technologies; the tools that grant the whole tree (`--alltech` of `tool/tournament.dart`, the `alltech` argument of `tool/ai_sim.dart` and `tool/fort_sim.dart`) skip `victoryTech`; `GameSetup.researchVictory`, `SetupOption.researchVictory`, the lines of `SetupOptions` and `StartOptions`, `GameStateNotifier.setResearchVictory`, the options-panel row and the hiding of the option for every scenario (the coordination rule of section 16, K-22); the research cards, the HUD badge and banner and the game-over title; the AI reserve (`AiPlan.agiReserve` through `AiPlan.canSpend`, called by every spending module, `ai_agi_reserve_test`) and race awareness (`AiView.researchRace`, `ResearchModule`, `DiplomacyModule`, `HuntModule`, `SiegeModule`; 6.5); `research_priority_test` entries

## The six standard exit criteria (every pull request; concept 3996-4033)

1. Tests (`dart test` in `packages/game_core`, `flutter test` in `flutter_app`; CI time at most half of `timeout-minutes`).
2. Analyzer (`dart analyze` findings no more than the baseline: 114 for `game_core`, 79 for `flutter_app`).
3. Determinism (`determinism_head_twice.sh` PASS; a content pull request turns `determinism_base_vs_head.sh` red only in the sets marked
   `reachable by this PR: yes`, with the set table, the regenerated files and their table in the description; a pull request that changes no game
   keeps it green).
4. Performance (a pull request that adds no rule or AI behaviour keeps the counters of `save-mid`, `save-late`, `calls-mid` and `calls-late` equal to the base; for any other the per-call ratios stay within N-02).
5. Models are optional and never a gate.
6. Balance and performance follow section 16, subject to D-82. Leave missing evidence open.

## Exit criteria from section 16

- [x] **`agi_cost_test`** (`agi_1` plus `agi_2` is 3 x the sum of the 39 ordinary technologies of era VI per resource, each payment at most `Resource.maxAmount` = 999 999 999)
- [x] **`research_victory_test`** (game over and the winners with the option on and off, an ally of the victor does not win, two victors in one round both win, a library lost in the completion round, an eliminated victor does not win, the cache is refreshed when only the research changes, built directly (a state whose research map gains `agi_2` by `copyWith` in the same turn: `isGameOver` flips), and `victors` runs 0 times over 100 moves, hits and harvests)
- [x] **`tradable` tests** (a deal, a direct call of `TechTradeRules.problem` and a find site refuse both technologies; the theft of stage 9 asks the same function and has its test there)
- [x] **`setup_option_test`** (the option is hidden and true in every scenario, a stale `false` of the free game is overridden, the free game offers the row)
- [x] a free-game save without the key is byte-identical (the checksums are unchanged; `checksum == checksumOfText` for a state with the option off)
- [x] the balance tool reports the elapsed time until AGI II payment for each eligible late_r300 economy, at most 150 rounds in the isolated funding test (D-118). See [payments](../analysis/agi-payments.txt) and `agi_reference_test.dart`.
- [x] **the research victory is reachable in a long game by a strong player, and not early** (K-21; added after the review of stage 3, D-46; the owner may revisit the cost level of era VI before this stage, and the agent changes no owner number but the proposals of this box): in the 20 seeded free games of 600 turns from era I (`tool/agi_pace.dart`, the same games as the box below) **no research victory falls before round 300 (proposal, gating)** and the games in which a strong player (Hard, `advanced`) wins by research do so **before round 600** (the share is reported, as in the box below); a game that ends earlier than round 300 is a finding: the base costs of the technologies of era VI or the AI reserve are raised by a new decision row until none does, and the estimate of 6.2.10 is recomputed; a run in which none of the 20 games ends by research is a finding of the other kind and is written on the status line for the owner (the first design of 6.2.10 was unreachable for any economy of the game, D-46)
- [x] the trade value of the technologies of era VI stays within the band of `era_rules_test` ("what a technology is worth in a trade", D-47): every technology that can be traded is worth 0.3 to 1.0 of the summed price of its research, so a technology that a later stage adds with a base cost outside the band moves the test and not the table; `agi_1` and `agi_2` (`tradable` false) are the only ones that skip it
- [x] the Hard research module starts both chapters in order on each of those same budgets, AGI I by round 60 and AGI II by round 150 after ordinary era VI completion (D-118). See [payments](../analysis/agi-payments.txt) and `agi_reference_test.dart`.
- [x] **the alliance rules of 6.2.10 rule 10** (`alliance_agi_test`: `DiplomacyRules.leaveAlliance` is refused with `allianceLocked` in the first 15 rounds of an alliance and **accepted at once when an ally runs `agi_2`** or holds `agi_1` and starts `agi_2`, for a human and for an AI; from `basic` on the AI neither proposes nor accepts an alliance with a player that holds `agi_1` or runs `agi_2`; an `advanced` AI that has an ally running `agi_2` ranks it as its top threat, does not hack it while allied, leaves the alliance in the round after the start although its reputation is below the floor of `_betrayIfWinning` (a seeded test with a low reputation; the command is the existing `LeaveAlliance`) and **declares war on the former ally within one turn**)
- [x] **`ai_agi_reserve_test`** also holds the case "a rival runs `agi_2`: the AI pays a hack and a missile below the reserve" (6.5)
- [x] `tool/agi_pace.dart` also prints the round of the first research victory in 20 seeded free games of 600 turns from era I (PR 15.4; the share of games that end by research is reported and not gated, only the floor of the box above gates: if fewer than 5 of the 20 end by research, the status line at the end of this section says so in plain words for the owner, and the agent changes no owner number)
- [x] the performance gate of N-02 holds (N-09)

## Implementation slices

- [x] **15.1** `Technology.chapterCostShare` and `tradable`, the share rule of `EraRules.costOf`, `agi_1` and `agi_2`, `agi_cost_test`, the `notTradable` check in `TechTradeRules.problem` and in `EventRules.pickFind` with their tests.
- [x] **15.2** `GameState.researchVictory`, the `_gameOver` branch, `winnerIds`, `victoryKind`, the cache key, `ResearchRules.victors` and `raceOf`, `research_victory_test`; the lock exception of `DiplomacyRules.leaveAlliance` (one condition that reads `raceOf`) with `alliance_agi_test`.
- [x] **15.3** The option: `GameSetup`, `SetupOption`, `SetupOptions`, `StartOptions`, `GameStateNotifier.setResearchVictory`, the options-panel row and the hiding for every scenario, `setup_option_test`; under the coordination rule of section 16 (K-22).
- [x] **15.4** AI (the derived spending reserve in `AiPlan.canSpend` with its `against` argument and the calls of every spending module, the exemption of payments against a leader, `ai_agi_reserve_test`; the race awareness; no alliance with a leader and leaving at the start of `agi_2`, then the declaration of war, in `alliance_agi_test`), UI (the research cards, the badge, the banner, the game-over title) and the balance tool of K-21, `tool/agi_pace.dart` (new, built first in this pull request; section 17), with the measurement, including the report of the first research victory in 20 seeded free games of 600 turns from era I (its floor, round 300, gates; the checklist of stage 15) and the share of rounds in which the reserve stops an AI's training (a freeze that a Proposed decision row answers with a floor, 6.5). *Stage 16*

## Appendix A and C checks

- [x] `models/units/unit_factory.dart` — one `case` per new type in the exhaustive `createUnit`: an armed type `throw StateError('built from the unit table')`; the unarmed `awacs`, `reconDrone`, `spy`, `mobileRadar` and `transportHelicopter` join the `CivilianBoat.create` case of `scoutPlane` and `transportPlane` (the class name is misleading, it builds from the table; Appendix C)
- [x] `models/research/technology.dart` — new fields with defaults (`detectionBonus`, `hackResistance`, `enablesHack`, `chapterCostShare`, `tradable`); the 22 new technologies of eras I to V **appended at the end** of `TechTree.standard`, with each requirement checked against the real ids; existing technologies that gain an unlock or an effect (`siege_crews` and `heavy_ordnance` unlock `catapult` and `howitzer`, `armoured_warfare` the light tank, the mechanized infantry and the self-propelled gun, `anti_air` the mobile flak, `radar` the mobile radar and its detection bonus); technologies of this plan with a second unlock, counted once in the stage that introduces them (`rotorcraft` the two helicopters of stage 13, `anti_tank_weapons` the tank destroyer, `jet_engines` three aircraft, `integrated_air_defence` the SAM launcher)
- [x] `rules/era_rules.dart` — the sixth row; literals removed, thresholds derived; the key technology of the previous era in `keyTechs`; `visibleRivals :204-223` skips concealed units (F8); the share rule of `costOf` and `_scaled` for `chapterCostShare` (a second pass over the era after the ordinary technologies are scaled; Appendix D); `skyAndSeaTechs` derived from the sizes of eras I to III (stage 0, 6.2.4 rule 6; read by `agents/rule_based/doctrine.dart:75`)
- [x] `rules/research_rules.dart` — tick skip by drag; `hackedUntil` (and `hackedBy`, D-70) carried through the rebuild at lines 502-505; `victoryTech`, `victors` and `raceOf` (the library rule of `advance` at `:493-505` stays as it is)
- [x] `rules/tech_trade_rules.dart` (`problem :76`, `check :122`) — one more `TechTradeRule` value `notTradable` and one test in `problem`: a technology with `tradable == false` is refused; `DealRules` (`diplomacy_deals.dart:124` and `:193`), the AI's `diplomacy_module.dart` (`:243`, `:549`) and the theft of stage 9 all ask `problem`, so they need no change
- [x] `agents/rule_based/ai_view.dart` — `matchupPower` (logic in new files) and, in stage 15, `researchRace` (a getter over `ResearchRules.raceOf`); no concealment filter
- [x] `agents/rule_based/training_module.dart`, `fleet_module.dart`, `air_module.dart`, `research_module.dart`, `rule_based_agent.dart` — call `CounterPicker`; wishes; pipeline entries; `research_module.dart` `_landmarks` lists four landmarks and prices all like the granary (the two wonders need their own entries: `manhattanProject` in stage 8 and `spaceCentre` in stage 14, section 16); in stage 15 `AiPlan.canSpend` also keeps the derived AGI reserve (`AiPlan.agiReserve`, 6.5) and every module that pays calls it (`training`, `air`, `fleet`, `hunt`, `expansion`, `economy`, `defence`, `fortify`, `siege`, `event_response`, `upgrade`, `research`, `trade`, the diplomacy payments and, from stage 16, `unit_upgrade_module`), and `DiplomacyModule`, `HuntModule` and `SiegeModule` read `AiView.researchRace` (basic and advanced)
- [x] `flutter_app/lib/ui3d/hud/game_over_3d.dart`, the research view, the HUD — the title from `victoryKind` (an exhaustive switch over `VictoryKind` after a null check: `victoryKind` is null while the game goes on); the AGI cards as a capstone ("1 x chapter", "2 x chapter"); the "Research race" badge and the countdown banner
- [x] `tool/tournament.dart` (`--alltech`), `tool/ai_sim.dart` and `tool/fort_sim.dart` (`alltech`) — skip `ResearchRules.victoryTech` when they grant the whole tree, or every such game ends at once
- [x] Whether the last-value cache of `GameState.isGameOver` keyed with the identity of the `research` map keeps hitting: which code replaces `state.research` (starting or finishing a research, a mastery purchase, a hack, a technology trade or theft, `ResearchRules.advance` at round end) and whether any of it happens per move, hit or harvest — N-09, 11.4 (7)
- [x] How a scenario gets the research victory forced on: `Scenario.hiddenOptions` hides an option, but `SetupPolicy.hidden` "keeps the value the set-up has" (`setup_policy.dart:6-7`) and only `SetupPolicy.fixed` takes the preset's value (`SetupPolicy.enforce`). The start of a scenario therefore copies `researchVictory: true` after `enforce` (6.2.10 rule 9); listing the option in `fixed` of every preset would change every scenario file, against C-13. The exact place is the scenario session's — C-14, K-22
- [x] How the AI ends an alliance with an ally that runs `agi_2` (D-36). **Verified:** the command `LeaveAlliance` (`DiplomacyRules.leaveAlliance`, `diplomacy_rules.dart:320`) makes the player leave its **whole** alliance (peace with every ally; the player is marked a traitor and, with deep diplomacy, `allianceLeft` is booked), is refused while the alliance is locked (`ActionError.allianceLocked`, the first `Diplomacy.allianceRounds` = 15 rounds) and the AI already issues it in `DiplomacyModule._betrayIfWinning` (`diplomacy_module.dart:650`, which keeps its word below a reputation floor). **Decided (6.2.10 rule 10):** the AI ignores the reputation floor and leaves in the round after the ally starts `agi_2`; the lock of the first 15 rounds is lifted while an ally runs `agi_2` (so a locked AI never has to wait; the review of 2026-12-21, finding 7), and the AI declares war within a turn of leaving. **Not verified:** what leaving every ally costs the AI in practice — D-36, 6.5
- [x] Whether `GameOptionsPanel` needs more than one row for a new `SetupOption` (`_shows`, `_guard`), what the remembered set-up of `settings_service.dart` stores for the new field and that `game_setup_screen.dart` needs no change — K-22
- [x] Which `GameRecorder` hash covers `GameState.researchVictory` (the checksum hashes `state.toJson(...)`, 11.2; `checksum == checksumOfText` for a state with the option off) and whether a recorded game with the option off replays exactly — 11.2, 17
- [x] The AGI spending reserve (decided in 6.5: derived `AiPlan.agiReserve`, one hook `AiPlan.canSpend`, exempt in the defend phase and for payments against a research leader): that every spending module of 6.5 reaches `canSpend` (the three that get no plan today are listed there), how much an `advanced` AI must hoard (the payments are about 0.85 M and about 1.7 M of wood per resource, an estimate after D-46, K-21) and that `AiMemory.reserveIron` (`ai_memory.dart:54`) stays as it is — 6.5, K-21
- [x] The reference economy of K-21 ("rounds from era VI complete to agi_2 paid", at most 150): what `tool/agi_pace.dart` plays and whether 150 is reachable; the cost estimate itself rests on the ten technologies of stage 3, whose base costs are about a twentieth of era V's (D-46: 14.6 / 12.6 / 11.5 against 275 / 235 / 212 on average), and on the assumption that the 29 later ordinary technologies of era VI keep that level; their stages decide their base costs and the balance run recomputes the sum from the table, and whether the research victory falls between round 300 and round 600 (checklist 15) — K-21

## Decisions and evidence

Pin the rebased counts plus the additions of this stage until the last merge.

### Integrated checks

162 focused core checks passed across research victory, prices, effects, era rules, setup, trade, AI reserve, cyber, diplomacy, priority, modernisation and strategic strikes. 32 Flutter checks passed across the era chip, technology tree and setup flow, including both AGI cards and victory disabled. GameRecorder.checksum matches checksumOfText with the option off. D-96 covers the setup boundary.

The 39 ordinary technologies cost 892,500 wood, 775,500 stone and 717,000 iron, the exact AGI I price. AGI II costs 1,785,000 wood, 1,551,000 stone and 1,434,000 iron. The price-only invocation of tool/agi_pace.dart ran. Its --reference and --long samples remain unmeasured under the owner's request to limit simulation work. No early-victory or reachability claim follows from the cost test.

## Review follow-up

The market now subtracts the AGI reserve before choosing sale quantities. The diplomacy screen explains the non-tradable rule. Three reserve and alliance tests and 12 technology-deal widget tests passed.

The true default emits no new key. research_victory_test checks the opt-out checksum against the text hash and checks that enabling the option changes the checksum. The deal sheet and the direct trade rule both reject AGI. AiView.researchRace delegates to ResearchRules.raceOf.

## Acceptance evidence (D-101)

research_victory_test covers a third party outside an alliance, an eliminated finisher, library loss, simultaneous finishers and a research-only cache miss. The cache counter stays flat over 100 state updates changing positions, health and resources. These updates reproduce the relevant cache inputs without replaying commands. tech_trade_test, espionage_test and research_victory_test cover both chapters at the command, direct rule and find-site boundaries.

alliance_agi_test checks human and AI lock exceptions, refusal and both alliance proposal paths, the target picked below the betrayal reputation floor, the ban on hacking an ally and immediate war. ai_agi_reserve_test pays for a hack and missile against an online AGI II rival while the ordinary budget is locked.

GameSetupScreen.normalize forces the option after policy enforcement for every non-free scenario. The screen hides the row via the same predicate. SettingsService persists GameSetup.toJson per scenario. setup_option_test and the setup screen widget tests cover stale opt-outs and the free game. The AGI cards, end-screen text and era UI have Flutter coverage. EraChip reads raceOf and GameHud3D announces AGI II starts.

The era, cost, roster and cyber suites verify derived gates, chapter shares, civilian factory dispatch, hack tracking and tick skips. ResearchRules.advance rebuilds research at round boundaries. The three all-tech tools explicitly exclude victoryTech. The three core batches passed 33, 38 and 109 checks, followed by 9 alliance and victory checks including the new nearest-neighbour control. The Flutter batches passed 70 and 33 checks with overlap. No full-tournament inference is made from these tests.

## Balance and performance evidence

See [the integrated measurements](../analysis/acceptance.md) for the matrix, the six fixed workloads, the AGI funding check and the limits of the sample.

## Combined acceptance (D-107–111)

The spending and target audit covers the shared purchase guard, separate trade and diplomacy deductions, research site selection and training diagnostics. Seed 4 won by research in round 488. The seeded technology-granted start missed both deadlines. See [integration checks](../analysis/integration-checks.md) for the sample and limitations.

## Validation follow-up (D-112)

The [spending audit](../analysis/integration-checks.md) maps modules to the shared session guard. ai_agi_reserve_test now probes the guard installed during a real turn for land, air, naval and missile training, upgrades and three construction commands. With 10,000 of each resource the guard preserves the chapter funds. Defence and leader exceptions have separate coverage. See the exact chapter prices above. AiMemory.reserveIron is unchanged. The event and reserve group passed 19 tests.

## Measurement update (D-113)

The [partial free sample](../analysis/agi-free-partial.txt) used agi_pace.dart --long --games 20 with three Hard players from era I and a 600-turn cap. Seeds 1–3 ended without a research victory. Seeds 4 and 5 ended by research in rounds 488 and 548. Training reservations were observed in 191 of 1,683 rounds. This build predates the final #413 recruitment, targeting and reserve adjustments. The run stopped during seed 6 after about 40 minutes to avoid continuing a superseded build. Only five completed games count. The 20-game requirement and the fresh-start timing targets remain open.

## Integrated exit checks (D-114 and D-115)

[Fixed economy](../analysis/agi-payments.txt) uses real StartResearch commands through the Hard research module on each eligible late_r300 budget separately. All three passed within 150 rounds. The [fresh era VI start](../analysis/agi-fresh.txt) failed both deadlines. Those two checklist items describe the same fresh-start experiment under section 17 and remain open. No starting resources were granted.

## Victory option off (D-116)

The victory-off branch keeps ordinary research, military budgets, alliance protection and target order. It can buy AGI I for live global sight with ordinary funds and skips AGI II even when funded. The research, alliance, victory and reference groups passed 19 tests. Both chapters remain available to human players. The [income diagnostic](../analysis/agi-income.txt) separates the unmodified saved economy from production with all ordinary technologies. It is not a trace of seed 16.

AGI I sight tests cover all four fog and victory combinations, ordinary and concealed positions, movement, reload, technology loss and alliance termination. The core groups passed 34 and 87 checks. The final perception group passed 32 overlapping checks. Flutter passed 13 world display and 36 statistics and tree tests.

## K-21 free games (D-117)

[All 20 outcomes](../analysis/agi-free.txt) on 136a4257, compiled with Dart 3.14.0. Two disjoint invocations of tool/agi_pace.dart --long --games 10 used --seed 1 and --seed 11. All seeds 1–20 occurred exactly once. Three Hard players, medium distance, realistic world, era I, 600-round limit. No research or resources granted. The earlier five partial outcomes are excluded.

Research decided 14/20 games (70%). The earliest was seed 16 at round 411 and the latest seed 18 at round 547. Median winning round 451.5. No research victory before 300. The reserve refused one or more training requests in 302/7543 rounds (4.00%). This measure counts each affected round once across all players. Food-only recruitment remains possible. The earlier fresh technology start is separate and still fails both payment deadlines.

This sample predates the new global vision effect in #419. The sample satisfies the original free-game measurement and cannot establish the post-change distribution. The new sight and conquest behaviour have direct test coverage. Hosted core, Flutter, determinism and web passed for #417 and #419. One #417 APK failed and mobile jobs were still running on #419 when checked. Neither was used as a gate.

## Owner correction (D-118)

The [cold start](../analysis/agi-fresh.txt) missed both deadlines and is outside the supported game design. The two revised checks use the existing mature economies. For seats 1, 3 and 4 respectively, the same seat paid AGI I and II at 43/141, 38/141 and 26/137 rounds. Seat 2 lacked the required infrastructure. Only research spending is enabled in this fixture. The free games above remain the evidence for normal play. No price, income or start change.
