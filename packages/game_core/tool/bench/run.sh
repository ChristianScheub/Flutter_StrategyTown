#!/usr/bin/env bash
# One command for the benchmark and the behaviour lock (see README.md here).
#
#   bash tool/bench/run.sh                 quick benchmark (compiled, ~4 min): tables + comparison with the baseline
#   bash tool/bench/run.sh full            full benchmark (5 repetitions, ~25 min)
#   bash tool/bench/run.sh golden          does the game still play exactly as before? (~1.5 min)
#   bash tool/bench/run.sh golden-full     the same with all games (~4 min)
#   bash tool/bench/run.sh check           golden, then the quick benchmark: what to run before a pull request
#   bash tool/bench/run.sh ab <base> [head]  two programs built and run side by side: speed AND identical play.
#                                          Without <head> the head is this checkout as it is, uncommitted changes included.
#   bash tool/bench/run.sh baseline        measure again and store it as the baseline of this machine
#   bash tool/bench/run.sh modules         only the time per AI module (military, hunt, diplomacy ...), ~1.5 min
#   bash tool/bench/run.sh list            the scenarios
#   bash tool/bench/run.sh selftest        checks of this tool itself (~10 s); not part of `dart test` or any pipeline
#
# Extra arguments go to the program (`--reps 4`, `--only ffa4-mixed`, `--suite full`).
# Set BENCH_JIT=1 to skip compiling (faster to start, but the numbers are the JIT's).
# `ab` plays the whole lock (27 games, ~8 min); AB_SUITE=quick plays the quick part only, AB_BENCH=0 skips the timing part.
set -euo pipefail
cd "$(dirname "$0")/../.."
HERE=$(pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
EXE=${BENCH_EXE:-$TMP/bench}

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
  modules) build; "${BENCH[@]}" modules "$@" ;;
  list) build; "${BENCH[@]}" list ;;
  selftest) build; "${BENCH[@]}" selftest ;;
  ab)
    BASE=${1:?usage: run.sh ab <base-ref> [head-ref] [options]}
    shift
    HEAD_REF=
    if [ $# -gt 0 ] && [[ "$1" != -* ]]; then HEAD_REF=$1; shift; fi
    REPO=$(git rev-parse --show-toplevel)
    REL=${HERE#"$REPO"}
    REL=${REL#/}
    # Every step of the clean-up must be allowed to fail: under `set -e` a failing one would replace the exit status.
    trap 'git -C "$REPO" worktree remove --force "$TMP/base" >/dev/null 2>&1 || true; git -C "$REPO" worktree remove --force "$TMP/head" >/dev/null 2>&1 || true; rm -rf "$TMP" || true; git -C "$REPO" worktree prune >/dev/null 2>&1 || true' EXIT
    git -C "$REPO" worktree add -q --detach "$TMP/base" "$BASE"
    BASE_DIR=$TMP/base/$REL
    if [ -n "$HEAD_REF" ]; then
      git -C "$REPO" worktree add -q --detach "$TMP/head" "$HEAD_REF"
      HEAD_DIR=$TMP/head/$REL
    else
      HEAD_DIR=$HERE
      echo "head: this checkout as it is ($(git -C "$REPO" rev-parse --short HEAD)$([ -n "$(git -C "$REPO" status --porcelain -- "$HERE")" ] && echo ' + uncommitted changes'))"
    fi
    # The same benchmark program (the one of this checkout) is built against each side's game code.
    if [ "$BASE_DIR" != "$HERE" ]; then rm -rf "$BASE_DIR/tool/bench"; cp -r "$HERE/tool/bench" "$BASE_DIR/tool/bench"; fi
    if [ "$HEAD_DIR" != "$HERE" ]; then rm -rf "$HEAD_DIR/tool/bench"; cp -r "$HERE/tool/bench" "$HEAD_DIR/tool/bench"; fi
    for side in base head; do
      dir=$BASE_DIR; [ "$side" = head ] && dir=$HEAD_DIR
      (cd "$dir" && dart pub get >/dev/null && dart compile exe tool/bench/bench.dart -o "$TMP/$side.exe" >/dev/null)
      echo "built $side"
    done
    T=(--exe "base=$TMP/base.exe@$BASE_DIR" --exe "head=$TMP/head.exe@$HEAD_DIR")
    status=0
    (cd "$HEAD_DIR" && "$TMP/head.exe" golden "${T[@]}" --suite "${AB_SUITE:-full}") || status=1
    if [ "${AB_BENCH:-1}" != 0 ]; then (cd "$HEAD_DIR" && "$TMP/head.exe" run "${T[@]}" "$@") || status=1; fi
    exit $status
    ;;
  *) echo "unknown command '$cmd' (see the top of this file)"; exit 64 ;;
esac
