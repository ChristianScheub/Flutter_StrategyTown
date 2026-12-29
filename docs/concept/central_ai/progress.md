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
| | 7 second half of the chapters (#908): Alexander, Caesar, Foch, Eisenhower, Elin Varga; all 100 missions play on the central AI, their texts read against the play; ships under an order (D-58) |
| | A unit that cannot get at its best target strikes the next one (D-56, #909) |
| | 8 The end (#910, #911): the script AI is deleted and the overall acceptance is done; what it found is put right, what is left stands on the owner's list |
| **In work** | nothing |
| **Next** | nothing |
| **Open decision** | none |

## Pull requests

| # | Name | Status | Pull request | Merged as |
|---|---|---|---|---|
| – | Stage 0, low levels | merged | #895 | 4f764d73 |
| 1 | Preparation | merged | [#898](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/898) | 8e4f6945, **the state all comparisons start from** |
| – | History of the computer sides in all missions (D-44) | merged | [#900](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/900) | 213a9051 |
| 2 | Untangling | merged | [#899](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/899) | f849c9c52 |
| 3 | The move | merged | [#902](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/902) | 104205e56 |
| 3B | Architecture inside | merged | [#903](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/903) | cbb388d4e |
| 4 | Orders | merged | [#901](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/901) | fd6d22d9 |
| 5 | Pilots | merged | [#905](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/905) | 02c7d71b |
| 6 | Chapters, first half | merged | [#906](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/906) | 1e650c9f |
| 7 | Chapters, second half | merged | [#908](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/908) | 74cdf8a2 |
| – | Next target (D-56) | merged | [#909](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/909) | 566f4cf0 |
| 8 | What the overall acceptance found: texts, D-59 | merged | [#911](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/911) | f7ab9f68 |
| 8 | The end | merged | [#910](https://github.com/ChristianScheub/Flutter_StrategyTown/pull/910) | |

## Steps

Newest first: date, step, commit, result of the checks, who reviewed it.

| Date | Step | Commit | Checks | Review |
|---|---|---|---|---|
| 2026-12-29 | 8f: comments and documents say what is there now; concept "Implemented", results of the acceptance so far in 17 (A) | (this commit) | architecture, game-core green; text and comments only | coordinator |
| 2026-12-29 | 8e: a side without a brief takes no orders (`OrderRules.of`) (A) | 0f0e4c8 | architecture, game-core, game-ai, game-scenarios green; determinism identical (123 games) | coordinator |
| 2026-12-29 | 8e: `sally` without `fromStart`, `March` without `look`, the food of the scripted sides gone. The trigger `saxonsStruck` of `frederick_05` stays although no order asks for it: a save lists the fired triggers, so removing it changes the checksum of that mission, and a test uses it (A) | 22e7b73 | architecture, game-ai, game-scenarios green; determinism identical (123 games) | coordinator |
| 2026-12-29 | 8d: the script AI is deleted (`ScriptedAgent`, `scripted(...)`, its branch in `central_players.dart`); `assault` and `guard` are only read; a real save of an old mission is refused with "This mission was rebuilt" (A) | 01b918a | architecture, game-ai, game-core, game-scenarios, the new app test green; determinism identical (123 games). `game-core` had been red from 8b to here (one case of `order_rules_test` about the script, now removed) | coordinator |
| 2026-12-29 | 8c: `packages/game_ai/README.md` read against the code; two sentences corrected (the steps of a turn, no import between topics left); `actions/` reads no plan (A) | a10901f | game-ai, architecture green; determinism identical (123 games) | coordinator |
| 2026-12-29 | 8 (review point of 8a): `landedStrike` takes the `Engagement`, `MilitaryModule.strike` is deleted, its two tests call `landedStrike` (A) | d5e366f | architecture, game-ai green; determinism identical (123 games) | coordinator |
| 2026-12-29 | 8a: the hunt no longer makes a military module; the strike of one soldier and what is worth hitting lie in `actions/` (A) | c5e5e7a | architecture, game-ai, game-core, game-scenarios green; determinism identical (123 games); speed `--no-slower 3`: +1.1 % | coordinator |
| 2026-12-29 | 8b: the tests that only used a side of the script use directed sides (game_core 7 files, game_ai 2, game_scenarios 3); new tests for the special cases of 21.3 at directed sides (one patrol per base, a damaged aircraft rests, a unit aboard waits, each unit breaches its own way, the orders are read once). What only describes the script AI is listed below for part 2 (A) | ddf4198 | game-ai, game-scenarios, architecture green, game-core green (`europe_start_test` run alone: it timed out once under load) | coordinator |
| 2026-12-29 | 8, D-59: a unit that has spent its shot at aircraft (SAM launcher, mobile flak) picks a target it can still attack; `CombatRules.spentOnAircraft` is the one place of that rule; two new tests in `engagement_test.dart` | (this commit) | game-core, game-ai, game-scenarios, architecture green; determinism differs in `missions` for `varga_10` only (300 games of all missions: `varga_09` and `varga_10`, same stars, rounds and losses). Refused attacks of this kind: 9 before, none now | coordinator |
| 2026-12-29 | 8, texts of Foundations to Napoleon read against the play (B), checked in the code (D): five corrected in `foundations_07`, `genghis_09`, `napoleon_05`, `_06` (en, de) and `napoleon_10` (en); historian and UX expert agreed | (this commit) | l10n and campaign tests of the app green | coordinator |
| 2026-12-29 | 7, texts of Alexander, Caesar, Foch, Eisenhower and Varga read against the play (17, "Texts"): ten corrected in `alexander_04`, `_06`, `_08`, `caesar_03`, `_07`, `_08`, `_10`, `foch_06`, `_10`, `varga_10` (en, de); historian and UX expert agreed (D) | (this commit) | l10n and campaign tests of the app green | coordinator |
| 2026-12-29 | 7, `ike_05`: the briefing tells the player to guard the commander (en, de); UX expert agreed (D) | (this commit) | l10n tests of the app green | coordinator |
| 2026-12-29 | 7, `ike_05` directed: the town stands and keeps its order, the counter-attack attacks at once, the paratroopers on the home airfield go for the headquarters; no piece added; new model solution; no test, no text changed (D) | (this commit) | model solution 3 stars, round 22, 4 losses (before: round 27, 7); blunt, idle and the plan-less plays never win | coordinator |
| 2026-12-29 | 7, `ike_08` directed: the boats attack at once, the battery stands and keeps its order; +4 destroyers; new model solution; no test, no text changed (D) | (this commit) | model solution 3 stars, round 22, 2 losses (before: round 24, 2), the late order wins too; blunt and idle never win | coordinator |
| 2026-12-29 | 7, a ship under an order does not make for a building it cannot harm (D-58): `enemyPositions` leaves it out for a ship, so `March.toEnemy` and the water it fires from ask the same rule; test in `march_test.dart` (D) | (this commit) | game-ai green, game-scenarios green but for the two tests of the model solution of `ike_08` (still on the script, it loses; converted next); in `mission_report` over all missions no other result or star changes | coordinator |
| 2026-12-29 | 7, `alexander_03` and `caesar_10` with and without D-56: model solutions only; Alesia's German riders all start on their ground (B) | f030a62f6 | game-scenarios (all, both states), architecture green | coordinator: no open point for Alexander, Caesar, Eisenhower part 1, Foch, `varga_02` to `_09`; open: `ike_01`, `_05`, `_08`, `_09`, `varga_01b`, `_10` (other sessions) |
| 2026-12-29 | 8, Austerlitz (`napoleon_05`): Davout moves up and holds the ground of the right wing; before, he stood at the edge of the map where he had come in (on the script too); no test changed | (this commit) | game-scenarios, architecture green. Model solution unchanged: 3 stars, round 26, 28 losses; idle never wins | coordinator |
| 2026-12-29 | 8, Waterloo (`napoleon_10`): Ney holds the near side of La Haye Sainte instead of stopping three tiles short, where he never struck; he takes part in the fight and cannot take the farm; no test changed | (this commit) | game-scenarios, architecture green. Model solution 3 stars, round 47, 6 losses (before: round 50, 8); the plays without a plan and idle never win | coordinator |
| 2026-12-29 | 8, Out of the Forest (`foch_09`): the spearhead presses on until it meets the allied corps; before, both stood four tiles apart from round 12 to the end and only the guns fired (on the script too); the guard of the airfield +2 soldiers, because the plays without a plan won otherwise; no test changed | (this commit) | game-scenarios, architecture green. Model solution 3 stars, round 49, 11 losses (before: round 47, 9); the ten plays without a plan and idle never win (idle: lost in round 27, before: open) | coordinator |
| 2026-12-29 | 7, Torch (`ike_01`) directed: Vichy is a garrison with the order it had, the relief column storms; pieces unchanged; new model solution (all land, straight at the fort, the column received west of it); no test changed | (this commit) | game-scenarios, architecture green; determinism differs in `missions` for `ike_01` only. Model solution 3 stars, round 27, 5 losses (before: round 32, 8); the plays without a plan and idle never win | coordinator |
| 2026-12-29 | 7, The Night Before (`ike_09`) directed: the guards of the towers have the orders they had, the panzer reserve storms; the troops from the sea `Hold` the towers instead of `Advance`: advancing, they fought their way past them and were never counted; pieces and model solution unchanged; no test changed | (this commit) | game-scenarios, architecture green; determinism differs in `missions` for `ike_09` only. Model solution 3 stars, round 14, 1 loss (before: the same); the plays without a plan and idle never win | coordinator |
| 2026-12-29 | 7, Port Ambry (`varga_10`) directed: every body on land is a garrison with the orders it had, the fleet attacks; the coast defence stands where it is instead of `Hold` over the port (with room to step out it killed men of the siege army nobody had fought); pieces unchanged; no test changed | (this commit) | game-scenarios, architecture green; determinism differs in `missions` for `varga_10` only. Model solution 3 stars, round 40, 18 losses (before: round 41, 19); the plays without a thought, slipping past the siege army and idle never win | coordinator |
| 2026-12-29 | 7, Night Raid (`varga_01b`) directed: whatever arrives attacks at once; milder, because marching at the enemy has to win it: one drone boat less in each wave, the commander two fields further from the western shore, the radar tower on level 2; no test changed | (this commit) | game-scenarios, architecture green; determinism differs in `missions` for `varga_01b` only. Model solution 3 stars, round 20, no loss (before: round 21, 0); marching at the enemy wins in all six ways with the commander at home (before: six), idle never wins | coordinator |
| 2026-12-29 | 7, Waterloo (`napoleon_10`) again: the 20 extra pieces of the player are taken back; Ney stops before La Haye Sainte (on the central AI he took it by himself in round 16, on the script never); new model solution (draw Hougoumont's guard out, meet the Prussians before Plancenoit, man the inn, then the farm without a shot at the ridge); no test changed | (this commit) | game-scenarios, architecture green; determinism differs in `missions` for `napoleon_10` only. Model solution 3 stars, round 50, 8 losses (before the rebuild: round 34, 12; first conversion: round 41, 32); the plays without a plan and idle never win | coordinator |
| 2026-12-29 | 7, Varga, first part: `varga_02` to `_09` directed; pieces: `_04` +2 destroyers, `_06` +1 marines; `_01b`, `_10` open; no test changed (B) | 228e44f1c | game-scenarios (all), architecture green. Model solutions 3 stars; idle never wins | coordinator |
| 2026-12-29 | 7, Eisenhower, first part: `ike_02`, `_03`, `_04`, `_06`, `_07`, `_10` directed; pieces: `_02` +2 tanks, `_04` +4 tanks, `_06` +3 motorised infantry, +3 anti-tank guns; `_01`, `_05`, `_08`, `_09` open; no test changed (B) | 901a7836a | game-scenarios (all), architecture green. Model solutions 3 stars; idle never wins | coordinator |
| 2026-12-29 | 7, Nancy (`foch_02`) directed: the column follows its orders, the storm and the horse come for the city; the player has 2 howitzers more; model solution as before; no test changed | (this commit) | game-scenarios, architecture green; determinism differs in `missions` for `foch_02` only. Model solution 3 stars, round 40, 7 losses (before: round 43, 7); the ten plays without a plan and idle never win | coordinator |
| 2026-12-29 | 7, Out of the Forest (`foch_09`) directed: corps and airfield guard hold their places, the spearhead follows its orders, relief and raid storm; pieces unchanged; new model solution (everything into the flank of the spearhead, then the airfield, the relief received west of the crossing, tanks last); no test changed | (this commit) | game-scenarios, architecture green; determinism differs in `missions` for `foch_09` only. Model solution 3 stars, round 47, 9 losses (before: round 53, 13); the ten plays without a plan and idle never win | coordinator |
| 2026-12-29 | 7, Amiens in Danger (`foch_07`) directed: the garrisons, the British and the Australians hold their places, every wave storms; pieces unchanged; new model solution (stand before the river, break the first two waves, then the villages, receive the last wave between them); no test changed | (this commit) | game-scenarios, architecture green; determinism differs in `missions` for `foch_07` only. Model solution 3 stars, round 46, 21 losses (before: round 34, 26); the ten plays without a plan and idle never win | coordinator |
| 2026-12-29 | 7, The Somme (`foch_06`) directed: British and first line are garrisons, ring and everything that comes later storm; the sortie of the first line goes for the start line of the army instead of the nearest enemy (that was the British beside it); counter-attack +6 soldiers; new model solution (the guns draw the line out, commander south of the village); no test changed | (this commit) | game-scenarios, architecture green; determinism differs in `missions` for `foch_06` only. Model solution 3 stars, round 47, 15 losses (before: round 47, 13); the ten plays without a plan and idle never win | coordinator |
| 2026-12-29 | 7, Foch, first part: `foch_01`, `_03`, `_04`, `_08`, `_10` directed; pieces: `_01` +5 soldiers, +2 howitzers, `_03` +2 cannons, `_10` +4 howitzers; `_02`, `_06`, `_07`, `_09` open; no test changed (B) | 8aaea530a | game-scenarios (all), architecture green. Model solutions 3 stars; idle never wins | coordinator |
| 2026-12-29 | 7, Caesar complete: `caesar_07` (free but for its orders, guard and general stand), `_10` (line holds until hit, falls back into a wider ground; the model solution waits at the lower ford), `_05` (relief waits by part; 6 more German riders); no test changed (B) | 5fed4d782 | game-scenarios (all), architecture green. Model solutions: 3 stars each (`_05` 2 before); idle never wins, plain play loses | coordinator |
| 2026-12-29 | 7, Caesar: `caesar_01` to `_03`, `_06`, `_08`, `_09`, `_19` directed; `caesar_05`, `_07`, `_10` not converted (the tests of their bonus stars fail with the central AI); pieces: `_01` 6 galleys for 2, `_02` +3 legionaries a line and +3 riders, `_09` +8 archers; no test, no text changed (B) | fabac98f6 | game-scenarios (all), architecture green; determinism differs in `missions` for converted missions only. Model solutions: stars as before or more; losses 18 (11) at Thapsus; idle never wins | coordinator |
| 2026-12-29 | 7, Alexander again: field armies free or holding only until hit, `Stand()` only where history or the map ties a group to its place (the galleys of Tyre with a measured reason); `alexander_06` +4 pikemen on each line, +4 archers (B) | 8fb5a9708 | game-scenarios (all), architecture green; determinism differs in `missions` for converted missions of the chapter only. Model solutions: same stars; losses 8 (4) at Gaugamela, else as before or near; idle never wins | coordinator |
| 2026-12-29 | 7, Alexander: the nine missions still on the script are directed (A's cookbook, `allies.md`); pieces: `alexander_01` +2 pikemen, `alexander_03` +2 pikemen on each line; model solution of `alexander_02` over the northern ford; no text, no order changed (B) | 2d32e063a | game-scenarios (all), architecture green; determinism differs in `missions` for `alexander_01` to `_04`, `_06` to `_10` only. Model solutions: same stars everywhere; idle never wins; blunt wins 7 (8) | coordinator |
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

## Findings of the acceptance

Measured on 2026-12-29 (concept 17).

- **Strength:** 40 maps (seeds 8200 to 8239, seats mirrored, 640 games, none failed), `8e4f6945` against `07ae7d48`. Share of the cities held by the higher
  level at the end, before → now, paired: Easy against Very easy 77.7 → 77.6 % (-0.1 ± 2.1); Medium against Easy 75.9 → 76.3 % (+0.4 ± 1.7); Hard against
  Medium 71.9 → 73.3 % (+1.4 ± 1.6); Very hard against Hard 59.0 → 62.3 % (+3.2 ± 1.5). The order of the levels is the same. The last gap has grown by a
  little more than twice the error; the only wanted change of moves in the free game is D-56, and measured by itself it made Very hard no stronger
  (50.9 ± 2.0 %). One of four comparisons this far out is not unusual by chance, and the gap grew where it was smallest. Accepted (coordinator).
- **Manner of play:** 32 maps, seeds 8300 to 8331, 200 rounds, fog, four styles on Very hard, `8e4f6945` against `07ae7d48`. Round 50 is the same.
  Round 200, paired: cities rusher +0.5 ± 0.6, turtle +0.5 ± 0.7, raider -0.4 ± 0.8, no style +0.1 ± 0.9; army and income within the error too; the
  first war comes in rounds 46 to 53 in both. Cities that changed hands: 138 before, 168 now (D-56).
- **Europe:** seed 1, Medium, fog, 36 computers: identical up to round 76, no error of an agent, the same time per round.
- **Speed (N-04):** -1.1 % and -1.9 %. **Finales (N-03):** the longest computer turn takes 267 ms with the CPU slowed four times; the limit is 3000 ms
  (without drawing).
- **Missions:** all 100. Every model solution has at least the stars it had (`caesar_02`, `_05`, `_08`, `frederick_05`, `_08` one more), the idle
  player never wins, no error of an agent.
- **"Full" in the free game:** 24 games (seeds 8301 to 8312, 2 and 3 players, Hard, Medium and Easy, fog, at most 200 rounds), `8e4f6945` against
  `3cf8bf33`: won 17 → 15, lost 1 → 1, open 6 → 8; within the noise.
- **Outdated save:** seen in the real app (Austerlitz, saved with `8e4f6945`: "This mission was rebuilt ...").
- **Texts:** 100 missions, both languages, 16 places corrected.
- **Look and feel:** 300 games searched for units that stand around; three missions put right (`foch_09`, `napoleon_05`, `napoleon_10`, D-59).
- **Look and feel in the web app:** one mission of every chapter, the player idle: no error in the log; attacks, losses and reinforcements are reported right.
- **Last run over all missions** (300 games, on the code of b08ff317, the script AI deleted): all 100 model solutions win with at least the stars they had,
  the idle player never wins, no error of an agent. Against the state before the deletion only `varga_09` and `varga_10` change (D-59), with the same
  stars, rounds and losses. "Could strike and does not": 122 → 118 units, else the same. The longest computer turn of the finales takes 4.8 ms in Dart
  (4.7 before the deletion).
- **README of the package:** all 120 names, folders and links looked up, one name corrected.
- **Look and feel in the app:** one mission of all ten chapters played in the web app and a free game with "Full" (72 rounds): no message in the log.

## For the owner's list

What the owner gets to read at the end: things to look at while playing, the missions that changed, what is known and left as it is, and the decisions
made for them.

### Look at while playing

- **The computer players strike more often in the free game** (D-56): a unit that cannot get at its best target now takes the next one instead of standing
  beside an enemy. Measured no weaker on any level. Very hard may stand out from Hard a little more than before. Something to look at while playing.
- **Missions against the computer players of the free game:** enemies weigh whom they strike and go on by their own plan where no order holds them. Every
  model solution still earns at least the stars it earned before; whether a mission is fair and fun only playing tells.
- **A launcher that has spent its shot at aircraft** (SAM launcher, mobile flak) picks another target when the computer plays it (D-59).
- **"Full"** now keeps the chosen level after a load and after a change of the difficulty for all enemies; before, it fell back to the default without a
  word (2c).

### Changed missions

45 of the 100 missions have other units than before; the other 55 have exactly the units they had. The buildings are the same everywhere. Compared by
machine, set-up and reinforcements, `8e4f6945` against `0f8dae94`. The pieces are the player's where nothing else is said.

| Chapter | Mission and change |
|---|---|
| Alexander | Chaeronea (`alexander_01`): +2 pikemen |
| Alexander | Issus (`alexander_03`): +4 pikemen |
| Alexander | Gaugamela (`alexander_06`): +4 archers, +8 pikemen |
| Hannibal | Ticinus (`hannibal_06`): +4 riders |
| Hannibal | The Trebia (`hannibal_07`): +3 archers |
| Caesar | The Pirates (`caesar_01`): +4 galleys |
| Caesar | Bibracte (`caesar_02`): +6 legionaries, +3 riders |
| Caesar | Alesia (`caesar_05`): the Germans (allies) +6 riders |
| Caesar | Thapsus (`caesar_09`): +8 archers |
| Genghis Khan | The Stolen Bride (`genghis_01`): +4 archers |
| Genghis Khan | Thirteen Camps (`genghis_02`): +2 soldiers |
| Genghis Khan | The Tatar Reckoning (`genghis_03`): +6 archers |
| Genghis Khan | The Khan's Tent (`genghis_04`): +4 archers |
| Genghis Khan | The Thousand Fires (`genghis_05`): +4 archers, +4 riders |
| Genghis Khan | Badger Pass (`genghis_07`): +4 archers |
| Genghis Khan | The Hungry Capital (`genghis_08`): +4 knights |
| Genghis Khan | To Samarkand (`genghis_09`): +4 knights |
| Frederick | Mollwitz (`frederick_01`): +4 musketeers |
| Frederick | Chotusitz (`frederick_02`): +3 cannons |
| Frederick | To Hohenfriedberg (`frederick_03`): +3 cannons |
| Frederick | Surprised at Soor (`frederick_04`): +4 musketeers |
| Frederick | Prague (`frederick_06`): +3 cannons, +4 musketeers |
| Frederick | Rossbach (`frederick_08`): +6 cannons |
| Frederick | The Bakery of Neumarkt (`frederick_09`): +3 cannons, +4 musketeers |
| Napoleon | Toulon (`napoleon_01`): +1 musketeer |
| Napoleon | The Bridge at Lodi (`napoleon_02`): +2 cannons, +4 musketeers |
| Napoleon | The Pyramids (`napoleon_03`): +1 dragoon, +3 musketeers |
| Napoleon | Marengo (`napoleon_04`): +2 cannons |
| Napoleon | Austerlitz (`napoleon_05`): +1 cannon, +2 dragoons, +6 musketeers |
| Napoleon | Jena (`napoleon_06`): +1 cannon, +3 dragoons, +8 musketeers |
| Napoleon | The Berezina (`napoleon_08`): +5 musketeers |
| Foch | Lorraine (`foch_01`): +5 soldiers |
| Foch | Nancy (`foch_02`): +2 howitzers |
| Foch | The Saint-Gond Marshes (`foch_03`): +2 cannons |
| Foch | Vimy Ridge (`foch_05`): enemy reserve +5 dragoons (raid 4, train 1) |
| Foch | The Somme (`foch_06`): enemy counter-attack +6 soldiers |
| Foch | Out of the Forest (`foch_09`): enemy field army +2 soldiers |
| Foch | The Last Offensive (`foch_10`): +4 howitzers |
| Eisenhower | The Race for Tunis (`ike_02`): +2 tanks |
| Eisenhower | The Tunis Pocket (`ike_04`): +4 tanks |
| Eisenhower | Salerno (`ike_06`): +3 anti-tank guns, +3 motorized infantry |
| Eisenhower | The Decision (`ike_08`): +4 destroyers |
| Elin Varga | Night Raid (`varga_01b`): enemy waves -2 sea drones |
| Elin Varga | Silent Depths (`varga_04`): +2 destroyers |
| Elin Varga | Blind Sky (`varga_06`): +1 marines |

What is not a number, by chapter ("new plan" means a new model solution of the test):

- **Foundations:** raiders storm, camps and garrisons hold.
- **Hannibal:** garrisons stand, field armies are free or hold until hit; at Cannae the riders of the plan set off from round 9.
- **Genghis Khan:** the plans are the same.
- **Alexander:** `alexander_02` wins over the northern ford.
- **Caesar:** no more than the pieces.
- **Frederick:** new plans for Prague (`_06`), Lobositz (`_05`) and Rossbach (`_08`); the star of Lobositz asks for "at most 10" units lost instead of 6
  (best measured: 9, D-57).
- **Napoleon:** some new plans. Austerlitz: Davout moves up and holds the right wing. Waterloo: Ney fights for La Haye Sainte but cannot take the farm; the
  plan is new and takes 47 of the 60 rounds.
- **Foch:** the star "at most 16 units" of Nancy counts the two howitzers too; Out of the Forest: the spearhead fights the allied corps instead of stopping
  before it, new plan; Amiens in Danger: new plan.
- **Eisenhower:** The Decision: new plan; Sicily (`ike_05`): the paratroopers on the home airfield make for the headquarters, the briefing says to guard the
  commander, new plan; Torch: new plan; The Night Before: the troops from the sea stay at the towers once they are there.
- **Elin Varga:** Night Raid (`varga_01b`): the commander starts two fields further from the western shore, the radar tower is on level 2; Port Ambry
  (`varga_10`): the coast defence no longer steps out of its places.
- **Texts:** 16 places of briefings, hints and notices corrected to what happens now, in both languages.

### Known, not changed

- **A free army in the field waits too long on Medium** (first seen at Prague, `frederick_06`; not new, the free game plays so): until its attack phase
  (round 20 to 29) a free unit strikes only what it reaches in the same turn, and does not step up to an enemy three or four tiles away. Cause:
  `AiView._threatsNear` (`game_ai/lib/src/perception/ai_view.dart`) counts an enemy as a threat only near the side's own buildings and workers, and a
  field army has none there. It is not `_guard`, as this list said before: without it as many wait (1,025 units instead of 1,018 in 300 games, all
  missions with three test players). Tried and not kept: with the army's own fighters counted too, 324 wait, but of those with an enemy within four tiles
  still 61 instead of 67 (this rest is not fully explained), 27 missions play differently and 7 model solutions lose. A task of its own. The wing of
  Prague keeps `sally` and charges. The same shows with the
  autopilot "Full" in Vimy Ridge (`foch_05`): it does nothing and loses in round 26, before the rebuild as now.
- **Allies who fall before the player arrives** (known, not new): at the Somme (`foch_06`) the British and at Port Ambry (`varga_10`) the coast defence are all
  dead by about round 20 when the model solution plays, and it arrives later. Before the rebuild it was the same (8e4f6945: by round 18 and round 21). Only the
  texts are corrected, they name the place and no longer the men; the pieces stay as they are.
- **Two model solutions lose more than the mark of the cookbook** (6.10: more than half and more than 4 units more): The Pyramids (`napoleon_03`) 10 → 17,
  Lorraine (`foch_01`) 4 → 9. Both have more pieces (+4, +5) and keep their 3 stars; accepted (coordinator).
- **Launchers and stacked tiles (D-59, not changed):** the computer player no longer wastes its turn on this, but the rule itself holds for the player too: a
  SAM launcher or mobile flak that has spent its shot at aircraft cannot attack a ship while an aircraft stands on the same tile. Whether that is meant is
  the owner's choice.
- **Europe on Medium is slow from about round 50** (not new, before the rebuild the same): nearly 50 s a round for all 36 computer players on a loaded
  machine.
- **Diplomacy window held sideways** (UX expert, seen with #907, not new): at 800×330 the list of countries is barely visible, already at text
  size 1.0 (of a country's card only the head shows). Proposed: below 500 dp of height the search field scrolls with the list and only title and tabs
  stay. A task of its own; ask the UX expert again with pictures before building it.
- Places where missions of today differ from history (invented landings, commanders who can die although they got away, and so on) are listed at the end of
  [`history_of_missions.md`](analysis/history_of_missions.md). The rebuild leaves them as they are; whether to change them is the owner's choice.

### The way back

The state before the rebuild is commit `8e4f6945` on `main` (no tag: the sessions may not push tags, D-46). Back to it: revert the merge commits of the pull requests in the table above that came after it, newest first.

### Decisions

- **A star for few losses may ask for more losses** where no test player earns it any more, after up to 6 more units or a new plan were tried (D-57).
- **A ship under an order** does not make for what it cannot harm (D-58).
- **Old saves of a rebuilt mission** no longer load: "This mission was rebuilt, so this save no longer loads. Start it again." (D-18).
- Every other decision, each with its reason, is a row of section 9 of the concept.
