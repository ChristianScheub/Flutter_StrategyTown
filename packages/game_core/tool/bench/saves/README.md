# Fixed saves of the benchmark

States of one 4-player game (seed 7, start distance medium, levels medium,
medium, hard (Adaptive AI), medium), so the engine is measured on the same
data whatever the computer players do today.

| file | round | made with |
|---|---|---|
| `mid_r125.json.gz` | 125 | `dart run tool/ai_duel.dart --seed 7 --players 4 --distance medium --levels medium,medium,hard,medium --turns 125 --every 500 --save-at 125 --save mid.json` |
| `late_r300.json.gz` | 300 | the same with `--turns 300 --save-at 300` |

Then `gzip -9n`. They are inputs, not results: do not regenerate them when
the AI changes (a regenerated file is a different benchmark, give it a new
name and a new scenario). `tool/saves/air_demo.json` and `tool/overseas_demo.json`
are used by the behaviour lock for the air and sea code.
