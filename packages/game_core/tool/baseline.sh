#!/bin/bash
# The shared null games: the computer players as they are on main, without any
# improvement on trial, on a fixed set of seeds. A trial is compared with these
# games instead of playing its own null games again, as long as games with the
# default options still play as on the main they were made on
# (tool/speedup_check.sh). A null game with `--trial x,y --only none` gives the
# same result as one without `--trial`; only the label differs.
#
#   tool/baseline.sh <seating> <opponent>...
#
#   seating   a: mediumEnhanced in slots 1 and 3, the opponent in 2 and 4
#             b: the opponent in slots 1 and 3, mediumEnhanced in 2 and 4
#   opponent  a level, a play style after a colon (mediumEnhanced:rusher), hard
#
# Fixed settings: radius 40, 4 players, 1000 rounds, without and with fog of
# war, seeds 40001 to 40008. Results go to tool/baseline/v1/.
#
# To compare a trial, play the same games with it:
#   build/acceptance_sim --games 8 --seed 40001 --turns 1000 --radius 40 \
#     --modes off,on --levels <the same levels> --trial <slots> --only <name>
# and give the report both files.
set -e
seating=${1:?usage: tool/baseline.sh a|b <opponent>...}
shift
jobs=${JOBS:-$(nproc)}
cd "$(dirname "$0")/.."
dir=tool/baseline/v1
mkdir -p "$dir" build
dart compile exe tool/acceptance_sim.dart -o build/acceptance_sim > /dev/null
for o in "$@"; do
  if [ "$seating" = a ]; then levels="mediumEnhanced,$o,mediumEnhanced,$o"; else levels="$o,mediumEnhanced,$o,mediumEnhanced"; fi
  name="$dir/r40_${seating}_${o//:/_}"
  for ((i = 0; i < jobs; i++)); do
    build/acceptance_sim --games 8 --seed 40001 --turns 1000 --radius 40 --modes off,on \
      --levels "$levels" --shard "$i/$jobs" --out "$name.$i.jsonl" 2> /dev/null > /dev/null &
  done
  wait
  cat "$name".[0-9]*.jsonl > "$name.jsonl"
  rm -f "$name".[0-9]*.jsonl
  echo "done: seating $seating against $o"
done
