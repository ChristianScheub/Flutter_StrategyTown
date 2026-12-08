# Status: further AI speed-ups (branch claude/hopeful-darwin-dp9don)

## Rules
- Results stay byte-identical: tool/determinism_check.dart against main, 15 extra games,
  Hard-level games, the CI guard's game sets (tool/speedup_check.sh), `dart test`.
- A `perf:` pull request with the label `speedup` is opened once the branch is about 40 %
  faster than the current main.

## Merged
- #22: about 25 % less AI time.

## On this branch (against main 4823c10b)
1. AiView: owners and parts taken over from the list a command changed.
2. AiView: threats, nearest-building distances and army strength kept while only fighters move.
3. ResearchRules: completed technologies looked up once per set.
4. AirModule: airfields per list of buildings, other aircraft gathered once.
5. Units by id through an index per list; cargo clean-up carried over.
6. AiView: enemies in sight worked out from the last full answer after moves.

## Measurements (AOT, base and branch side by side)
| run | main | branch |
|---|---|---|
| guard set a (seeds 21,33,64; 2/3/4 players; 250 rounds; medium; with Hard) | 257.4 s | 148.7 s (-42 %) |
| guard set b (seeds 5,13; 3/4 players; 300 rounds; far; with Hard) | 137.8 s | 102.9 s (-25 %) |
| training-like (3 players, 500 rounds, medium, Hard; seeds 1,2; before item 5/6) | 243 s | 125 s (-49 %) |

## Next
Command execution (attack: target look-up and sorting; move: blocking unit look-up), the
event log's trimming (app and tournament only), economy city sorting, path searches.
