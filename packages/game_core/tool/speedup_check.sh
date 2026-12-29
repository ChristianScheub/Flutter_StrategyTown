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
#
# A second mode answers "not slower", for work that is meant to stay as fast as it was:
#
#   bash tool/speedup_check.sh --no-slower 15 [head-ref] [base-ref]
#
# It builds the game runner of each side into a program, plays the smaller set of fixed games
# (the one 2. times) three times on each side, base and head in turn, and takes the time per
# round played of the best run (the games' own times: compiling and starting do not count). Red (`RESULT FAIL`, exit 1)
# when the head needs more than 15 % longer per round. No test suite; games that differ are
# reported loudly but are no failure. The last line is `RESULT PASS slower=<percent>` or
# `RESULT FAIL ...` (a negative percent: faster).
set -u
NO_SLOWER=
if [ "${1:-}" = "--no-slower" ]; then
  NO_SLOWER=${2:-}
  [[ $NO_SLOWER =~ ^[0-9]+$ ]] || { echo "RESULT FAIL --no-slower needs a whole number of percent"; exit 1; }
  shift 2
fi
HEAD_REF=${1:-HEAD}
BASE_REF=${2:-origin/main}
HERE=$(cd "$(dirname "$0")/.." && pwd)
REPO=$(git -C "$HERE" rev-parse --show-toplevel)
WORK=${RUNNER_TEMP:-/tmp}/speedup_check
OUT=$WORK/out
rm -rf "$WORK"; mkdir -p "$OUT"
# A run that was broken off leaves its worktrees registered.
[ -n "$NO_SLOWER" ] && git -C "$REPO" worktree prune

git -C "$REPO" worktree add -q --detach "$WORK/base" "$BASE_REF" || { echo "RESULT FAIL cannot check out $BASE_REF"; exit 1; }
git -C "$REPO" worktree add -q --detach "$WORK/head" "$HEAD_REF" || { echo "RESULT FAIL cannot check out $HEAD_REF"; exit 1; }
echo "base $BASE_REF $(git -C "$WORK/base" rev-parse --short HEAD)"
echo "head $HEAD_REF $(git -C "$WORK/head" rev-parse --short HEAD)"

now() { python3 -c 'import time; print(time.time())'; }

SET_A=(--seeds 21,33,64 --players 2,3,4 --turns 250 --distance medium --levels medium,hard,easy,veryEasy)
SET_B=(--seeds 5,13 --players 3,4 --turns 300 --distance far --levels hard,medium,medium,easy)

# The per-game times and the closing "total N ms" line are timings, not results.
strip() { sed -E 's/ *\([0-9]+ ms\)//; /^total [0-9]+ ms$/d' "$1"; }

remove_worktrees() {
  git -C "$REPO" worktree remove --force "$WORK/base" 2>/dev/null
  git -C "$REPO" worktree remove --force "$WORK/head" 2>/dev/null
}

# --no-slower: compile, play in turn, compare the time per round.
if [ -n "$NO_SLOWER" ]; then
  trap remove_worktrees EXIT
  for side in base head; do
    ( cd "$WORK/$side/packages/game_core" && dart pub get > /dev/null 2>&1 &&
      dart compile exe tool/determinism_check.dart -o "$WORK/$side.exe" > "$OUT/$side.compile.txt" 2>&1 ) ||
      { echo "RESULT FAIL cannot compile the $side"; tail -5 "$OUT/$side.compile.txt" 2>/dev/null; exit 1; }
  done
  for run in 1 2 3; do
    # Who goes first changes with every run, so that neither side always has the warmer machine.
    if [ $(( run % 2 )) = 1 ]; then order="base head"; else order="head base"; fi
    for side in $order; do
      "$WORK/$side.exe" "${SET_A[@]}" > "$OUT/$side.$run.txt" 2>&1 ||
        { echo "RESULT FAIL run $run of the $side did not finish"; tail -5 "$OUT/$side.$run.txt"; exit 1; }
    done
  done
  if ! diff <(strip "$OUT/base.1.txt") <(strip "$OUT/head.1.txt") > "$OUT/diff.txt"; then
    echo "!!! THE GAMES DIFFER between base and head (no failure in this mode): the two sides did not do the same work,"
    echo "!!! so read the time per round with care."
    head -10 "$OUT/diff.txt"
  else
    echo "games: identical on both sides"
  fi
  python3 - "$OUT" "$NO_SLOWER" <<'PY'
import re
import sys

out, limit = sys.argv[1], int(sys.argv[2])
best = {}
for side in ('base', 'head'):
    runs = []
    for run in (1, 2, 3):
        # A game starts in turn 1, so it has played one round less than its final turn says.
        games = [(int(turn) - 1, int(ms)) for turn, ms in
                 re.findall(r'^players .*: winner .*, turn (\d+), .*\((\d+) ms\)$', open(f'{out}/{side}.{run}.txt').read(), re.M)]
        rounds, ms = sum(g[0] for g in games), sum(g[1] for g in games)
        if not rounds:
            sys.exit(f'RESULT FAIL no games in run {run} of the {side}')
        runs.append(ms / rounds)
        print(f'{side} run {run}: {len(games)} games, {rounds} rounds, {ms / 1000:.1f} s, {ms / rounds:.3f} ms per round')
    best[side] = min(runs)
slower = 100 * (best['head'] / best['base'] - 1)
print(f"best of three, per round: base {best['base']:.3f} ms, head {best['head']:.3f} ms: {slower:+.1f} % (limit +{limit} %)")
if slower > limit:
    sys.exit(f'RESULT FAIL slower={slower:.1f}')
print(f'RESULT PASS slower={slower:.1f}')
PY
  exit
fi

# $1 worktree, $2 output file
set_a() { ( cd "$1/packages/game_core" && dart run tool/determinism_check.dart "${SET_A[@]}" > "$2" 2>&1 ); }
set_b() { ( cd "$1/packages/game_core" && dart run tool/determinism_check.dart "${SET_B[@]}" > "$2" 2>&1 ); }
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

remove_worktrees
if [ $ok = 1 ]; then echo "RESULT PASS speedup=$speed"; else echo "RESULT FAIL speedup=$speed"; exit 1; fi
