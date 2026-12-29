# Progress of the central AI

The log of the work described in [ConceptCentralAi.md](ConceptCentralAi.md), section 16. A new coordinator takes over from these two files.
Updated with every step, and by each pull request before it is merged: what is done, what comes next. Decisions are rows in section 9 of the concept, marked "coordinator".

**Go given:** 2026-12-29, by the owner, for everything up to the last merge (D-39). Nobody waits for them until the overall acceptance is done.

## Now

| | |
|---|---|
| **Done** | 1 Preparation: the comparison of moves plays Hard, Very hard, all missions, the combat autopilot and "Full"; the check of the speed; the table of the missions with the state before the rebuild (`analysis/missions_before.csv`) |
| | 2 Untangling: the engine no longer asks the AI. It knows a port (`ComputerPlayers`) and opens the session in which a computer player gives its commands; levels, styles and all rules lie in the engine; the screens ask one place (`services/computer_players.dart`) |
| | History of the computer sides for all 100 missions (`analysis/history_of_missions.md`) |
| | 3 The move: the computer players are the package `packages/game_ai`, in the folders of 11.1; the engine knows them only through the port. 39 of their tests moved with them |
| | 3B the cleaning inside `game_ai` (#903), merged as cbb388d4e |
| | Test library (after 3B, a pull request of its own, #904), merged as 32ac99fb2: no test imports another; the tests about the computer players lie in `packages/game_ai/test` |
| | 5a to 5d: the order rules, the engagement and the march as actions, the lock at the session, the directive, the executor of the orders, the directed side. On the branch of pull request 4; no mission uses them |
| | The second independent review of 4, 5b and 5d is worked off: ten points, all dealt with (D-53 to D-55, the fixes of the order path, two as text only) |
| | 6 the pilot missions (#905): The Persian Gates, Prague, Vimy Ridge; the cookbook (concept 6.10) |
| | 7 first half of the chapters (#906): Foundations, Hannibal, Genghis Khan, Frederick, Napoleon play on the central AI |
| **In work** | 7 second half of the chapters (pull request 7): Alexander, Caesar, Foch, Eisenhower, Elin Varga; the next target in the free game (D-56, #909) |
| **Next** | 8 the overall acceptance and the end of the script AI |
| **Open decision** | none |

## Pull requests

| # | Name | Status | Pull request | Merged as |
|---|---|---|---|---|
| – | Stage 0, low levels | merged | #895 | |
| 1 | Preparation | merged | [#898](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/898) | 8e4f6945, **the state all comparisons start from** |
| – | History of the computer sides in all missions (D-44) | merged | [#900](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/900) | 213a9051 |
| 2 | Untangling | merged | [#899](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/899) | f849c9c52 |
| 3 | The move | merged | [#902](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/902) | 104205e56 |
| 3B | Architecture inside | merged | [#903](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/903) | cbb388d4e |
| 4 | Orders | merged | [#901](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/901) | |
| 5 | Pilots | merged | [#905](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/905) | |
| 6 | Chapters, first half | reviewed, merges as soon as CI is green | [#906](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/906) | |
| 7 | Chapters, second half | – | | |
| 8 | The end | – | | |

## Steps

Newest first: date, step, commit, result of the checks, who reviewed it.

| Date | Step | Commit | Checks | Review |
|---|---|---|---|---|
| 2026-12-29 | 8c: `packages/game_ai/README.md` read against the code; two sentences corrected (the steps of a turn, no import between topics left); `actions/` reads no plan (A) | a10901f | game-ai, architecture green; determinism identical (123 games) | open |
| 2026-12-29 | 8 (review point of 8a): `landedStrike` takes the `Engagement`, `MilitaryModule.strike` is deleted, its two tests call `landedStrike` (A) | d5e366f | architecture, game-ai green; determinism identical (123 games) | open |
| 2026-12-29 | 8a: the hunt no longer makes a military module; the strike of one soldier and what is worth hitting lie in `actions/` (A) | c5e5e7a | architecture, game-ai, game-core, game-scenarios green; determinism identical (123 games); speed `--no-slower 3`: +1.1 % | open |
| 2026-12-29 | 8b: the tests that only used a side of the script use directed sides (game_core 7 files, game_ai 2, game_scenarios 3); new tests for the special cases of 21.3 at directed sides (one patrol per base, a damaged aircraft rests, a unit aboard waits, each unit breaches its own way, the orders are read once). What only describes the script AI is listed below for part 2 (A) | ddf4198 | game-ai, game-scenarios, architecture green, game-core green (`europe_start_test` run alone: it timed out once under load) | open |
| 2026-12-29 | Next target (D-56): a free unit that has no tile for its best target strikes the best it has one for. Share of the cities against the old way, 1000 rounds, with and without fog: Very easy 52.8 ± 1.2 %, Easy 51.9 ± 0.6 %, Medium 51.8 ± 2.0 %, Hard 50.5 ± 1.5 %, Very hard 50.9 ± 2.0 %. One seed of `ai_test` swapped (8 for 7: the game now stays open) (A) Missions: the model solution of `frederick_04` turns on the enemy at radius 10 instead of 9 (3 stars again, round 22, 6 losses); no other mission test changed. | (branch `claude/central-ai-next-target`) | before the merge of `main`: architecture, game-ai, game-core, game-scenarios green; speed `--no-slower 3`: +0.0 %. **Moves of the free game change** (label `game-change`) | coordinator: accepted |
| 2026-12-29 | 7, Napoleon: all ten on the central AI; sallies of Toulon and Waterloo stay, two garrisons stand (Borodino redoubts, far bank of the Berezina), the rest free; more pieces and some new model solutions. Waterloo's model solution loses 31 units instead of 12 (no way found to bring it down) (A) | 0853cee, b9809f5 | game-scenarios, architecture green; determinism differs for `napoleon_01` to `_10` only | coordinator: measured again; Waterloo gets a new model solution in the second half |
| 2026-12-29 | 7, Frederick: nine converted (`_06` was a pilot); Lobositz's star asks for at most 10 units lost (D-57) (A) | da34d15, 81c9079 | game-scenarios, architecture, app l10n green; determinism differs for the converted ones only | coordinator: no open point |
| 2026-12-29 | 7, Genghis: all ten; more pieces for the player in eight (A) | d4586ea, 81c9079 | game-scenarios, architecture green; determinism differs for `genghis_01` to `_10` | coordinator: no open point |
| 2026-12-29 | 7, Hannibal: all ten; field armies free or holding until hit, garrisons stand (A) | 8e53d79, 8627ec3 | game-scenarios, architecture green; determinism differs for Hannibal only | coordinator: no open point |
| 2026-12-29 | 7, Foundations: all with a computer side (A) | 10c399b | game-scenarios green; determinism differs for `foundations_03` to `_06`, `_08`, `_09` only | coordinator: no open point |
| 2026-12-29 | 6, Q-05: a side of a mission with a role is offered nothing (`DiplomacyRules.negotiates`, in `propose` too) and the diplomacy window says so; UX expert agreed, also to the pictures (B) | #907 | game-core, game-scenarios, game-ai, flutter-app, architecture green; determinism identical to the step before | coordinator: no open point |
| 2026-12-29 | 6, the cookbook (concept 6.10, commit 119a06a) and N-03: computer turns of the three pilots, dart2js -O4 (the compiler of the web build; the game without its screens) in Chromium, CPU slowed 4 times. Longest round before → after: `alexander_05` 6 → 18 ms, `frederick_06` 35 → 60 ms, `foch_05` 66 → 82 ms; limit 3,000 ms (A) | 119a06a | text only | coordinator: no open point |
| 2026-12-29 | 6, `analysis/allies.md` checked against the cookbook: the rules fit; what the pilots add for an ally is written down. Diplomacy window in a directed mission (Q-05): pictures in `docs/pr-screenshots/central_ai/`, proposal accepted by the UX expert, built in a pull request of its own (B) | 7c1db1b85 | text only | coordinator: no open point |
| 2026-12-29 | 6, Prague, review: army and reserve hold until hit and are free then (no `sally`); the wing keeps `sally(..., fromStart: true)`, a new switch of the helper (dropping its `when` for all sides would change the unconverted `frederick_01` and `_10`). Changed tests in `standing_struck_test.dart`: the two Prague cases of army and reserve now name the triggers `until:armyStands`/`until:reserveStands`; 'a group that has sallied goes back to its post' now uses the wing instead of the reserve (A) | a83ad51 | game-scenarios (all) green; numbers of Prague as in the line above | coordinator: no open point |
| 2026-12-29 | 6, checks over all missions for directed sides (`order_checks.dart`): ships are sent to water only, no missile under an order; `directed_save_test.dart`: a directed mission saved in any round and loaded tells every side the same. Ids, implied triggers, level and economy stock came with 5a (B) | 56ca5c336 | game-scenarios, architecture green; no game changes | coordinator: no open point |
| 2026-12-29 | 6, Vimy Ridge: `line` and `battery` are directed garrisons (`otherwise: Stand()`), `reserve` is directed with `quietRounds: 0` and `otherwise: Assault()`; the order for guns without cover stays. Two plan-less plays (commander behind) won with the new target choice: the raid brings 4 more dragoons, the train 1 more. No test, no text changed (B) | 5989f7bb9 | game-scenarios (all), architecture green; determinism differs in `missions` for `foch_05` only. Model solution 3 stars, round 32, 12 losses (before: round 32, 11); blunt and idle never win; turns beside an enemy without an attack 1 (6); units that never acted 5 (6) | coordinator: no open point |
| 2026-12-29 | 6, Prague: four directed sides, orders kept, `sally` stays with a plain `Hold` after it (`Hold` with a leash does not replace it, concept 6.2.5); 3 cannons and 4 musketeers more for the player; new model solution (stand at the ponds in the first stage), the only changed test file `test/support/solutions_frederick.dart`; no text changed (A) | 7d7d21f | game-scenarios (all), architecture green; determinism differs in `missions` for `frederick_06` only. Model solution 3 stars, round 22, 12 losses (before: round 19, 11); blunt 1 star (before 3); idle never wins | coordinator: no open point |
| 2026-12-29 | 6, The Persian Gates: `gates` is one directed side with `otherwise: Stand()`, no order; no test changed, no text changed (A) | 0765faa | game-scenarios (all), architecture green; determinism differs in `missions` for `alexander_05` only. Model solution 3 stars, round 20, 2 losses (before: round 20, 1); blunt 3 stars (before 3); idle never wins; units that never acted 4 (4) | coordinator: no open point |
| 2026-12-29 | 6, start of the pilot pull request: this log | (this commit) | text only | – |
| 2026-12-29 | 4, the end: the whole branch with all fixes of both reviews | 294dc9514 | determinism identical to 8e4f6945 (123 games); speed `--no-slower 15` against 8e4f6945: +2.1 % (measured on 08e742001, the same code); architecture, game-core, game-ai, game-scenarios green | coordinator: no open point |
| 2026-12-29 | 4, second review, the order path: an ordered ranged unit shoots a building in breach, gas picks no building it may not attack (free game too), a unit that dies on its way, walls beside the road (D-55); the trial of 21.1 with the finished code (A) | 6b7676bbb, 6047019ab, 08e742001; trial up to 294dc9514 | as the line above | coordinator: no open point |
| 2026-12-29 | 4, second review: recruits held back (D-53), the unarmed of a side with an economy (D-54), no settler for a side that may not expand, an ordered unit aboard does not lock its boat (B) | a5f371ada | architecture, game-core, game-ai, game-scenarios green; determinism identical to the step before (123 games); comparison with 8e4f6945 and speed follow on the state with the fixes of the order path | coordinator: no open point, D-53 to D-55 agreed |
| 2026-12-29 | 4, the whole branch with `main` (#904) merged in: the played directed side tested in `game_ai`, its world in the test library; progress and concept brought up to date (B) | 1aa16cdef | determinism identical to 8e4f6945, the start of all comparisons (123 games); speed `--no-slower 15` against 8e4f6945: +1.2 % | coordinator: no open point |
| 2026-12-29 | 5d-3: `OrderExecutor` (`orders/`), called by `DirectedTurn`, which takes the dials of the level; the player is left out only when every unit is bound and there is nothing to build or negotiate; a directed side is played; parity scenes and test in `game_ai` (A) | 46d698367, 14a964dab, b09a096c8 | architecture, game-core, game-scenarios, game-ai, flutter-app, backend-service green and determinism identical to the step before (123 games), speed `--no-slower 15` +3.5 % against the step before and +0.0 % against 8e4f6945, all before the rebase on 5d-2b; after it game-ai, game-core analyse and the shared tests green | coordinator and a second reviewer |
| 2026-12-29 | 5d-2b: `fieldArmy` in `AiView`, `AiPlan` and `RuleBasedAgent` (a side with no city, told so by its directive, looks for its enemy from its army); `ignoresFog` on the session of a directed side (B) | 0135db35a | architecture, game-core, game-ai, game-scenarios, flutter-app, backend-service, web-build green; determinism identical to the step before (123 games); speed `--no-slower 15`: -2.2 % against the step before, +0.3 % against 8e4f6945 | coordinator and a second reviewer |
| 2026-12-29 | Test library: the worlds that test files share are `game_core/lib/testing/` (for `test/` and `tool/` only, `tool/arch`), 27 more test files about the computer players move to `packages/game_ai/test`; no test imports another. Tests: game_core 2171 -> 1905, game_ai 418 -> 684, the same 2589 names (B) | 32ac99fb2 (#904) | all jobs of `tool/check.sh` but determinism, which is not needed: under `lib/` only `testing/` is new | coordinator: no open point |
| 2026-12-29 | 5b: `PlayerSession` final with `permits` and `send`, `UnitLock` at its door (`ports/`), `actorOf`, `UpgradeBatch` in `commands/`; `DirectedTurn` locks the ordered units (B) | e57d22dad | all jobs of `tool/check.sh` but game-world green before the rebase on step 4; determinism identical to the step before (123 games); speed `--no-slower 15`: -0.6 % against the step before, -1.5 % against 8e4f6945 | coordinator and a second reviewer |
| 2026-12-29 | 4: `Engagement` (`game_ai` `actions/engagement.dart`) out of `MilitaryModule._engage`; a free unit runs the same lines, `mayStand` is the one extra branch; the grids and `Tactics` moved with it (A) | a0296bd71 | architecture, game-ai, game-core, game-scenarios green; determinism identical to the step before (123 games); speed `--no-slower 15`: -2.0 % against the step before, -3.8 % against 8e4f6945 | coordinator and a second reviewer |
| 2026-12-29 | 5c: `playTurn(session, directive)`, `AiDirective` with orders, otherwise and fieldArmy, `DirectiveReader`, `DirectedTurn`; the combat autopilot builds its own directive; 3B (341c6c417) merged before (B) | 03ae4449e | all jobs of `tool/check.sh` but game-world green; determinism identical to the merge commit (123 games, `combat` included); speed `--no-slower 15`: -0.1 % | coordinator and a second reviewer |
| 2026-12-29 | 5d-1: the marching of the script AI is `March` (`game_ai` `actions/march.dart`), with the state it looks at as its one new parameter (B) | 60a31321c | game-core, game-ai, game-scenarios, architecture green; determinism identical to the step before (123 games); speed `--no-slower 15`: -0.6 % | coordinator and a second reviewer |
| 2026-12-29 | 5d-2a: `SeatRole.directed`, `directed(...)`, `Campaign.isOutdated` in both places; the player's allies listed (`analysis/allies.md`) (B) | ef6c10e42..c6924dd7f | game-core, game-scenarios, flutter-app, architecture, backend-service green; determinism identical to the step before (123 games) | coordinator: no open point |
| 2026-12-29 | 5a: `Land` goes, `Stand`, `Free`, the leash; `OrderRules` (the script AI asks it); `until:` and the quiet start as implied triggers, `SideBrief`, `SideStruck`, `EnemyNear`; tests of the orders of every mission (B) | 955e2718a..d8a6f3eb6 | game-core, game-scenarios, flutter-app, architecture, backend-service green; determinism identical to the state before (123 games) | coordinator: no open point |
| 2026-12-29 | 3d, review: `fightingOnly` and `headStart` leave the directive (`levelSight` on the session), `late final` plan, imports ordered (`directives_ordering`) | the last commits of #903 | jobs of `tool/check.sh` green; determinism identical to 8e4f6945 | coordinator |
| 2026-12-29 | 3d 6: `HuntMemory` and `PlannerMemory` as parts of `AiMemory` | de40b561d | game-ai, game-core, architecture, flutter-app green; determinism identical to the step before and to 8e4f6945 (123 games) | coordinator: no open point |
| 2026-12-29 | 3d 5: `drafted` and `homeBusy` in the `TurnContext` | 9266594ee | game-ai, game-core, architecture green; determinism identical to the step before | coordinator: no open point |
| 2026-12-29 | 3d 4: what topics of `modules/` share moves down; one import left (hunt → military) | d5e9da99d | as above | coordinator: no open point |
| 2026-12-29 | 3d 3: `PurchaseGuard`, `chooseDials`, `SurplusUpgradeModule`, `dials/doctrine_dials` | 613534241 | as above | coordinator: no open point |
| 2026-12-29 | 3d 2: a turn is one list of steps; `AiDirective` | f9461de2d | as above; speed `--no-slower 15` against the step before +3.2 %, against 8e4f6945 -1.2 % | coordinator: no open point |
| 2026-12-29 | 3d 1: `AiModule` with `TurnContext`; one view of the turn | 648a1c6ae, 14bfcd0a8 | as above; speed against `main` +0.3 %, against 8e4f6945 +0.9 % | coordinator: no open point |
| 2026-12-29 | 3c: 39 tests about the computer players to `packages/game_ai/test`; those that share a world with engine tests stay | f7df94b31 | all jobs of `tool/check.sh` green; determinism identical to `main` and to 8e4f6945 (123 games); speed `--no-slower 15` against `main`: +3.6 % | – |
| 2026-12-29 | 3b: the first test of the backend; `score_service.dart` and `stats_service.dart` go | 755b8d389, ec99637 | as above | – |
| 2026-12-29 | 3b: the move into `packages/game_ai` by `analysis/move.py`; in 75 moved files only imports and the two names | 2dcc65bd4 | as above; `move.py verify`: no other change | – |
| 2026-12-29 | 3b: the engine stops naming the computer players (install lines, hand-made dials as an extension) | d57f0a6b6 | game-core, game-scenarios, flutter-app, architecture green; determinism identical to the state before (123 games) | – |
| 2026-12-29 | 3b: `ai_support.dart` | cefc3a681 | architecture green, game_core analysed, its structure tests green | – |
| 2026-12-29 | 3a: the screens ask `services/computer_players.dart` (`AiInsight`); `aiProfile`, `aiProfileOf`, `ruleAgents`, `allRuleLogic`, `aiPhases` and `aiDoctrines` leave the notifier (B) | 1f26de6c5, 27ce9715e | game-core, game-scenarios, flutter-app, web-build, architecture, backend-service green; determinism identical to the step before (123 games) | coordinator: points of 2026-12-29 worked in |
| 2026-12-29 | 2e: the engine opens the session (`ports/player_session.dart`) and hands it to the port; `ComputerRound` beside the port catches a player that throws (A) | 14b6dd167, f11181bb5, 0fc372c42 | game-core, game-scenarios, flutter-app, web-build, architecture, backend-service green on top of 3a; determinism identical to the step before (123 games); speed `--no-slower 15` against cb4353003, before the rebase on 3a: -2.5 % | coordinator: no open point |
| 2026-12-29 | 2d: the six cuts inside the AI (`ai_timing`, `land_reach`, `land_field`); `tool/arch` keeps its layers, no import cycle and its static variables (B) | 723c6c0b4..4a8596ada | game-core, game-scenarios, flutter-app, web-build, architecture, backend-service green; determinism identical to the step before (123 games); speed -2.0 % (limit 15 %) | coordinator: no open point |
| 2026-12-29 | 2c: the port `ComputerPlayers`, `ComputerRound`, `default_players.dart`; settings read from the state, `playSide` takes an `AiSetting` (A) | 138fe57ad | game-core, game-scenarios, flutter-app, architecture, backend-service green; determinism identical to the step before (123 games); speed `--no-slower 15`: +2.0 % (before the last fix of hand-made dials, which no game in play reaches) | coordinator and a second reviewer: points of 2026-12-29 worked in |
| 2026-12-29 | 2a: strength, `MapScan`, the flood check, score, statistics and the end of a round are rules of the engine; `models`, `rules`, `commands` import nothing from above (A) | eb16cf5b3..d53213bf0 | game-core, game-world, game-scenarios, flutter-app, web-build, architecture, backend-service green; determinism identical before and after the rebase on 2b (123 games); speed `--no-slower 15` of 2a against the commit before it: -0.1 % | coordinator: no open point |
| 2026-12-29 | 2b: levels, doctrines, handicap and `AiSetting` in `models/ai`; `StartedGame.profiles` gone (B) | 62f6fb1d7 | game-core, game-scenarios, flutter-app, architecture green, backend analysed; determinism identical to the step before (123 games) | coordinator: no open point |
| 2026-12-29 | 1B: speed check `--no-slower 15` and how to use it (head against itself -1.4 and +1.4 %; a built-in brake +20.7 %, red) | cdfa9a4c4, d3f6470a3 | game-core, game-scenarios, architecture green | coordinator: no open point |
| 2026-12-29 | 1B: missions before the rebuild, `analysis/missions_before.csv` | da8833c7f | game-core, game-scenarios, architecture green | coordinator: no open point |
| 2026-12-29 | 1B: tool for the table per chapter (`game_scenarios/tool/mission_report.dart`) | e8ffbc197 | game-core, game-scenarios, architecture green | coordinator: no open point |
| 2026-12-29 | 1: label `mission-change` (A) | 75710d422 | game-core, game-scenarios, flutter-app, architecture, determinism green; a changed script AI is red in `missions` only and passes with `MISSION_CHANGE=1`, a changed rule AI stays red with it | coordinator: no open point |
| 2026-12-29 | 1: determinism sets `hard`, `missions`, `combat`, `full` (A) | e98bf09ec | as above; head twice identical (123 games); `missions`, `combat`, `full` are compared from the next pull request on | coordinator: no open point |
| 2026-12-29 | 1: turn of the combat autopilot in `game_core` (A) | 254f33ec5 | as above | coordinator: no open point |

## For stage 8, part 2: tests that only describe the script AI

Removed with the script AI, each with what replaces it:

| Test | Replacement |
|---|---|
| `game_ai/test/orders/scripted_air_test.dart` (both) | `order_executor_test.dart`: a fighter patrols unless sent to storm; one fighter patrols over a base; a badly damaged aircraft rests |
| `order_rules_test.dart`: 'stays for a side of the script, which falls back to its role' (and the `role` parameter of its `_start`) | the same group: 'passes on to the next order on a side with a brief' |
| `outdated_save_test.dart`: the cases that write a mission with `scripted(...)` | a test that loads a real saved game of an old mission (8d) |

## For the owner's list

What the owner gets to read at the end: decisions made for them, missions that stayed as they were, things to look at while playing.

- The state before the rebuild is commit `8e4f6945` on `main`, not a tag: the sessions may not push tags (D-46).
- Places where missions of today differ from history (invented landings, commanders who can die although they got away, and so on) are listed at the end of
  [`history_of_missions.md`](analysis/history_of_missions.md). The rebuild leaves them as they are; whether to change them is the owner's choice.
- "Full" now keeps the chosen level after a load and after a change of the difficulty for all enemies; before, it fell back to the default without a word (2c).
- **A free wing under fire stands and takes it on Medium** (seen at Prague, `frederick_06`; not new, the free game plays so): a single unit does not walk into
  the reach of a stronger group (`_guard`, `safeAdvance`), and only a level with full tactics gets out of the way (`_evadeAll`). Situation: the Austrian
  wing free from round 10, eight cannons of the player firing from four tiles; the musketeer at (22,15) and the cannon at (22,6) stay at x=22 until they
  fall. The wing of the mission keeps `sally` and charges. Not changed.
- **The computer players strike more often in the free game** (D-56): a unit that cannot get at its best target now takes the next one instead of standing
  beside an enemy. Measured no weaker on any level. Something to look at while playing.
- **Diplomacy window held sideways** (UX expert, seen with #907, not new): at 800×330 the list of countries is barely visible, already at text
  size 1.0 (of a country's card only the head shows). Proposed: below 500 dp of height the search field scrolls with the list and only title and tabs
  stay. A task of its own; ask the UX expert again with pictures before building it.
- **Pieces changed in the pilots:** Prague (`frederick_06`): the player has 3 cannons and 4 musketeers more, and the model solution is new. Vimy Ridge
  (`foch_05`): the raid brings 4 more dragoons and the train 1 more.
- **A star became easier to reach (D-57):** `frederick_05` asks for "at most 10" units lost instead of 6 (best measured with the central AI: 9). The model
  solutions of `frederick_05` and `_08` are new; `_08` has 6 cannons more for the player, so that its star "at most 7" holds.
