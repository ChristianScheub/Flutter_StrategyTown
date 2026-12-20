# Baseline of the computer players before the border work (PR 0)

Measured on `main` at the merge of the borders concept (2026-12-20), before any rule change of the plan in
[`ConceptBorder.md`](../../ConceptBorder.md) section 16. Reproduce or repeat on another checkout with:

```
bash docs/concept/borders/analysis/measure.sh <out-dir> 60        # about 20 minutes on 4 cores
python3 docs/concept/borders/analysis/compare.py docs/concept/borders/analysis/baseline <out-dir>
```

## What is measured

Three fixed sets of 60 games each (fog of war and deep diplomacy on, 3 players, 300 rounds, start distance medium, every
second game with the levels in reverse order), the determinism lines of the three sets of `tool/determinism_base_vs_head.sh`,
and a run of the Europe scenario (`tool/europe_sim.dart`, seed 1, 100 rounds, level easy). The raw games are the `set_*.jsonl`
files; `summary.txt` sums them up.

| Set | Standing per game and level (mean +- standard error) | Gap |
|---|---|---|
| `hardRules` against `medium` | hardRules +0.251 +- 0.036, medium -0.180 +- 0.023 | +0.432 +- 0.056, hardRules ahead in 53 of 60 games |
| `medium` against `easy` | medium +0.217 +- 0.029, easy -0.179 +- 0.016 | +0.395 +- 0.042, medium ahead in 59 of 60 games |
| `medium` mirror (seat bias) | seat 0 +0.029 +- 0.018, seat 1 -0.054 +- 0.020, seat 2 +0.026 +- 0.018 | n/a (the standings of one game add up to 0) |

The standing is counted once per level and game (the mean of the slots of that level): the slots of one game are correlated.
No agent errors in any game. Rounds per game: 263, 286 and 295 on average. Europe: 36 players, 303 cities at round 51, 304 at
round 101, 2,800 and 3,594 buildings, a round took 203 ms and 568 ms (a compiled binary; timings vary by machine).

## The noise band

The games are deterministic per seed, so two runs of the same code give identical lines: there is no run-to-run noise. The only
noise is the sample of 60 seeds. A change of a rule is therefore compared **game by game on the same seeds**: `compare.py` pairs
them and prints per level, per gap, per seat (mirror set) and for the rounds the paired difference (head minus base) and its
standard error. Its exit code says what is flagged (the header of the script has the details):

- **1** the two runs do not hold the same sets or seeds;
- **2** the **gap** between the two levels of a set shrank by more than two standard errors, the rounds per game moved by more than
  10 %, or the head has agent errors. A move of one level alone is printed and not flagged: a border rule changes the standing of
  both levels, and the gap is what measures the strength of the play. The mirror set is read by seat (no seat may drift);
- **3** with `--strict` the determinism lines are not byte-identical. Preparation and display PRs must pass with `--strict`.
