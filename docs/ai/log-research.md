# Research log

Share of cities, wins and players out, paired against a null run on the same seeds. SE = standard error.
Fog on. Kept short; numbers only where a decision rests on them.

| Lever | Test | Result (diff, SE) | Decision |
|---|---|---|---|
| More universities per city (3 + cities, 3 to 9, instead of 2 + cities/2, 2 to 6) | 500 rounds, fog, paired, seeds 1-2, radii 40/70, 28 games | wins +0.000 (0.000), out +0.036 (0.036, z +1.0), cities +2.3 (3.3, z +0.7) | neutral, under 2 SE: no 1000-round run, not merged |
| Several architects build the research buildings in parallel | 1000 rounds, fog, 45 pairs | wins +0.022 (0.039), out +0.067 (0.121), cities -2.6 (4.2) | neutral, not merged; the 500-round screen (+0.07 / +0.14 / +3.8) did not hold |
| Era VI ranking (the ten technologies of stage 3 at the end of `ResearchModule.priority`: the economy first, `computers` before all) with base costs of 14 / 12 / 11 for a plain technology (about a twentieth of the first design; a technology costs about half of one of era V) | 10 seeded three-player games from `--start-era 5` (Hard, Medium, Easy), 220 rounds, `tool/ai_duel.dart`; `docs/concept/arsenal/analysis/era-six-pace-stage-3.md` | 17 of 20 Hard and Medium players complete 3 era VI technologies within 60 rounds of reaching era VI (at a cost like era V's, base 28 / 24 / 22: 7 of 20); the first player opens era VI in rounds 76 to 110 (1 of 10 games by round 80) | kept; the 80 rounds of the first proposal became 120 (D-45), the base costs D-46 |
| Fortification mastery counts towers double (tower worth 30 to 60; was trial fortmast) | 500 rounds, fog, paired, seeds 1-2, 28 games: cities +6.1 (4.2, z +1.5). Then 1000 rounds, fog, radius 40, 4 players, 40 games, trial seats against the same level in the same games: cities +4.12 (1.75, z +2.36), out -0.05 (0.05), players out 5 vs 9, winners 19 vs 16 | cities clearly better, wins and out not worse | merged, on for every level that researches |
| Capital upgrades at two thirds of the store thresholds (600 wood, 600 stone, 250 food instead of 900/900/400; trial citytime) | 500 rounds, fog, paired, seeds 1-2, radii 40/70, 28 games | wins 0.000 (0.051), out -0.036 (0.141, z -0.3), cities +0.5 (4.8, z +0.1) | neutral, under 2 SE: no 1000-round run, not merged, trial stays off |

Open: nothing. All three research levers (universities, fortification mastery, upgrade timing) came out neutral.
