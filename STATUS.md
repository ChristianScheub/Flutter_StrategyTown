# Status: speed-military

Goal: faster rule-based AI turns (military code first) with identical game results.

## Stage
Optimising (profiling with VM CPU samples + AOT Stopwatch counters). All commits so far keep
the determinism check IDENTICAL to the baseline below and `dart test` green (210 tests).

## Done (commits on this branch)
1. TileMap: integer-keyed tile look-up (was a "x,y" string per call).
2. AiView.threatsNear: distance per threat computed once (not per sort comparison), stacked positions skipped.
3. PathFinder: reach searches remembered within an AI turn while the blocking sets are unchanged.
4. PathFinder: walled-in targets proven unreachable by a small flood fill (exact), cached per context.
5. Position: direct == / hashCode with the identical Equatable hash value.
6. GameEventLog: describe changes by comparing only changed entries.
7. AiView.findBreach: integer keys + per-tile cost cache; exact unreachability proof (flood) before the 40000-node search.
8. AiView: grid lookup for vision / threat anchors.
9. PathFinder: small enclosure check (128 tiles) before every search in an AI turn.
10. Diplomacy.key cached per pair; path memo with record keys; AiView owners per list cached.

## Determinism-check wall time (AOT, 3 processes in parallel, 4 cores)
| players | baseline | now |
|---|---|---|
| 2 | 8.5 s | 1.8 s |
| 3 | 41.8 s | 11.3 s |
| 4 | 63.0 s | 13.4 s |

## Committed
- `packages/game_core/tool/determinism_check.dart`: plays seeds 7, 11, 52 with 2, 3 and 4
  players (150 rounds, levels medium,easy,veryEasy, distance near) and prints winner, final
  turn, final state checksum and a checksum over every round.

## Baseline (main, fc3f956e)
```
players 2 seed 7: winner ai_player_1, turn 59, final 3095928497, rounds 350382234, ids 3252
players 2 seed 11: winner ai_player_1, turn 99, final 443314967, rounds 3253336167, ids 30332
players 2 seed 52: winner ai_player_1, turn 66, final 526749345, rounds 1545205340, ids 8300
players 3 seed 7: winner ai_player_1, turn 130, final 944374548, rounds 4057249041, ids 41990
players 3 seed 11: winner none, turn 151, final 1650386485, rounds 1301870243, ids 62963
players 3 seed 52: winner ai_player_1, turn 109, final 73316223, rounds 724140406, ids 44024
players 4 seed 7: winner ai_player_1, turn 130, final 1292390545, rounds 3276987264, ids 60158
players 4 seed 11: winner ai_player_1, turn 104, final 547466010, rounds 187722036, ids 27783
players 4 seed 52: winner ai_player_1+ai_player_2, turn 125, final 2585053981, rounds 184913249, ids 59129
```
Wall time (AOT, 4 cores, one process per player count): 2p 8.5 s, 3p 41.8 s, 4p 63.0 s.

Tournament seed 7, 4 players, 120 turns: round median 55-79 ms, p90 ~420 ms; military ~45 % of AI time.

## Open problems
None yet.

## Next
Command execution (moveUnit look-ups), threatsNear per defending unit, FrontBuilder, stepToAttack.
