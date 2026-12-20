#!/usr/bin/env bash
# Numbers behind section 2.1 of ConceptScenarioEngine.md.
# Run from anywhere: bash docs/concept/scenario_engine/analysis/count_code.sh
# Counts lines of Dart (and the one Python generator); nothing is written.
set -u
root="$(cd "$(dirname "$0")/../../../.." && pwd)"
cd "$root" || exit 1

lines() { find "$@" -name '*.dart' -print0 2>/dev/null | xargs -0 cat 2>/dev/null | wc -l; }

echo "== Code base (lines of Dart)"
echo "game_core lib           : $(lines packages/game_core/lib)"
echo "  of which agents/      : $(lines packages/game_core/lib/src/agents)"
echo "game_core test+tool     : $(lines packages/game_core/test packages/game_core/tool)"
echo "flutter_app lib         : $(lines flutter_app/lib)"
echo "flutter_app test        : $(lines flutter_app/test)"

echo
echo "== Europe-only files (name matches *europe*)"
find packages flutter_app tool -type f \( -name '*europe*' -o -name '*Europe*' \) \
  ! -path '*/build/*' ! -path '*/.dart_tool/*' ! -name '*.pyc' 2>/dev/null | sort | while read -r f; do
  printf '%7d  %s\n' "$(wc -l < "$f")" "$f"
done

echo
echo "== Start entry points of InitGameForGuiService (line numbers)"
grep -n "bool init[A-Za-z]*(" packages/game_core/lib/src/services/controlService/init_game_for_gui_service.dart

echo
echo "== Call sites (files) per start entry point, whole repository"
for n in initSinglePlayerGame initMultiPlayerGame initAITestGame initCustomGame; do
  printf '%-22s files=%s  lines=%s\n' "$n" \
    "$(grep -rl "$n" --include='*.dart' packages flutter_app 2>/dev/null | wc -l)" \
    "$(grep -r  "$n" --include='*.dart' packages flutter_app 2>/dev/null | wc -l)"
done

echo
echo "== Files under lib/src that import the public barrel package:game_core/game_core.dart"
grep -rln "import 'package:game_core/game_core.dart'" packages/game_core/lib/src

echo
echo "== Agents files that import the start service or GameSetup (a frozen edge)"
grep -rln "init_game_for_gui_service.dart\|game_setup.dart" packages/game_core/lib/src/agents
