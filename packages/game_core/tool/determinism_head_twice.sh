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
# The sets are the ones of `determinism_base_vs_head.sh` and must be kept in step with it (the fourth,
# late-era set `late` was added to both scripts by PR 3.4 of the arsenal concept). The last line is `RESULT PASS` or `RESULT FAIL ...`;
# the exit code says the same.
set -u
HEAD_REF=${1:-HEAD}
HERE=$(cd "$(dirname "$0")/.." && pwd)
REPO=$(git -C "$HERE" rev-parse --show-toplevel)
WORK=${RUNNER_TEMP:-/tmp}/determinism_head_twice
OUT=$WORK/out
rm -rf "$WORK"; mkdir -p "$OUT"

git -C "$REPO" worktree add -q --detach "$WORK/head" "$HEAD_REF" || { echo "RESULT FAIL cannot check out $HEAD_REF"; exit 1; }
echo "head $HEAD_REF $(git -C "$WORK/head" rev-parse --short HEAD)"

# The fixed games (the same options as in `determinism_base_vs_head.sh`).
set_default() { ( cd "$1/packages/game_core" && dart run tool/determinism_check.dart > "$2" 2>&1 ); }
set_classic() { ( cd "$1/packages/game_core" && dart run tool/determinism_check.dart --classic --seeds 5,21 --players 2,3 --turns 120 > "$2" 2>&1 ); }
set_options() { ( cd "$1/packages/game_core" && dart run tool/determinism_check.dart --seeds 9,33 --players 3,4 --turns 120 --distance far --fog --events normal --sky rare --levels hard,medium,easy,veryEasy > "$2" 2>&1 ); }
set_late() { ( cd "$1/packages/game_core" && dart run tool/determinism_check.dart --start-era 5 --seeds 3,4 --players 3 --turns 120 --levels hard,medium > "$2" 2>&1 ); }

( cd "$WORK/head/packages/game_core" && dart pub get > /dev/null 2>&1 )

ok=1
for set in default classic options late; do
  for run in 1 2; do "set_$set" "$WORK/head" "$OUT/run$run.$set.txt"; done
done

# Only the result lines count (`players N seed S: ...`, without the per-game time, which is a timing).
strip() { grep '^players' "$1" | sed -E 's/ *\([0-9]+ ms\)//'; }
games=0
for set in default classic options late; do
  if ! grep -q '^players' "$OUT/run1.$set.txt"; then echo "no output from the run of set $set:"; tail -5 "$OUT/run1.$set.txt"; ok=0; continue; fi
  if ! diff <(strip "$OUT/run1.$set.txt") <(strip "$OUT/run2.$set.txt") > "$OUT/diff.$set.txt"; then
    echo "THE HEAD IS NOT DETERMINISTIC in set $set:"; head -12 "$OUT/diff.$set.txt"; ok=0
  fi
  games=$(( games + $(grep -c '^players' "$OUT/run1.$set.txt") ))
done
[ $ok = 1 ] && echo "determinism: the head gives identical lines twice on all sets ($games games)"

git -C "$REPO" worktree remove --force "$WORK/head" 2>/dev/null
if [ $ok = 1 ]; then echo "RESULT PASS"; else echo "RESULT FAIL"; exit 1; fi
