# Stage 3: Era VI base, economy and science (stage file)

This file quotes [`ConceptArsenal.md`](../ConceptArsenal.md) and decides nothing (section 16, autonomous execution, rule 7). It is the working
copy of the exit checklist of stage 3, extended by one box for every named test of the stage and for every row of Appendix A and Appendix C whose
column "Stage" names stage 3. Each box has its source line in the concept. A pull request ticks the boxes it completes; stage 3 is complete when
every box is ticked, or an unticked one is covered by a Proposed decision row (section 16, autonomous execution, rule 3).

**Status: complete, merged on 2026-12-21** (pull requests 335, 337, 342, 346, 348 and the closing record 350; every box below is ticked, the first number of the pace box is covered by the
Proposed row D-45). The measurements are in [`analysis/stage-03-exit.md`](../analysis/stage-03-exit.md) and [`analysis/era-six-pace-stage-3.md`](../analysis/era-six-pace-stage-3.md).

Stage 3 is a **content** stage for the games that reach era VI and a pure refactoring for every other game: the sixth `EraRules` row, the table-driven
counts and the UI of the sixth era change no game by themselves; the ten technologies of era VI change what a game can research once a player has
opened era VI, and so only the games that get there. Every pull request says which kind it is and follows the determinism procedure of section 16 (the
set table, the regenerated files, `determinism_head_twice.sh`). The sets that never reach era VI must stay byte-identical (`reachable by this PR: no`).
The pull requests, by dependency (concept 4446-4453): 3.1 (the era row and the table-driven counts), 3.2 (the ten technologies, the research weights
and `research_priority_test`), 3.3 (UI sixth era, the golden-vector test with the new technologies, the seeded `--start-era 5` games, documents), 3.4
(the late-era determinism set and the `determinism` job timeout). Stage 3 depends on stage 0 only (12.7); it merges in any order against stages 1 and 2, so
every count is relative: a pull request pins what its base holds after the rebase plus its own additions and derives every threshold from the tables.

## The six standard exit criteria (every pull request; concept 3996-4033)

1. Tests (`dart test` in `packages/game_core`, `flutter test` in `flutter_app`; CI time at most half of `timeout-minutes`).
2. Analyzer (`dart analyze` findings no more than the baseline: 114 for `game_core`, 79 for `flutter_app`).
3. Determinism (`determinism_head_twice.sh` PASS; a content pull request turns `determinism_base_vs_head.sh` red only in the sets marked
   `reachable by this PR: yes`, with the set table, the regenerated files and their table in the description; a pull request that changes no game
   keeps it green).
4. Performance (a pull request that adds no rule or AI behaviour keeps the counters of `save-mid`, `save-late`, `calls-mid` and `calls-late` equal to the base; for any other the per-call ratios stay within N-02).
5. Models are optional and never a gate.
6. Balance (stage 3 adds no fight and no unit: `counter_matrix` and the tournament gate do not apply; the affordability of era VI is the measurement of checklist 3).

## Checklist 3: Era VI base, economy and science (concept 4175-4183)

- [x] Written relative to what is merged: `EraRules.eras.length` is 6 and no literal count of eras or technologies remains outside the frozen neural features (a grep in the pull request) (4177) — PR 3.1 ([337](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/337)): `EraRules.eras.length` is 6 (`era_rules_test`); the grep of the pull request finds `plannedCostFactorVI` only in the concept's own text and a historic sentence of `docs/era-research.md`, and no literal count of eras or technologies outside the frozen neural features (the remaining `5` are the five tiers of the mastery main range, the legacy table and the phrase "eras I to V" of tests)
- [x] `era_rules_test` and `era_catchup_test` derive every count and every threshold from `TechTree.standard` and `EraRules.eras` (`ceil(0.6 x n)` plus the key technology), so they pass whichever of the stages 1 and 2 are merged (4178) — PR 3.1 ([337](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/337)): both derive from `TechTree.standard` and `EraRules.eras`, and pass on the base before and after the sixth row
- [x] at least 8 of 10 seeded three-player AI games started with `--start-era 5` reach era VI within 80 rounds and finish without exception (proposal), and in those games at least 8 of the 10 `basic` or `advanced` players complete 3 era VI technologies within 60 rounds of reaching era VI (proposal: era VI's cost factor is 1500, ten times era V's 150, and era IV's 200 is above era V's, so affordability is not a given; `tool/ai_duel.dart` prints the cost of each era VI technology in rounds of the player's income, a line added in PR 3.3) (4179) — PR 3.3: `analysis/era-six-pace-stage-3.md` (ten seeds, `tool/ai_duel.dart`, Hard, Medium, Easy, 220 rounds): **no exception in 10 of 10**; a player reaches era VI within 80 rounds in **1 of 10** games, which a Proposed decision row replaces (D-45: at least 8 of 10 within 120 rounds, measured 10 of 10; the criterion is covered by the row, section 16 rule 3); **17 of 20** Hard and Medium players complete 3 era VI technologies within 60 rounds of reaching it (the proposal 8 of 10 holds; the base costs are D-46)
- [x] `EraPresets.techsFor(6)` is closed under `requires` and `EraRules.eraOf` of a player with the whole tree is 6 (4180) — PR 3.2: `era_six_test` (closed under `requires`, `eraOf` of the whole tree is 6, `techsFor(5)` stands in era V)
- [x] the golden vectors of stage 0 are unchanged with the ten new technologies present (4181) — PR 3.2 and 3.3: `features_golden_test` passes unchanged with the technologies in the tree (0 differences), and `neural_new_techs_test` holds every new technology in a player's research: the research inputs and the rival inputs are equal, only the economy inputs move (the incomes, the net food and the economy part of the score)
- [x] every technology has an effect or an unlock (`tech_effects_test`) (4182) — PR 3.2: `tech_effects_test` (the one technology whose effect is an ability read by id, `harbour_defences`, is named in the test)
- [x] `docs/era-research.md` updated (4183) — PR 3.1 and 3.3: the sixth row, the ten technologies, the costs and the measurement

## The named tests, tools and pull requests of stage 3 (concept 4446-4453, 4576-4578, 381, 3915, 2089-2098)

- [x] **[3.1]** the sixth `EraRules` row `EraInfo(6, 'VI', 'Digital Age', costFactor: 1500, minTurns: 14, maxTurns: 18)`; `plannedCostFactorVI` and its pin are gone (a grep of `packages/game_core`, `flutter_app`, `backend_service` and `docs` finds none) (4446-4447, 845-850) — PR 3.1 ([337](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/337))
- [x] **[3.1]** the table-driven counts in rules, tests and UI (the literals 5 and 59 are removed there, **not** in the frozen neural features); the thresholds are derived (6.2.4 rule 6) (4446, 863-866) — PR 3.1 ([337](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/337)): the era help, the autopilot, the research view, the model manifest range
- [x] **[3.1]** `era_rules_test` and `era_catchup_test` derive from the tables (4577) — PR 3.1 ([337](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/337))
- [x] **[3.2]** `techs_digital_age.dart` with the ten technologies (`computers`, `networks`, `artificial_intelligence`, `automation`, `precision_agriculture`, `smart_grid`, `smart_logistics`, `additive_manufacturing`, `vertical_farming`, `robotics`), each with the effect of 6.3, appended to `TechTree.standard` by one line (4448, 1716-1727) — PR 3.2
- [x] **[3.2]** the effects that name unit types are literal lists in the data, and a test compares each list with the unit table (`robotics`: every armed land type, domain, role, `MasteryRules.unitsOf`) (1712-1714) — PR 3.2: `era_six_test` compares the `robotics` map with the armed land types of the unit table
- [x] **[3.2]** the era VI research weights and their `ResearchModule.priority` entries (economy first, then science; the two AGI technologies stay off the list) and `research_priority_test` (K-20, N-08) (4448-4449, 2089-2098, 381, 3915) — PR 3.2: the ten ids at the end of `priority` (economy, science, army); `research_priority_test` (the written list of the seven technologies left to the default, the order of the ten, what Medium, Hard and Very hard start in turn)
- [x] **[3.2]** `tech_effects_test` (every technology has an effect or an unlock, every `requires` id exists, no cycle) (4578) — PR 3.2
- [x] **[3.2]** `era_six_test` (era VI holds its technologies in the branches of 6.3; relative: the ten of this stage and what the base holds) (4576) — PR 3.2
- [x] **[3.3]** UI sixth era: the research view shows era VI, the gate and the era names are read from the table (4450, 4104) — PR 3.3: the sixth tab is the table's (PR 3.1 removed the planned tab); `tech_tree_eras_test` (the last era opens with its ten cards and no gate; the gate from era V names `radar`; the tab says how much is researched), `era_view_test` (the gate to the last era, the recommended technology of an era without a key)
- [x] **[3.3]** the golden-vector test with the new technologies present (still today's vectors) (4450, 4181) — PR 3.3: `neural_new_techs_test`
- [x] **[3.3]** the seeded `--start-era 5` games and the line of `tool/ai_duel.dart` that prints the cost of each era VI technology in rounds of the player's income (4179, 4450) — PR 3.3: `ai_duel.dart` prints the era entries, the completions of the last era and its costs in rounds of income; the ten games are in `analysis/era-six-pace-stage-3.md`
- [x] **[3.3]** documents: `docs/era-research.md`, `docs/tech-tree-proposal.md`, `docs/ai/` (4450, 3887) — PR 3.3: `docs/era-research.md`, `docs/tech-tree-proposal.md` (a status line), `docs/ai/log-research.md` (a row); `docs/military-mastery.md` came with PR 3.2
- [x] **[3.4]** the late-era determinism set `late` (`--start-era 5`, two seeds, three players, 120 turns, levels hard and medium) in `determinism_base_vs_head.sh` and `determinism_head_twice.sh` (4452-4453) — PR 3.4: `set_late` in both scripts, `--start-era 5 --seeds 3,4 --players 3 --turns 120 --levels hard,medium` (two games, both reach era VI on the head of PR 3.4), `diff.late.txt` is in the files that the job uploads (the glob `diff.*.txt`); `determinism_base_vs_head.sh` and `determinism_head_twice.sh` print `RESULT PASS` with 19 games
- [x] **[3.4]** the pull request times the new set locally (base and head, every set twice as the job does) and raises `timeout-minutes` of the `determinism` job in `.github/workflows/tests.yml` (60 today) so that the measured time is at most half of it (4453, 5007) — PR 3.4: the late set takes 9 to 10 s per run (two games); base and head of the four sets 2 m 52 s, the head twice 2 m 25 s on this machine; the job of CI takes about 2 minutes: far below half of the 60 minutes, so `timeout-minutes` stays at 60 and the workflow comment says so

## Appendix A rows of stage 3 (concept 4756-4927)

- [x] **[3.2]** `models/research/techs_digital_age.dart`: new file with the technologies of era VI of this stage (ten); one append line in `TechTree.standard` (4799) — PR 3.2
- [x] **[3.1]** `rules/era_rules.dart`: the sixth row; literals removed, thresholds derived (4801) — PR 3.1 ([337](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/337))
- [x] **[3.1, 3.2]** `test/era_rules_test.dart` and other pinned counts: the pins are derived from the tables, and `scenario/presets/era_presets.dart` (the other session's file) is announced and not edited (4853) — PR 3.1 and 3.2: the pins derive from the tables; `era_presets.dart` is announced in the pull request descriptions and not edited
- [x] **[3.2]** `agents/rule_based/research_module.dart`: the era VI ids in `priority` (4849 and K-20; each stage appends its ids) — PR 3.2

## Appendix C rows of stage 3 (concept 4965-5042)

- [x] **[3.4]** How long the late-era set of PR 3.4 (`--start-era 5`, 120 turns) takes for base plus head: PR 3.4 measures it, raises `timeout-minutes` of the `determinism` job (60 at `tests.yml:91`) to at least twice that time and cuts the turns when that is not enough (5007) — PR 3.4 (the same measurement): no raise and no cut of the turns is needed
- [x] **[3.1, 3.2]** `EraRules._scaled` for era VI (minimum 14, maximum 18 rounds) and the pin `plannedCostFactorVI = 1500` at `test/era_rules_test.dart:123` (5011) — PR 3.1 and 3.2: `era_rules_test` pins the band 14-18 and the factor 1500, `era_six_test` the times of the ten (14 to 18, the shortest and the longest of the era)
- [x] **[3.1]** Existing tests that pin counts besides `era_rules_test.dart` (a search for `59`, `31`, `5`, `60 %` and the per-era numbers) (5013; the rows of stage 1 are done by that stage) — PR 3.1 and 3.2: `era_catchup_test`, `mastery_test` (the health sum of the technologies), `start_profile_test` (no key technology for the last era), `era_chip_test`, `tech_tree_eras_test`, `model_manifest_test`
- [x] **[3.2]** How many of the new technologies the AI must rank explicitly in `ResearchModule.priority` and whether `research_priority_test` can pin the order (5014; the rows of every stage) — PR 3.2: all ten are ranked; `research_priority_test` pins that a technology is on the list or on the written list of those left to the default
