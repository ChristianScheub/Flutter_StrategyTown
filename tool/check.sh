#!/usr/bin/env bash
# The checks of .github/workflows/tests.yml, to run before a push: one function for each job of the workflow, with the
# same commands. tool/arch/test/workflow_test.dart fails when a job or a command of the workflow is missing here.
#
#   tool/check.sh                              every job
#   tool/check.sh architecture flutter-app     only these
#
# Needs the Flutter SDK (`. tool/sdk_env.sh` installs it where there is none) and node (for game-core and game-world).
# determinism compares the last commit with the point where the branch left origin/main, so commit first. For a change
# that is meant to move the game: GAME_CHANGE=1 tool/check.sh determinism, for one that is meant to move missions only:
# MISSION_CHANGE=1 tool/check.sh determinism

cd "$(dirname "$0")/.." || exit 2

jobs=(game-core game-world game-scenarios game-ai flutter-app web-build architecture determinism backend-service)

job_game_core() {
  cd packages/game_core
  dart pub get
  dart analyze --fatal-infos
  dart test
  dart test -p node test/fog_culling_test.dart test/fog_of_war_test.dart test/same_sort_test.dart test/drawn_map_save_test.dart test/drawn_map_start_test.dart test/drawn_map_endless_test.dart
}

job_game_world() {
  cd packages/game_world
  dart pub get
  dart analyze --fatal-infos
  dart test
  dart test -p node test/drawn_map_test.dart test/map_shapes_test.dart test/map_text_test.dart
}

job_game_scenarios() {
  cd packages/game_scenarios
  dart pub get
  dart analyze --fatal-infos
  dart test
}

job_game_ai() {
  cd packages/game_ai
  dart pub get
  dart analyze --fatal-infos
  dart test
}

job_flutter_app() {
  cd flutter_app
  flutter pub get
  dart analyze --fatal-infos
  flutter test --concurrency=2 --exclude-tags screenshots
}

job_web_build() {
  cd flutter_app
  flutter pub get
  flutter build web --release --no-web-resources-cdn
}

job_architecture() {
  cd tool/arch
  dart pub get
  dart analyze --fatal-infos
  dart test
}

job_determinism() {
  git fetch -q origin main || echo "could not fetch origin/main: comparing with the one this checkout has"
  base=$(git merge-base origin/main HEAD)
  if [ -n "$(git status --porcelain -- packages)" ]; then echo "NOTE: what is not committed in packages/ is not compared"; fi
  bash packages/game_core/tool/determinism_base_vs_head.sh HEAD "$base"
}

job_backend_service() {
  cd backend_service
  dart pub get
  dart analyze --fatal-infos
  dart compile kernel bin/server.dart -o "${TMPDIR:-/tmp}/server.dill"
  dart test
}

if [ $# -gt 0 ]; then selected=("$@"); else selected=("${jobs[@]}"); fi
for job in "${selected[@]}"; do
  case " ${jobs[*]} " in
    *" $job "*) ;;
    *) echo "unknown job: $job (there are: ${jobs[*]})" >&2; exit 2 ;;
  esac
done

command -v dart > /dev/null || { echo "no dart on the PATH: . tool/sdk_env.sh" >&2; exit 2; }
. tool/sdk_versions.env
case "$(dart --version 2>&1)" in
  *" $DART_VERSION "*) ;;
  *) echo "NOTE: CI uses Dart $DART_VERSION (Flutter $FLUTTER_VERSION), this is another one: $(dart --version 2>&1)" ;;
esac

failed=()
for job in "${selected[@]}"; do
  echo
  echo "=== $job"
  ( set -e; "job_${job//-/_}" )
  # Asked after and not with `if`: inside a condition `set -e` would not stop the job at its first failure.
  [ $? -eq 0 ] || failed+=("$job")
done

echo
if [ ${#failed[@]} -gt 0 ]; then echo "FAILED: ${failed[*]}"; exit 1; fi
echo "passed: ${selected[*]}"
