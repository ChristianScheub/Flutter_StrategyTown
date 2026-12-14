# Games without a winner at round 1000

Raw data for the question why many long games end with no winner.

## Data

12 JSONL files, 24 games, from the airborne session (branch `claude/ai-airborne-h7`, based on
main at PR #128). Setup: 4 players, radius 40, fog, 1000 rounds, Very hard vs Hard, seats mirrored.
Files `r40_<level>[_<style>].<n>.jsonl`: one line per game with `end`, `winners`, and per slot
`cities`, `army`, `out`, `ships`, `captures`, `attacks`, `peakCities`.
These are raw runs without a null run, so they show no paired effects.

## First numbers

- 9 of 24 games ended before round 1000 (all with a winner); 15 ran to the end with none.
- Means per slot: Very hard 33.0 cities, army 32247; Very hard turtle 35.1 / 38190;
  Very hard skyAndSea 31.5 / 37446; Hard 31.9 / 22346.
- Armies are large (20-40k) and `attacks` runs in the tens of thousands per game, with few captures,
  so the stall looks like armies that fight but rarely take cities.

Questions for the analysis: which games stall, how many cities change hands in the last
300 rounds, and does a siege or finishing rule help.
