# Browser benchmark

Measures the release web build with a big game loaded (Playwright + Chrome
DevTools profiler). Numbers: frame gaps (p50/p95/max), long tasks, and "app CPU"
(profile time minus idle and image read-back, which software GL inflates).

1. Make a big game: `cd packages/game_core && dart run tool/ai_duel.dart --seed 7
   --players 4 --distance medium --levels medium,medium,hard,medium --turns 125
   --every 125 --save-at 125 --save big.json`; turn one AI into the human
   player (`human_player_1`) in the JSON.
2. `cd flutter_app && flutter build web --release --source-maps --no-web-resources-cdn`
   and serve `build/web` on port 8765.
3. `node tool/web_bench/bench.js --only idle,select,endturn1 --out result.json`
   (edit `load.js`-style save injection in `harness.js` for the save path).

Engine only: `dart run packages/game_core/tool/perf_bench.dart big.json`.
