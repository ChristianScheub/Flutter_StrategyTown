# Status: further AI speed-ups (branch claude/hopeful-darwin-dp9don)

## Rules
- Results stay byte-identical: tool/determinism_check.dart against main, 15 extra games,
  Hard-level games, the CI guard's game sets (tool/speedup_check.sh), `dart test`.
- A `perf:` pull request with the label `speedup` is opened once the branch is clearly
  faster than the current main.

## Merged
- #22: about 25 % less AI time.
- #25: about 40-47 % less AI time.

## On this branch (against main c5c8b18d)
1. Combat: the unit lists of an attack and a hit copied once.
2. UnitSpecs by index; path contexts keep the kind of their unit.
3. PathFinder: what-if worlds (one wall more) reuse the context of the real world.
4. AiView: sort keys of the front and economy cities worked out once per sort.
5. CombatRules: blocking unit look-up as a plain loop; fighter owners carried over.
6. FrontBuilder: way lengths of what-if walls kept while the world is the same.
7. GameState: owners of a city or settler kept per list for the homeless check.
8. AiView: threats and enemies in sight carried over after hits.
9. DiplomacyModule: strengths summed once per unit list.
10. HealingRules: rates per owner, only for hurt units.
11. GameRng: ids written from a hex table (same ids).
12. Unit lists note the entries a move or a hit replaced: the kept answers for the last
    list only look at those entries.

## Measurements (AOT, main and branch side by side)
| run | main | branch |
|---|---|---|
| guard set a (seeds 21,33,64; 2/3/4 players; 250 rounds; medium; with Hard) | 146.2 s | 93.1 s (-36 %) |
| guard set b (seeds 5,13; 3/4 players; 300 rounds; far; with Hard) | 101.0 s | 56.9 s (-44 %) |
| quick (seeds 64,21; 4 players; 250 rounds) | 47.1 s | 29.2 s (-38 %) |

## Next
Attack moves (step to attack, path searches), training wish list, economy turns, the
plan's threat model, the breach search.
