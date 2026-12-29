# Measuring the computer players

Tools to play many games between computer players and to sum them up.

| File | What it does |
|---|---|
| `tournament.dart` | plays games between any players, prints and records (`--jsonl`) what came out |
| `player_spec.dart` | how a player is written: `name[@style][~noise][+head][^arsenal]` |
| `baseline_plan.dart` | the games of the baseline measurement of the Adaptive AI, and the scoring |
| `baseline.dart` | plays that plan, several games at a time, and goes on where it was stopped |
| `early_call.dart` | when a game counts as decided before the last city falls |
| `baseline_report.dart` | sums a run up: per opponent, against plain Hard on the same maps, by water |
| `start_era.dart` | `--start-era N` and `--tech ids` of `tournament.dart`, `ai_duel.dart` and `determinism_check.dart`: every player starts with the technologies of era N (`EraPresets.techsFor`) and/or those technologies and what they require, seeded again every round, and research goes on |
| `record_fixture.dart` | the replay fixture of stage 1 (`test/fixtures/stage1_replay.jsonl`): records a seeded game of computer players with `GameRecorder` (`--seed 3 --players 3 --turns 60 --levels medium,hardRules,mediumEnhanced`), writes it with a final line that holds the checksum of the last state, and replays it at once; `--check` only replays. `test/replay_fixture_test.dart` does the same in the suite: a change that makes it fail records the fixture again and says why |
| `ai_units.dart --mix` | the unit mix of the AI by role (20 games of 150 turns per level) and its comparison with the stored mix `docs/concept/arsenal/analysis/ai-unit-mix-base.json` (arsenal concept 6.5) |
| `cyber_window.dart` | the hack of the arsenal concept (stage 4): from seeded games saved at several rounds it plays the ten rounds of a hack twice with the computer players off, unhacked and hacked, and asserts that the research ticks of every university are 70 % (drag 300) and 85 % (with `cryptography`) within one tick; it also prints the finished technologies, the state "hacked again at every cooldown" for researches of 14, 16 and 18 rounds and the price of a hack against the hacker's income |
| `counter_matrix.dart` | the balance tool of the arsenal concept: the list of the armed unit types with their prices now, the engagement and reach passes from stage 1 on |
| `europe_prof.dart` | where the time of a round of Europe 2020 goes when the computer plays the human's side (the autopilot's full mode): the human's side, each computer country, the end of the round, the printing of the logs, in rounds from the start or after `-DWARMUP=N` rounds; compile-time settings (`-DROUNDS`, `-DLEVEL`, `-DFOG`, `-DEVENTLOG`, `-DVERBOSE`, `-DSECTIONS`), no `dart:io`, so it also compiles to JavaScript for `node --cpu-prof`; the figures are in `docs/performance/europe-2020-round-time.md` |
| `replay_prof.dart` | what carrying out the commands costs without any deciding: records the commands of late rounds (`-DWARMUP`, `-DROUNDS`), applies them again `-DREPEAT` times, prints the time per command type and checks the round checksums. Nothing is cached from deciding, so moves cost more here than in the live game; profile the live game too before trusting a saving |
| `bench/` | the benchmark and the behaviour lock; its work counters and the fixed calls (`calls-mid`, `calls-late`) are the performance gate of the arsenal concept (`bench/README.md`) |

## Baseline measurement

The Adaptive AI (`hard`) against a set of opponents. Each game is also played by
`hardRules` (the same brain without the network) on the same map, seat and
opponents, so the difference is what the network adds.

| Block | Opponents | Games per subject in a round of 100 |
|---|---|---|
| A | Hard with a fixed play style, all six styles | 600 |
| B | erratic Hard with a changing play style and noise 0.5 to 1.5 | 100 |
| C | Hard (network only: Hard against itself says nothing) | 200 |
| D | Very hard | 100 |
| E | Medium | 100 |
| F | three and four players, opponents with play styles | 200 |

Fog of war is on, random events off, maps of the current
generator, start distance near, medium and far in turn,
at most 2000 rounds (many games run long); an open game counts by the standing at the end.

A game is ended early when a side has held 80 % of the cities and of the army
strength for 150 rounds, from round 400 on (`early_call.dart`). Every tenth game
is played to the end instead, and the report says how often the called side
really won.

```
dart compile exe tool/tournament.dart -o /tmp/tournament
dart run tool/baseline.dart --binary /tmp/tournament --out <dir> --workers 6
dart run tool/baseline_report.dart <dir>
```

More games later: `--from 100 --to 200` (only new games are added).

Build the binary once and keep it for the whole measurement: all games of a
comparison must play the same code.

## Not slower

`speedup_check.sh` has two modes. Without options it checks a speed-up (identical games, the test suite, the time saved:
what `speedup-guard.yml` runs). For work that must not become slower, above all the rebuild of the central AI (N-04 of
[its concept](../../../docs/concept/central_ai/ConceptCentralAi.md)):

```
bash tool/speedup_check.sh --no-slower 15 [head] [base]      (defaults: HEAD, origin/main)
```

- It compares commits, not the working tree (for something not committed yet: `git stash create` gives a commit of it).
- It plays 9 fixed games (2 to 4 players, 250 turns, Medium, the Adaptive AI, Easy, Very easy) three times on each side, base
  and head in turn, about 3 minutes with compiling. Run nothing else meanwhile.
- It compares the time per round played of the best of three runs, so games that differ do not pass for a faster game.
  That they differ is reported and is no failure here.
- On a 4-core cloud machine the same code on both sides came out at -1.4 and +1.4 %, single runs up to 8 % apart; a
  built-in wait of a quarter of each computer turn came out at +20.7 % (red).
