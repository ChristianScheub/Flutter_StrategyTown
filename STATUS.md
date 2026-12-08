# Status: further AI speed-ups (branch claude/hopeful-darwin-dp9don)

## Rules
- Results must stay byte-identical: tool/determinism_check.dart against main, 15 extra games, Hard-level games, `dart test`.
- A `perf:` pull request with the label `speedup` is opened only once the branch is about 40 % faster than the current main.

## Merged
- #22: about 25 % less AI time (AiView parts per list, enclosure check after a short search,
  threats without sight test, elimination check per list, blocking units kept, move/building look-ups).

## On this branch since #22
1. AiView: owners and parts taken over from the list a command changed (about 3-5 %).

## Measurements against main ecdbcb77
| run | main | branch |
|---|---|---|
| determinism 3p (seeds 7,11,52) | 7.4 s | 7.1 s |
| determinism 4p | 9.1 s | 8.7 s |

## Findings
- Training-like games (3 players, medium distance, 500 rounds, Hard level) take about 127 s of AI
  time per game (seed 1); military 71 %, aircraft 15 %. These are the next targets.

## Next
Profile the 500-round game: military module (attack/defend), aircraft staging, path searches,
command execution (unit look-ups, cargo clean-up), FrontBuilder what-if searches.
