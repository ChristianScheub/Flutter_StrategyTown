#!/usr/bin/env bash
# One command for the benchmark and the behaviour lock (see README.md here).
#
#   bash tool/bench/run.sh                 quick benchmark (compiled, ~3 min): tables + comparison with the baseline
#   bash tool/bench/run.sh full            full benchmark (5 repetitions, ~25 min)
#   bash tool/bench/run.sh golden          does the game still play exactly as before? (~1 min)
#   bash tool/bench/run.sh golden-full     the same with all 26 games (~4 min)
#   bash tool/bench/run.sh check           golden, then the quick benchmark: what to run before a pull request
#   bash tool/bench/run.sh ab <base> [head]  two git refs built and run side by side: speed AND identical play
#   bash tool/bench/run.sh baseline        measure again and store it as the baseline of this machine
#   bash tool/bench/run.sh list            the scenarios
#
# Extra arguments go to the program (`--reps 5`, `--only ffa4-mixed`, `--suite full`).
# Set BENCH_JIT=1 to skip compiling (faster to start, but the numbers are the JIT's).
set -euo pipefail
cd "$(dirname "$0")/../.."
HERE=$(pwd)
EXE=${BENCH_EXE:-${TMPDIR:-/tmp}/game_core_bench}

build() {
  dart pub get >/dev/null
  if [ "${BENCH_JIT:-0}" = 1 ]; then BENCH=(dart run tool/bench/bench.dart); return; fi
  dart compile exe tool/bench/bench.dart -o "$EXE" >/dev/null
  BENCH=("$EXE")
}

cmd=${1:-bench}
[ $# -gt 0 ] && shift
case "$cmd" in
  bench|quick) build; "${BENCH[@]}" run "$@" ;;
  full) build; "${BENCH[@]}" run --suite full --reps 5 "$@" ;;
  golden) build; "${BENCH[@]}" golden "$@" ;;
  golden-full) build; "${BENCH[@]}" golden --suite full "$@" ;;
  check) build; "${BENCH[@]}" golden "$@"; "${BENCH[@]}" run "$@" ;;
  baseline) build; "${BENCH[@]}" run --suite full --reps 5 --update-baseline "$@" ;;
  list) build; "${BENCH[@]}" list ;;
  ab)
    BASE=${1:?usage: run.sh ab <base-ref> [head-ref]}
    HEAD_REF=${2:-HEAD}
    [ $# -gt 1 ] && shift 2 || shift 1
    REPO=$(git rev-parse --show-toplevel)
    REL=${HERE#"$REPO"/}
    W=$(mktemp -d)
    trap 'git -C "$REPO" worktree remove --force "$W/base" 2>/dev/null; git -C "$REPO" worktree remove --force "$W/head" 2>/dev/null; rm -rf "$W"' EXIT
    git -C "$REPO" worktree add -q --detach "$W/base" "$BASE"
    git -C "$REPO" worktree add -q --detach "$W/head" "$HEAD_REF"
    for side in base head; do
      # The same benchmark program (the one of this checkout) is built against each side's game code.
      rm -rf "$W/$side/$REL/tool/bench"
      cp -r "$HERE/tool/bench" "$W/$side/$REL/tool/bench"
      (cd "$W/$side/$REL" && dart pub get >/dev/null && dart compile exe tool/bench/bench.dart -o "$W/$side.exe" >/dev/null)
      echo "built $side: $(git -C "$W/$side" rev-parse --short HEAD)"
    done
    T=(--exe "base=$W/base.exe@$W/base/$REL" --exe "head=$W/head.exe@$W/head/$REL")
    status=0
    "$W/head.exe" golden "${T[@]}" --suite full || status=1
    (cd "$W/head/$REL" && "$W/head.exe" run "${T[@]}" "$@") || status=1
    exit $status
    ;;
  *) echo "unknown command '$cmd' (see the top of this file)"; exit 64 ;;
esac
