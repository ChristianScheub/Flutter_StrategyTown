#!/usr/bin/env bash
# Instructions executed by the Europe 2020 benchmark (europe_prof.dart), counted by valgrind.
#
# Timings on the shared VMs vary by 15-20 %, so a gain of 1 % cannot be timed. This count repeats to
# about 0.01 %. It counts instructions, not time (a cache miss and a large copy weigh too little, and
# the parallel work of the garbage collector is switched off), so a change must also not be slower in
# alternated timed runs.
#
# From packages/game_core (valgrind is needed; a run is about 40 times slower than natively):
#   tool/europe_instructions.sh -DROUNDS=10
#   tool/europe_instructions.sh -DROUNDS=5 -DWARMUP=60 -DLEVEL=hardRules   # the warm-up is counted too
#   OUT=/tmp/cg.txt tool/europe_instructions.sh -DROUNDS=10                # then: callgrind_annotate /tmp/cg.txt
set -euo pipefail
cd "$(dirname "$0")/.."

sdk=$(dirname "$(readlink -f "$(command -v dart)")")
runtime="$sdk/dartaotruntime"
[ -x "$runtime" ] || runtime="$sdk/cache/dart-sdk/bin/dartaotruntime"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

dart compile aot-snapshot -DSIDE=hardRules "$@" tool/europe_prof.dart -o "$work/prof.aot" >/dev/null
valgrind --tool=callgrind --smc-check=all-non-file --callgrind-out-file="${OUT:-$work/callgrind}" \
  "$runtime" --deterministic "$work/prof.aot" >"$work/log" 2>&1 || { tail -20 "$work/log"; exit 1; }
grep -E "checksum|agent errors|I +refs" "$work/log" | sed 's/^==[0-9]*== //'
