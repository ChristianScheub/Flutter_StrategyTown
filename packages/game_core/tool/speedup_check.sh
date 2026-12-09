#!/usr/bin/env bash
# Checks a speed-up against its base, the same way locally and in the CI guard:
#  1. determinism: two sets of fixed AI games (seeds a branch's author does not use,
#     also the Hard level and a far start) must give byte-identical results on the
#     base and on the head (winner, final turn, final and per-round checksums),
#  2. speed: the smaller set is timed twice on each side (best of two), result in
#     percent less time,
#  3. the full test suite on the head.
# Changes nothing in the repository (it works in temporary git worktrees).
# The last line is `RESULT PASS speedup=<percent>` or `RESULT FAIL ...`.
#
#   bash tool/speedup_check.sh [head-ref] [base-ref]      (defaults: HEAD, origin/main)
set -u
HEAD_REF=${1:-HEAD}
BASE_REF=${2:-origin/main}
HERE=$(cd "$(dirname "$0")/.." && pwd)
REPO=$(git -C "$HERE" rev-parse --show-toplevel)
WORK=${RUNNER_TEMP:-/tmp}/speedup_check
OUT=$WORK/out
rm -rf "$WORK"; mkdir -p "$OUT"

git -C "$REPO" worktree add -q --detach "$WORK/base" "$BASE_REF" || { echo "RESULT FAIL cannot check out $BASE_REF"; exit 1; }
git -C "$REPO" worktree add -q --detach "$WORK/head" "$HEAD_REF" || { echo "RESULT FAIL cannot check out $HEAD_REF"; exit 1; }
echo "base $BASE_REF $(git -C "$WORK/base" rev-parse --short HEAD)"
echo "head $HEAD_REF $(git -C "$WORK/head" rev-parse --short HEAD)"

now() { python3 -c 'import time; print(time.time())'; }

# $1 worktree, $2 output file, $3 = "timed" to return the seconds in $SECS
set_a() { ( cd "$1/packages/game_core" && dart run tool/determinism_check.dart --seeds 21,33,64 --players 2,3,4 \
            --turns 250 --distance medium --levels medium,hard,easy,veryEasy > "$2" 2>&1 ); }
set_b() { ( cd "$1/packages/game_core" && dart run tool/determinism_check.dart --seeds 5,13 --players 3,4 \
            --turns 300 --distance far --levels hard,medium,medium,easy > "$2" 2>&1 ); }
timed_a() { local s e; s=$(now); set_a "$1" "$2"; e=$(now); python3 -c "print($e-$s)"; }

for side in base head; do ( cd "$WORK/$side/packages/game_core" && dart pub get > /dev/null 2>&1 ); done

ok=1
# determinism sets, and the first timing of set a
tb1=$(timed_a "$WORK/base" "$OUT/base.a.txt")
th1=$(timed_a "$WORK/head" "$OUT/head.a.txt")
set_b "$WORK/base" "$OUT/base.b.txt"
set_b "$WORK/head" "$OUT/head.b.txt"
# second timing round (best of two)
tb2=$(timed_a "$WORK/base" "$OUT/base.a2.txt")
th2=$(timed_a "$WORK/head" "$OUT/head.a2.txt")

# The per-game times and the closing "total N ms" line are timings, not results.
strip() { sed -E 's/ *\([0-9]+ ms\)//; /^total [0-9]+ ms$/d' "$1"; }
for set in a b; do
  if ! diff <(strip "$OUT/base.$set.txt") <(strip "$OUT/head.$set.txt") > "$OUT/diff.$set.txt"; then
    echo "DETERMINISM DIFFERS in set $set:"; head -10 "$OUT/diff.$set.txt"; ok=0
  fi
done
games=$(( $(grep -c '^players' "$OUT/base.a.txt") + $(grep -c '^players' "$OUT/base.b.txt") ))
[ $ok = 1 ] && echo "determinism: identical on both sets ($games games)"
if ! grep -q '^players' "$OUT/base.a.txt"; then echo "no output from the base run"; ok=0; fi

best_base=$(python3 -c "print(min($tb1, $tb2))")
best_head=$(python3 -c "print(min($th1, $th2))")
speed=$(python3 -c "print(round(100*(1-$best_head/$best_base),1))")
echo "set a, best of two: base ${best_base}s, head ${best_head}s: ${speed} % less time"

( cd "$WORK/head/packages/game_core" && dart test > "$OUT/tests.txt" 2>&1 )
test_rc=$?
if [ $test_rc -eq 0 ]; then echo "tests: all passed ($(grep -oE '[0-9]+ tests? passed' "$OUT/tests.txt" | tail -1))"; else echo "TESTS FAILED (exit code $test_rc)"; tail -15 "$OUT/tests.txt"; ok=0; fi

git -C "$REPO" worktree remove --force "$WORK/base" 2>/dev/null
git -C "$REPO" worktree remove --force "$WORK/head" 2>/dev/null
if [ $ok = 1 ]; then echo "RESULT PASS speedup=$speed"; else echo "RESULT FAIL speedup=$speed"; exit 1; fi
