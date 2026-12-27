# medium-quality: status

Stage: library changes give the first clear lead; validating (2p wide, then 3p/4p, then Easy/Very easy).

Committed:
- `mediumNext` level (not offered in the UI): Medium plus the `AiProfile.advanced` flag, so new and
  old Medium can play each other in one tournament. Behind the flag nothing differs yet.
- `tool/ai_duel.dart`: one game with a timeline (diplomacy changes, city captures, eliminations,
  per-player army, kills and losses to units / towers).

Baseline observations (Medium self-play, 4 games, 2/3/4 players):
- Armies grow to 200-300 land units; wars turn into long stand-offs (2-player far game still
  undecided at turn 200 with ~270 soldiers each).
- Combat has no counter-attack, so first strike decides. The army walks toward its target each turn
  and units arrive one by one inside enemy reach without striking (suspected main tactical weakness).
- 4-player diplomacy is incoherent at times (allied with A while A's enemy holds a pact with me).

Changes behind the flag so far (`tactics.dart`, `military_module.dart`):
- battlefield arithmetic (damage by the rules' formula, expected damage on a tile next enemy turn)
- kill-first target choice, ranged units fire from the tile with the least return fire
- safe advance: no walking into reach of a stronger group without striking; strike when locally 1.5x
- force allocation: only as many defenders as the local threat needs, the rest keeps the campaign
- evade: units that did not strike and stand in a lethal spot step out of reach

Tournament tables (new vs old Medium, 2 players, near+medium, seat-swapped):
- v1 (safe advance + kill-first only): 1 won, 5 lost of 6 finished -> worse, stopped.
  Diagnosis: non-striking units left standing inside enemy reach; defenders only held.
- v4 (all of the above): running.

- v7 (tactics + campaign target + local defence, 2 players near/medium, 11 of 16 games before stopping):
  mediumNext 2 won, old Medium 2 won, 7 draws at 400 rounds -> not better yet; draws dominate.

Findings from long timelines (tool/ai_duel.dart, fixed: the event log is bounded, so stats after
round ~200 were wrong before):
- 2-player wars are a meat grinder: 1500-2500 units lost per side over 300 rounds, cities change
  hands back and forth, kill ratio near 1:1. Both sides train at most 10 units per round (the AI's
  own limit) and lose ~8 per round, so neither breaks through.
- Stalemate rule: after 80 rounds of war a peace offer is made and accepted, war follows 2-3
  rounds later (cycle).
- Seed 7 (3 players): one start is an emergency position in the map corner, reachable only over
  water/air; that game cannot be decided by land. Map/start problem, not AI: excluded from tuning.
- Resources grow to billions late; the market only matters early.

Human-seat play (tool/play.dart, two test games by a scripted human player, seed 5): both old and
new Medium won (round 58 / 68). The players noted: the AI keeps a large stacked army with archers in
front, strikes first, captures empty cities; little army in the first 40 rounds.

Key rule found: a player without a library loses ALL research (ResearchRules.advance). Old Medium
neither protects its own library nor goes for the enemy's. Changes behind the flag:
- 3 land fighters guard the own library at war; 2 towers next to it.
- the campaign target prefers the enemy library (25 tiles bonus): taking it wipes the rival's research.
- the architect walks to its research project while saving up (library ~round 20 instead of ~36,
  first university ~31 instead of none by 60 in seed 3, seat 2).
- after a peace that ended a war, no new war for 30 rounds unless 1.5x stronger (no war/peace cycling).
- the brief extra training pace at war (20/round) was removed again: the 10/round pace stays as is.

- v13 (library guard + target + towers, 2p near, 8 games before it was stopped for newer changes):
  mediumNext 7 won, old Medium 1 won, 0 draws.
- v15 (all of the above, 2p near+medium seeds 1-5, 400 rounds, 20 games):
  near: mediumNext 8 won, old Medium 1 won, 1 undecided (mediumNext ahead).
  medium distance: mediumNext 1 won, 9 undecided (ahead 5:5 by cities/army) -> stalemate at the army cap.
- Library protection variants (near, 10 games each vs old Medium):
  v16a 3 guards + 2 towers, no walls: 8 won / 1 lost / 1 undecided;
  v16b 1 guard + wall ring + towers: 5 / 2 / 3;  v16c no guard, walls + towers: 5 / 3 / 2.
  -> keep the 3 guards (under 1% of a late army). Walls are checked again (v20 vs v20_nowalls)
  now that the surplus raises them.
- Further changes from reading the modules: towers and walls are upgraded past the old level cap
  with surplus (tower damage +30%/level, 2nd/3rd shot at 8/15; wall health +20%/level for +15%
  cost); a tower beside every farm/lumber camp/mine from level 8; up to 5 architects; up to 16
  founded cities (old cap 10); a campaign reckons with at least 70% of the rival's known defence.
- Against the erratic opponent (Medium logic without handicap plus random wars/offers/raids/sloppy
  moves), 2 players, first 16 games each: old Medium 13 won 0 lost; mediumNext 12 won 2 lost (both
  seed 1). Single-game ablations of that loss flip either way (chaotic): needs the full set.
- Medium distance timeline (seed 2): mediumNext attacks into many towers with an even army and
  trades badly (480 kills vs 788 losses). Suspect: readiness judged on local defence only. Ablation
  v17 (medium distance: base / no localDefence / no campaign) queued.
- v17 result (medium distance, seeds 1-5, both seats, 10 games each, with defenceFloor, library
  walls/towers, rich towers/walls, tower at high-level farms/camps/mines):
  base: 3 won, 7 undecided (all 7 ahead), 0 lost. no localDefence: 2 won, 8 ahead. no campaign:
  2 won, 7 ahead, 1 behind. Before (v15) it was 1 won and 5:5 ahead. Keep the base.
- Long games (up to 1000 rounds, v20 = branch head), new vs old Medium:
  2 players, seeds 1-4, near and medium distance, both seats (16 games): new Medium won 13,
  3 undecided at round 1000 (new ahead in all 3), lost 0. Games end around round 120-670.
  3 players, new vs two old Medium, seeds 1-2 near, all seats (6 games): new Medium won all 6,
  3 of them as a shared alliance win with one old Medium; old Medium never won alone.
- 3 players new / old / simulation opponent (seeds 1-4 near, 400 rounds, seats rotated, 12 games
  each; a shared alliance win counts for both):
  turtle: new 7, old 4, turtle 1. rusher: new 9, old 7, rusher 0.
  erratic: new 8, old 6, erratic 1. erraticRich: new 6, old 1, erraticRich 4.
  Games a Medium did not win (beaten or eliminated), of 12 each: turtle new 0 / old 3,
  rusher 2 / 3, erratic 1 / 2, erraticRich 1 / 6. Three of erraticRich's four wins were shared
  with new Medium as its ally. New Medium's four losses are all in the first seat (seeds 3 and 4).
- Library walls (v20 vs v20 without library/rich walls, seeds 1-6 near, 12 games each): 7 won,
  4 ahead, 1 behind vs 8 won, 3 ahead, 1 lost. No measurable difference; walls stay (cheap,
  and they help against a human who goes for the library).

Merged origin/main (speed-ups) into the branch; determinism_check gives identical checksums for
medium/easy/veryEasy on main and on the branch; dart test green.

Tournament summaries now also count undecided games by who is ahead (cities, then army) at the end.

Push to GitHub worked after the GitHub App was installed.

Environment: 4 cores; one 2-player game ~1.5 min (AOT), 3-4 players several minutes.

Next: threat-aware advance and kill-first target choice in the army (behind the flag), then
tournaments new vs old Medium.

Largest setting (9 players, far start, up to 1000 rounds; one of each: new Medium, old Medium,
easy, veryEasy, mediumRich, erratic, erraticRich, turtle, rusher; 4 games, seat order reversed in
two). No game ended with a winner. End state, cities/army:
- seed 1: new 45/504 (most cities), mediumRich 41/364, old 10/427.
- seed 2: rusher 33/624, turtle 24, erratic 22, erraticRich 16, new 16/469, mediumRich 12; old out.
- seed 3: new 39/543 (most cities), rusher 17, turtle 16, old 14/454.
- seed 4: new 53/371 (most cities), erraticRich 33/584, old 13/459.
New Medium leads in three of four; old Medium never leads and is eliminated once.

Promotion, by the user's decision: the improved logic is a level of its own,
`mediumEnhanced` ('Medium (enhanced)', offered to the player). `medium` stays exactly as it was,
so training and the simulation opponents (built on it in neural/episode.dart) are unaffected.
`mediumNext` is the next development version; for now it plays exactly like mediumEnhanced.

Against Easy and Very easy (2 players, seeds 1-5, near and medium distance, both seats, 400
rounds, 20 games each): new Medium beats Easy 20/20 and Very easy 20/20 (average game length 128
and 120 rounds); old Medium beats Easy 18/20 (2 undecided, one with Easy ahead) and Very easy
20/20 (124 and 117 rounds). No regression.

4 players, two new vs two old Medium (seeds 1-3 near, 4 seat patterns each, 400 rounds, 12 games):
10 undecided at round 400, new Medium the strongest player in all 10; 2 shared alliance wins at
round 52 (seed 3, one new and one old Medium together each time). Average end state per player:
new 13.9 cities / 270 army, old 8.4 / 245; each eliminated twice (seed 3, second seat).
3 players new / old / mediumRich (seeds 1-4 near, rotated, 12 games): new 6 wins, mediumRich 5,
old 0; new Medium never failed to win, old Medium failed in 6.

## After the merge of PR 27 (Medium (enhanced))

Development line: `mediumNext` = mediumEnhanced + `AiProfile.next`, compared against
`mediumEnhanced` with the same rules as before.

1. Coalition-aware diplomacy (switch 'coalition'). Seed 4, 3 players, first seat: Medium
   (enhanced) declared war on a player whose ally then joined, fought two fronts from round 80 on,
   lost its library around round 275 and was eliminated. Now:
   - a war is declared only when I am 1.2 times as strong as the target, its allies and my
     current enemies together (unless the target is the last rival);
   - at war with several players stronger than me together, peace is offered to all but the
     weakest.
   Same game afterwards: survives, ends the two-front war, wins with an ally at round 351.
   Measuring: 3 players next / enhanced / X for every simulation opponent (seeds 1-6, rotated),
   4 players next / enhanced / erraticRich / medium (seeds 1-4).

   Result n1 (next vs enhanced, 3 players with each simulation opponent, seeds 1-6 rotated, 18
   games each; plus 4 players next/enhanced/erraticRich/medium, seeds 1-4, 16 games):
   | opponent | next win / ahead / not won / cities | enhanced win / ahead / not won / cities |
   | erraticRich | 4 / 3 / 3 / 12.3 | 6 / 8 / 1 / 17.4 |
   | rusher | 12 / 0 / 2 / 12.2 | 12 / 4 / 2 / 12.4 |
   | erratic | 12 / 3 / 0 / 15.2 | 7 / 2 / 5 / 10.7 |
   | turtle | 10 / 0 / 2 / 11.8 | 11 / 6 / 1 / 14.4 |
   | mediumRich | 7 / 4 / 2 / 14.1 | 7 / 6 / 0 / 17.5 |
   | 4 players | 6 / 5 / 2 / 14.4 | 5 / 2 / 3 / 14.6 |
   Not better overall (fewer wars, fewer cities). A loss looked at (seed 3, erraticRich) came from
   the two others allying at round 30, not from the new rule. Variants queued (n3): margin 1.0
   instead of 1.2 (switch coalitionStrict), without the peace offers (coalitionPeace), both.
2. Library guards only when an enemy fighter is within 10 tiles of the library (switch
   guardNear). Ablation n2 queued (2 players vs enhanced, seeds 1-8 near): guards only when
   threatened / always (3) / none.

   Result n2 (2 players next vs enhanced, seeds 1-8 near, both seats, 16 games): guards only when
   threatened: 3 won / 5 ahead each side, cities 13.4 vs 12.0, i.e. no loss, a little more growth.
   (The other two variants switch the guard off for enhanced too, since switches are global:
   they are mirror matches and only show the harness is fair: 1/8 vs 1/8 and 2/6 vs 2/6.)

   Result n3 (variants, with guardNear, 3 players vs erratic/erraticRich/mediumRich/turtle, 72
   games each). Head to head (per game: next better = won while enhanced did not, else more
   cities, then army): n1 47:58, margin 1.0 34:38, without peace offers 31:41, both 33:39.
   mediumRich is the clear minus everywhere (enhanced ends with ~19 cities, next ~14).
   Decision: coalition rule removed. New yardstick for all further steps: head to head (h2h.py).

   Result n4 (next without any library guard vs enhanced with 3 guards; 2 players seeds 1-8 near
   and medium, 32 games, plus 3 players with erraticRich, 18 games): head to head 20:30 for
   enhanced (2 players: 12:20; at medium distance all 16 undecided, enhanced ahead in most).
   The guards are worth their cost; keep them, posted only when an enemy comes near (n2: equal).
3. Ally first (switch allyFirst): with 3+ players and no ally, from round 20 offer an alliance to
   the nearest neighbour that is not my target and has at least 60% of my strength. Series n6
   running (3 players with every simulation opponent, seeds 1-6; 4 players, seeds 1-4).

   Result n6 (ally first, with guardNear; 106 games): head to head 56:50 (53%). Wins in the 90
   three-player games: next 51, enhanced 38; games not won: next 9, enhanced 23
   (rusher 3 vs 9, erraticRich 1 vs 5, turtle 1 vs 3, mediumRich 0 vs 2, erratic 4 vs 4).
   4 players 6:10 head to head. Kept in next (survival in 3 players much better); not yet the
   60% needed.

Medium distance stand-offs, cause: towers and walls gain 20% health per level and are upgraded
without a cap by both sides (round 200: towers L30-40, walls L50-60; armies ~300 each). A melee
unit could take a tower by walking in, but the wall rings are unbreakable, and towers do not shoot
at aircraft but bombers cannot dent such health either. Mirror games therefore stall; against
opponents who do not fortify like this it is an advantage. Left as is.

Games against language-model players: tool/play.dart --assist hands the seat's economy to the
Medium logic (with Medium's head start) and leaves strategy to the player: diplomacy and standing
army orders (order attack X Y / defend / hold), brief summary, --log per-round census. Haiku
agents play through a replay wrapper (the game is deterministic, every call replays the command
file). First four games: 2 players vs mediumNext, seeds 1-4, styles aggressive conqueror, library
hunter, sly diplomat, erratic human.

First four games against Haiku players (2 players, seeds 1-4, vs mediumNext, up to 200 rounds):
- sly diplomat (seed 3): mediumNext won at round 111 (war at 80, Haiku's library lost at ~90).
- library hunter (seed 2): mediumNext won at round 145; Haiku never reached the library.
- erratic human (seed 4): no winner at round 200; Haiku 7 cities / 131 army, mediumNext 10 / 362.
- conqueror (seed 1): stopped at round 152 (call limit); Haiku 7 cities / 90, mediumNext 10 / 302.
Finding (from the per-round log with AI phases): in both undecided games mediumNext sat in the
defend phase for 50-110 rounds (r89-200, r96-136) although up to 2.5 times stronger, because the
Haiku army kept hovering near its cities, and the defend phase never strikes back.
4. Counter-strike (switch counter): at war, threats at home, my army at least 1.3 times what I
   know of that enemy (army and towers) and twice the threat at home -> attack phase against it;
   the force allocation keeps enough fighters at home. Replaying the Haiku commands of both
   undecided games with it: the Haiku seat is beaten by round ~61-66 in both (indicative only:
   the recorded commands do not react). Series n7 running (2 players vs enhanced seeds 1-8 near
   and medium; 3 players with erraticRich, rusher, turtle, erratic seeds 1-6).

State (for coordination): the container restarted and stopped series n7; restarted at once
(same binary, same games). Expected: 2 players ~30 min, the 72 three-player games ~1.5 h more.
Next promotion (mediumNext -> mediumEnhanced): not yet. Up to now head to head next vs enhanced
was 53% (ally first; needs 60%). If counter-strike lifts it to 60% or more over 2/3/4 players and
all simulation opponents, then: easy/veryEasy check (20+ games each), 4-player series, a second
round of Haiku games, and a pull request. `medium` stays unchanged throughout.

   Result n7 (counter-strike, with ally first and guardNear; 104 games, head to head next vs
   enhanced): 64:40 = 62% of decided games.
   | setting | games | next better | enhanced better | next wins / not won | enhanced wins / not won |
   | 2 players near+medium, seeds 1-8, both seats | 32 | 17 | 15 | 2 / 1 | 1 / 2 |
   | 3 players + erratic, seeds 1-6 rotated | 18 | 14 | 4 | 11 / 1 | 6 / 6 |
   | 3 players + rusher | 18 | 12 | 6 | 10 / 2 | 5 / 9 |
   | 3 players + turtle | 18 | 13 | 5 | 8 / 1 | 7 / 3 |
   | 3 players + erraticRich | 18 | 8 | 10 | 10 / 2 | 10 / 2 |
   Running (n8): 3 players + mediumRich, 4 players, easy and veryEasy (20 games each).


Second round of Haiku games (vs mediumNext with counter-strike, 2 players, up to ~200 rounds):
- erratic human (seed 8): Haiku eliminated at round 159.
- turtle then strike (seed 9): Haiku eliminated at round 208 (took 3 cities back for a while,
  then ground down by an army of ~300).
- harasser (seed 6): no winner at round 200; Haiku 9 cities / 150, mediumNext 12 / 333.
- conqueror (seed 5): running.
Findings from the harasser game (replayed with the new `spy P` command of tool/play.dart: own and
enemy fighters near the library and per city):
- r104-113 mediumNext lost its library and 3 cities while stronger (315 vs 255): its fighters
  stood spread over quiet cities (40-154 each) while the attacked city had 1-9 defenders against
  ~80, and the library none. In the defend phase every free fighter walked toward the threat
  nearest to any of my buildings, which was a lone raider, not the main attack.
- r158-179 it offered peace though twice as strong: the stalemate rule (war longer than 80
  rounds -> offer peace) ignores strength.
5. Concentrate (switch concentrate): in defence the free fighters go to where the strongest
   group of attackers stands (most enemy strength within 4 tiles), not to the first threat.
   Scenario test: lone raider at home, 16 attackers at the second city: enhanced sends none of
   24 toward the attack, next 17. Series n9 queued (same matrix as n7).
6. Press on (switch pressOn): no stalemate peace while 1.5 times stronger. Scenario test. Series
   n10 queued (concentrate + press on, same matrix).
- conqueror (seed 5): Haiku eliminated at round 193. Haiku declared war at round 31; mediumNext
  played the boomer doctrine and stayed in it with ~30% less army (r41: 39 vs 52), lost its
  library at r47 and a city by r71, and only turned the war around from r80.
7. War footing (switch warFooting): a boomer at war with a stronger army (1.1 times) switches to
   balanced at the next doctrine check. Scenario test. Series n11 queued (concentrate + press on +
   war footing, same matrix).
Haiku round 2 total: 3 of 4 eliminated by mediumNext, 1 undecided at round 200 (mediumNext ahead).

Result n8 (same binary as n7):
   | 3 players + mediumRich, seeds 1-6 | 18 | next 11 | enhanced 5 | next wins 9, not won 2 | enhanced wins 7, not won 4 |
   | 4 players next/enhanced/erraticRich/medium, seeds 1-4 | 16 | next 9 | enhanced 7 | next wins 9, not won 2 | enhanced wins 7, not won 4 |
   | mediumNext vs easy / veryEasy (near+medium, seeds 1-5, both seats) | 20 / 20 | won 20 / 20 | | | |
   n7+n8 together: next better 84, enhanced better 52 = 62% of decided; no loss against easy or
   veryEasy. The counter-strike version meets the promotion rule. Plan: wait for n9-n11 (the
   fixes from the Haiku games, ~2 h each, 4 cores) and promote the best measured version.

Result n9 (concentrate v1 alone, on top of the n7 version; 104 games): next better 60, enhanced
better 43 = 58% (n7: 62%), fewer cities in 2p and with erraticRich. The defenders picked near a
raider also left for the main attack. Replaced by:
5b. Concentrate v2 (switch concentrate, `_allocateGroups`): the threats are grouped (within 4
   tiles); the strongest group gets defenders first (nearest units, until 1.6 times its
   strength), then the next; units left over go on the campaign or, without one, to the strongest
   group. Scenario test updated (next 16 of 24 toward the attack, enhanced 0). Series n10/n11
   (built with v1) stopped; series n12 = concentrate v2 + press on + war footing, same matrix.

Result n12 (concentrate v2 + press on + war footing, with the n7 version; 104 games, next vs enhanced):
   | setting | games | next better | enhanced better | next wins / not won | enhanced wins / not won |
   | 2 players near+medium, seeds 1-8 | 32 | 18 | 13 | 5 / 3 | 3 / 5 |
   | 3 players + erraticRich | 18 | 10 | 8 | 9 / 3 | 9 / 3 |
   | 3 players + rusher | 18 | 13 | 5 | 13 / 1 | 4 / 10 |
   | 3 players + turtle | 18 | 13 | 5 | 11 / 0 | 7 / 4 |
   | 3 players + erratic | 18 | 13 | 5 | 11 / 1 | 6 / 6 |
   Total 67:36 = 65% of decided (n7: 62%). Best version so far. Series n13 running: easy and
   veryEasy (20 each), 3 players + mediumRich, 4 players. If they pass: promotion.

Result n13 (same binary as n12):
   | 3 players + mediumRich, seeds 1-6 | 18 | next 8 | enhanced 9 | next wins 13, not won 2 | enhanced wins 13, not won 2 |
   | 4 players next/enhanced/erraticRich/medium, seeds 1-4 | 16 | next 8 | enhanced 8 | next wins 6, not won 1, cities 16.7 | enhanced wins 4, not won 4, cities 10.4 |
   | mediumNext vs easy / veryEasy | 20 / 20 | won 20 / 20 | | | |
   n12 + n13 together: 83:53 = 61% of decided games, no loss against easy or veryEasy.

Promotion 2: mediumEnhanced takes over the next logic (counter-strike, grouped defence, press on,
war footing, ally first, guards near the library); the checks moved from `next` to `advanced`.
Checked: the new mediumEnhanced plays move for move what mediumNext played in n12 (sample games),
medium and the simulation opponents unchanged; dart test green. mediumNext stays as the next
development line (now identical to mediumEnhanced).
Pull request: NOT opened from this session. Creating it was refused by this session's permission
settings (it needs the user's own go-ahead here); a peer request cannot replace that. The branch
is ready (efac949f and later). The report for the pull request text is in
the section "Report for the pull request" at the end of this file; whoever opens it can copy it.

## Report for the pull request (promotion 2)

The logic developed under `mediumNext` since PR 27 moves into `mediumEnhanced`. `medium` is unchanged: training and the simulation opponents in `episode.dart` keep playing the same way. `mediumNext` stays as the development line and currently plays exactly like `mediumEnhanced`.

### What changes (logic only: no new units, buildings, resources, rules or balance numbers)

1. **Counter-strike.** In the old logic, an enemy army waiting near my cities kept the AI in the defend phase for 50-110 rounds, even when it was 2-2.5 times stronger. Now it attacks that enemy when its army is at least 1.3 times what it knows of the enemy's army and towers, and at least twice the threat at home.
2. **Grouped defence.** Threats are now grouped: attackers within 4 tiles of each other form one group. The strongest group gets defenders first, nearest units first, until they reach 1.6 times its strength; then the next group. Units left over go on the campaign or, without one, to the strongest group. Before, every free unit walked to the threat nearest any of its buildings, often a lone raider, while a city or the library was overrun.
3. **Press on.** After a long war (80+ rounds) the AI no longer offers peace while it is 1.5 times stronger.
4. **War footing.** If the AI is playing the economy-first strategy (boomer) and is at war with an army 1.1 times stronger than its own, it switches to the balanced strategy.
5. **Ally first.** With three or more players, from round 20, an AI without an ally offers an alliance to its nearest neighbour. That neighbour must not be its target and must be at peace with it (or bound to it by a pact), not at war with its ally, and at least 0.6 times as strong.
6. **Library guards on demand.** Guards take post only once an enemy fighter comes within 10 tiles of the library; until then they march with the army.

Each change has a scenario test in `test/medium_next_test.dart`.

### Measurements (new = mediumNext with these changes, old = mediumEnhanced of PR 27, 400 rounds)

"Better" per game: won while the other did not; otherwise more cities; otherwise the larger army.

| Setting | Games | new better | old better | new wins / not won | old wins / not won |
|---|---|---|---|---|---|
| 2 players, near + medium distance, seeds 1-8, both seats | 32 | 18 | 13 | 5 / 3 | 3 / 5 |
| 3 players + erraticRich, seeds 1-6, rotated | 18 | 10 | 8 | 9 / 3 | 9 / 3 |
| 3 players + rusher | 18 | 13 | 5 | 13 / 1 | 4 / 10 |
| 3 players + turtle | 18 | 13 | 5 | 11 / 0 | 7 / 4 |
| 3 players + erratic | 18 | 13 | 5 | 11 / 1 | 6 / 6 |
| **Subtotal** | 104 | **67** | **36** | 65% of decided games | |
| 3 players + mediumRich, seeds 1-6 | 18 | 8 | 9 | 13 / 2 | 13 / 2 |
| 4 players (new, old, erraticRich, medium), seeds 1-4 | 16 | 8 | 8 | 6 / 1 (16.7 cities) | 4 / 4 (10.4 cities) |

All settings together: 83 : 53 = 61% of decided games.

No regression against the weak levels: new vs Easy 20/20 wins, new vs Very easy 20/20 wins (near and medium distance, seeds 1-5, both seats).

After the change, `mediumEnhanced` plays move for move what `mediumNext` played in these series (checked on sample games). `medium`, `easy`, `veryEasy` and the simulation opponents play unchanged.

### Games against language-model players

The `tool/play.dart` options added in this PR:
- `--assist`: the seat's economy is run by the Medium logic, with Medium's head start.
- `--brief`: a short summary each round.
- `--log`: one line per round, with the AI phase and strategy.
- `spy P`: a command that shows the fighters near the library and near each city.

Haiku agents with different styles played diplomacy and army orders against mediumNext, 2 players, about 200 rounds:
- Round 1 (seeds 1-4, before the counter-strike): mediumNext won 2 games; 2 were undecided with mediumNext far ahead. The logs showed the defend-phase stand-off that the counter-strike fixes.
- Round 2 (seeds 5, 6, 8, 9, with the counter-strike): the Haiku player was eliminated in 3 of 4 games. The fourth was undecided at round 200 with mediumNext ahead (12 cities and 333 army vs 9 and 150). Two weak spots showed up: the scattered defence and the boomer strategy kept during an early war. The grouped defence, press on and war footing come from these games.

`dart test` passes.

## After promotion 2 (PR 30): Haiku round 3 and the next line

Haiku round 3 (vs the new mediumEnhanced = PR 30 logic, 2 players, ~200 rounds):
- early rusher (seed 10, near): Haiku eliminated at round 155.
- backstabber (seed 11, near): no winner at round 200; Haiku 1 city, mediumEnhanced 5+ cities, 207 fighters.
- opportunist (seed 12, medium): no winner at round 201; Haiku 2 cities, mediumEnhanced 7 cities, ~278 fighters.
- patient builder (seed 13, medium): no winner at round 220; Haiku 11 cities / 296, mediumEnhanced
  13 / 319: the closest game so far (peace until ~120, then one big push).
Finding (rusher game, spy r66-86): mediumEnhanced in the defend phase with 150-190 fighters, 80-120
of them standing at a quiet city (6,-10) while 83-108 Haiku fighters took the city 4,8 (1-14
defenders). The grouped defence assigned them correctly, but their goal was the enemy's own tile:
no path leads onto an occupied tile, the fallback (nearest reachable tile closer to the goal)
got stuck at a mountain range between the cities, so 110-150 units found no step per round.
8. Rally (switch rally, next only): each group of attackers gets a free walkable tile next to it
   as the goal. Scenario test (a defender north of a mountain range: enhanced stays, next walks
   round). Replaying the Haiku commands: 43-90 defenders at 4,8 instead of 1-14 (indicative).
   Series n14 running (same matrix as n12, next vs enhanced). Note: this commit is on
   medium-quality and so also in PR 30; it changes mediumNext only.

Haiku 3-player games (Haiku vs mediumNext (with rally) vs easy, up to 1000 rounds):
- diplomat/kingmaker (seed 14, near): Haiku eliminated at round 137. mediumNext made a pact with
  Haiku (r17) but refused its alliance, attacked easy (Haiku's ally) at r81 and took it out by
  r97 (8 -> 14 cities), Haiku never helped its ally; then war on Haiku at ~r100, out at r137
  (mediumNext 21 cities / 386).
- snowball (seed 15, medium): Haiku declared war on easy at r56; mediumNext, at war with easy since
  r41, allied with easy against Haiku (r61), took 7 Haiku cities, accepted peace at r86, attacked
  again at ~r126 and eliminated Haiku at r145 (mediumNext 17 cities / 367, easy 9 / 127).
No weakness of mediumNext visible in these logs. Note: Haiku players keep reporting "workers
killed during peace"; the events are `KILLED ... of human_player_1 (by human_player_1)`, i.e. its
own settlers founding cities and workers used up for buildings, not attacks.
Haiku totals so far: 12 games, Haiku won none; 8 eliminated, 4 undecided at round 200-220 (Medium
ahead in all, closest: patient builder 11 vs 13 cities).

Result n14 (rally, mediumNext vs the new mediumEnhanced, 104 games): 57:46 = 55% of decided.
   2p 18:14 (cities 15.9 vs 13.8), erraticRich 8:9, rusher 11:7, turtle 13:5 (wins 14 vs 9),
   erratic 7:11. Below the 60% rule, so no promotion; one small change against a mirror is
   within the noise. Series n15 (more seeds: 2p seeds 9-16, 3p erratic and erraticRich seeds 7-12)
   to see whether the erratic setting is a real loss.

Result n15 (rally, more seeds): 2p seeds 9-16 10:22, erratic seeds 7-12 9:9, erraticRich 9:8.
n14+n15 together 85:85 = 50%: rally as goal of every defender is neutral to slightly negative
against the bots. Changed: the rally tile is used only when a unit finds no step toward the
attackers at all (the mountain case); otherwise the old goal. The Haiku case stays fixed (43-90
defenders at 4,8). Series n16: 2p seeds 1-16, 3p erratic/erraticRich/rusher/turtle seeds 1-6.

Promotion 2 merged into main (PR 30, merge 6aa18265, opened by the coordinating session; this
session is not allowed to open pull requests without the user's own go-ahead, so the next
promotion PR will again need to be opened by the coordinator or the user). origin/main merged
into medium-quality (fast-forward), tests green. Work continues behind `mediumNext` only.
Noted from the coordinator: the new logic costs about 50% more time per game; to look at (where
the time goes in the military module) once series n16 is done, without touching path_finder.dart.

Result n16 (rally only as fallback; 136 games, next vs enhanced): 69:67 = 51%; 2p seeds 1-16
35:29, erratic 9:9, erraticRich 7:11, rusher 9:9, turtle 9:9. Neutral against the bots (the
stuck case is rare there), fixes the Haiku case; kept in mediumNext, no promotion on its own.

Time per game (the coordinator's remark, about 50% slower): profiled with temporary timers (not
committed), seed 1, 2 players, 250 rounds. medium,medium 17.6-19.9 s, mediumEnhanced x2 39-41 s.
Inside the military module the cost per unit is about the same for both levels (defend: engage
~10%, list of visible enemy fighters ~5%, threats filter ~3-4%; safe advance and charge 3% each,
grouped allocation itself negligible). The extra time comes mostly from bigger armies and longer
games (the improved logic loses fewer units and fights on). The one cheap-looking saving (the
visible-enemy list per unit) cannot be cached by identity: the view and its lists are rebuilt
after every move, and the real cost is the visibility update inside AiView, a hot inner loop that
is out of scope here. No change made.

Haiku/Sonnet round 4 (vs mediumNext, 2 players):
- patient builder, seed 16 medium: no winner at round 300; Haiku 10 cities / 168, mediumNext 16 / 410
  (112 rounds in the attack phase without a city taken: the known fortress stand-off).
- builder + strike at the library, seed 17 near: Haiku eliminated at round 181.
- builder, war of attrition, seed 18 FAR: no winner at round 350; Haiku 10 / 218, mediumNext 16 / 238.
- free Haiku, seed 20 medium: Haiku eliminated at round 238.
- free Sonnet, seed 19 medium: no winner at round 328, 13 vs 13 cities, Sonnet 303 vs 331 army:
  the strongest opponent so far. (Its own report says mediumNext was beaten; the log says
  otherwise: it simply saw none of ai1 any more.)
Finding (far game): mediumNext at war from r126 to 350, in the attack phase, never reached a Haiku
city. From r200 it switched exactly every 4 rounds between attack and armUp. Debug: the campaign
reckons with the local defence (floor 70% of the known army); the known army of the rival is only
what is in sight, so it was ~0 most rounds; every 8 rounds the Haiku army came into sight near the
target, attackReady was false for that one round, the phase fell to armUp and the minimum phase
length kept it there 4 rounds, the army walked home.
9. Remember (switch remember): the largest seen defence of the rival is kept and fades by 2% a
   round while out of sight. Scenario test.
10. Sticky attack (switch stickyAttack): an attack under way is called off only after 3 rounds in a
   row not ready. Scenario test. Replaying the far game: attack held to ~r202 and the Haiku library
   was hit (indicative only). Series n17: 2p far seeds 1-6 (new), 2p near+medium, 3p matrix.

User decisions: unlimited tower and wall levels are intended and stay (no work on the fortress
stand-off as a rule question). Games against language-model players run up to 1000 rounds from
now on, so that every game gets a winner.

Control (current mediumEnhanced vs the original medium, tour_n16): 2 players seeds 1-8 near+medium:
31:1 (wins 15 vs 1, cities 17.0 vs 5.7); 3 players + erratic seeds 1-6: 17:1 (wins 12 vs 3).

Round 5 (up to 1000 rounds, vs mediumNext with remember + sticky attack):
- Sonnet, free, seed 21 medium: Sonnet eliminated at round 293.
- Haiku, free, seed 22 FAR: Haiku eliminated at round 276 (the far map is now won).
- Haiku, patient builder, seed 23 near: Haiku eliminated at round 511.
Finding (Sonnet game, r168-196): mediumNext in the defend phase with ~300 fighters, its captured
city -21,21 held by 5-17 against 170. Debug: in some rounds 109-275 of 285 fighters were marked
"drafted" for a boat and left out of the army's orders. FleetModule._board drafted every soldier
in distance order and let each that could not reach the boat this turn walk toward it; only the
ones that embarked counted, so for four seats the whole army walked to the harbour. (The same
bug is in the old levels; they stay unchanged.)
11. Draft few (switch draftFew, next only): only as many soldiers as there are seats are drawn to
   the boat, none in the defend phase. Scenario test (30 soldiers, one boat: enhanced moves >10,
   next at most 4). Replay of the Sonnet game: 44-104 defenders at -21,21 instead of 5-17, the
   attackers driven off (indicative). Series n18 queued after n17 (same matrix incl. far).

Finding (builder game, seed 23): mediumNext in the defend phase from r121 to r461 (356 of 510
rounds), stalemate at 8 vs 11 cities with ~300 fighters each and stores in the hundreds of
millions. Spy at r250: no enemy within 6 of any of its cities. Threats count within 7 of any own
building (farms, mines, towers in the field), the Haiku army stood at outlying buildings, and the
defend phase trains no settler, so it never expanded again.
12. Settle in war (switch settleInWar, next only): in the defend phase the settler is still
   trained (first in the list) unless enemy fighters stand within 6 of a city. Scenario test
   (enemies at a far farm: enhanced 0 settlers, next 1; enemies near the city: 0). Replay of the
   builder game: 16 cities at r241 instead of 8, Haiku out at r398 instead of r511 (indicative).
   Series n19 queued after n18.
n17 partial (remember + sticky vs mediumEnhanced): far 7:5, 2p 13:19, erratic 8:10, erraticRich
10:8: about even, not yet a gain.

Round 6 (up to 1000 rounds, vs mediumNext incl. settle in war):
- free Sonnet seed 24 near: Sonnet eliminated at round 86 (only 6 calls, long blind steps; mediumNext at war from r41, 200 vs 87 fighters at r76, fastest win so far).
- free Haiku seed 25 medium: Haiku eliminated at round 117 (mediumNext ~300 fighters at the end).
Ablation queued after n19: 2p near+medium with remember off, with stickyAttack off.

n17 final (remember + sticky, vs mediumEnhanced): far 7:5, 2p 13:19, erratic 8:10, erraticRich 10:8, rusher 10:8, turtle 9:9; total 57:59 (49%). Neutral; the 2p weakness is checked by the ablation.

4-player games with briefing (user request): two language-model seats (Sonnet + Haiku, a team in practice) vs ai1 = mediumEnhanced and ai2 = mediumNext, up to 1000 rounds. play.dart got several seats (--humans 2, "as K") and --assist-level (the seats' economy runs with the mediumEnhanced logic, same head start). A small script feeds one game process the commands of both seats per segment. Both players get a briefing with everything learned so far (AI behaviour, weaknesses incl. the ones fixed only in mediumNext, what lost earlier games, a suggested team plan).
- q1 seed 33 medium: Sonnet p1, Haiku p2: running.
- q2 seed 34 medium: Haiku p1, Sonnet p2: running.

n18 final (+ draft few): far 7:5, 2p 15:17, erratic 8:10, erraticRich 13:5, rusher 10:8, turtle 9:9; total 62:54 (53%). Slightly better than n17 (49%), still below 60%.

User decision: measurement series run up to 1000 rounds from now on (a series may take half a day); only real wins count for a promotion, "ahead at the end" is reported apart. Series k19 (mediumNext with all of n17-n19 vs mediumEnhanced, 1000 rounds: 2p seeds 1-8 near+medium, far seeds 1-6, 3p erratic/erraticRich/rusher/turtle seeds 1-6), then the ablation (remember off, stickyAttack off) at 1000 rounds. The 400-round n19 run was stopped.
- q2: Sonnet (p2) eliminated at round 397. At r401: Haiku p1 16 cities / 230, ai1 (mediumEnhanced) 16 / 308, ai2 (mediumNext) 50 / 564. Game goes on.
- Harness bug found: proposals between the two seats lapsed at the end of the round before the partner could answer, so the team alliance never formed in q1/q2 (both tried). Fixed in the script (answers to the partner are repeated after both seats have sent); the running players were told.
- q2 final: Haiku (p1) eliminated at round 473 (game over, ai1 and ai2 allied winners). End: ai1 mediumEnhanced 16 cities / 319, ai2 mediumNext 66 / 646. ai2 was the stronger, persistent attacker in both humans' reports.
- q1: Sonnet stopped by itself at round 419 (13 cities / 230; ai1 35 / 503, ai2 25 / 476); sent back to play to the end.
- q1 final: Haiku (p2) eliminated at round 487, Sonnet (p1) at round 566 (game over, ai1 and ai2 allied winners).
  End: ai1 mediumEnhanced 44 cities / 579, ai2 mediumNext 43 / 575.
Trace (new `--trace` of play.dart: one JSON line per round with cities, units, resources, towers,
plan, threat and target of every player, kills, captures, diplomacy; replaying the commands gives
the same game, so traces can be made afterwards) and analyze.py over both 4-player games:
- q1: ai1 took 52 cities, lost 20; ai2 took 44, lost 18; both killed ~2.3-2.4k units and lost 0.8-1.0k.
- q2: ai2 (mediumNext) took 71 cities, lost 20, 66 cities at the end; ai1 (mediumEnhanced) 65% of the
  rounds in the attack phase but only 87 units killed and 1 city taken in 470 rounds (a campaign
  that never arrives: the far-campaign problem that remember + sticky address in mediumNext).
- ai2 in q2: 93 rounds in the defend phase with no enemy near a city (enemies at outlying buildings);
  it keeps settling there now (settle in war), but does not attack either: to look at.
- Core towers reach level 60-86 (intended).
Finding (traces q1/q2): in the attack phase the campaign city changed every ~5 rounds; 26-49 of
the changes per game left a city that was still the enemy's, e.g. mediumNext in q1 r88-100
switching every 2 rounds between 2,32 and -11,18. The cost of a city is measured from the army's
centre, which moves as it marches, so two cities of about the same cost took turns.
13. Sticky campaign (switch stickyCampaign, next only): the city the campaign already goes for
   counts 12 tiles cheaper. Scenario test (army moving between two equal cities: enhanced
   switches, next keeps its goal). Series k20 (1000 rounds) queued after k19 and the ablation.
4-player round 2 (alliance working, briefing extended with the lessons of q1/q2, traces written):
- q3 seed 35: Sonnet p1, Haiku p2 vs ai1 mediumEnhanced, ai2 mediumNext: running.
- q4 seed 36: Haiku p1, Sonnet p2 vs ai1 mediumNext, ai2 mediumEnhanced: running.
- q4 final: both language-model players eliminated at round 199 (game over, ai1 and ai2 allied
  winners). ai1 (mediumNext) 20 cities / 404, took 11 cities, lost 1, killed 803 units for 265;
  ai2 (mediumEnhanced) 15 / 381, took 10, lost 3. The players were picked off one at a time.
  Trace: p2 (Sonnet) kept pacts with both AIs; its economy then has the "calm" posture, which keeps
  the army at half (86 fighters at r81-111 with ~600k food) while ai1 grew to 185 and broke the
  pact at r117. (Same rule for the AIs themselves; noted for the briefing, no change.)
14. Match army (switch matchArmy, next only): the army target is at least 0.8 x the largest army
   seen of a player that is not an ally (remembered, fading like remember). From q4: a player at
   peace keeps half an army (calm posture) and was overrun when the armed neighbour broke the pact;
   the same rule holds for the AI. Scenario test (150 rival fighters in sight: enhanced target < 120,
   next >= 120). Measured together with sticky campaign in k20 (tour_n20 rebuilt with both).
k19 2p (1000 rounds) done: mediumNext 6 wins vs mediumEnhanced 4, ahead-at-end 12 vs 10; only 10 of
32 games decided even at 1000 rounds (mirror matches end in fortress stand-offs): more seeds will
be needed for a firm promotion decision.
Captured cities lost again (traces q1/q2/q4): about a quarter of the cities taken are retaken,
mostly within 1-2 rounds (mediumNext q2: 10 of 19 within 15 rounds, 5 in 1 round). To look at
(garrison of a freshly taken city), needs a replay to see why.
- q3: Sonnet (p1) eliminated at round 706 (peak 17 cities / ~340 at r230-290; lost its library to ai2 at ~r328 while its army was out). Haiku (p2) still in at r726 with 20 cities / 375 vs ai1 (mediumEnhanced) 31 / 477, ai2 (mediumNext) 29 / 456. Core towers at level 90+.
- q3 final: Haiku (p2) eliminated at round 1284 (the 2-seat script had no round limit; now capped
  at 1000). At round 1000: Haiku 15 cities / 269, ai1 (mediumEnhanced) 34 / 409, ai2 (mediumNext)
  31 / 558: no winner at the limit, the AIs far ahead. ai2 took 89 cities and lost 52 over the game.
Bug found in the trace (engine, not logic): resources overflow the 64-bit integer in very long games
(ai2 food from +8.9e18 to -8.9e18 at round 1176, repeatedly after). Negative food then starves the
army (ai2 624 -> 378 at r1051-1151). Only after ~1150 rounds, so the 1000-round series are not
affected. Not changed (engine/rules area): asked the user.
4-player summary (q1-q4, all played to the end): the AIs won all 4; language-model teams held out
to rounds 566, 473, 1284 (q3: no winner at the 1000 limit) and 199.
k19 final (mediumNext with remember, sticky attack, draft few, settle in war vs mediumEnhanced,
1000 rounds, 116 games): wins (shared wins of allies count for each) 57 vs 44; games not won
(beaten or eliminated) 16 vs 29; cities at the end higher in every setting. Per setting wins:
2p 6:4, far 1:0, erratic 12:9, erraticRich 16:14, rusher 9:5, turtle 13:12. Head-to-head
"better" 66:49 = 57% of decided. Below the 60% rule, but consistent in every setting.
Ablation (2p seeds 1-8 near+medium, 1000 rounds, vs mediumEnhanced): all of k19 18:14 (wins 6:4);
remember off 18:14 (wins 6:4, same); stickyAttack off 16:16 (wins 5:5, fewer cities). Neither part
hurts in 2p; sticky attack helps, remember is neutral here (it was made for the far map). The 41%
of n17 2p at 400 rounds was noise of the short games. Both kept. Series k20 (+ sticky campaign,
match army) running.
User decisions: tower values stay as they are (a rule change would mean retraining the neural
network). The pull request for the next promotion may be opened by this session.
Finding (rules): every fighter that can capture takes a tower (or any building but a wall) by
attacking it from next to it, whatever its level or health; a ram or cannon only damages it (a
level-60 tower has ~7 million health). So high towers are not beaten by siege but by reaching them.
k19: all 16 games at medium distance ended without a winner at round 1000; at near distance most
were decided by round 80-170, before the towers grow.
15. Tower capture (switch towerCapture, next only): a fighter with a tower in reach takes it at once,
   also when the army would otherwise pull back from the towers; siege units leave towers of level
   15+ alone. Scenario test (soldier next to a level-20 tower: enhanced does not take it, next does).
16. Staging (switch staging, next only): in the attack, a unit does not step into the towers' reach
   until 3 fighters per tower shot covering the goal (or 80% of the army) stand near it.
   Scenario test (4 fighters one step outside a tower, 40 far behind: enhanced steps in, next waits).
   Series k21 (with 13-16) queued after k20.

PR opened (user go-ahead): https://github.com/ChristianScheub/Flutter_StrategyTown/pull/32 (next logic behind mediumNext, resource overflow fix, play tool). Promotion follows in a separate PR once k20/k21 clear the rule. origin/main (PR 31) merged in, 254 tests pass.

17. Garrison (next, switch `garrison`): when an enemy that can capture comes within 4 of a city, a land fighter goes onto the city tile (or sets out for it if it gets there next turn) and strikes from there. A city with a unit on it cannot be taken in one blow. Scenario test included.

k20 (stickyCampaign + matchArmy, otherwise as k19), 116 games, 1000 rounds: wins 51:44, not-won 15:22, h2h 62:54 = 53% (k19: 57:44, 16:29, 57%). Within the noise (about +-5%), so neutral so far. k21 (+ towerCapture, staging, garrison) is running.

Finding (census with plan output, medium distance): from about r250 both sides have about 500 units and towers up to level 70+, and food runs into the billions. Both stay in defence forever because enemy units stand at outlying buildings, and the target defence is never outweighed. Every 80 rounds a stalemate peace follows. The tower logic of k21 does not come into play at all, because it only runs in the attack phase.
18. fieldWar (next): no enemy at a city, and the army >= 1.6 x threat + defence of the campaign city -> attack phase (the allocation keeps the defenders at the threat). Test included.
19. holdLead (next): with >= 1.3x as many cities (and at least 3 more), no stalemate peace offer, and peace is refused while the army is >= 0.8 x the rival army. Test included.
Quick test, 4 medium-distance games: still no winner at 1000, next ahead in cities in 3 of 4. k22 (all of it, 2p with 12 seeds) is queued after k21.

k21 (k20 + towerCapture, staging, garrison), 116 games: wins 52:41, not-won 12:24, h2h 63:51 = 55%. Same level as k19/k20, within the noise. k22 is running.

k22 (k21 + fieldWar + holdLead; 2p with 12 seeds), 132 games: wins 56:40, not-won 13:29, h2h 80:50 = 62%. First time over 60%. Strongest against turtle (15:8 wins) and rusher. Confirmation k22b with fresh seeds (2p 13-24, far 7-12, 3p 7-12) and regression vs easy/veryEasy (8 seeds x 3 distances x 2 seats, 1000 rounds) are running.

Diplomacy log (seed 11, medium): war and peace alternate in a fixed rhythm (81 rounds of war, 31 of peace). Next accepted peace at 24:17 cities with its army at 0.79 of the rival army, so landHoldRatio went from 0.8 to 0.6. k23 (= k22 + that change, same seeds as k22) is queued after k22b.

## Promotion (k22 state into Medium enhanced)
k22 + k22b: 246 games, h2h 147:97 = 60% of the decided ones (k22 62%, k22b with fresh seeds 59%), wins 97:66, not-won 22:53. Regression: mediumNext 48/48 against easy and 48/48 against veryEasy (old enhanced 47/48 each). The parts tested in k22 now run under `advanced`: stickyAttack, remember, rally, draftFew, settleInWar, stickyCampaign, matchArmy, towerCapture, staging, garrison, fieldWar, holdLead (army ratio 0.8). Control game: the new mediumEnhanced plays the same seed exactly like the old mediumNext. Under `next` only holdLead6 remains (ratio 0.6, k23 is measuring it). Tests now compare each part against the same level with that part switched off.

## After the promotion (main contains k22 as Medium enhanced)
20. siegeTower (next): an architect follows the army; where enough of its own fighters stand in reach of enemy towers (more than their shots + 2), it builds a tower there and raises it above them (each upgrade <= 10% of the stores). Towers shoot units first and then barracks and towers, and a tower of the same level destroys another with one shot. Test included. Diagnosis: such sheltered moments are rare (30 of 300 rounds in seed 2) and the architect is usually 16-40 tiles away, so the effect is probably small. k24 (holdLead6 + siegeTower against the new enhanced) is queued after k23.

k23 (k22 + holdLead6, same seeds as k22, against the old enhanced): h2h 82:48 = 63% (k22: 62%), wins 56:40. Practically the same, most games identical: the 0.6 ratio rarely matters. The machine restarted in between; run.py now takes --done LOG and does not replay games already finished. k24 (holdLead6 + siegeTower against the new enhanced) is running.

k24 (holdLead6 + siegeTower, against the NEW enhanced = old k22), 132 games, 1000 rounds: h2h 88:43 = 67%, wins 59:35, not-won 9:31. Clear in every group (rusher 15:3, erratic 12:6, turtle 12:6, 2p 31:17, far 8:4). Confirmation k24b (fresh seeds + easy/veryEasy) and ablation (each of the two parts off, 96 2p games) are running.

## Promotion 2 (k24 into Medium enhanced)
k24 + k24b: 246 games, h2h 154:91 = 63% (k24 67%, k24b with fresh seeds 58%), wins 104:68. Regression: 48/48 against easy and veryEasy (as before). Ablation (96 2p games each): siegeTower off -> 51% (the gain is gone), holdLead6 off -> 61% (neutral). Taken over as measured: siegeTower under `advanced`, landHoldRatio 0.6. Control game identical to the measured mediumNext, determinism check unchanged, 262 tests green.

## After promotion 2 (main contains siege towers as Medium enhanced)
21. siegeCrew (next): two siege architects instead of one, up to five siege towers per siege, and architects are trained during the attack too (+2 while at war). Test included.
k25 (siegeCrew against the new enhanced, 228 games, 1000 rounds, twice the seeds of k24): h2h 117:109 = 52%. Not enough; stays switched on only under next until something better replaces it. Far-distance games are never decided (24/24 without a winner, 16-36 cities each). Census of a far and a medium game is running to see why no city falls.
22. siegeShots (next): diagnosis in a far game (seed 4): the army stands at 300 units, but almost none ever enters tower reach. The siege size counted every known enemy tower (3 + level/3 each, those far from the target a quarter), so late in the game it reached about 330 and avoidTowers kept the whole army outside. Now only the towers that reach the target count, each with 3 units per shot plus 2. Test included. k26 (siegeCrew + siegeShots against enhanced, far games first, same groups as k25) is running.
Result: siegeShots changes nothing. The far game is identical turn for turn, and the first 24 far games of k26 give 13:11. A debug run shows the siege size was always far below the army (about 100 against 300), so avoidTowers never held the army back. The diagnosis above was wrong; the change is reverted and k26 stopped.
23. holdCities (next): with food >= 1e6 every city near a rival (city safety minus its tower bonus < 20) wants 4 towers, and towers more than 3 levels below the middle level of my towers are raised at once (each upgrade <= 5% of the stores, 3 towers per turn). Tests included.
k27 (siegeCrew + holdCities against enhanced, 228 games): h2h 127:101 = 56% (k25 52%). far 16:8, rusher 24:12, 2p 53:43, turtle 18:18, erratic 16:20. Better, not yet 60%. Next: a stronger version (6 towers at the front, 2 everywhere else).
k28 (k27 + holdMore: six towers at the front, two elsewhere): h2h 124:104 = 54%, no better than k27 (56%). holdMore stays off.
24. airPower (next): towers do not shoot at aircraft. With food >= 1e6 up to 30 aircraft (instead of 12), fighters first, and bombers leave towers of level 15+ alone (their hits do nothing there) and strike units instead. Test included. k29 = k27 + airPower (holdMore off) is running.
k29 (k27 + airPower): h2h 125:103 = 55%. 2p 60:36 (best so far), far 11:13, rusher 21:15, turtle 18:18, erratic 15:21. Every variant since k25 lies at 52-56%, and erratic games lose every time (k24 before siegeCrew: 12:6). k30 = k29 without siegeCrew is running.
k30 (k29 without siegeCrew): h2h 109:119 = 48%. So siegeCrew is worth about 7 points (rusher 12:24 instead of 21:15). The erratic games lose either way (14:22): in the 3p rotation the cyclic order is always next -> enhanced -> erratic, so a seat effect is possible there.
25. siegeMore (next): three siege architects, up to eight siege towers, +3 architects trained during an attack. Test included. k31 = k29 + siegeMore is running.

Idea for later (a rule change, separate project and branch, needs the networks retrained): a military research branch with repeatable levels (about +25% attack and +20% health per level, cost x1.25 per level like towers), so that armies grow with the economy as towers do. Today towers are the only place a late surplus does anything, and units keep their fixed values.
k31 (k29 + siegeMore): h2h 135:93 = 59%, wins 96:58 (2p 27:7, turtle 29:24, rusher 25:14, the first far win). Clearly the best so far. Confirmation k31b (fresh seeds: 2p 25-48, far 13-24, 3p 13-24) and regression against easy/veryEasy are running.
Measurement set from now on also has 4-player games (the setting the owner plays most), with four different AIs at the table: mediumNext, one of erratic/rusher/turtle, mediumEnhanced (the last released Medium) and the original medium or easy. The two random picks are drawn per seed (run.py --mix), all four seat rotations, seeds 1-24, 1000 rounds (96 games). Also back in: erraticRich (3p) and a direct comparison with the original medium.
k31b (confirmation with fresh seeds): h2h 149:79 = 65%. k31 + k31b: 456 games, h2h 284:172 = 62%, wins 175:111 (2p 132:60, turtle 45:27, rusher 40:32, erratic 39:33, far 28:20). Regression: 48/48 against easy and 48/48 against veryEasy.

## Promotion 3 (k31 into Medium enhanced)
Taken over under `advanced`: siegeCrew with siegeMore (three architects, up to eight siege towers, +3 architects during a war), holdCities (four towers at frontier cities with full stores, catch-up of new towers) and airPower. holdMore is removed (neutral in k28). siegeMax (four architects, twelve towers) stays under next only; k32 measures it. Control games: the new mediumEnhanced plays seeds 3 (2p near) and 5 (3p medium) exactly like the measured mediumNext of k31. Determinism check unchanged, all tests green.
Promotion PR: https://github.com/ChristianScheub/Flutter_StrategyTown/pull/44. k31c so far: erraticRich (3p, 36 games) h2h 16:20, wins 26:24 (both Mediums often win together as allies), about even. k32 (siegeMax) now runs against the NEW enhanced (binary rebuilt after the promotion).
PR 44 merged into main (3772f57d); origin/main merged into medium-quality (it brings the speed-ups of #36). Note from the merge: the neural-network seat of the training now plays the logic of Medium (enhanced), so each promotion also moves the baseline of that training. Promotions stay small and measured and are announced here.
k31c, measured with the k31 binary (next = what became promotion 3, enhanced = before it):
- Against the original medium (2p, 48 games): next wins 42 and is ahead in the other 6. The original medium holds 1.0 city on average at the end.
- 4-player games with four different AIs (96 games): wins next 53, enhanced 48, medium 16, turtle 10, erratic 8, rusher 5, easy 5. Average cities at the end: next 14.0, enhanced 13.8, medium 2.9, turtle 2.8, erratic 2.0, rusher 1.6, easy 0.7. The two Mediums usually win together as allies, so the 4p table hardly separates them.
k32 (siegeMax: four architects, twelve siege towers, against the new enhanced, 324 games incl. 4p): h2h 151:173 = 47%. far 8:16, erratic 9:27, 4p 43:53. Worse; siegeMax removed. Three architects is the right crew size.
26. expandMax (next): city target capped at 30 instead of 16; with food >= 1e6 two settlers at a time, and a settler does not head for land another settler of the same player is already going to. Test included. k33 (expandMax against enhanced, same groups as k32 incl. 4p) finished: h2h 222:102 = 69% of 324 decided games (2p 82:14, far 22:2, 4p 61:35, erratic 18:18, rusher 21:15, turtle 18:18). Average cities clearly higher (2p 27.9 vs 17.7, far 32.0 vs 20.2, 4p 18.6 vs 14.4). Weak point: in the 3p games next wins less often (turtle 21 vs 26, erratic 15 vs 20) and leaves more games open; it holds more land but finishes fewer. Confirmation k33b (fresh seeds) plus regression against easy, veryEasy and the original medium is running.
27. towerWise (next): a loss count of seed 2 (2p near, turns 300-500) showed the late game is a meat grinder: both sides train about 10 units a round (2008 vs 1901 in 200 rounds, the limit, so 30 cities give no more soldiers than 3), and most of them die to towers (next lost 941 tanks to enemy towers). Defenders now ignore enemies that stand in the reach of their own towers away from my cities, do not path into that reach, and step out of it at the end of the move. Test included. k34 (expandMax + towerWise against enhanced) is queued after k33b.

## Promotion 4 (expandMax into Medium enhanced)

Confirmation k33b (fresh seeds: far 13-24, 2p 25-48, 3p 13-24, 4p mix 25-48): h2h 219:105 = 68 %. k33 + k33b: 441:207 = 68 % over 648 games. Regression (k33 binary, seeds 1-8, near/medium/far, both seats): easy 48/48 wins, veryEasy 48/48, original medium 45 wins + 3 ahead. Wins are about even (k33b 2p 13:13, 4p 45:47, 3p a little fewer for next against erratic and rusher); the gain is land: average cities 2p 27.3 vs 17.7, far 35.2 vs 21.6, 4p 19.0 vs 17.5.
expandMax now runs under `advanced`. Control games: new mediumEnhanced (seed 3 2p near vs medium, seed 5 3p medium vs medium + turtle, 400 rounds) play exactly like tour_n33 mediumNext. determinism_check: seed 52 hashes unchanged. Note for the training seat: Medium (enhanced) now settles up to 30 cities, which shifts the baseline.
towerWise (item 27) stays next-only; k34 will measure it against the new enhanced.

## After promotion 4 (PR 51 merged, main 3eb5d419)

Request from the owner's side: next promotion texts report wins and "not won" next to the better-per-game figure, and the focus is turning a lead into finished games (both the training and the acceptance count wins).
28. closeOut (next): enemies in the reach of their own towers, away from my cities (more than 2 tiles), no longer count as threats in the plan, and the defensive posture alone no longer pins the army at home when every enemy close by stands under its own towers. In seed 2 the next logic sat in defence for 850 rounds with 13 to 30 cities against 3 to 4, so the siege crew never went out. Test included. k35 (towerWise + closeOut against the new enhanced) is queued after k34.
k34 (towerWise alone against the new enhanced, 324 games): h2h 157:166 = 49 %. Wins next 103, enhanced 133; erratic 11:22 wins, 2p 12:18, 4p 47:54. Worse: towerWise is dropped (stays switched off in the measurements; the code is removed once closeOut is decided). k35 now measures closeOut alone (`--off towerWise`).
k35 (closeOut alone against the new enhanced, 324 games): h2h 159:164 = 49 %. Wins next 121, enhanced 139 (2p 10:22, erratic 16:22, turtle 22:26, 4p 46:51); not won next 71, enhanced 43. Worse: going out while enemies stand under their towers costs games instead of finishing them. closeOut and towerWise are both removed from the code.

Why games stay open (k33 to k35, 1296 games): about 90 % of the undecided games end with only the two Mediums left at war with each other (about 30 cities each); a weak third player surviving is rare (about 12 games per series). A census of seed 4 (2p near, both sides the current enhanced logic) shows the war is interrupted again and again by peace (r173, r284, r396, r510, r598), often accepted by the side that is ahead (r396: 24 against 21 cities). After each peace both sides only raise their towers (level 30 at r200, 60 at r400), so each new war starts against higher walls.
29. lastFoe (next): against the last rival left in the game, peace is offered only when losing and accepted only below 0.8 of its strength (otherwise 1.1, and a stalemate peace after 80 rounds). Test included. k36 (lastFoe against enhanced) is running.
k36 (lastFoe against enhanced, 324 games): h2h 165:158 = 51 %. Wins next 126, enhanced 127; 2p wins 16:11 (not won 11:16), 4p 53:48, but 3p a little fewer (erratic 17:22, rusher 16:19, turtle 24:26). Neutral; kept under next for now to combine with the next step.
30. siegeMargin (next): a tower gains 30 % attack per level but only 20 % health, so a high tower kills towers far above its own level (level 20 one shot up to 24, level 40 up to 56, level 60 up to 87, level 100 up to 147). Siege and border towers were raised to only three levels above the enemy towers they face, which from about level 15 on is no margin at all. Now they are raised until they outlive a whole round of fire from every enemy tower that reaches them (at most 60 levels above, each upgrade still at most a tenth of the stores). Test included. k37 (siegeMargin alone, `--off lastFoe`) is running.
k37 (siegeMargin alone against enhanced, 324 games): h2h 146:177 = 45 %. Wins next 114, enhanced 131 (far 8:16 better-per-game, erratic 16:20 wins, rusher 14:20). Worse: pumping the towers so high costs the stores more than it wins. siegeMargin is removed.
k38: control run with identical logic on both sides (next with lastFoe switched off) to measure the noise and any seat effect; the 3p games against erratic went against next in every series so far (k33 to k37).
k38 (control, identical logic, 324 games): 2p and far exactly even (10:10 wins, 48:48 better), but the 3p games favour the seat order: wins next 53, enhanced 65 with the same logic (order next -> enhanced -> third), while the 4p games go the other way (53:49). So the weak 3p results of next in k33 to k37 are mostly a seat effect. Measured against this control (wins 117:125), lastFoe (126:127) is slightly positive and siegeMargin (114:131) slightly negative.
From k39 on every series also plays the 3p games with next and enhanced swapped (enhanced -> next -> third) and the 4p games with the two swapped, so the seat order cancels out (504 games per series). k39 measures lastFoe again this way.
k39 (lastFoe against enhanced, balanced seats, 528 games): h2h 272:255 = 52 %. Wins next 241, enhanced 232; 2p 16:11 (not won 11:16), 4p 53:48 and swapped 49:52, 3p erratic 17:22 and swapped 21:17, rusher 16:19 and 19:14, turtle 24:26 and 26:22. With the seats balanced the 3p results even out; lastFoe stays a small plus under next, far from the 60 % needed for a promotion.
31. earlyPush (next, tried): while the target's towers were at most level 8 the attack needed only 0.75 of the usual lead. Quick check (2p near/medium, seeds 1-24, 300 rounds): more games ahead (42 against 34) but fewer wins (14:11 against 16:11 without it). Dropped.
32. expandAll (next): city target cap 50 instead of 30. Late in a long game both Mediums sit at about thirty cities with free land left. Test included. Quick check (2p near/medium/far, seeds 1-12, 1000 rounds, 72 games): h2h 56:16 = 78 % (the same games in k39: 37:35), wins 6:6, average cities 43.0 against 31.7. k41 (the full balanced series, 504 games) is running.
k41 (expandAll + lastFoe against enhanced, balanced seats, 528 games): h2h 332:196 = 63 %. 2p 74:22, far 21:3, 4p 59:37 and swapped 52:44, erratic 18:18 / 23:13, rusher 22:14 / 22:14, turtle 18:18 / 23:13. Wins next 241, enhanced 233; not won next 88, enhanced 96. Average cities 2p 38.0 vs 26.2, far 49.3 vs 37.7. Promotion candidate: confirmation k41b (fresh seeds: far 13-24, 2p 25-48, 3p 13-24, 4p 25-48, balanced seats) plus regression against easy, veryEasy and the original medium is running.

## Promotion 5 (expandAll and lastFoe into Medium enhanced)

Confirmation k41b (fresh seeds: far 13-24, 2p 25-48, 3p 13-24, 4p 25-48, balanced seats, 528 games): h2h 333:195 = 63 %. k41 + k41b: 665:391 = 63 % over 1056 games. Wins k41b next 210, enhanced 209; not won 107 against 108. Regression (seeds 1-8, near/medium/far, both seats): easy 48/48 wins, veryEasy 48/48, original medium 46 wins + 2 ahead.
expandAll (city cap 50) and lastFoe (no peace with the last rival unless clearly losing) now run under `advanced`. Control games: the new mediumEnhanced plays seed 3 (2p near against medium), seed 5 (3p against medium and turtle) and seed 1 (2p far, 1000 rounds, both seats the same level) exactly like the measured mediumNext. determinism_check unchanged. Note for the training seat: Medium (enhanced) now settles up to 50 cities and keeps a war with the last rival going, which shifts that baseline.
33. expandHuge (next): city target cap 80 instead of 50 (far games reached 54 cities with land still free). Test included. Quick check (2p near/medium/far, seeds 1-12, 1000 rounds) against the new enhanced is running. Next-only, does not touch Medium (enhanced) in PR 57.

## World size, city spacing and auto-explore

New for players:
- Start distance "Huge" (radius 70) next to Near, Medium and Far.
- City spacing in the new-game screen and dialog: Close (0, the default and the old behaviour), Normal (9), Wide (12), Vast (16). A city cannot be founded closer than the gap to another city; the action panel says so. The gap lives in the game state (`GameState.cityGap`), written to JSON only when above 0, so old saves load unchanged.
- Auto-explore for scouts (rider, scout boat, scout plane); dragoons, tanks, warships and cruisers ask first. Modes: fan out, find rivals (the circle the players start on), follow the coast (boats). App only (`AutoOrder.explore`), it gives ordinary move commands and only walks to tiles the player has already seen. The unit tells when it sees a rival city and when nothing is left to explore.

AI: the rule-based expansion module only checks `BuildRules.cityGapKept` when choosing a founding site, so settlers do not aim at impossible spots when a gap is set. With cityGap 0 nothing changes: determinism_check (seed 52, 2/3/4 players) gives the same hashes as main. Tools: `--gap` in tool/tournament.dart and tool/play.dart.

Done (app only, no rule or AI change):
- Founding preview ring (image b3): with a settler selected and `cityGap` above 0, the 2D and the 3D map tint the zone round every known city (red, dashed) and mark the free tiles the settler can found on (green); fog of war shows only known cities. A tap in the zone, and the "Found city" button, say "Too close to <city>: distance N, needed M". A "Go to nearest site" chip sends the settler there (`AutoOrder.travel`). Nothing changes at gap 0.
- World overview (image b2): a button under the mini map (2D and 3D) opens a full-screen, read-only overview (`ui3d/hud/world_overview.dart`): explored land, own cities with their areas, known rival cities (with fog only seen ones, with the round last seen), lines from the nearest own city with distance and march rounds for soldiers and riders (from `UnitSpecs`), and the gap line. Esc or the button closes it.
- Map markers for the goals of exploring units: a dashed line from the unit and a flag at the goal, on both maps.

Still missing:
- A tournament with cityGap above 0, and the AI's handling of very large maps (separate line of work).

## Deep diplomacy

> **2026-12-22:** the Classic / Deep switch is gone; every game plays with the deep diplomacy (see
> `docs/decisions/2026-12-22-only-deep-diplomacy.md`). The notes below describe the time with the switch.

Branch `diplomacy-deep`. Two steps; the default stays **classic** and nothing of the second step runs there.

### Step A: factors, no change in behaviour
- `DiplomacyModule._decide` now returns a `DiplomacyAnswer`: a list of factors (label, number, note) and a list of vetoes (hard reasons), next to the yes/no and the one-sentence reason. The rules are the old ones: the first veto or deciding rule that applies ends the check; otherwise the sum of the factors above 0 is a yes. Strength comparisons count their margin as a percentage of the larger army, so a close call is a small number.
- Proof that nothing changed: `test/diplomacy_factors_test.dart` keeps a private copy of the old rules and compares 3888 answers (every AI, every asker, every kind of offer, ~7 hand-made variants per state of short games of three seeds and six levels) with the new ones; `determinism_check` (seed 52, and seeds 7 and 52 with `hard,mediumNext,hardRules,medium`) and a 3-game tournament (medium, mediumNext, hardRules, 250 rounds) give the same lines as origin/main.
- The window (`diplomacy_3d.dart`, `diplomacy_details.dart`): "Details" under each computer player with three tabs. Reasons: the factor table, the sum, "just a no" / "yes", the chance label, and "What would help?" (only waiting exists today: the same calculation some rounds on). Offers: open offers. History: how the relation stands, who fights whom, traitors. No payments or deals yet.

### Step B: incidents, opinion, reputation, reason for war (only with `GameSetup.diplomacy = deep`)
- Option: `GameSetup.diplomacy` (`DiplomacyMode.classic | deep`) -> `GameState.diplomacyDeep` (JSON only when true; old saves load). New game screen and new game dialog have a "Diplomacy: Classic / Deep" switch with a help text.
- Incidents (`Incident`, `Diplomacy.incidents`, JSON only when not empty): cityTaken, warDeclared, treatyBroken (war within 20 rounds of a peace treaty), allianceLeft (also still adds to `traitors`, so the traitor veto and the network's observation are as before), peaceRefused, borderViolation (2+ soldiers within 5 tiles of a city of a player at peace or in a pact; at most one per pair per 8 rounds), sharedWar, peaceKept (30 rounds of peace, pact or alliance). Weights and fade times are constants in `IncidentKind` (opinion weight / rounds, reputation weight / rounds): cityTaken -25/60, warDeclared -12/40, treatyBroken -20/60 and reputation -10/120, allianceLeft -30/100 and reputation -20/160, peaceRefused -4/12, borderViolation -8/20, sharedWar +10/40, peaceKept +6/30. They fade linearly; a war with a reason (the other side did a border violation or conquest against the declarer in the last 30 rounds) counts half.
- Recording: `DiplomacyRules` (declare war, refuse peace, leave alliance, end of round for borders, common war, long peace, pruning), `CombatRules.captureBuilding` for conquests. All of it only when `diplomacyDeep`.
- `DiplomacyOpinion.of(state, a, b, memory)`: factors (the incidents that still count, one line per kind; the reputation of b among the others; the situation: respect for their army, common enemy, stretched thin, war weariness) and their sum clamped to -100..100. `DiplomacyOpinion.reputationOf`. `WarOutlook.of` for the question before a declaration of war (same numbers).
- Effect on the AI (`DiplomacyModule`, only deep): (a) the opinion x 0.5 is one more factor in answers to peace, pact and alliance offers; vetoes stay vetoes; (b) a revenge target: the player it hates (opinion <= -40) can be attacked at a lower edge (1.2 down to 1.0 at -100), and it does not open a war on a friend (opinion >= 40) unless that is the last rival; (c) pact partners are offered by opinion first, then distance; (d) it does not leave an alliance when its reputation would fall to -25 or below.
- Memory by level (`AiProfile.diplomacyMemory`, one table): Very easy nothing; Easy only cityTaken and allianceLeft (and the reputation from them); Medium, Very hard, the Hard rules, Medium (next) and the Adaptive AI everything plus the situation. The Adaptive AI's network sees none of it: its observation and outputs are unchanged and no retraining is needed.
- The window: opinion bar per computer player, your reputation, the opinion table (Reasons), the incidents (History), and the consequences in the war question (reputation, what a missing reason costs, expected opinions of the others).
- Tests: `test/diplomacy_deep_test.dart` (recording, fading, reputation, levels, vetoes, revenge, order of partners, betrayal, saves, determinism of a deep game, smoke game of three Medium players over 150 rounds) and widget tests (`test/diplomacy_factors_test.dart`, `new_game_dialog_test.dart`, `start/start_flow_test.dart`). `tool/tournament.dart --deep` switches the option on for a run.

### Still open (step C)
- Border pressure and competition for land with a city distance; deals (payments, trade, sharing sight); texts of the AI per personality; "what would help" with payments.
- No tournament measurement with `deep` has been made yet: the numbers above (weights, opinion weight 0.5, thresholds -40 / +40, reputation floor -25) are first values, not tuned. Results of tournaments change a lot with `deep`, as intended.

### Deep diplomacy, step C: deals, land competition, texts (still only with `diplomacy = deep`)
- **Terms and deals** (`DealTerms`, `Deal`, `Proposal.terms`, `Diplomacy.deals`; JSON only when present; old saves and classic unchanged). A proposal can carry: a payment once (what the proposer gives, what it asks for), a trade (a resource for a resource every round), shared sight, a border guarantee, and for the last three a time of 3 to 30 rounds. New kind `ProposalKind.deal` for an offer of its own; peace may carry a payment (tribute); pacts and alliances carry nothing. Commands: `Propose` got an optional `terms` (codec and recorder as before, `terms` only when present) and there is a new `EndDeal`. A classic game rejects both.
- **Rules** (`rules/diplomacy_deals.dart`): absolute caps: 300 of one resource in a payment, 20 of one resource per round in a trade, 3 to 30 rounds. Checked when the offer is sent (both stores, caps, no second trade, sight or guarantee between the same two, no second open offer of the same kind) and again when it is accepted. A trade is a swap between two players (nothing appears from nowhere); the market's flat rate (`TradeRules.rate`, the same for every resource) only measures what a swap is worth (1 point-unit per resource unit). The round's end (`DiplomacyRules.endOfRound`) moves the goods; a side that cannot deliver ends the deal with a broken-treaty incident against it (reputation as for any broken treaty). A deal with N rounds moves goods N times and ends on its last round.
- **Shared sight**: `Vision.sideOf` counts a partner of a running sight deal, only in deep games and only while it runs (fog of war, perception and the shared memory follow from that).
- **Border guarantee**: troops of one side on the other's city land end the deal, count as two border violations and one broken treaty. A **declaration of war** ends every deal with that player and counts once as a broken treaty (unless the war broke a recent peace treaty already). **Ending a deal yourself** (`EndDeal`) is allowed and costs a small incident (`dealEnded`, -3 opinion for 20 rounds, no reputation). Players who left the game take their deals with them.
- **Land competition** (in the situation of `DiplomacyOpinion`, the constants are one block there): cities of the two players closer than 12 tiles (the game has no `cityGap` setting yet; 12 is the reference) cost up to 10 points, growing as they come nearer; each city of the other within 15 tiles of mine costs 2 (at most 6). Troops near foreign cities stay the existing border violation (not counted twice).
- **The computer players** (all numbers in `agents/rule_based/deal_policy.dart`, `DealWeights`, one table by level in `AiProfile.dealPolicy`): they value a deal with the same sum as every other answer: payments 0.1 points a unit, a trade 10 points plus 0.05 a unit of surplus over its whole time, shared sight +6, a guarantee +8, plus opinion x 0.5; vetoes stay vetoes (traitor, "they mean to fight you", cannot pay what is asked; and a war that is too young for peace). Levels: Very easy takes no deals; Easy takes simple payments and tribute only; Medium, Very hard, Hard rules, Medium (next) and the Adaptive AI (its network sees none of it) take everything and offer: tribute with a peace offer when losing (10 % of its largest store, at least 20), shared sight to allies, an even trade (5 a round for 10 rounds, its surplus for its need) to players of opinion 20 or more, at most one offer a round and one per player every 12 rounds. The answer carries `paymentUnits`: how much payment would turn a no into a yes, which the window offers under "What would help?" (capped to what you hold).
- **Texts** (`diplomacy_texts.dart`): a fixed table by doctrine (Warlord, Bastion, Pioneer, Admiral, Raider, Strategist) and occasion (offer peace, refuse, offer trade, tribute, thanks), two sentences each, chosen by round and speaker, no chance. Display only.
- **Window**: "Make a deal" (or "Peace with payment" at war) opens the builder per computer player (payments, trade, sight, guarantee, time, their answer with the numbers and chance, their voice, what would help); incoming offers with terms show their words, the terms and what it is worth to you, with Accept / Counter (declines and opens the builder with the terms turned around) / Decline; running deals with the rounds left and "End deals" in the overview; the land competition factors appear in the opinion table under Reasons.
- Tests: `packages/game_core/test/diplomacy_deals_test.dart` (rules, caps, trade over N rounds, default, war breaks deals, sight, guarantee, ending, saves, codec, AI answers and offers, vetoes, land, texts, deep games twice the same, smoke games with deals) and `flutter_app/test/diplomacy_deals_test.dart`.
- **Not measured or tuned**: every weight above is a first value; no tournament has been played with deep and deals. The tuning of the AI and the scenarios are with the other line of work; the AI part is kept small in `deal_policy.dart` and in `DiplomacyModule` (`_decide`, `_tribute`, `_offerDeals`) so that it can be changed there. Open: deals between two people (the window only has a builder for computer players' answers, but the commands work), deals with more than two players, help in war ("help in a war" of the design), a text for every answer in the round report.

## Scenarios (events)

Branch `scenarios-impl`, packages 1 and 2 of `docs/design/review/scenarios/SCENARIOS.md`. **Default: off**; with the option off the game is byte for byte what it was (`determinism_check` and the tournament give the same lines as origin/main; no new key in the saved state, the recorder's rules version stays 3 because older recordings never contain events).

- **Option**: `GameSetup.events` (`EventFrequency`: Off / Rare ~ every 30 rounds / Normal ~ every 15 / Wild ~ every 6) -> `GameState.eventFrequency` (JSON only when not off). Switch in the new game screen and the new game dialog. "The same lot for all" is the only mode: every player gets the same event in the same round, each around its own capital.
- **Data**: `GameState.events` (`GameEvents`, JSON only when not empty): running effects with their last round (`ActiveEffect`), ruins on the map (`FindSite`, the only new map marker), the choices made (`choices`) and a log for the statistics (`log`, left out of the checksum). The schedule itself is not stored: `EventRules.plan(state, round)` is a pure function of the world seed and the round (hash with small factors, no `GameRng` stream, ruin ids are hashes). Forecast: `EventRules.upcoming` (3 rounds ahead; one round before it is settled whether it comes or "All clear").
- **Hook**: `EventRules.endOfRound` at the end of `GameState.nextTurn` (early exit with the option off and nothing running); `EventRules.afterCommand` in `executeCommand` (a unit that steps on a ruin takes it at once).
- **Drought**: food of the farms within 14 tiles of the capital -40 % on the finished yield (`collectResourcesForPlayer` and `UpkeepRules.foodIncome` use the same factor; the income cache is keyed by the weather) for 6 rounds, and 30 % of the food stock spoils at the start (at least 5 rounds of upkeep stay). The **granary** (landmark, built already) stops the spoilage: an additional effect of an existing building. Before round 60, and as long as the player has not reached era 2, it is a mild drought: -25 %, 4 rounds, nothing spoils. The decision window (command `ChooseEventOption`, 'buyFood' trades the stock of the biggest resource for food at the market as the drought starts, 'sitOut'; without a choice it is sat out; the computer players buy if they have a market) opens when it is settled. Water does not recede (package 3).
- **Rich harvest**: food +30 % in the region for 5 rounds.
- **Plague**: once -20 % of the maximum health (-15 % with Medicine, -10 % with Modern medicine, at least 1 health stays) of the land units within 4 tiles of the player's biggest group (a city or an army); for 3 rounds no recovery away from city centres (also not with Modern medicine, nor at barracks), in a city with housing +10 points; cities do not grow (`ActionError.plague`). Boats, planes and units on a boat are not hurt. `HealingRules.heal` got the callbacks `blocked` and `bonusFor`.
- **Find**: a ruin 14 to 24 tiles from the capital, out of sight, on walkable ground; a unit of the player that ends there finds a random technology of its own era (the highest era of anything researched, at least 1) that it has not got and does not research, implemented, **gap in the tree allowed** (`ResearchRules.grant`). Without a library (research would be wiped at the round's end) it gives materials instead (150 wood, 100 stone, 50 iron per era). Dialog "You found: <technology> (Era N)". The ruin is shown on the 2D and 3D map once a unit or building of the player has been within 12 tiles of it.
- **Magic sword**: a ruin only for human players; only a commander takes it up; x2 attack (`EventRules.attackFactor` in `CombatSystem.performAttack` and both siege paths in `CombatRules`) for all own units within 3 tiles of the commander (towers excluded) for 15 rounds; if the commander dies it stays lying with its rounds left. The computer players do not take part (no sword for them). Aura and bearer are shown on the map, a card in the weather report shows the rounds left.
- **Interface**: weather section in the round report (`weather_report.dart`; chance in words: High chance / Fair chance / Possible, "It is coming", "All clear"; numbers; "What you can do" with only what is possible and relevant, and what is missing only when nothing can be done; "Show me" and "Build" (takes you to the city and says what to do)); the decision window; the find dialog; the "Events" tab in the statistics (coming, running, history); ruins, sword reach and plague region on both maps.
- **Neural network**: untouched (`agents/neural`, `tool/train_es.dart` and the saves are as before; the observation does not see events). It plays only with the option off.
- **Tests**: `packages/game_core/test/events_test.dart` (schedule and frequency, every event, caches, JSON, codec, determinism, off = unchanged), `events_replay_test.dart` (recorded games replay exactly), `flutter_app/test/ui3d/events_ui_test.dart`; `tool/determinism_check.dart --events normal|wild` plays AI games with events (smoke: 3 Medium players, 150 rounds, seeds 52 and 7, and wild 200 rounds, without errors). Pictures: `docs/pr-screenshots/events/` (`test/screenshots/events_screenshots_test.dart`).
- **Limits**: the computer players take part in the weather and the plague, take no sword and chase no ruin (explorers may step on one by chance), and decide a drought by one rule only; the estimate of the tactics module does not know the sword. The numbers (chances, weights, spacing 14 / 7 / 2) are first values and are not tuned. "Build" in the report does not open the build menu itself. The plague centre is the biggest group of units at the moment it starts, so the forecast names no place.
- **Open (not in this branch)**: package 3 (flood, the receding water of the drought, `TileMap.withTiles`, dam protection, mud) and package 4 (meteorites, fog): built in the next section.

## Scenarios (events), packages 3 and 4

Branch `scenarios-impl-2`, packages 3 and 4 of `docs/design/review/scenarios/SCENARIOS.md`: flood, the receding water of the drought, meteorites, fog. Same option as before (`GameSetup.events`, default **Off**); with it off the game is byte for byte what it was (`determinism_check` and the tournament give the same lines as origin/main; no new key is saved, the recorder's rules version stays 3). No new units and no new buildings: the **dam** gets a second effect, everything else uses what exists.

- **Data**: `EventKind.flood`, `meteor`, `fog` (appended). `GameEvents.terrain`: the tiles an event changed for a while (`TerrainChange`: tile, the original type and resource, ring, whether it is changed now; kinds `flood`, `dry`, `mud`), saved only when not empty. Fog is one `ActiveEffect` of player `*` (everybody), a meteorite strike is one `ActiveEffect` per impact (announced two rounds ahead). A new second switch **Sky events** (`GameSetup.sky`, `GameState.skyFrequency`, `EventFrequency` Off / Rare / Normal / Wild, default **Off**, JSON only when on, only means something with events on): meteorites have a raster of their own (a chance every 20 / 10 / 4 rounds, one in two comes: about every 40 / 20 / 8 rounds), from round 20.
- **Map changes**: `TileMap.withTiles(Iterable<Tile>)` makes one new map for hundreds of tiles (`madeFrom` stays null on purpose: the path search's one-tile shortcut never applies to it). Water is put back by changing the type of the tile that lies there then (`rules/terrain_events.dart`), never by writing the old tile back; a flooded tile loses its resource while it is water and gets it back (`Tile.copyWith` cannot clear a resource, so the tile is built whole).
- **Flood** (`TerrainEvents`): weight 2, chance 45 %, from round 20, a heavy event (never together with a drought or a plague, and the schedule keeps 10 rounds between two). It starts for a player only when round 60 is reached or the player has reached era 2. **The real rivers**: the generated world (`TileMap.waterKindAt`, a map made from the seed alone) is searched within 40 tiles of the capital for river tiles with land at their edge; up to 3 stretches of river (9 tiles to each side of a point, at least 14 apart) flood at once, so on a large map it is likely that players and the computer are hit. The water climbs **one ring a round** (4-neighbour steps from the water over grass and forest) to **2 or 3 rings** (the dice), at most **400 tiles** per player, then falls back one ring a round: 4 to 6 rounds in all. Mountains and city centres stay dry. Units on land that floods go to the **nearest dry tile** (first an empty one, else with friends only) and lose **50 % of their maximum health, one stays**; buildings in the water lose 50 % of their maximum health (one stays), nothing is destroyed; a **farm in the water yields nothing** while its tile is flooded (`EventRules.foodFactor`, the income cache is keyed by the round while terrain events run); boats sail into the flood; no dam can be built on flood water. **Dam**: land within **3 tiles** (|dx| + |dy|) of any dam, whoever owns it, is not flooded, and the flood does not run through it; a dam built during the flood holds back the rings that have not flooded yet. **Mud**: farmland (a wheat field with no building on it, or a tile with a farm), outside every city's land, gives **+20 % food from a farm on it for 10 rounds** once the water has left it. No river within 40 tiles: the coast of a sea or lake (open water) gives a **storm surge** of 2 rings at most; no coast either: **no flood** (the report says "No river or coast within 40 tiles of your capital"). A city keeps its land while the water stands on it (`CityArea` counts the original tiles).
- **Drought, receding water**: a full drought (round 60 or era 2; the mild one before does not) lets the water on the shores (water tiles with a land neighbour, one ring) within 14 tiles of the capital fall dry for **5 rounds** (at most 400 tiles): land bridges, fords. The seabed is a grass tile with `hasBuilding` set, so nothing can be built on it; it keeps no resource. **A boat on it is stranded** (`ActionError.stranded`, no route, the AI sees nothing to reach). When the water comes back, land units on it go to the nearest land and lose 50 % (one stays), boats float again. Drought and flood never run in one region (the flood is not started while a drought runs for the player, and the water does not recede while a flood runs).
- **Meteorites** (switch Sky events): 4 strikes of radius 1, announced **2 rounds ahead** as rings on both maps (the rounds left in the middle: dots on the 3D map, a number on the 2D map) and in the weather report ("It is coming", sure, what stands in the rings); a strike belongs to a player (round-robin from a hashed start, only players for whom round 60 or era 2 holds; one all of whose surroundings are sea hands it to the next) and falls 5 to 18 tiles from that player's capital, never on water or a building, **never within 3 tiles of any capital**, 6 or more tiles from another strike, **at most one city centre in all the rings**. Units in a ring (not planes, not units on a boat) lose **60 % of their maximum health, one stays**; buildings 50 % (one stays; a city centre's health does not decide a conquest and it cannot be repaired, so this has hardly a consequence there). The middle tile becomes a **mountain with 500 iron** (walkable, a miner can build a mine on it; it adds to iron already there).
- **Fog**: weight 2, chance 60 %, from round 10, only in a game **with fog of war** (without it the kind is not drawn: sight does not matter there). Everybody (rivals too) sees **6 tiles instead of 12 for 3 rounds**: `Vision.sightOf(state)` is a function of the game now (12 with an empty event state: the same path and the same answers as before), `Vision` carries the range it was made with, `PerceptionTracker` starts anew when it changes, and the sight at which a ruin is seen follows it.
- **Weather report**: cards for the flood (rings, tiles, what of yours is in the way, mud; "Build a dam", "Move your units" with "Show me"; without the technology Hydraulics the missing thing is named only when nothing else helps), the drought (the receding water), meteorites (rings, what stands in them), fog (the one hint); a player a flood cannot reach is told why ("It cannot reach you before round 60 or era 2", "No river or coast within 40 tiles of your capital"). The map shows the land the next ring or the sure flood reaches (blue), flood water (outline), dried seabed (sand), mud (brown), the rings of meteorites; the statistics' event tab has a line for each; the new game screen and dialog have "Sky events" (shown with events on).
- **Computer players**: they are hit like everybody. `HazardModule` takes a unit that stands in a ring or on land the flood has or reaches next round to the nearest safe tile it can reach, and the army planning keeps out of such tiles (`AiView.inDanger` for `MapScan(danger:)`; with events off it is exactly the tower test as before). Nothing else (no dam building, no plans around the strikes, no vote).
- **Neural network**: untouched (`agents/neural`, `tool/train_es.dart`, the saves). It sees nothing of this and plays only with events off.
- **Caches** (the risk of this package): a new map is a new object, so the path search's contexts (`identical(map)`), `CityArea` and the terrain renderer drop what they know; the remembered routes of an AI turn (`PathFinder.clearMemo`) are dropped when the water changes; `TerrainEvents` keeps an index of the terrain list (by list identity) and the river scans (by seed and place). Tests (`events_terrain_test.dart`): a route before and after the flood, the ford and the fall back, a boat through the flood, remembered routes, income and collecting agree through the whole flood and the mud.
- **Tests**: `packages/game_core/test/events_terrain_test.dart` (withTiles, the flood on the real river ring by ring and the original back, units, buildings, farms, mud, dam of a foreign owner, unlock, no river, storm surge, determinism and JSON, city land, the drought's water and the stranded boat, meteorites, fog, the option, the caches, the path search, the AI's hazard module, an AI game of 150 rounds with every event in both worlds), `events_replay_test.dart` (a recorded game with floods, meteorites and fog replays exactly, map and all), `flutter_app/test/ui3d/events_ui_test.dart` (cards, marks, the dialog), `tool/determinism_check.dart --events wild --sky wild --fog` (both worlds). Pictures: `docs/pr-screenshots/events2/` (`test/screenshots/events2_screenshots_test.dart`).
- **Limits**: a flood starts from the river stretches near the capital only (the computer's other cities are not looked at); players whose capital has no river or coast within 40 tiles get none (fair, and said in the report); overlapping floods of two players give a tile to the first. Land that a flood covers may hold a building of someone else's: it is hurt like the player's own. A unit that finds no dry tile within 30 tiles stays put (still loses health). The numbers (chances, weights, 40 / 14 / 3 tiles, 5 and 10 rounds, 4 strikes) are first values and are not tuned. In the test engine the troop badges of the 3D map are squares (known), so the rings count in dots. The sky switch is only read with events on. The recorder's rules version stays 3: a recording of a game with events made before this change would not replay the same (it is only data then).

## World generation (realistic world, the new default)

> **2026-12-24:** the "Classic" world is gone; every generated map is the realistic one. `WorldStyle`, `GameSetup.worldStyle`, `TileMap.style`,
> the "World" row of the new game screen and the `--classic` switches of the tools no longer exist, and `determinism_check` has three sets
> instead of four. The same seed gives the same map as before (compared tile by tile; the pinned fingerprints did not move). A save or recording
> of a Classic world is refused with a message (`UnsupportedWorldException`) and is neither deleted nor pushed out by later autosaves.
> Saves from before the realistic world existed name no style and cannot be told apart: they load as realistic, as they already did.
> The text below is how it was built.

Branch `map-generation`. Water is no longer small ponds: a map has seas with coasts, bays and islands, a few lakes, and long rivers with fords. Mountains, forests, grass and the resources on them are the classic terrain, unchanged.

- **Option**: `WorldStyle { realistic (default), classic }` (`GameSetup.worldStyle`, JSON only when classic; new game screen and dialog: "World"). The style is part of the map (`TileMap.style`, saved only when classic; a save without it loads as realistic, so an old save may show another map). The notifier's `setWorldStyle` replaces the fresh map before anybody is placed (`initGame`, `initAITestGame(worldStyle: ...)`). `--classic` in the tools (`tournament`, `ai_duel`, `determinism_check`, `acceptance_sim`, `erratic_tour`, `play`, `ai_sim`, `ai_units`).
- **Seas**: `WorldGen` (`packages/game_world/lib/src/world/world_gen.dart`), a pure function of seed and position: continent noise (wavelengths 300, 129, 54, 21; sea below -0.18) plus a home land (the land is raised by 0.8 up to a radius of 40, fading to 120) and five seas that reach in towards the start (distance about 80, radius about 48). Lakes of their own (cells of 60, 7 in 10 cells, 7 to 15 wide).
- **Rivers**: a drainage tree on a grid of 14-tile cells. Every land node flows to its lowest neighbour; a node has a river when a spring (8 % of the cells) lies at or above it, so a river never ends in land: it runs to the sea or to a lake in a sink (99.9 % of the river systems measured end in a sea or lake). Width 1, 2 (from 40 cells of catchment) or 3 (from 130). Drawn as meandering lines (8-connected, so the four-direction walkers cannot cross them). A ford (2 walkable grass tiles) on 30 % of the connections: the gap from a ford to the next is 20 tiles at the median (95 % under 60).
- **Start**: the first start must lie on a walkable region of at least 3000 tiles, every other start on the same region (`InitGameForGuiService._regionOk`). Over 200 seeds and the radii 10, 22, 40, 70 with 2, 3 and 4 players: 100 % connected starts with the rule (without it: 96.5 to 100 %; the failures were small pockets behind rivers, lakes and mountains). A large sea (2000 tiles or more) within 30 tiles of the start: 20 % (radius 10), 38 % (22), 69 % (40), 75 % (70).
- **Fish and harbours**: fish only in water with at least 5 of 8 water neighbours (not in rivers); a harbour or lighthouse needs such open water next to it (`TileMap.isOpenWater`, `BuildRules.touchesWater`; classic: any water as before). Boats may sail rivers (fords and dams stop them).
- **Cost**: 1M tiles through `TileMap`: 1.4 s against 1.15 s (classic) in a sweep, 2.7 s against 1.5 s in random access (a cold block of 64 x 64 costs about 1.2 ms).
- **Tests**: `world_gen_test.dart` (the classic window has the hash it had on main; land outside the new water equals the classic terrain; determinism in any order and at 30000 tiles; shares of sea, lake and river; rivers do not break; fords are walkable; no sea around the start; fish; the style in JSON; starts on one land for 48 seeds and all distances; ruins of the events on walkable ground). Changed for the new default: `naval_test` (fish are looked for far from the start), `city_area_test` (the water of the harbour test is two tiles wide).
- **Checks**: `determinism_check --classic` gives the lines of origin/main (9 of 9 identical, no `--classic` on main); without the flag the realistic world is reproducible (two runs give the same lines) and `--events normal` runs without errors in both worlds. The old pictures in `docs/pr-screenshots` show the classic world; the new ones are in `docs/pr-screenshots/map` (`tool/map_screenshots.sh`).
- **To be measured again on the new maps (not done here)**: the network of the level Hard (`agents/neural`, `tool/saves`), all tournament baselines in this file (Medium, mediumNext, hardRules, the control games n33 and the like, difficulty ladder), `difficulty_ladder_test`, `medium_strategy_test`, the acceptance report. Note: `tool/train_es.dart` (and `agents/neural`, which this change does not touch) start their games through `initAITestGame` and so move silently to the realistic world unless `worldStyle: WorldStyle.classic` is given; until the network is trained again on the new maps, training and its baselines need the classic world.
- **Known limits**: the computer players settle away from water (the site score), so few of them found cities on a coast: in 16 games of 250 rounds there were 9 harbours against 64 in the classic world; their cities per player at round 150 are the same (9.5 against 9.6). The mountains and forests lie on a visible grid (period of about 126 and 63 tiles) because the classic terrain function is periodic: kept on purpose, a later change. The computer players are not tuned for the long rivers.

## Polish 1

Four small fixes. With the default options (classic diplomacy, events off) the game is byte for byte what it was: `determinism_check` and the tournament give the same lines as origin/main.

- **Deal caps follow the stores** (deep diplomacy only, `rules/diplomacy_deals.dart`). A payment of one resource may be up to `max(300, 10 % of the giver's store of it)` (`DealRules.paymentCap`); a trade may move up to `max(20, 2 x the giver's yield of it per round)` per round (`DealRules.tradeCap`; the yield is `UpkeepRules.foodIncome` for food and `collectResourcesForPlayer` into an empty store for the others, the same number the statistics show). "Giver" is the side that gives that resource: for what the proposer gives it is the proposer, for what the proposer asks it is the other player. The caps are checked when the offer is sent and again when it is accepted (with the stores of that moment); the stores of both sides are checked at sending, at acceptance and at every settling, so nothing comes from nowhere, and a trade stays a pure swap. `maxPayment` (300) and `maxTradePerRound` (20) are now the floors. The computer players use the same caps (tribute: 10 % of the largest store, no longer cut at 300; a trade proposal is sized to the caps of both givers) and so does the deal builder (it names the current limit under each amount and its steps scale with it).
- **Pact end in the round report** (`RoundReport.between`, display only): "The pact with X has ended" (Needs you, because it may be renewed) when the relation went pact -> peace between the end of the player's turn and the next round; "The alliance with X can be left now" (Done) in the round the binding time of an alliance runs out. No game state is touched.
- **Hunger in the event log**: units that desert for want of food are logged as `STARVED ... (deserted, no food)` instead of `KILLED ... (by end of round ...)`. `UpkeepRules._starve` records the ids it removes into `UpkeepRules.deserterLog` only while the log is on (`TurnService.finishRound`); losses by towers, fights and removed players stay `KILLED`. The log is a text buffer: the state is identical with it on or off (test).
- **"Adaptive AI AI"**: the statistics appended " AI" to every level label; `AiLevelLabel.kind` leaves a label that already ends with "AI" alone ("Very easy AI", "Hard AI", "Very hard AI", "Adaptive AI") and the level chip shows "Adaptive AI" instead of "AI: Adaptive AI".
- Tests: `diplomacy_deals_test.dart` (game_core and app), `game_event_log_test.dart`, `round_report_test.dart`, `stats_test.dart`, `diplomacy_ai_level_test.dart`. Pictures: `docs/pr-screenshots/polish/` (`flutter_app/test/screenshots/polish_screenshots_test.dart`).
- Not done: a running trade is not cut when the giver's yield falls below the cap that allowed it (it only ends, as before, when a side cannot pay).

## Economy 1: payback display and auto-upgrade

Display and an app function only: no rule, no formula and no number of the game changes (`determinism_check` and the tournament give the same lines as origin/main). The measurement behind it is the report "Wirtschaftswachstum der KI gegen den Menschen" (1000-round games; `CONCEPT.md` sections 1 to 3 and 6 in the scratchpad of that work, tables `out/formula_base.md`). It found that one upgrade of a farm, mine or lumber camp multiplies the stored yield by 1.4, that the income comes from that stored value, and that the "gain" the game and the computer players work with (`Building.yieldGainOfNextUpgrade`, from `getProduction`, which adds another +20 % per level) is 2.5 to 9 times the real gain. The formulas are left as they are here; taming them is a separate, later step. Until then a human player who uses the auto-upgrade catches up with the computer players in the economy, on purpose.

- **When an upgrade pays back** (`rules/upgrade_payback.dart`, `UpgradePayback`, pure functions, exported from `game_core`). Definition: `rounds = cost / gain`. Cost is what the player really pays (`ResearchRules.upgradeCost`, after the research discount). Gain is the real extra yield per round: the stored yield of the next level minus the stored yield now, times the multiplier the income uses (research, bonus buildings, countryside of the city), the same number the building info shows as "+X /round"; not `getProduction`. Several resources are summed on both sides with the weights of the computer players (`UpgradeModule._worth`: food and wood 1, stone 1.4, iron 2.5). It is the definition of `UpgradeModule._economy` with the real gain in place of the overstated one, so display and auto-upgrade agree with each other; the computer players keep their own (unchanged) choice. Only farm, lumber camp and mine have one (barracks, harbour and the like do not pay back through yield and show nothing). Hint on the display: up to 10 rounds "good", up to 30 "ok", above "slow" (only a text colour); more than 60 rounds reads "more than 60 rounds". Checked against the measured table (levels 1, 6, 10, 20 of the three buildings) in `upgrade_payback_test.dart`.
- **Display.** 3D panel: the building info shows "Upgrade: +24 food per round" and "pays back in 5 rounds · good" across its width, and the upgrade tile says "Lv 7 · back in 5 rounds". 2D panel: the same two lines under "Next upgrade". The old "+40 %" texts of the 2D panel are unchanged in value (they were the stored next yield, which is real); the hard-coded 1.4 there now reads the upgraded building itself.
- **Auto-upgrade** (app only, human player only; `services/auto_upgrade/`, menu entry "Auto-upgrade" in the game menu, the sheet `widgets/auto_upgrade_sheet.dart` with a short explanation). A standing order like the auto-harvest orders: at the start of each turn of the human player (and at once when switched on, once a round) it gives ordinary `UpgradeBuilding` commands. Per type switchable (farms, mines, lumber camps). Choice: quickest real payback first (ties by building id, so it is deterministic), only within the limit, only what can be paid, each building once a round, at most the cap per round. Reserve: a quarter of each resource the player holds at the start of the round stays in the store (for building and training). Defaults: off, limit 30 rounds (choices 10, 20, 30, 45, 60), cap 3 a round (choices 1, 3, 5, 8). Saved with the game under its own key (`auto_upgrade_<save key>`, in `AutoHarvestSave`); a save without it loads with it off; a new game starts off. The round report gets one line in "done": "Auto-upgrade: 3 mines to level 12, 2 lumber camps to level 9", or why nothing happened (every upgrade over the limit / nothing affordable yet / the rest would use up the reserve).
- Tests: `game_core/test/upgrade_payback_test.dart`, `flutter_app/test/auto_upgrade/auto_upgrade_test.dart` (choice, limit, cap, reserve, human only, once a round, hand upgrade, determinism, saving, report line), `flutter_app/test/widgets/upgrade_payback_view_test.dart` (panels, sheet). Pictures: `docs/pr-screenshots/economy1/` (`flutter_app/test/screenshots/economy_screenshots_test.dart`).
- Not done: the tame formulas themselves; an upgrade rule for other buildings (towers, barracks); the computer players still choose by the overstated gain.

## Economy 2: the "Balanced" upgrade curve

One formula for everybody (human and computer players), no option and no classic mode; old saves are not migrated (a building keeps its stored yield and goes on with the new factors). Why and what: `docs/economy-balanced.md`. All numbers are in `rules/economy_rules.dart` (`EconomyRules`).

- **Formula** (farm, lumber camp, mine; threshold 8, yield growth 1.2, cost growth 1.32). Up to level 7 as ever: each upgrade multiplies the stored yield by 1.4; the upgrade costs base cost x factor x (1 + 0.2 x (L - 1)) up to level 6 and twice the old gain at level 7 (farm 180 food). From level 8: yield(L) = yield(7) x 1.2^(L-7), cost(L) = cost(7) x 1.32^(L-7). The "5x gain from level 10" rule is gone; the curve is continuous at the joint.
- **`getProduction()`** of farm, camp and mine returns the stored yield (what is paid out). The old extra +20 % per level never reached the income; it only inflated costs and the payback the computer players saw.
- **Single source**: `Farm`/`LumberCamp`/`Mine.applyUpgradeValues` (`EconomyRules.nextStoredYield`), `Building.getUpgradeCost` (`EconomyRules.paidUpgradeCost`), `UpgradePayback`, `UpgradeModule` (payback limit 30 -> 60 rounds, 8 upgrades a round unchanged), the auto-upgrade (default limit 30 -> 60 rounds), the 2D panel ("Next upgrade: +20 % production", the percentage and the value come from the rule/`upgrade()`).
- **Measured** (single player, 1000 rounds, no opponent, seeds 1-8, median; total yield per round of the four resources, level `hardRules`; same game on the same code with only the formula changed):

| Round | before (origin/main) | after |
| --- | --- | --- |
| 25 | 248 | 248 |
| 50 | 1.8k | 1.7k |
| 100 | 183k | 16.1k |
| 150 | 7.7M | 42k |
| 226 | 428M | 73k |
| 500 | 5.9G | 161k |
| 1000 | 17.5G | 356k |

  The highest resource store after 1000 rounds is 999,999,999 (the limit) before and 79M after; the highest building level 47 / 46 / 48 (farm / camp / mine) before and 17 / 17 / 18 after. A farmer who never upgrades makes 4.7k at round 226 (computer player / never upgrades: about 15 instead of about 100,000).
- **Computer players**: Medium, mediumEnhanced and hardRules still play on level. 2 players near, seat swapped, 250/300 rounds, games won before -> after: Medium vs Easy 12/12 -> 12/12; mediumEnhanced vs Medium 12/12 -> 11/12 (one undecided); hardRules vs Medium 1/12 -> 6/12; 3 players (Medium, Medium, Easy; 4 games) 2 decided before, 4 after, Easy none. No agent errors. Nothing was changed on the computer players except the payback limit 60. `determinism_check` (seeds 7 and 52, 2 and 3 players): two runs give identical lines; the checksums differ from origin/main because the economy differs. The neural network (`agents/neural`, `tool/saves`, `tool/train_es.dart`) is untouched; it was not retrained, its baselines are those of the old curve.
- **Tests**: `game_core/test/economy_rules_test.dart` (yield and cost at levels 1, 7, 8, 9, 20, 40, continuity at the joint, monotonic, preview = real upgrade, payback = building numbers, last level), `upgrade_cost_test.dart` and `upgrade_payback_test.dart` (new numbers), `erratic_test.dart` (the turtle's wall count at round 120: 6 instead of 8, a little less income), app tests for the panels and the auto-upgrade. Pictures: `docs/pr-screenshots/economy2/` (`flutter_app/test/screenshots/economy2_screenshots_test.dart`).
- Not done: other buildings (towers, barracks) keep their curves; the network of the level Hard was not retrained.

## Research eras

Five eras instead of three, era costs and times, catch-up, an era-gap bonus in defence and technology trade in deals. One rule set for everybody (human and computer players); no option and no classic mode; old saves are not migrated. Why and what, with the rules in detail: `docs/era-research.md`. All numbers are in `rules/era_rules.dart` (`EraRules`), the rules of a technology deal in `rules/tech_trade_rules.dart`. Game logic only: no new screens (the two tech tree screens only read the era names and tabs from the table).

| Constant | Value |
| --- | --- |
| Eras | I Antiquity (12 technologies), II Middle Ages (14), III Gunpowder Age (11), IV Industrialisation (11), V Modern (11); keys `bronze_weapons`, `ironworking`, `engineering`, `electricity`, `radar`; next era at 60% + key (as before) |
| Cost factor of the era | 1 / 3 / 20 / 200 / 150 (VI, planned: 1500, no technologies); calibrated with measurements, see below |
| Research time bands (rounds) | 3-6 / 6-9 / 8-12 / 10-14 / 12-16; the old time of a technology placed linearly in the band of its era (order kept); writing still saves a round, never below 2 |
| Catch-up | a technology a rival you can see has: 30% less time; an ally has it: 50% less; minimum 2 rounds; cost unchanged. With fog: allies, shared sight and rivals with a unit or building in sight |
| Era gap in defence | own city area: +1 defence point per era the attacker is ahead, at most +3 (5% each, cap 80% stays); also in the fight preview and the computer players' estimate |
| Technology trade | one technology per deal, only one the giver has and the receiver lacks, of the receiver's era or earlier, receiver has a library; between two computer players 1 per 10 rounds for each of them, with a person 1 per 3 rounds for the pair; resale ban 20 rounds; value = time x era factor x 20 points; computer players sell at 1.5x, offer to buy at 1.6x, one offer per player per 24 rounds |
| Elsewhere | sky-and-sea doctrine at 40 technologies (was 30), full events at era III (was "era 2" of three; the dam, `hydraulics`, is an era II technology: masonry + mathematics, defence branch), 50 score points per era (now up to 200), `completed.length / 59` of the network unchanged |

- **Computer players**: `ResearchModule` needed no change (priority list, affordability and the number of universities cope; see the measurement). The neural network (`agents/neural`, `tool/saves`, `tool/train_es.dart`) is untouched and was not retrained.
- **Era gates, single-player economy tool** (no opponent, 1000 rounds, seeds 1-4, median round in which the era opened; in brackets how many of the 4 seeds got there). The upgrade policies are those of the economy work: `bauer` never upgrades, `g10_1` one upgrade every 10 rounds ("gemaechlich"), `f2`/`f3` two or three upgrades a round, `easy` the Easy computer player, the rest the computer players:

| Policy | II | III | IV | V | tree done | techs R100 | R200 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| bauer | 111 (3) | 143 (3) | 177 (3) | 438 (3) | - | 1 | 37 |
| g10_1 | 92 (3) | 123 (3) | 158 (3) | 384 (3) | 842 (3) | 10 | 38 |
| f2 | 57 (4) | 92 (4) | 131 (4) | 245 (4) | 388 (4) | 21 | 40 |
| f3 | 57 (4) | 92 (4) | 131 (4) | 183 (4) | 369 (4) | 21 | 45 |
| easy | 53 (4) | 87 (4) | 162 (4) | 449 (4) | - | 23 | 37 |
| medium | 36 (4) | 68 (4) | 106 (4) | 146 (4) | 227 (4) | 31 | 53 |
| mediumEnhanced | 34 (4) | 66 (4) | 99 (4) | 129 (4) | 189 (4) | 36 | 59 |
| hardRules | 47 (4) | 71 (4) | 110 (4) | 157 (4) | 223 (4) | 30 | 53 |

  The estimate for a "gemaechlich" human path was II ~42, III ~79, IV ~165, V ~274 (computer players 30 / 60 / 99 / 160). The measured human-like paths lie around it (`f2` 57 / 92 / 131 / 245, `g10_1` 92 / 123 / 158 / 384); the computer players (`medium`) are at 36 / 68 / 106 / 146. Every later era lasts longer than the one before for all policies except `mediumEnhanced` (32, 33, 30 rounds for II to V: era V comes a little faster than IV). Deviations: era II opens 15 to 50 rounds later than estimated for the human paths, and the weak economies (`bauer`, `easy`) do not finish the tree within 1000 rounds (era V at about 440), which is what the catch-up rules are for. This table is for the first factors 1 / 3 / 10 / 120 / 150; they were calibrated afterwards (next paragraph). The factors are one table in `EraRules.eras` to change.
- **Calibration of the factors to 1 / 3 / 20 / 200 / 150** (a measurement report on the eras: with 1 / 3 / 10 / 120 / 150 era IV lasted only 28 to 39 rounds in 2-player games, shorter than era III). Round in which the era opens (median; 4 seeds in the single-player economy tool, 1000 rounds; 8 players of 4 seeds in 2-player games of equal computer players, far apart, 700 rounds), before -> after, measured on main with the dam in era II. The model for a "gemaechlich" human is II 42, III 79, IV 165, V 274:

| Source | II | III | IV | V | tree done | length of IV | length of V |
| --- | --- | --- | --- | --- | --- | --- | --- |
| single `f2` | 58 -> 58 | 97 -> 97 | 147 -> 152 | 270 -> 314 | 412 -> 467 | 122 -> 162 | 138 -> 154 |
| single medium | 36 -> 36 | 71 -> 71 | 125 -> 125 | 168 -> 181 | 235 -> 252 | 45 -> 57 | 67 -> 74 |
| single mediumEnhanced | 35 -> 35 | 68 -> 68 | 109 -> 109 | 142 -> 159 | 200 -> 214 | 34 -> 50 | 55 -> 52 |
| single hardRules | 47 -> 47 | 72 -> 72 | 126 -> 130 | 172 -> 195 | 226 -> 252 | 47 -> 69 | 54 -> 53 |
| 2 players medium | 56 -> 56 | 95 -> 95 | 167 -> 167 | 219 -> 230 | 295 -> 311 | 49 -> 60 | 82 -> 83 |
| 2 players mediumEnhanced | 51 -> 51 | 87 -> 87 | 159 -> 167 | 194 -> 221 | 253 -> 271 | 40 -> 58 | 57 -> 66 |
| 2 players hardRules | 51 -> 51 | 87 -> 87 | 154 -> 163 | 192 -> 202 | 254 -> 259 | 40 -> 60 | 69 -> 62 |

| Source | IV shorter than III | V shorter than IV |
| --- | --- | --- |
| single f2 | 0/4 -> 0/4 | 1/4 -> 3/4 |
| single medium | 3/4 -> 1/4 | 0/4 -> 0/4 |
| single mediumEnhanced | 4/4 -> 1/4 | 0/4 -> 2/4 |
| single hardRules | 3/4 -> 0/4 | 0/4 -> 3/4 |
| 2 players medium | 7/8 -> 5/8 | 0/8 -> 1/8 |
| 2 players mediumEnhanced | 7/8 -> 4/8 | 1/8 -> 3/8 |
| 2 players hardRules | 6/8 -> 4/8 | 0/8 -> 2/8 |

Era II and III open in the same rounds before and after (the factors 1 and 3 do not matter to the computer players, who are limited by research time and universities). With the dam in era II (14 technologies there, 11 in III) era III is long (50 to 80 rounds), so era IV is still shorter than III in many 2-player games; the new factors lower the number (before -> after in the second table) but do not remove it, and era V is now sometimes shorter than IV (factor V stayed 150, it mostly moves the end of the tree). A strictly rising order needs a larger factor for IV and later gates (the measurement report names about 350).
- **Tournaments** (`tool/tournament.dart`, 2 players near, 6 games per seat order = 12 games, seats swapped, no events, classic diplomacy), games won by slot, "before" = origin/main at the start of the work, "after" = this branch; no agent errors in any run:

| Run | before: slot 1 / slot 2 (undecided) | after: slot 1 / slot 2 (undecided) | cities at the end, slot 1 / slot 2 (a, b order) before -> after |
| --- | --- | --- | --- |
| Medium vs Easy, 250 rounds, Medium as slot 1 | 4 / 0 (2) | 3 / 0 (3) | 13.5 / 3.5 -> 13.3 / 4.5 |
| Easy vs Medium, Medium as slot 2 | 0 / 4 (2) | 0 / 4 (2) | 3.2 / 13.8 -> 3.0 / 13.2 |
| mediumEnhanced vs Medium, 300 rounds | 1 / 0 (5) | 1 / 0 (5) | 18.5 / 7.5 -> 18.8 / 7.7 |
| Medium vs mediumEnhanced | 0 / 1 (5) | 0 / 2 (4) | 8.2 / 18.8 -> 5.7 / 22.0 |
| hardRules vs Medium, 300 rounds | 2 / 1 (3) | 0 / 0 (6) | 17.2 / 9.0 -> 20.8 / 9.2 |
| Medium vs hardRules | 0 / 3 (3) | 0 / 1 (5) | 4.3 / 20.0 -> 9.3 / 19.5 |
| 3 players Medium, mediumEnhanced, Easy, 300 rounds | 0 / 2 / 1 (4) | 0 / 2 / 0 (4) | 6.3 / 22.0 / 10.3 -> 8.7 / 21.3 / 3.5 |
| 3 players Easy, Medium, mediumEnhanced (seed 7) | 0 / 0 / 1 (5) | 0 / 0 / 1 (5) | 3.3 / 7.8 / 23.8 -> 3.7 / 10.0 / 22.3 |

  Nothing collapses: the stronger level keeps its lead in cities and army in every pairing, Medium beats Easy as before, mediumEnhanced Medium. Hard (`hardRules`) against Medium now conquers less in 300 rounds (1 decided game of 12 against 6; its lead in cities is as before or larger, 20.8 against 17.2 cities). Two single switches of the new rules were tried on that pairing: without the era-gap defence 3 games decided, with the old technology costs 3: neither alone explains it (12 games are noisy); both slow a conquest a little. Deep diplomacy 3 players (Medium, mediumEnhanced, Hard, 6 games, 300 rounds): 10 technologies changed hands, 6 with fog of war; no errors; the games decide (7 and 2 of 6).
- **Determinism** (`tool/determinism_check.dart`, seeds 7 and 52, 2 and 3 players): two runs of this branch give identical lines (checksums differ from origin/main, as the tree differs).
- **Tests**: `game_core/test/era_rules_test.dart` (era assignment of all 59, no prerequisite of a later era, keys, opening at 60% + key for every era, era of a player, a seventh era in another tree, costs, store limit, bands and order of the times, writing, score, events), `era_catchup_test.dart` (30% / 50%, minimum 2, fog and shared sight, era gap in defence 1 to 3 and the cap, outside the city area, estimate = real fight), `tech_trade_test.dart` (terms and JSON, value, validity: known / not known / era / library / one per deal, windows 10 and 3 rounds with the people exception, resale ban, symmetric accounting, check at the answer, computer players' prices and reasons, their offers and the cooldown), the existing research and event tests adapted to the five eras. `dart test` in `game_core`: 612 passed, `flutter test`: 526 passed, 102 skipped, `flutter analyze` at the baseline of 9 warnings.
- **What the screens will need**: `EraRules.eras` (names, numbers, factors, bands), `EraRules.eraOf(state, player)`, `Technology.turns/cost` (with the era) next to `baseTurns/baseCost`, `ResearchRules.turnsFor(state, player, tech, visibleRivals:)` (the time with catch-up) and `EraRules.catchUpOf` (none / rival / ally), `EraRules.visibleRivals`, `EraRules.gapDefence` and `CombatSystem.extraDefence` (the line "era gap +n" in the fight preview; `CombatOdds` already shows the real numbers), `TechTradeRules.problem` (reason text of a refused technology term), `EraRules.valueOf` (price in value points), `DealTerms.techGive/techGet`, `Diplomacy.techTransfers`, `DiplomacyModule.prognosis` (answer, reasons and `paymentUnits` of the computer players).
- Not done: Stone Age and Digitalisation (era 0 and VI are table rows plus technologies), mastery and veterans, a screen for any of it, retraining of the network.

## Veterans

Fighting units earn experience and rise from Recruit to Veteran and Elite. One rule set for everybody (human and computer players); no option; old saves are not migrated. Why and what, with the rules in detail: `docs/veterans.md`. All numbers are in `rules/veteran_rules.dart` (`VeteranRules`). Game logic only: no new screens.

| Constant | Value |
| --- | --- |
| Ranks | Recruit (0 XP), Veteran (8), Elite (32); no Hero (commander and magic sword stay separate), commanders have no rank, no drill ground |
| Thresholds | 8 and 32 as recommended by the epochs measurement report (Elite 24 gave up to 19% Elite at round 150 in Medium against Medium) |
| XP | hit on a combat-capable unit +1, kill +3 more, a defender that survives a hit +1 once per round and only below 8 XP (guards become Veterans, never Elite) |
| No XP | buildings and walls, civilians, boats/planes without an attack, targets that cannot hit the attacker's layer (aircraft against ground troops); a unit attacks once per round, so no pair can be farmed (a per-pair cap would never apply) |
| Bonuses | Veteran +8% attack; Elite +15% attack and +1 defence point (inside the 5% per point rule, 80% cap holds) |
| Order | base attack, defence points (own + garrison + era gap + Elite point, 80% cap), x (1 + technology bonus; mastery is inside `ResearchRules.attackBonus`, cap +150%), x rank factor, x kind / (1 + technology defence), x sword, rounded; a rank gain of at least 0.3 before rounding counts as at least 1 point |
| Lifetime | healing, research and moves keep XP; death loses it; no operation merges or splits units (`mergedXp` weighted average rounded down, `splitXp` keeps XP, for later) |
| Computer players | `Tactics.damage` uses both ranks (cache key); force and threat estimates use `AiView.powerOf` (mastery and rank, +4% Veteran, +11% Elite); `strengthOf` (net, score) unchanged; no XP-seeking behaviour |
| Score | kills and captures keep their glory; ranks give no points, so nothing is counted twice |
| Saves | `xp` and `guardRound` written only when above 0 (also in the checksum); `UnitFactory.fromJson` now restores attack, defence, health and max health of a fighter (before it reset to a new unit of the type) |

- **Share of ranks** (`tool/tournament.dart --ranks`, units of all players alive at the round, 12 games or 6 for Medium vs Medium and 3 players; V = exactly Veteran, E = Elite):

| Run | R100 V / E | R150 V / E | R300 V / E (R250 for Medium vs Easy) |
| --- | --- | --- | --- |
| Medium vs Easy | 0 / 0 | 4.4 / 0.1 | 3.1 / 0.5 |
| mediumEnhanced vs Medium | 10.2 / 0.9 | 16.5 / 1.6 | 6.9 / 1.9 |
| hardRules vs Medium | 5.5 / 0.2 | 23.4 / 1.6 | 16.0 / 2.5 |
| 3 players Medium, Medium, Easy | 1.2 / 0 | 13.0 / 1.4 | 15.5 / 3.2 |
| Medium vs Medium | 1.7 / 0 | 13.1 / 3.1 | 12.2 / 3.6 |

  Worst single slot at round 150: 5.3% Elite (target: at most 10 to 15%). Veterans at round 150 are 13 to 23% in the war-heavy runs.
- **Tournaments** (2 players, 6 games per seat order, no events; "before" = origin/main, "after" = this branch; games won slot 1 : slot 2 (undecided), average length of the decided games, cities at the end slot 1 / slot 2; no agent errors):

| Run | before | after | rounds to decision | cities before -> after |
| --- | --- | --- | --- | --- |
| Medium vs Easy, 250 | 3:0 (3) | 3:0 (3) | 144 -> 144 | 13.3/4.5 -> 13.7/4.2 |
| Easy vs Medium, 250 | 0:4 (2) | 0:5 (1) | 133 -> 148 | 3.0/13.2 -> 1.7/14.3 |
| mediumEnhanced vs Medium, 300 | 1:0 (5) | 3:0 (3) | 115 -> 182 | 18.8/7.7 -> 18.2/4.2 |
| Medium vs mediumEnhanced, 300 | 0:2 (4) | 0:3 (3) | 264 -> 249 | 5.7/22.0 -> 3.8/22.5 |
| hardRules vs Medium, 300 | 0:0 (6) | 3:1 (2) | - -> 201 | 20.8/9.2 -> 16.3/6.2 |
| Medium vs hardRules, 300 | 0:1 (5) | 0:1 (5) | 208 -> 247 | 9.3/19.5 -> 8.5/21.3 |
| 3 players Medium, Medium, Easy, 300 (6 games) | 3:3:0 (3) | 3:3:0 (3) | 111 -> 111 | 11.2/12.0/0 -> 12.0/11.5/0 |
| Medium vs Medium, 300 (6 games) | 1:0 (5) | 2:0 (4) | 216 -> 208 | 10.5/9.3 -> 12.8/6.8 |

  Nothing collapses; the stronger level keeps its lead in every pairing and the games decide at least as often as before (ranks reward the side that fights more). The round time is unchanged within the noise of a loaded machine.
- **Determinism** (`tool/determinism_check.dart`, seeds 7 and 52, 2 and 3 players, 150 rounds): two runs give identical lines.
- **Tests**: `game_core/test/veterans_test.dart` (29 tests: thresholds, bonuses, each XP rule, defender cap, no farming, buildings/civilians/aircraft, tower shots, 80% cap, preview equals the real fight for every pair/rank/garrison, rounding of small damage, healing, JSON round trip and checksum, merge/split, promotions, army overview, tactics estimate equals fight, observation of the net unchanged, a computer-player game). `dart test` in `game_core`: 641 passed (612 before); `flutter test`: see the PR; `flutter analyze` at the baseline of 9 warnings. `ai_test` used seed 1 for a 3-player Very Easy game that now ends in a stalemate (no winner in 600 rounds; seeds 2 to 11 decide as before): the test uses seed 2 instead.
- **What the screens will need**: see the API table in `docs/veterans.md` (`VeteranRules.rankOf/xpOf/xpToNext/armyRanks/promotionsOf`, `CombatSystem.breakdown` with `BreakdownLine`s, `GameEvents.promotions`).
- Not done: screens, retraining of the network.

## Military mastery

Repeatable military research per line of units (infantry, ranged, cavalry, siege, fortification, armour, navy and air), +8% attack and health per level (levels 11 to 30: +2%), a free level for every new era, a tail that turns late resources into strength. One rule set for everybody (human and computer players); no option; old saves are not migrated. Rules, formulas and the API for the screens: `docs/military-mastery.md`. All numbers are in `rules/mastery_rules.dart` (`MasteryRules`). Game logic only: no new screens (the tech tree screens only use `PlayerResearch.busy` / `busyCount`).

| Constant | Value |
| --- | --- |
| Effect | +8% attack and health per level 1-10 (+2% for 11-30), in the same sum as the technologies; technology + mastery attack capped at +150%. Fortification: +8% tower damage, tower health, wall health (existing and new). Siege: also +8% damage against buildings |
| Cap | level 10 main range, highest level = 2 x era (2/4/6/8/10); tail 11-30 only from level 10, no era cap; levels never decay |
| Cost | base of the line (Drill 140/100/110, Composite bows 140/100/90, Lances 150/100/110, Siege crews 150/110/100, Fortification 150/200/60) x 3 per era (tier = ceil(level/2)) x 1.25 per level; tail x **1.08** per level (the planned 1.35 gave 85 million for level 30) |
| Duration | 5, 6, 7, 8, 8, 10, 10, 12, 12, 14 rounds; tail 12-14; one university like a technology (shared), savings as for technologies |
| Era gift | one free level (line of choice) when era II, III, IV, V is entered the first time; pending until chosen, instant, no university |
| Computer players | gift at once (most units); levels after 30 technologies or era III, at most half of the universities (all when no technology can start), line by units/(level+1), fortification from 4 towers, pays 1.5 x price; strength estimates include mastery; neural net inputs unchanged |

- **Level 10 of infantry** costs 211,225 (2.9 rounds of a computer player's income of 73k at round 226, 1.3 at round 500, 10 rounds of a human-like 20k at round 275), levels 1-10 together 483,000; **level 30** costs 984,513 (6.2 rounds of 160k at round 500, 14 of a human-like 70k at round 800); tail 11-30 together 10.4 million per line.
- **Tournaments** (2 players near, 12 games per pairing with seats swapped, no events, classic diplomacy), "before" = origin/main at the start, "after" = this branch. Games won by slot (undecided), average decided game length in rounds, cities / army at the end per slot (mean of 6 games), agent errors 0 in every run:

| Run | before | after | cities / army before -> after |
| --- | --- | --- | --- |
| Medium vs Easy, 250 r | 3/0 (3), 144 | 3/0 (3), 139 | 13.3, 4.5 / 314, 66 -> 14.0, 3.8 / 326, 58 |
| Easy vs Medium | 0/4 (2), 133 | 0/5 (1), 155 | 3.0, 13.2 / 49, 325 -> 1.7, 15.0 / 23, 323 |
| mediumEnhanced vs Medium, 300 r | 1/0 (5), 115 | 4/0 (2), 180 | 18.8, 7.7 / 281, 212 -> 18.5, 3.3 / 331, 83 |
| Medium vs mediumEnhanced | 0/2 (4), 264 | 0/2 (4), 283 | 5.7, 22.0 / 141, 346 -> 7.2, 21.0 / 201, 334 |
| hardRules vs Medium, 300 r | 0/0 (6), - | 3/0 (3), 218 | 20.8, 9.2 / 308, 271 -> 19.3, 5.2 / 330, 149 |
| Medium vs hardRules | 0/1 (5), 208 | 0/2 (4), 288 | 9.3, 19.5 / 170, 342 -> 5.7, 22.2 / 186, 346 |

  The 3-player run (6 games): wins by slot 2/3/2 (2 undecided), 197 rounds before; 1/3/2 (2 undecided), 204 after (an alliance can win together); cities 7.2 / 13.7 / 13.2 -> 5.5 / 17.5 / 10.3. Nothing collapses: the stronger level keeps its lead everywhere, Medium still beats Easy; more games are decided (mediumEnhanced vs Medium 1 -> 4, hardRules vs Medium 0 -> 3 of 6) because the army grows with the era and the research. Computer players end a 250-300 round game with about 3-9 levels per line (Easy 2-4).
- **Long games** (mediumEnhanced vs Medium, 1000 rounds, seeds 1-3): before: 3 of 3 decided, after 588 rounds on average, highest tower level 31-33, biggest store 39M-78M; after: 3 of 3 decided after 203 rounds on average, highest tower 13-18, biggest store 0.8M-5.4M (the limit 999,999,999 is far away; before it was 78M). Mastery of the winner at the end: for example ranged 15, cavalry 13, fortification 11, siege 10, infantry 4. Median round time 42 ms before, 33 ms after. No stalemate in these seeds; the tail was not bought in these short games (it is reached late); a stalemate pairing was not looked for.
- **Determinism** (`tool/determinism_check.dart`, seeds 7 and 52, 2 and 3 players): two runs of this branch give identical lines, with `--turns 250` (default levels) and with `--turns 300 --levels mediumEnhanced,medium,easy`.
- **Limits found by the measurement of PR 0** (see `docs/military-mastery.md`): tower shots are at the damage cap from tower level 8 to 10, so army mastery does nothing against towers there and tower damage of the fortification line works below that only; the use of the fortification line is tower and wall health. The fight rounds the damage to whole numbers (unchanged): +8% and +16% can give the same damage for a weak hit, the damage never falls with the level (test).
- **Tests**: `game_core/test/mastery_test.dart` (unit table (only units that fight are in a line), bonus sum and cap +150%, costs and durations at levels 1, 2, 3, 10, 11, 30, caps by era, tail rules, shared universities, library loss, era gift flow and jumps, health of existing units, towers and walls, fights, preview = real damage, siege and fortification damage, JSON round trip, commands, query), `mastery_ai_test.dart` (strength estimates, a game of two computer players: gifts, slots, store limit). `dart test` in `game_core`: 649 passed (612 before), `flutter test`: 529 passed, 102 skipped, `flutter analyze` at the baseline of 9 warnings.
- **What the screens will need**: see "API for the screens" in `docs/military-mastery.md` (`MasteryRules.overview/status`, `BuyMastery`, `ChooseEraGift`, `PlayerResearch.giftsPending`, `ActionError` reasons).
- Not done: screens, retraining of the network, mastery in the score.

## Tower fire

Details, tables and measurements: `docs/tower-fire.md`.

* A tower shot hits a tile: its damage runs through all enemy units on it (fighters first, lowest health first); a unit that falls passes the rest on. Each shot of a round picks another tile; with fewer tiles than shots the rest hit the best tile again.
* No damage cap (999 removed from `CombatSystem`, `CombatCapability.calculateDamage`, `Tactics.damage`); only `Resource.maxAmount` bounds it.
* One growth of the attack: `10 x 1.3^(level - 1)` (level 25: 5,428, was 45,264). Shots `1 + (level - 1) ~/ 7` and health x1.2 per level unchanged.
* Upgrade cost L to L+1: `0.147 x 154 x 1.36^(L-1)` (build cost unchanged), about 60 % of a tank's price per point of damage per round (5.0 against 8.33). All constants in `TowerBalance` (`costShare` is the one to turn).
* Computer players: `AiView.towerKills` (expected units felled per round) replaces "a tower kills a unit every round" in siege size, breach cost, campaign target and defence value.
* Tools: `tool/tower_scenario.dart` (cost table, 100 tanks against towers), `tool/tournament.dart` prints a `towers:` line per game.
* Not measured yet: permanent war and stalemate, tower level distribution and tower resources over 1,000 rounds.

## Cities fall by damage

Design and numbers: `docs/city-fall.md`. What is in this change:

- City radius grows with the level (2 / 3, then +1 every 2 levels up to level
  10, +1 every 4 above, at most 20 at level 63) with the table 1..70 in the
  doc; minimum sites 4 per radius step; the nearest city owns a contested
  tile whoever owns it; the highest city level is 63 (`CityGrowth`).
- City upgrades from level 5: `1500 x 1.8^(L-5)`, x1.5 where the radius grows,
  saturating at the store limit (table in the doc).
- A captured city: half the level (rounded down, at least 1), half the new
  maximum health, buildings outside the new core demolished, the rest to the
  new owner, loot 1/N of every store (N: cities before), a `CityCapture`
  record in `GameEvents.captures`, and `CityFall.preview` for the UI.
- Computer players: city growth is only chosen when the stores are in reach
  of the price.

- City centres fall like towers (docs/city-fall.md, section 4): damage by all
  combat units, never demolished (1 health at least), breach below 25 %, an
  adjacent melee unit takes the city by attacking it, no capture by entering
  or touching, garrison of 50 units with +2 defence per level, cities can be
  repaired. `CombatRules.buildingAttackPreview` covers cities.
- Computer players treat enemy cities like towers (siege units sized for the
  city, goal logic for breach and capture), frontier cities get a garrison of
  idle soldiers. Not done: a joint-assault plan of its own for cities, loot
  weighing; a city the army cannot break is left alone.

## Towers and cities fall by damage: the screens

What the player sees (`flutter_app/lib/ui3d/hud/building_fall.dart` and the cards that use it; every number comes from
`CombatRules.buildingAttackPreview`, `CombatRules.takenOver` and `CityFall.preview`):

- Health bars of towers, fortresses, flak towers and city centres carry the breach line at a quarter (gold line, red
  inside the breach), in the selection card, the card of a foreign building and on the map (`BreachBar`, `_bar`).
- A line under them says where the breach is, or that it is open ("In breach: a melee unit next to it can take it");
  for an own building "an enemy melee unit ... Repair it".
- Attack verdict (`CombatVerdictCard`): a building target says the breach ("Breach below 180 health", "This opens the
  breach", "Already in breach: only a melee unit can take it"); when the attack takes the building over the button says
  **Capture** and the card lists what it changes (level, radius, buildings demolished or gained, loot, "Their last
  city: you take all their stores"). A tower, fortress or flak tower that survives says that it can shoot back.
- Troop attack card (`TroopAttackCard`): a Breach row (opens / open / below N health), the capture facts and a Capture
  button.
- Round report: one line when a city of the player fell (who took it, level, buildings demolished, loot); the
  buildings it took with it are not told again.
- Texts that said "any melee unit that enters takes it" are replaced (no capture by entering any more).
- `TowerBalance` is exported from `game_core`.

Pictures: `docs/pr-screenshots/buildings-fall-ui/` (made by `test/screenshots/buildings_fall_screenshots_test.dart`).
Tests: `test/ui3d/building_fall_ui_test.dart`. Not done: a map marker for "can be taken now" on a breached building.

## Worker autopilot and fields that share their workers

Branch `autopilot-workers`. App only (`services/auto_harvest`): no rule, no new key in the game state, the recorder and the checksum are as before; the neural network (`agents/neural`, `tool/train_es.dart`, the saves) is untouched. Design notes: `docs/design/automation/WORKER_AUTOPILOT.md` (the larger plan is `CONCEPT.md`).

- **The units agree on their fields** (`HarvestMemory`, kept between turns, in memory only). Before, every harvesting unit took the nearest tile with stock; units that were only on their way had taken nothing yet, so twenty farmers from one spot all chose the same field and then the next one together. Now a tile takes only as many workers as its stock feeds in a round (`stock / (yield * actions)`, at least one), a unit keeps its field while it is good, and a unit that finds every field in reach taken waits and says so ("every field in reach has its workers, waiting"). The units are planned one after the other in the order of their ids, so the result is deterministic. A test world with 20 farmers from one spot and ten fields of 90 food: 900 food in six rounds (it gave 450 before, with a pile of 20 on one field in the first round).
- **Autopilot per worker type** (`WorkerAutopilot`, `AutoHarvestRunner.setAutopilot`; menu "Worker autopilot"): for the farmer, the lumberjack and the miner: Off (the default, also in a new game), Harvest, Build. A worker without an order of its own gets its type's order at the start of each of the player's turns, and a worker trained during the turn at once. The miner takes stone only (iron has no autopilot). A worker the player moved or switched off by hand is left alone (`isHandsOff`) until the player gives it an order again. Saved next to the game under its own key (`auto_workers_<slot>`); an old save has none.
- **Build mode** (all three types alike: farm on a wheat field, lumber camp in a forest, mine on stone): the worker walks to the nearest free site and builds there; building uses the worker up. The site is found by `AutoWorkerService.site` (in reach, within 14 of one of the player's cities, `BuildRules.zoneError` clear, not in enemy reach, not where the flood comes), no two workers get the same site, and the cost of the sites already on the way is counted against the store. A worker that cannot be given a site yet (cannot pay, nothing free) harvests meanwhile and is looked at again every turn. No limit per city.
- **Round report**: one line "Autopilot: 3 lumberjacks on their way to build lumber camps, 2 farmers harvest" in "Done".
- **Tests**: `test/auto_harvest/worker_autopilot_test.dart` (spreading, income, keeping a field, waiting, determinism, off by default, trained later, stone only, hands off, other players, build mode with no limit and with a budget, farms and mines, saving) and `worker_autopilot_sheet_test.dart`. Full `flutter test`: 675 passed. `flutter analyze`: no new lines.
- **Limits**: the assignment is greedy by unit id, not the best overall; the capacity of a field assumes a unit uses all its actions on it; a build worker stands on its way over several turns (not counted as harvesting meanwhile); the sites are not spread evenly over cities, the nearest one wins; no limit means a whole forest can be covered with camps if the player can pay.

### Worker autopilot, follow-up

- A harvesting worker that finds nothing free within 12 steps now looks farther, ring by ring up to 24 and 40 steps (`AutoHarvestService.searchRadii`, seen tiles only), and walks there over several turns instead of waiting. Before, with fields taken it waited with "every field in reach has its workers" for many rounds.
- That message is left out of the round report (the worker window is to count the waiting ones); other waiting news is still listed, and the same news from many units is one line with a count ("... (x3)"). This also fixes a duplicate-key error in the report when several units said the same thing.
- Pictures of the menu entry, the sheet, the workers on the map and the report: `flutter_app/test/screenshots/workers_screenshots_test.dart`.

- In the mode "Build" a worker no longer harvests while it cannot pay: it goes to its own site and waits there, and builds as soon as the resources are in the store. A worker that finds no site stays where it is and tries again each turn.

## Autopilot hub

- The menu entries "Worker autopilot" and "Auto-upgrade" are one entry, **Autopilot** (`ui3d/hud/autopilot_hub.dart`): the areas Workers, Research, Architects, Training and Upgrades with their state, **Stop all / Resume all**, and the order in which the areas get the money (the player moves an area up or down; default Workers, Research, Architects, Training, Upgrades). Research, Architects and Training are listed as "Coming soon".
- `HubSettings` (pause flag, order) is saved next to the game under `auto_hub_<slot>` (nothing is written for the defaults). While paused, the worker autopilot gives no new orders and the auto-upgrade does nothing; the settings of each area stay.
- The Workers and Upgrades windows use the HUD style (`ui3d/hud/hud_window.dart`: `HudWindow`, `HudPill`, `HudCard`) instead of bottom sheets; the widget keys are unchanged. The Workers window shows the count per type and "Taken over by you: N – Give back".
- A selected worker has the chip **Autopilot: Harvest / Build / By hand** (`AutoHarvestRunner.unitMode`, `setUnitMode`): a tap changes only this worker, in that order. The type setting stays the default of new workers. `giveBack(type)` returns the taken-over workers to the autopilot.
- Decisions for the next steps: no stock-like goals ("Towers N") for the architects, only queued jobs; at the first switch-on "train an architect when none is free" is on and "build more libraries and universities" is off.

## Research autopilot

- The hub area **Research** (`widgets/research_autopilot_sheet.dart`, `services/autopilot/research_*`): off by default. Goal: recommended path (the star of the tech tree), reach an era (key technology first), or reach one technology (what leads there). Ties go by preference (balanced, economy, military); technologies a rival or ally knows are preferred (catch-up). Every free university starts the next technology on the player's turn; a university the player started by hand is left alone; if the next technology cannot be paid, it saves up for it.
- Free era gift: asked (default) or picked (line with most units). Mastery levels with an idle university: off by default. "Build more libraries and universities" is stored here and is acted on by the architects.
- `ResearchPlanner` is pure (the window's "Next up" preview and the runner use the same plan). Settings are saved under `auto_research_<slot>` (`AutoHarvestSave.areaToSave`/`pendingAreas`, shared with the architects and training areas).
- New notice kinds `research`, `architect`, `training` for the round report.

## Architect autopilot and build plans

- The hub area **Architects** (`widgets/architect_autopilot_sheet.dart`, `services/autopilot/architect_*`), off by default: master switch, money kept in the store (0/10/25/40 %, default 25), "at war: defence first" (on), "train an architect when none is free" (on), per-city on/off.
- Each own city has a **build plan** (button "Build plan" in the city panel, or Autopilot → Architects → city; `ui3d/hud/plan_panel.dart`): an ordered list of buildings an architect can build. Add a job with **Auto place** or **Pick on map** (tap a free city tile with a hammer); move earlier/later, choose another place, remove. Only queued jobs are built; there are no stock-like goals. The research autopilot's "Build more libraries and universities" adds library/university jobs ("Research buildings").
- Each city works on the first line of its plan: a free architect (no order, not taken over by the player) is sent to the place by an ordinary travel-and-build order (`AutoHarvestRunner.assignBuild`), waits there if the building cannot be paid, and builds when it can; a line whose building stands is dropped. Defence jobs go first at war; the reserve is a share of the store at the start of the round. Lines get a place at once (`ArchitectSites`: free city tiles that the rules allow; towers and walls towards the nearest enemy city at war).
- **Planned buildings show as ghosts** on both maps (see-through at 40 % opacity with a gold outline; `plannedGhosts` in `scene_painter.dart`, `plannedOpacity`).
- Plans and settings are saved under `auto_architects_<slot>`; a plan whose city is lost is dropped.

## Training queue per city

- The hub area **Training** (`widgets/training_autopilot_sheet.dart`, `services/autopilot/training_*`), off by default. Every own city has training lines in its plan window (the "Plan" button of the city panel): "3 ×" once, or "Every round" (optionally until N cities). Only units that a trainer building of the city can train and that are researched can be queued. No stock targets.
- Lines are worked in order at the start of the player's turn with ordinary `TrainUnit` commands. A line that cannot be paid makes the later lines of that city wait (it saves up). A once-line counts down and goes when done.
- Rule row per city: train always or at war only; keep 0/10/25/40 % of the store (default 25). The window shows "Next round: N units for …" from the same planner that the run uses (`TrainingRunner.plan`).
- Saved under `auto_training_<slot>`; "Stop all" pauses it. All five hub areas are now open.

## Autopilot UI review fixes

- Review of the new windows by phone and desktop screenshots (`docs/pr-screenshots/autopilot-v1/`). Done: plan lines get a place as soon as they are added (also with the autopilot off; towers and walls also stand in the countryside ring), planned buildings are stronger on the 3D map (50 % opacity, gold outline) and now also bordered in gold on the 2D map (above the units), the hub shows ON/OFF as pills, Research and Architects dim their options and say "Switched off – your settings are kept" when the master switch is off, shorter wording ("Needs an architect", "Waiting for money", "Keep in reserve"), the coordinates moved to the muted line of a plan job, the worker modes are "Off / Harvest / Build" with the noun in the description.
- Not done (ideas from the review): a bottom action bar for "Add job", two columns for the plan window on wide screens, a "Turn on" pill in the banners, summary lines per area in the hub, collapsing "How it works".

## Money order of the autopilot areas

- The hub's "Who gets the money first" now acts. `AutopilotConductor` (`services/autopilot/conductor.dart`, wired by `conductor_provider.dart`) starts the turn of the five areas (workers, research, architects, training, upgrades) in the order the player set, once at the start of a human player's turn. The areas give ordinary commands that change the game at once, so what an earlier area spends is missing for the later ones; each area still keeps its own reserve. The areas no longer start by themselves (`deferTurn`); a change of a setting during the round still acts at once.
- The plan window's two add buttons ("+ Add job", "+ Add line") sit in a bar at the bottom, within the thumb's reach. Two columns on wide screens are left for later.

## Autopilot polish (round two)

- The hub shows a summary line under every area ("Farmers: harvest", "3 planned jobs", "Nothing on yet. Start here." for workers, ...).
- The "How it works" text of the Workers, Architects, Training and Upgrades windows is folded (`HudHelp`) until opened.
- The banners of the plan window ("Architects are off", "Training is off") have a "Turn on" pill that switches the area on.

## Autopilot: tech tree strip and review points (round three)

- The tech tree has a thin strip under its header: "Autopilot · <goal>" with a switch for the research autopilot. The technology the autopilot takes next carries a **NEXT** tag. The details column of the tree scrolls when it is short.
- The unit/city panel has a fold (chevron) that hides the chips and the action tiles, so the map is free to see.
- Cost lines in the plan window show a resource the store cannot cover in red. The muted grey of the HUD is lighter (#B8BFC9), the scrim behind HUD windows is lighter (40 %), the area windows are 560 px wide on desktop and the plan window 720 px.

## Repair autopilot

- The hub area **Repairs** (`widgets/repair_autopilot_sheet.dart`, `services/autopilot/repair_*`), off by default, last in the default money order. It sets the game's own **self-repair** (`SetAutoRepair`) for all buildings in the chosen scope (defence: city centres, walls, towers, fortresses; economy: the rest; all) at the start of the turn and for every building that stands later. The game repairs at the end of the round (a tenth of the health for half the cost, if the player can pay), so the autopilot spends nothing itself and keeps no reserve. Switching it off leaves the buildings as they are.
- Saved under `auto_repair_<slot>`; "Stop all" pauses it; an old save without the area gets it at the end of the money order.
- Healing in the game rules (for a possible rotation autopilot): wounded units recover 20 % of their maximum health per round in or next to an own city centre (soldiers also at a barracks), more with research; away from home only a quarter of that, and only with the technology "heal anywhere".

## Rotation autopilot and who gave an order

- The hub area **Rotation** (`widgets/rotation_autopilot_sheet.dart`, `services/autopilot/rotation_*`), off by default, last in the default money order: at the start of the turn a wounded fighter (below 30/50/70 % health, default 50) that is not next to one of its homes walks to the nearest own city or barracks as an order of the autopilot, heals there by the game's own rule (a fifth of its health a round) and walks back to where it was when it reaches 70/90/100 % (default 90). Commanders and workers are not part of it.
- **The player's commands always win, and the app remembers who gave what:** `AutoOrder.auto` (saved with the order) is false for an order of the player and true for one of the autopilot; the autopilot never replaces an order of the player (`assignTravel` refuses), the unit chip shows "· auto" for an autopilot order. A fighter that the player orders or moves away is released from the rotation (and not sent again while it is wounded); a building whose self-repair the player switches off by hand stays off (the repair autopilot remembers it, saved under `auto_repair_<slot>`).
- HUD windows are fully opaque now: a window opened over another one (plan window over a hub window) no longer shows the one below through it.

## Control modes: Manual, Selective, Full

- The Autopilot hub has a switch **Manual | Selective | Full** on top (design variant D: the chip of A, the hub of B). A new game starts **Manual** (all areas paused); **Selective** is the hub with its areas as before (a save from before the modes loads as Selective); **Full** hands the player's side to the game's own computer player.
- **Full** (`ModeRunner`, `services/autopilot/mode_*`): the *same* agent as for the computer opponents plays the human's side (`TurnOrchestrator.playPlayer`, `TurnService.playSide`, `GameController.playSide/releaseSide` in game_core: additive, nothing else in game_core changed; the agent keeps its memory from round to round). The only settings are those a computer player already has: the level (only levels without a head start: Very easy, Easy, Hard, Adaptive AI) and the play style (character; none for the Adaptive AI), plus an optional "hand back at round N" (default never). At the start of each of the player's turns it plays; the player reads a digest of **what was done** (units trained, buildings built, research, moves, cities, diplomacy, resource change, threats; no reasons, `RoundDigest`) and confirms ("Confirm & end round"), lets 5 rounds run ("Run 5 rounds": digests skipped) or takes over. The areas rest in Full (`HubSettings.areasPaused`); they come back in Selective. Settings are saved with `auto_hub_<slot>`.
- **Chip** in the 3D HUD beside the minimap (`ModeChip`): Manual / Selective · N on / Full · level; a tap opens a menu with the autopilot window, the digest and a direct "Take over" in Full. The menu entry shows the mode.
- Hand back at round N: the side is given back by hand with a message ("Round N: back to you").


## Income statement (net per round and where it comes from)

- `IncomeRules.of(state, player, resource)` in game_core (`rules/income_statement.dart`, read only, no state changes) splits what a resource's stock changes by per round into lines: farms, lumber camps, mines, weather (events), running trade deals and unit upkeep (food). The numbers are the same ones the end of the round uses (`collectResourcesForPlayer`, `UpkeepRules`, `DiplomacyDeals.settle`); a test checks that the lines add up to them. Only recurring items are in it: one-off spending (building, training, repairs, autopilot) is not.
- **Statistics, Economy tab:** a card "Income statement" under the own production card (income, expenses, net, "lasts N rounds" when the stock shrinks); on a wide screen a second card with all four resources side by side. Opponents still show totals only.
- **Top bar:** a tap on a resource opens a small window with the same table (button "Full statement" opens the statistics on that resource). The change per round under each resource (`ResourceChipFormat.perRound`) now uses the same numbers, so running trade deals are counted in it too.
- `Stats3D.show(context, tab:, resource:)` can open the economy tab on a given resource.

## First steps (goals list for a new player)

- Variant A of `docs/design/firstmin`: a round button (flag, count "n/7") above the round buttons opens a list of 7 steps (found a city, train a farmer, put the farmer to work, choose research, train a lumberjack, build a defensive tower, try the autopilot); the next one is marked and "Go" jumps to the place for it. The steps are **worked out from the game** (`FirstStepsController.done`, `services/first_steps/first_steps.dart`), so a player who did something already sees it ticked; a step once seen done stays done. No game rule changes.
- When it shows (kept calm for experienced players): only the **first game** has the button (a counter in the settings; a loaded game and every later game start without it); the small note "New: your first steps" shows once, in round 1, until the list was opened; a list never opened by round 4 shrinks to a small dot; from round 12, or when all 7 are done, it leaves the map.
- Always findable: Menu → **First steps · n of 7** and **How to play** (new in the game menu, with a "First steps" button); Options on the start screen → **Show first steps in new games** (also takes back "Hide goals"). "Hide goals" in the list asks once and hides the button in every game.
- Saved in the settings: hidden, always, opened once, games started with the list.

## New navigation: bottom bar and More (phase 1 of the interface redesign)

- **Bottom bar** (`ui3d/hud/hud_nav.dart`, `HudBar`): Empire (statistics, S), Research (R), the round button in the middle, Diplomacy (D), More. It never moves and is never covered; the panel of a selection stands above it (`GameHud3D.mapInsets` keeps the map controls clear). The doors keep their signals: Research has a gold dot while nothing is researched, Diplomacy shows the number of new offers and a red dot at war, More shows the number of round-report entries. The round button (`_EndTurnButton`) got a `size` and scales its contents.
- **More** (`MoreWindow`) replaces the hamburger menu and the column of round buttons: a search, quick actions (quick save, go to city, find settler, go to rival capital, last autosave) and tiles with their state: Autopilot, Army (needs you), Eras & mastery, World map, Round report, Save & load, Players (developer mode only), Settings, Help. The group pages hold the old menu entries: Save & load (save, load, quick save, last autosave, new game and main menu set apart, both ask first), Players (multiplayer setup, manage players, switch player), Settings (3D map, AI difficulty, recording), Help (first steps, how to play). The search also finds the entries inside the pages. The game screen runs them through `_menuAction` (same keys as the old pop-up menu, which the 2D layout still uses).
- **On the map:** the defence tool (T) stands in the row of the mode chip and the players pill (an icon on a phone, labelled on a wide screen); the first-steps button stands beside the world-map button. The panel of a selection is capped to the room between the top bar and the bar (phone held sideways). The diplomacy and report chips of the wide top bar and the round buttons (report, diplomacy, research, rival capital, defence, city) are gone from the map; every one has a new place (see docs/design/redesign/GAP_ANALYSIS.md on the design branch).
- Unchanged in this phase: the statistics, research, diplomacy and autopilot windows, the players pill, the era chip with its comparison, the minimap with the world-map button. Phase 2: windows as pages that keep the bar, the players list inside Empire, the Autopilot page with one row per area.

- The More window reads the autopilot mode, the first-steps count and the game state live. In the small 3D entry point (`lib/main_3d.dart`) More is `limited` to "New game". A test reads the `case` keys of `_menuAction` from the source and checks that every one has a place in More or on the bar.

## Navigation, phase 2: windows keep the bar, the players list moves into Empire, a rail on big screens

- **Windows keep the bar.** `HudPageFrame` (`ui3d/hud/hud_nav.dart`) wraps every window over the map (statistics, research, diplomacy, the autopilot and More through `HudWindow.show(door:)`): the window gets the room above the bar and a copy of the bar stands under it, its door lit. The HUD registers how to build the bar in `HudNavHost` (a door closes the windows over the map first and then opens its own window; the lit door only closes its window; the round button ends the turn from a window and closes it). A window opened without a HUD (a test of one window) has no bar.
- **The players list is in Empire.** The pill and panel "Players · score · era" are gone from the map. The overview of the statistics now carries what they showed: the era mark of every player, the relation to me (war, pact, alliance), what is known of each (cities, units, fighters, buildings; with fog of war only what is seen; "Eliminated"; the rounds left without city and settler) and a list of the relations among the others. A new **Eras** tab holds the comparison of eras (the popover under the era chip and the More tile still open it too).
- **Rail on big screens.** From 900 x 560 px the bar is a rail at the left (the same four doors under each other, the round button at the bottom, windows start beside it). `GameHud3D.mapInsetsFor` keeps the map controls clear of it. Phones, also held sideways, keep the bar at the bottom.
- The autopilot window already had one row per area with its setting, a status and the order of the money; it only gained the bar.

- Review fixes: `HudNavHost` keeps a stack of owners and notifies after the frame (a HUD that is created or disposed while a window is mounted no longer marks it mid-build); `_closePages` checks that the map's route is still active; the windows refresh their bar only when the game, the round button's state or the report count changed; the Eras tab embeds the comparison without its own box and close button; the player colours in the statistics use the same set as the map; the group pages of More keep the More door; the Empire door's tooltip says where you stand ("#2 of 4").

- Era chip: the contents (badge and the two lines) now stand in the middle of the chip and the research progress line runs along its lower edge; before, a running research hung the contents at the bottom (the badge stuck out and the line crossed the second line). The chip also clamps the text size of the phone to 1.15x inside its fixed height.

## Calm autoplay (Full mode)
While the computer player plays the player's side in Full mode, rounds run without notices: no round banner, no research snackbar or banner, no promotions banner. What would have been announced (finished research, promotions, new era) is carried into the round digest. Rounds that run on their own are summed into one digest ("Rounds 2–11") after N rounds; N is a Full-panel setting (3 / 5 / 10 / 20, default 5, button "Run N rounds"). The last 30 digests can be read from the digest sheet and the Full panel (History). A strip at the bottom ("Playing for you · N more rounds", Pause) shows that rounds are running; rounds wait a short moment between each so units can be seen moving. The mode panel shows a one-time hint explaining the three modes, and switching from Selective to Manual asks first when areas are on. Era stamps, army alerts and event notices are unchanged.

## The 2D interface is gone
The game has one interface: the 3D map with the dark HUD. Removed: the "3D map" switch (More → Settings, the start screen's Options, the old pop-up menu), the setting `setting_3d_map`, the light 2D layout of the game screen (top resource row, turn panel, side lists, bottom action bar, "Current player" button) and the screens only it used (`DiplomacyScreen`, `ResearchScreen`, `ResourcePanel`, `TurnInfoPanel`, `SaveLoadDialog`). Dialogs, research, diplomacy, save & load and game over all open in their 3D versions. The flat `GameMap` widget has since been removed too: the 3D map is built from a `MapDescription`, and on a device that cannot draw it a short message says so. The 3D view itself is unchanged (a started game opens at the camera and zoom it always had). Older notes in this file that talk about the 2D layout describe the time before this change.

## Combat stance "AI defends" and saving up

Design: three variants were drawn for each topic, variant C was chosen for both. App and engine; opponents play as before.

- **Combat stance** (Autopilot → Combat AI): "Who commands your troops?" **Me** / **AI defends** / **AI attacks too** (`CombatStance`, `widgets/combat_autopilot_sheet.dart`). "AI defends" is the Hard combat logic with `defendOnly`: it fights what threatens the empire, sends units abroad home and attacks no cities or buildings outside the player's land. A lost city is not retaken, and the round report says so. Details: `docs/combat-autopilot.md`.
- **Save up** (Autopilot → "Who gets the money first"): each area that spends money (workers, research, architects, training, upgrades) has a switch, off by default. A saving area keeps the price of its **next** purchase from the areas below it in the order; they spend what is left. An area with its own reserve (architects, training, upgrades) keeps enough for that reserve too, or it could never buy; the line says "incl. its 25 % reserve". Under the row a line says what is held and how far it is ("Held for Mathematics · Wood 54/80"), or why nothing is. Only the autopilot is held back, never the player's own clicks and orders. Repairs cost nothing and have no switch. "Stop all" holds nothing; an area that is off holds nothing and keeps its switch.
- How it works: `services/autopilot/savings.dart` adds up the next purchases (`savingTarget` of each runner) of the saving areas ranked above; each runner takes that off the store it may spend from. `HubSettings.saving` is saved with the other hub settings (old saves: none).
- A building the autopilot's worker or architect is about to put up waits when the money is saved up above, and the unit says so instead of naming a missing resource.


## Settler autopilot

App and engine; the computer opponents play as before.

- **Autopilot → Settlers** (`AutopilotArea.settlers`, `widgets/settler_autopilot_sheet.dart`): a switch, **off by default** (per player), only in Selective and not while "Stop all". On: at the start of the player's turn every free settler walks toward good land and founds a city there; switched on mid-turn, the free settlers that have not moved yet start at once. Founding costs nothing (only training the settler does), so the area takes no part in the money order.
- **The player's settlers stay theirs.** A settler the player moves (while the autopilot is on) or gives an order to ("Send to…", explore) is left alone, also after it has arrived, until the player taps **Let it settle**. **Take over** (window, or on the selected settler) does the same without moving it.
- **Site and way** are the computer players' own (`ExpansionModule`, through `agents/settler_pilot.dart`): no site on another player's land, the usual distances, two settlers never for the same land, only what the player has seen (fog of war). On top of that (only here) no site and no step within reach of an enemy at war or its towers: the settler waits and the round report lists it under "Needs you".
- **What the player sees:** a line per settler in the round report (on the way, founded, waiting, no site), the state on the selected settler, a flag at every goal on the map and the way of the selected settler, and in the window **Show on map**.
- **Never stuck** (only on this path): a way longer than twice the distance plus 10 is not chosen (the nearest sites are searched then), and one that grows past that by more than 10 tiles on the road (a border closed) is given up; a founding the game refuses (something unseen) gives that land up; after 3 rounds behind a standing enemy the settler looks elsewhere for 12 rounds. The distances shown are the length of the way. The computer player's moves in Full mode do not count as the player's.
- Saved with the game (`settlers` in the areas' save: switch, settlers by hand, goals).
- Not done: settlers do not take ships to land over the water (the computer players' sea lift is not used); a settler that already stands in an enemy's reach waits, it does not flee.

## Rally point

New units of a training building (city centre, barracks, fortress, harbour) walk to a point the player set and wait there.
App only (`services/rally`, the order runner, `widgets/rally_ui.dart`); the engine and the computer players are unchanged.
See [docs/rally-point.md](docs/rally-point.md). Left for later: following a troop, a point for aircraft.
