#!/usr/bin/env bash
# The sibling of `determinism_base_vs_head.sh`: the head is played twice with the same options and
# the two outputs must be byte-identical. It proves that the head itself is deterministic, so that a
# red `determinism_base_vs_head.sh` of a content pull request means "differs from the base on
# purpose" and not "not deterministic" (section 16, standard exit criterion 3, of
# docs/concept/arsenal/ConceptArsenal.md). A pure tool: it changes nothing in the repository (it
# works in a temporary git worktree) and has no base.
#
#   bash tool/determinism_head_twice.sh [head-ref]      (default: HEAD)
#
# The sets are those of `determinism_sets.sh`. The last line is `RESULT PASS` or `RESULT FAIL ...`; the exit code says the
# same.
set -u
HEAD_REF=${1:-HEAD}
HERE=$(cd "$(dirname "$0")/.." && pwd)
REPO=$(git -C "$HERE" rev-parse --show-toplevel)
WORK=${RUNNER_TEMP:-/tmp}/determinism_head_twice
OUT=$WORK/out
rm -rf "$WORK"; mkdir -p "$OUT"

git -C "$REPO" worktree add -q --detach "$WORK/head" "$HEAD_REF" || { echo "RESULT FAIL cannot check out $HEAD_REF"; exit 1; }
echo "head $HEAD_REF $(git -C "$WORK/head" rev-parse --short HEAD)"

. "$HERE/tool/determinism_sets.sh"
compile_tool "$WORK/head" "$WORK/head.dill"

for set in $SETS; do
  for run in 1 2; do start_set "$WORK/head.dill" "$set" "$OUT/run$run.$set.txt"; done
done
wait

ok=1
games=0
for set in $SETS; do
  if ! finished "$OUT/run1.$set.txt" || ! finished "$OUT/run2.$set.txt" || ! grep -qE '^(players|mission) ' "$OUT/run1.$set.txt"; then
    echo "a run of set $set did not finish:"; tail -5 "$OUT/run1.$set.txt" "$OUT/run2.$set.txt"; ok=0; continue
  fi
  if ! diff <(strip "$OUT/run1.$set.txt") <(strip "$OUT/run2.$set.txt") > "$OUT/diff.$set.txt"; then
    echo "THE HEAD IS NOT DETERMINISTIC in set $set:"; head -12 "$OUT/diff.$set.txt"; ok=0
  fi
  games=$(( games + $(strip "$OUT/run1.$set.txt" | wc -l) ))
done
[ $ok = 1 ] && echo "determinism: the head gives identical lines twice on all sets ($games games)"

git -C "$REPO" worktree remove --force "$WORK/head" 2>/dev/null
if [ $ok = 1 ]; then echo "RESULT PASS"; else echo "RESULT FAIL"; exit 1; fi
