#!/bin/sh
# A/B series: one fresh Chrome per variant and repeat, idle and pan phases, results in <out>/results.jsonl.
# Usage: ab.sh <save.json> <out dir> <repeats> <secs> "<label>=<query>" ...   (query may be empty: label=)
# URL=http://localhost:8766/ selects the served build, PHASES=idle limits the phases.
# Example: ab.sh late.json out 2 12 "base=" "pr1=pixelratio=1" "nosh=fx=noshadow"
SAVE="$1"; OUT="$2"; REPEATS="$3"; SECS="$4"; shift 4
DIR="$(cd "$(dirname "$0")" && pwd)"
r=1
while [ "$r" -le "$REPEATS" ]; do
  for v in "$@"; do
    label="${v%%=*}"; query="${v#*=}"
    node "$DIR/measure.js" --save "$SAVE" --phases ${PHASES:-idle,pan} --secs "$SECS" --mode fps --shot 0 --url "${URL:-http://localhost:8765/}" \
      --query "$query" --out "$OUT" --label "$label-$r" >/dev/null 2>>"$OUT/ab.err" || echo "failed: $label-$r" >> "$OUT/ab.err"
  done
  r=$((r + 1))
done
echo done >> "$OUT/ab.done"
