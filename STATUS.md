# Status: speed-military

## Stage
Done. Pull request against main opened with the final report below.

## Final report
Makes the rule-based AI turn about **4.3× faster overall** (≈3.5–5.5× on 3–4 player games) without changing a single game result. Every commit keeps the determinism check byte-identical to `main` and `dart test` green.

### What changed
Only inner loops and look-ups changed. No rule, balance number or AI decision was touched, and the economy, defence, diplomacy, upgrade, training and neural code is untouched.

- **TileMap**: integer-keyed tile look-up (`getTileAt(x, y)`) instead of building an `"x,y"` string on every call.
- **Position**: direct `==` / `hashCode` that returns exactly the same hash value as Equatable (checked on 2M random positions). The generic list-based props comparison was a top profile entry.
- **PathFinder** (within one AI turn, while the blocking sets are unchanged):
  - reach searches are remembered;
  - walled-in targets are proven unreachable by a bounded flood fill. A route has to end in the target's enclosed area, so if the start doesn't touch it the answer is `null`, which A* would also return after exhausting its node budget;
  - memo keys are records instead of strings;
  - the search context and its building sets are reused after a command when buildings, diplomacy and map are unchanged;
  - the per-tile "can enter" answers are cached;
  - an int-priority binary heap with the same sift order replaces `PriorityQueue<(int, int)>`.
- **AiView**:
  - `findBreach` uses int keys, a per-tile cost cache and the same exact enclosure proof before its 40,000-node search. This search was ≈25% of AI time in 4-player games, mostly failing searches.
  - `threatsNear` computes distances once per threat instead of once per sort comparison, and is memoised per view.
  - grid buckets for vision and threat anchors;
  - eyes are de-duplicated;
  - the owner list and tower range are cached per state list.
- **MilitaryModule**: reuses the `AiView` while the game state object is unchanged (`_view()` helper; no other change in that file).
- **Smaller fixes**:
  - `GameEventLog.describeChanges` compares only changed entries;
  - `Diplomacy.key` is cached per pair;
  - `cleanedCargo` collects only the ids the cargo names;
  - `TechTree.byId` keeps an index.
- **New tool**: `tool/determinism_check.dart` prints the winner, final turn, final state checksum, a checksum over every round and the id-counter for each seed and player count.

### Measured speed-up
AOT binaries of `main` (fc3f956e) and of this branch, `tool/tournament.dart --games 1 --turns 120 --distance near --levels medium,easy,veryEasy`. AI time per part is in seconds.

| players | seed | round median ms | round p90 ms | AI total s | military | diplomacy | plan | economy | training | fleet | path search |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 2 | 7 | 2 → 2 | 18 → 12 | 0.7 → 0.3 (×2.3) | 0.34 → 0.13 | 0.18 → 0.02 | 0.01 → 0.02 | 0.10 → 0.06 | 0.04 → 0.04 | 0 → 0 | 0.4 → 0.1 |
| 2 | 11 | 4 → 3 | 153 → 29 | 4.5 → 0.9 (×5.0) | 2.79 → 0.48 | 0.32 → 0.04 | 0.85 → 0.05 | 0.23 → 0.10 | 0.23 → 0.16 | 0 → 0 | 2.3 → 0.3 |
| 2 | 52 | 2 → 2 | 51 → 23 | 1.1 → 0.5 (×2.2) | 0.55 → 0.26 | 0.01 → 0.01 | 0.25 → 0.06 | 0.18 → 0.05 | 0.08 → 0.07 | 0 → 0 | 0.5 → 0.2 |
| 3 | 7 | 48 → 20 | 258 → 51 | 10.4 → 2.7 (×3.9) | 5.72 → 1.65 | 2.18 → 0.11 | 1.04 → 0.14 | 0.42 → 0.27 | 0.42 → 0.30 | 0.42 → 0.11 | 3.2 → 0.7 |
| 3 | 11 | 8 → 8 | 159 → 45 | 7.4 → 2.1 (×3.5) | 3.18 → 0.88 | 1.41 → 0.19 | 0.89 → 0.10 | 0.44 → 0.25 | 0.44 → 0.36 | 0.81 → 0.17 | 1.9 → 0.6 |
| 3 | 52 | 9 → 6 | 226 → 62 | 7.4 → 2.2 (×3.4) | 4.00 → 1.32 | 1.18 → 0.11 | 1.18 → 0.09 | 0.37 → 0.22 | 0.37 → 0.29 | 0.15 → 0.04 | 2.2 → 0.6 |
| 4 | 7 | 44 → 21 | 309 → 66 | 13.4 → 3.1 (×4.3) | 6.16 → 1.74 | 3.48 → 0.22 | 1.47 → 0.15 | 0.80 → 0.34 | 0.54 → 0.40 | 0.54 → 0.12 | 3.7 → 0.7 |
| 4 | 11 | 54 → 9 | 294 → 53 | 10.2 → 2.0 (×5.1) | 3.77 → 1.06 | 3.37 → 0.14 | 0.71 → 0.10 | 1.73 → 0.26 | 0.31 → 0.28 | 0 → 0 | 3.6 → 0.5 |
| 4 | 52 | 151 → 11 | 416 → 82 | 19.7 → 3.6 (×5.5) | 8.87 → 2.12 | 5.32 → 0.22 | 2.76 → 0.14 | 1.38 → 0.36 | 0.59 → 0.43 | 0.59 → 0.14 | 5.4 → 0.8 |

Summed over these 9 games:

| part | before | after | speed-up |
|---|---|---|---|
| military | 35.4 s | 9.6 s | ×3.7 |
| diplomacy | 17.5 s | 1.1 s | ×16 |
| plan | 9.2 s | 0.9 s | ×11 |
| economy | 5.7 s | 1.9 s | ×3.0 |
| training | 3.0 s | 2.3 s | ×1.3 |
| fleet | 2.5 s | 0.6 s | ×4.3 |
| path search | 23.2 s | 4.5 s | ×5.2 |
| **all AI turns** | **74.8 s** | **17.4 s** | **×4.3** |

Diplomacy and plan gained most because their cost was mostly the shared breach and path searches; their own code is unchanged. Winners and wins-by-slot are the same for `main` and this branch in every configuration.

Determinism-check wall time (AOT, 150 turns, 3 seeds per player count): 2p 8.5 → 1.8 s, 3p 41.8 → 9.8 s, 4p 63.0 → 10.3 s.

### Proof of identical results
`dart run tool/determinism_check.dart --seeds 7,11,52 --players 2,3,4 --turns 150 --distance near --levels medium,easy,veryEasy` gives exactly the `main` output after every commit, including the per-round checksum and the id-generator call count:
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
15 more games were also compared against a `main` binary, and all were identical:
- seeds 1–4 with 4 players, 200 turns, medium distance;
- seeds 5, 6 and 8 with 3 players, 200 turns, far distance;
- seeds 9, 10, 12 and 13 with 2 and 5 players, 180 turns.

`dart test` in `packages/game_core`: all 210 tests pass.

### What is left
- **Engine command execution** (≈25% of the remaining AI time): commands copy and scan whole unit and building lists (O(N), ≈50 µs per command).
- **Long successful A\* searches in long or far games**, e.g. the 8,000-node what-if searches in `FrontBuilder._wallSite`. On far maps of 200 turns the total gain is about ×3 rather than ×4–5. A JPS or hierarchical search would change tie-breaking, so it would need its own exactness argument.
- **Enemy filtering and visibility per view**: still rebuilt for each new state.
- **Training and economy modules**: now ≈10–14% of the time each. They were left alone because they hold decision logic.
