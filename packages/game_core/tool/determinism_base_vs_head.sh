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
# The sets are listed in `determinism_sets.sh`. A set the tool of the base does not know yet is skipped there, with a
# message; from the next change on it is compared.
#
# GAME_CHANGE=1 (the pull request carries the label `game-change`): the game is meant to move. Differences are then
# reported and pass; a head run that does not finish, or a base run without any result, still fails.
# MISSION_CHANGE=1 (label `mission-change`): missions are meant to move. Only differences in the set `missions` pass; the
# differing missions are listed, with or without the label.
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

. "$HERE/tool/determinism_sets.sh"
for side in base head; do compile_tool "$WORK/$side" "$WORK/$side.dill" & done
wait

skipped=
compared=
for set in $SETS; do
  if knows_set "$WORK/base" "$set"; then
    compared="$compared $set"
    start_set "$WORK/base.dill" "$set" "$OUT/base.$set.txt"
  else
    skipped="$skipped $set"
    echo "SKIPPED set $set: the base does not know it yet, so there is nothing to compare with"
  fi
  start_set "$WORK/head.dill" "$set" "$OUT/head.$set.txt"
done
wait

broken=0
differs=0
missions_differ=0
for set in $SETS; do
  finished "$OUT/head.$set.txt" && grep -qE '^(players|mission) ' "$OUT/head.$set.txt" ||
    { echo "the head run of set $set did not finish:"; tail -5 "$OUT/head.$set.txt"; broken=1; }
done

games=0
for set in $compared; do
  if ! grep -qE '^(players|mission) ' "$OUT/base.$set.txt"; then echo "no output from the base run of set $set:"; tail -5 "$OUT/base.$set.txt"; broken=1; continue; fi
  games=$(( games + $(strip "$OUT/base.$set.txt" | wc -l) ))
  if ! diff <(strip "$OUT/base.$set.txt") <(strip "$OUT/head.$set.txt") > "$OUT/diff.$set.txt"; then
    echo "DETERMINISM DIFFERS in set $set:"; head -12 "$OUT/diff.$set.txt"
    if [ "$set" = missions ]; then
      missions_differ=1
      echo "missions that differ: $(mission_ids "$OUT/diff.$set.txt" | tr '\n' ' ')"
    else
      differs=1
    fi
  fi
done
[ $broken = 0 ] && [ $differs = 0 ] && [ $missions_differ = 0 ] &&
  echo "determinism: identical on all compared sets ($games games)${skipped:+; skipped:$skipped}"

git -C "$REPO" worktree remove --force "$WORK/base" 2>/dev/null
git -C "$REPO" worktree remove --force "$WORK/head" 2>/dev/null
if [ $broken = 0 ] && [ "${GAME_CHANGE:-0}" = 1 ] && [ $(( differs + missions_differ )) -gt 0 ]; then
  echo "the game moved, as the label game-change says it should"
  differs=0
  missions_differ=0
elif [ $broken = 0 ] && [ $missions_differ = 1 ] && [ "${MISSION_CHANGE:-0}" = 1 ]; then
  echo "missions moved, as the label mission-change says they should (the pull request has to name exactly those listed)"
  missions_differ=0
fi
if [ $broken = 0 ] && [ $differs = 0 ] && [ $missions_differ = 0 ]; then echo "RESULT PASS"; else echo "RESULT FAIL"; exit 1; fi
