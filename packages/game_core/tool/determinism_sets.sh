# The fixed games of the determinism check, for `determinism_base_vs_head.sh` and `determinism_head_twice.sh` (sourced by
# both, so there is one list). The options of a set are those of `determinism_check.dart`.
#
#  - default, options (fog of war, events and the sky on), late: every player starts with the technologies of the eras
#    below V and a part of V (`--start-era 5`, arsenal concept, PR 3.4), so the games reach era VI; the first two sets
#    never get beyond era IV. The Adaptive AI ('hard') and Medium play it.
#  - hard: the levels "Hard" (hardRules) and "Very hard" (mediumEnhanced) of the menu.
#  - missions: every mission of the campaign, one line each.
#  - combat: a person's side under the combat autopilot (attacking in one game, defending in the other).
#  - full: a person's side played by `playSide`.
SETS="default options late hard missions combat full"

# The `--mode` of a set ('free': none).
set_mode() {
  case $1 in
    missions | combat | full) echo "$1" ;;
    *) echo free ;;
  esac
}

set_args() {
  case $1 in
    default) ;;
    options) echo "--seeds 9,33 --players 3,4 --turns 120 --distance far --fog --events normal --sky rare --levels hard,medium,easy,veryEasy" ;;
    late) echo "--start-era 5 --seeds 3,4 --players 3 --turns 120 --levels hard,medium" ;;
    hard) echo "--seeds 7,11 --players 2,3 --turns 120 --levels hardRules,mediumEnhanced" ;;
    missions) echo "--mode missions --turns 30" ;;
    combat) echo "--mode combat --seeds 5,6 --players 3 --turns 100 --levels hardRules,medium" ;;
    full) echo "--mode full --seeds 5,6 --players 3 --turns 100 --levels hardRules,medium" ;;
  esac
}

# Whether the tool of the checkout $1 can play the set $2: a set of a new mode is unknown to an older base.
knows_set() {
  local mode
  mode=$(set_mode "$2")
  [ "$mode" = free ] || grep -q "^const determinismModes = .*'$mode'" "$1/packages/game_core/tool/determinism_check.dart"
}

# Compiles the tool of the checkout $1 to $2 (once: the sets then run side by side).
compile_tool() {
  ( cd "$1/packages/game_core" && dart pub get > /dev/null 2>&1 && dart compile kernel tool/determinism_check.dart -o "$2" > "$2.log" 2>&1 )
}

# Plays the set $2 with the tool compiled to $1, its output to $3; the exit code is left in $3.status.
start_set() {
  while [ "$(jobs -rp | wc -l)" -ge "${DETERMINISM_JOBS:-$(nproc 2>/dev/null || echo 2)}" ]; do wait -n; done
  (
    if [ -f "$1" ]; then
      # shellcheck disable=SC2046
      dart "$1" $(set_args "$2") > "$3" 2>&1
      echo $? > "$3.status"
    else
      cat "$1.log" > "$3"
      echo 1 > "$3.status"
    fi
  ) &
}

finished() { [ "$(cat "$1.status" 2>/dev/null)" = 0 ]; }

# Only the result lines count: `players N seed S: ...` per game and `mission <id>: ...` per mission (the time is a timing,
# not a result). What a start prints on the way is log noise.
strip() { grep -E '^(players|mission) ' "$1" | sed -E 's/ *\([0-9]+ ms\)//'; }

# The ids of the missions among the differing lines of the diff $1.
mission_ids() { sed -nE 's/^[<>] mission ([^:]+):.*/\1/p' "$1" | sort -u; }
