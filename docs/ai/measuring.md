# Measuring computer players

## Tools (`packages/game_core/tool/`)

| Tool | Use |
|---|---|
| `acceptance_sim.dart` | plays whole games and writes one JSON line per game (winners, out, cities, army, wars...) |
| `acceptance.sh` | the usual set in parallel: one level against the usual opponents, radii, with and without fog |
| `acceptance_report.dart` | sums the lines up |
| `baseline.sh` | shared null games (seeds 40001-40008); outdated whenever rules change, replay instead |
| `tournament.dart` | `--swap --shard --jsonl`, mirrored match-ups |
| `speedup_check.sh`, `determinism_check.dart` | the same arguments must play the same games |
| `overseas_sim.dart`, `airborne_sim.dart`, `fort_sim.dart`, `tower_scenario.dart` | scenario tests: water, air, a passive fortress, towers |

Compile once (`dart compile exe tool/acceptance_sim.dart -o <bin>`) and run the binary; it starts faster
than `dart run` and several copies can run side by side.

## acceptance_sim flags

`--games --seed --players --turns --radius --distance --modes off,on --levels a,b,c --shard i/n --out file`
`--trial slots --only names --off names` (improvements on trial), `--events off|rare|normal|wild`,
`--sky ...` (meteors), `--layout ring|damring --island --inner --water` (water between players),
`--boost slots`, `--rich slots`, `--seesall slots`, `--trace N`.

`--price-ranked 1,3`: these slots train by price also when rich (without richArmy), old against new in one game.

A level may name a style after a colon: `mediumEnhanced:turtle`. `hard` is the network.
`--levels` names the level per slot (the last repeats). `--modes on` is fog of war.
`--out` writes only when the process ends. A null run with `--trial x --only none` equals a plain run
except for the label.

## Protocol that worked

1. **Screen** short: fog on, 500 rounds, 16 paired games against a null run. Drop at once if clearly bad.
2. **Confirm**: 1000 rounds, fog, at least 40 paired games, against the network and in the mirror
   (very hard against itself). Stop early when |effect| > 2.5 standard errors.
3. **Merge** only for a clear gain (> 2 SE) with fog not worse and wins/outs not worse.
4. Test a new part also against the styles (rusher, turtle, sky and sea), not only against a balanced opponent.

Pair the games: same seeds, mirrored seats (the seat effect is large). One 1000-round game of 4 players
takes about 6 minutes on one core; 6 players take longer.

## Traps

- 250 rounds overstates a head start (very hard against hard: 70.5 % at 250, 62.5 % at 1000). Judge at 1000.
- In fog about a quarter of the games end early (round 110-250) by a three-player alliance and play
  identically in both arms; only the long games carry information.
- A bigger army is not automatically better.
- Start long runs as background jobs of the tool; a plain `nohup ... &` inside one shell call died silently.
- Do not stop a running measurement because main moved, unless the rule change touches the topic.
- Shared null games go stale after every rule change; replay the null games with the same binary.
- Use real numbers from `--trace` and the JSON lines before building: count how often the situation occurs.
