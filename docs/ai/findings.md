# Findings

Percent values are the share of cities (or of games won) of the player or level under test.
SE = standard error. All fog, 1000 rounds unless noted.

## Merged (in main)

| Change | Evidence |
|---|---|
| The hunt over water makes the research steps to a transport boat urgent (seaChain: sawmilling, seafaring, forestry, shipbuilding; the last two once era III opens them; before only `fishing`, so the boats waited for the ordinary order). Helps without fog only | `overseas_sim --scenario sea --level hardRules --peace --modes off`, 600 rounds, 40 paired seeds: first landing 33 +/- 11 rounds earlier (median 174 to 144), city taken 49 +/- 17 rounds earlier (27 to 30 of 40). At war from the start, fog off: 10 +/- 12 and 24 +/- 17 earlier. **With fog, 40 paired seeds: no measurable change** (landing +0.1 +/- 0.1, city -0.8 +/- 0.9; the island is first seen around round 218). 4 player ring map with one island, fog on, 40 paired seeds: wins 41 : 41 |
| With fog of war the search over water walks and sails at the same time (seaScout), Hard and up: a walker looks at the land in sight of my shore while a boat is prepared for the land beyond, the boat keeps to the nearest such land, a bridge is built for it only near home, the search starts at round 60 (not 120), a boat's goal is given up after 120 rounds and the research side leaves the hunt its architect (that last part also without fog). Before, one walker crossed the continent from place to place and no harbour or boat was started until none was left | `overseas_sim --scenario sea --modes on`, 800 rounds, 79 paired seeds, `--off seaScout`: rival first seen median 214 to 97 (`--level veryHard`, the Hard profile) and 205 to 95 (`--level mediumEnhanced`, menu Very hard), no seed later by more than 50 rounds; city taken median 328 to 176 and 359 to 169, but 11 and 10 seeds take it over 50 rounds later or not at all. Old against new in the same game, fog, 1000 rounds, 40 mirrored pairs a row: wins new : old Hard 69 : 58 (normal map, z +2.3), 37 : 45 (island map, z -1.0), Very hard 48 : 39 (island map, z +1.3); cities and army shares 48 to 50 %. **Medium was worse on the island map with an earlier version (wins 38 : 57, z -2.5)** and no different on the normal one (50 : 46), Easy was worse in a shorter run: both play as before |
| In the last era a player that plays to win starts technologies instead of mastery (raceFocus): it wins more | old against new in the same game (`acceptance_sim --without slots --parts raceFocus`), Hard, 4 players, fog, 1000 rounds, 40 paired seeds: wins 88 : 69 (+0.47 +/- 0.13 per pair), city share 50.3 +/- 0.4 %, army share 49.0 +/- 0.7 %, out 35 : 34 |
| Rich players that play to win pick the strongest unit, not the cheapest for its strength (richArmy): late armies larger; wins, cities and players out not measurably different | old against new in the same game (`acceptance_sim --price-ranked`), Hard, 4 players, fog, 1000 rounds, 40 paired seeds: army share 55.3 +/- 1.5 % (mean 41205 against 31088), city share 49.1 +/- 0.8 %, wins 66 : 57 (+0.23 +/- 0.15 per pair), out 36 : 36. Very hard against Hard with it on, 40 paired seeds: Very hard leads, wins 73 : 44, city share 56.6 +/- 1.7 %, out 15 : 45 |
| Coast tools, event cost tool, airborne fixes (reach campaign), deals with deep diplomacy | airborne PR first hurt against the network (fog 9.9 % vs 53.9 %) until the step was kept on a failed path; fixed |
| Pickets and garrison at war | +1.7 +/- 2.0 points at 1000 rounds, no degradation |
| Mastery by line strength | measured with the research work |
| Speed work | simulation about 55 %, 16 % and 4 % faster; determinism checked |
| Level ladder (one brain, dials) | see levels-and-styles.md |
| Hunt overseas (harbour, dam, galleons), default on | all levels |
| Answers to random events (8 parts: plague, drought, harvest, find, sword, flood, meteor, fog) | mirror -8 points (z -1.1), against hard +14.5 (z +1.4), wild events, 4 seeds |
| Settle across water (dam for narrow, harbour and boat for wide water) | ring map with water 20: 32 against 21 cities in one seed, 31 against 31 in the other; normal games unchanged |
| More towers in threatened front cities (3 strongest threatened get 3, others 1) | fog against the network +7.7 +/- 4.0 (screen) and +3.2 +/- 4.4 (new seeds), mirror +0.5 +/- 0.7 |
| A turtle walls itself in on every level (inner ring, towers, outer ring, limited by reserves) | tests; fixed turtle on any level |
| Sky and sea uses ships, aircraft, crossings and water settling earlier and stronger, more bombers | tests; neutral dials give the old values |

## Measured and dropped

| Idea | Result |
|---|---|
| Speed: a shut-in army looks for its way out only every 4th round, the wall to break is kept 8 rounds (no fog) | not weaker in wins (Hard 99 : 96, Very hard 102 : 104), but only 1.8 % of a late round shows directly, and a shut-in army can lose its request for passage altogether: the request and the own trade offers share one cooldown, so a trade offer takes the slot in the other rounds |
| Speed: the war target of the diplomacy only every 4th round | saved most (diplomacy and planning -22 %), not wanted: the computer is to keep considering a war; under fog of war it also played worse |
| A rich Hard builds a university in every city (up to 14) | 40 paired seeds: wins 87 : 74 (+0.33 +/- 0.17), not clear, and in 3 player games conquests come later (two tests that expect a winner in 250 rounds fail) |
| Hack the player whose victory research is running, also at peace | 24 paired seeds: every game identical, it never fired |
| Spare libraries (2 to 3) in other cities, built right after the first (losing the last library wipes all research, which happens to some player in most 4 player games) | 40 paired seeds: wins 59 : 72 (-0.33 +/- 0.21), players out 40 : 26 |
| The same, built last and only from 20000 food | 40 paired seeds: wins 63 : 60 (+0.07 +/- 0.17) |
| A racing player buys mastery again when it can pay no open technology and saves for no victory research | 40 paired seeds: wins 77 : 73 (+0.10 +/- 0.15) |
| Great library before the granary in the research race | 40 paired seeds: wins 65 : 63 (+0.05 +/- 0.16) |
| Guarding the university that runs the victory research: not tried, it is rarely lost | 32 games: about 5 of 60 started victory researches lost, 3 of them in one game |
| A rich Hard grows further cities to level 5 for more landmarks, great library first | 16 games, 6 players: wins 8 : 9, city share 51.1 +/- 1.9 % |
| Two or three settlers at once from 600 food in store | 16 games, 6 players: wins 9 : 8, city share 50.5 +/- 2.7 % |
| Focus bundle in combat | -1.1 +/- 1.9, fog -1.4 |
| "compact" army | clearly worse |
| net caution, bigger net army | neutral or worse |
| Research: catch-up, era order, era gap, libraries | no gain |
| Research: more universities per city (3 + cities) | wins 0.000, out +0.036 +/- 0.036, cities +2.3 +/- 3.3 (28 games, 500 rounds) |
| Research: several architects in parallel | wins +0.022 +/- 0.039, out +0.067 +/- 0.121, cities -2.6 +/- 4.2 (45 games) |
| Reserve at the front (spread units so no front city is thin) | -1.9 +/- 1.3 |
| Half of the front garrison in the best tower | +0.4 +/- 0.4 |
| Secure a conquered city at once | -0.5 +/- 0.9 |
| Upgrade front towers instead of building new ones (up to 5 % of stores) | -1.2 +/- 3.9 |
| Retreat fighters below 50 % health instead of 35 % | against the network -8.4 +/- 5.0; styles neutral (+2.0 +/- 1.8, +1.7 +/- 2.1) |
| Siege size: count only towers near the target, spread the siege | all +0.7 +/- 1.3; fog -0.5 +/- 1.6; against the network -2.7 +/- 2.0; no fog +4.4 +/- 1.3 |
| Retake a lost city at once | the lost city stays empty and falls again: same cause as "secure at once" |
| Level lever: coordination full against gathered | 52 % (not measurable) |
| Level lever: tactics full against standard | 50.5 % (not measurable) |
| Medium with ambition 0.8 | beats hard (hard 41.5 %); rejected |

Real levers of the levels are the ambition packages and the head start.
