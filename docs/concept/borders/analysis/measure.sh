#!/usr/bin/env bash
# Measures the computer players and the determinism of the code in this checkout, for the border work
# (docs/concept/borders/ConceptBorder.md, section 16.4). It changes nothing in the repository.
#
#   bash docs/concept/borders/analysis/measure.sh <out-dir> [games-per-set]
#
# It compiles three tools of packages/game_core/tool, plays three fixed sets of AI games (fog of war and
# deep diplomacy on, 300 rounds, the same seeds every time), prints the determinism lines and the timing of
# the Europe scenario, and sums the games up with summarize.py. Run it on the base and on the head of a
# change and compare the two runs with compare.py (the same seeds are paired, see its header for the rules).
set -euo pipefail
[ $# -ge 1 ] || { echo "usage: measure.sh <out-dir> [games-per-set]" >&2; exit 2; }
mkdir -p "$1"
OUT=$(cd "$1" && pwd)
GAMES=${2:-60}
HERE=$(cd "$(dirname "$0")" && pwd)
CORE=$(cd "$HERE/../../../../packages/game_core" && pwd)
cd "$CORE"
# --enforce-lockfile: this script must not rewrite the tracked pubspec.lock.
dart pub get --enforce-lockfile >/dev/null
for t in tournament europe_sim determinism_check; do dart compile exe "tool/$t.dart" -o "$OUT/$t" >/dev/null; done
rm -f "$OUT"/set_*.jsonl   # the tournament appends to its --jsonl file

# Three fixed sets: a stronger level against a weaker one, a mirror (seat bias), and the middle level against the weakest.
common=(--fog --deep --turns 300 --distance medium --swap --quiet --players 3)
pids=()
"$OUT/tournament" --games "$GAMES" --seed 1   --levels hardRules,medium "${common[@]}" --jsonl "$OUT/set_hardRules_vs_medium.jsonl" >"$OUT/set_hardRules_vs_medium.log" 2>&1 & pids+=($!)
"$OUT/tournament" --games "$GAMES" --seed 101 --levels medium,easy      "${common[@]}" --jsonl "$OUT/set_medium_vs_easy.jsonl"      >"$OUT/set_medium_vs_easy.log" 2>&1 & pids+=($!)
"$OUT/tournament" --games "$GAMES" --seed 201 --levels medium           "${common[@]}" --jsonl "$OUT/set_medium_mirror.jsonl"       >"$OUT/set_medium_mirror.log" 2>&1 & pids+=($!)
for pid in "${pids[@]}"; do wait "$pid"; done   # a bare `wait` would hide a failed tournament

# The determinism lines (the sets of tool/determinism_base_vs_head.sh): one line per game.
{
  "$OUT/determinism_check"
  "$OUT/determinism_check" --classic --seeds 5,21 --players 2,3 --turns 120
  "$OUT/determinism_check" --seeds 9,33 --players 3,4 --turns 120 --distance far --fog --events normal --sky rare --levels hard,medium,easy,veryEasy
} 2>&1 | grep -E '^players ' | sed -E 's/ *\([0-9]+ ms\)$//' >"$OUT/determinism_lines.txt"
[ -s "$OUT/determinism_lines.txt" ] || { echo "no determinism lines" >&2; exit 1; }

# The Europe scenario: time of a round and the state of the world.
"$OUT/europe_sim" --seed 1 --rounds 100 --level easy --every 50 2>&1 | grep -v '^🚀' >"$OUT/europe_sim.txt"

python3 "$HERE/summarize.py" "$OUT" | tee "$OUT/summary.txt"
