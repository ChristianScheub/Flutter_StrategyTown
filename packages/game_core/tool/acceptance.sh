#!/bin/bash
# The acceptance test of a computer player: it plays (slots 1 and 3) against
# each opponent (slots 2 and 4) up to round 1000, with and without fog of war,
# on each map size, and the report sums up the hard facts at the end: wins,
# players out, cities held.
#
#   tool/acceptance.sh <level> [games per match-up] [first seed] [out dir]
#
#   tool/acceptance.sh hard               # the network against the usual opponents
#   tool/acceptance.sh mediumEnhanced 8   # more games per match-up
#
# Settings through the environment (defaults in brackets):
#   OPPONENTS  levels of the opponents, a play style after a colon
#              [mediumEnhanced mediumEnhanced:rusher mediumEnhanced:turtle
#               mediumEnhanced:boomer mediumEnhanced:skyAndSea mediumEnhanced:raider hard]
#   RADII      radius of the circle of the starts per map size [22 40 70]
#              (medium 22 and far 40 are the sizes of the game; 70 is larger)
#   MODES      off: without fog of war, on: with it [off,on]
#   TURNS      rounds per game [1000]
#   JOBS       games played at once [number of cores]
#
# Every run with the same arguments plays the same games, so results of
# different versions can be compared directly.
set -e
level=${1:?usage: tool/acceptance.sh <level> [games] [first seed] [out dir]}
games=${2:-4}
seed=${3:-1}
dir=${4:-acceptance_${level//:/_}}
opponents=${OPPONENTS:-mediumEnhanced mediumEnhanced:rusher mediumEnhanced:turtle mediumEnhanced:boomer mediumEnhanced:skyAndSea mediumEnhanced:raider hard}
radii=${RADII:-22 40 70}
modes=${MODES:-off,on}
turns=${TURNS:-1000}
jobs=${JOBS:-$(nproc)}

cd "$(dirname "$0")/.."
mkdir -p "$dir" build
dart compile exe tool/acceptance_sim.dart -o build/acceptance_sim > /dev/null
dart compile exe tool/acceptance_report.dart -o build/acceptance_report > /dev/null
rm -f "$dir"/*.jsonl "$dir"/*.log

for r in $radii; do
  for o in $opponents; do
    name="$dir/r${r}_${o//:/_}"
    for ((i = 0; i < jobs; i++)); do
      build/acceptance_sim --games "$games" --seed "$seed" --turns "$turns" --radius "$r" --modes "$modes" \
        --levels "$level,$o,$level,$o" --shard "$i/$jobs" --out "$name.$i.jsonl" 2> "$name.$i.log" > /dev/null &
    done
    wait
    echo "done: radius $r against $o"
  done
done
build/acceptance_report "$dir"/*.jsonl | tee "$dir/report.txt"
