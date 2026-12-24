#!/usr/bin/env bash
# The determinism check of a pull request: fixed AI games must give byte-identical
# results on the base and on the head (winner, final turn, final and per-round checksums,
# the number of ids drawn). A change that is meant to leave the game as it is (a refactoring
# of the start, the map, the services) must not move a single line. Changes nothing in the
# repository (it works in temporary git worktrees). Used by `.github/workflows/tests.yml`;
# the speed-up guard (`speedup_check.sh`) is the label-gated sibling that also times it.
#
#   bash tool/determinism_base_vs_head.sh [head-ref] [base-ref]      (defaults: HEAD, origin/main)
#
# The last line is `RESULT PASS` or `RESULT FAIL ...`; the exit code says the same.
#
# GAME_CHANGE=1 (the pull request carries the label `game-change`): the game is meant to move. Differences are then
# reported and pass; a head run that does not finish, or a base run without any result, still fails.
set -u
HEAD_REF=${1:-HEAD}
BASE_REF=${2:-origin/main}
HERE=$(cd "$(dirname "$0")/.." && pwd)
REPO=$(git -C "$HERE" rev-parse --show-toplevel)
WORK=${RUNNER_TEMP:-/tmp}/determinism_check
OUT=$WORK/out
rm -rf "$WORK"; mkdir -p "$OUT"

git -C "$REPO" worktree add -q --detach "$WORK/base" "$BASE_REF" || { echo "RESULT FAIL cannot check out $BASE_REF"; exit 1; }
git -C "$REPO" worktree add -q --detach "$WORK/head" "$HEAD_REF" || { echo "RESULT FAIL cannot check out $HEAD_REF"; exit 1; }
echo "base $BASE_REF $(git -C "$WORK/base" rev-parse --short HEAD)"
echo "head $HEAD_REF $(git -C "$WORK/head" rev-parse --short HEAD)"

# The fixed games (`determinism_head_twice.sh` has the same sets and must be kept in step): the default set (the realistic world), the first generator (--classic), one
# set with fog of war, events and the sky on (the options the start applies), and the late-era set (arsenal concept, PR 3.4): every player starts with the technologies of
# the eras below V and a part of V (`--start-era 5`), so the games reach era VI and what the later stages add to it; the Adaptive AI ('hard') and Medium play 120 rounds
# (the first three sets never get beyond era IV, so a pull request that adds late content cannot move them).
set_default() { ( cd "$1/packages/game_core" && dart run tool/determinism_check.dart > "$2" 2>&1 ); }
set_classic() { ( cd "$1/packages/game_core" && dart run tool/determinism_check.dart --classic --seeds 5,21 --players 2,3 --turns 120 > "$2" 2>&1 ); }
set_options() { ( cd "$1/packages/game_core" && dart run tool/determinism_check.dart --seeds 9,33 --players 3,4 --turns 120 --distance far --fog --events normal --sky rare --levels hard,medium,easy,veryEasy > "$2" 2>&1 ); }
set_late() { ( cd "$1/packages/game_core" && dart run tool/determinism_check.dart --start-era 5 --seeds 3,4 --players 3 --turns 120 --levels hard,medium > "$2" 2>&1 ); }

for side in base head; do ( cd "$WORK/$side/packages/game_core" && dart pub get > /dev/null 2>&1 ); done

broken=0
differs=0
for set in default classic options late; do
  "set_$set" "$WORK/base" "$OUT/base.$set.txt"
  "set_$set" "$WORK/head" "$OUT/head.$set.txt" || { echo "the head run of set $set did not finish:"; tail -5 "$OUT/head.$set.txt"; broken=1; }
done

# Only the result lines count: one `players N seed S: winner ..., final <checksum>, rounds <checksum>, ids <n>` per game (the
# per-game time is a timing, not a result). What a start prints on the way is log noise: the start was rewritten and prints less.
strip() { grep '^players' "$1" | sed -E 's/ *\([0-9]+ ms\)//'; }
games=0
for set in default classic options late; do
  if ! grep -q '^players' "$OUT/base.$set.txt"; then echo "no output from the base run of set $set:"; tail -5 "$OUT/base.$set.txt"; broken=1; continue; fi
  if ! diff <(strip "$OUT/base.$set.txt") <(strip "$OUT/head.$set.txt") > "$OUT/diff.$set.txt"; then
    echo "DETERMINISM DIFFERS in set $set:"; head -12 "$OUT/diff.$set.txt"; differs=1
  fi
  games=$(( games + $(grep -c '^players' "$OUT/base.$set.txt") ))
done
[ $broken = 0 ] && [ $differs = 0 ] && echo "determinism: identical on all sets ($games games)"

git -C "$REPO" worktree remove --force "$WORK/base" 2>/dev/null
git -C "$REPO" worktree remove --force "$WORK/head" 2>/dev/null
if [ $broken = 0 ] && [ $differs = 1 ] && [ "${GAME_CHANGE:-0}" = 1 ]; then
  echo "the game moved, as the label game-change says it should"
  differs=0
fi
if [ $broken = 0 ] && [ $differs = 0 ]; then echo "RESULT PASS"; else echo "RESULT FAIL"; exit 1; fi
