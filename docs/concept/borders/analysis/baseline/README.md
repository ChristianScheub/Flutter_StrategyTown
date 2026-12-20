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

| Set | Standing (mean +- standard error) | Best standing in |
|---|---|---|
| `hardRules` against `medium` | hardRules +0.192 +- 0.032, medium -0.192 +- 0.022 | hardRules 59 of 60 games |
| `medium` against `easy` | medium +0.176 +- 0.023, easy -0.176 +- 0.017 | medium 58 of 60 games |
| `medium` mirror (seat bias) | medium +0.000 +- 0.011 | n/a |

No agent errors in any game. Rounds per game: 263, 286 and 295 on average. Europe: 36 players, 303 cities at round 51, 304 at
round 101, 2,800 and 3,594 buildings, a round took 203 ms and 568 ms (a compiled binary; timings vary by machine).

## The noise band

The games are deterministic per seed, so two runs of the same code give identical lines: there is no run-to-run noise. The only
noise is the sample of 60 seeds. A change of a rule is therefore compared **game by game on the same seeds**
(`compare.py` pairs them): per level the mean difference of the standing (head minus base) and its standard error.

- A difference beyond **two standard errors** counts as a change of strength; anything inside is noise of the sample.
- A rule PR passes the duels when no level moves beyond two standard errors **against the intended direction** (the stronger
  level of a set must stay the stronger one, the mirror stays at 0), the agent errors stay at 0, and the rounds per game stay
  comparable (+-10 %).
- Rule PRs change the game on purpose (borders), so a shift of the standing of both levels together is expected and is read
  together with the gap between the two levels: the gap is what measures the strength of the play.
- Preparation and display PRs must reproduce the determinism lines **byte for byte**.
