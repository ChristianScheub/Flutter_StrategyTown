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

The stealth save of the arsenal concept (stage 2, N-02b) is not a game of its own: it is `mid_r125` with eight submarines and four destroyers of two players (the only ones that have water near their cities; the games of the benchmark never build a harbour), made by `dart run tool/bench/make_stealth_save.dart` (deterministic):

| file | round | made with |
|---|---|---|
| `stealth_r125.json.gz` | 125 | `dart run tool/bench/make_stealth_save.dart` (from `mid_r125.json.gz`: 4 submarines and 2 destroyers on the water nearest to the cities of `ai_player_1` and of `ai_player_2`, `submarines` and `sonar` for both, the two at war) |

For the two stage 5 measurements use `dart tool/bench/make_stealth_air_save.dart`. The output `stealth_air_r125.json.gz` starts with the same midgame save. It gives each of two players a supported wing of one stealth fighter, one stealth bomber and one AWACS. This is a fixed workload, independent of AI recruitment.
