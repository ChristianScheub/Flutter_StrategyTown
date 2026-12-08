#!/bin/zsh
# Keeps the neural-network training going without anybody watching:
#  - starts the trainer (resuming from the saved network) whenever it is not running,
#  - reads the trainer's options from tool/saves/train_args.txt on every start, so
#    changing that file and stopping the trainer restarts it with the new options,
#  - pushes the saved networks to the branch `nn-checkpoints` every 30 minutes,
#  - stops when the network has reached TARGET_GEN generations,
#  - keeps the Mac awake while it runs (caffeinate).
#
# Start it once, detached:   nohup zsh tool/train_watchdog.sh > /dev/null 2>&1 &
# Stop it:                   touch tool/saves/STOP_WATCHDOG   (or kill the script)
# Log:                       /tmp/claude-501/t/watchdog.log
#
# TARGET_GEN (default 200) is the generation count at which it ends.
CORE=$(cd "$(dirname "$0")/.." && pwd)
SAVES="$CORE/tool/saves"
LOG=${WATCHDOG_LOG:-/tmp/claude-501/t/watchdog.log}
TARGET_GEN=${TARGET_GEN:-200}
CHECK_EVERY=60
PUSH_EVERY=1800

mkdir -p "$(dirname "$LOG")"
say() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$LOG"; }

# The watchdog itself keeps the Mac awake too.
caffeinate -i -s -w $$ > /dev/null 2>&1 &

generation() {
  python3 -c "import json,sys; print(json.load(open('$SAVES/hard_net.json'))['generation'])" 2>/dev/null || echo 0
}

last_push=0
say "watchdog started (target generation $TARGET_GEN)"
while true; do
  if [ -f "$SAVES/STOP_WATCHDOG" ]; then
    say "stop file found: watchdog ends"
    rm -f "$SAVES/STOP_WATCHDOG"
    exit 0
  fi

  gen=$(generation)
  if [ "$gen" -ge "$TARGET_GEN" ]; then
    say "generation $gen reached the target $TARGET_GEN: stopping the trainer, pushing the final checkpoint and ending"
    pkill -f "dartvm.*train_es[.]dart"
    sleep 3
    zsh "$CORE/tool/push_checkpoint.sh" >> "$LOG" 2>&1
    exit 0
  fi

  # Match the Dart VM process itself: any other command line that merely mentions
  # the script name (a shell, a monitor) must not count as the trainer.
  if ! pgrep -f "dartvm.*train_es[.]dart" > /dev/null; then
    remaining=$(( TARGET_GEN - gen ))
    args=$(cat "$SAVES/train_args.txt" 2>/dev/null)
    run_log="/tmp/claude-501/t/train_wd_$(date +%m%d_%H%M%S).txt"
    say "trainer not running: starting it at generation $gen ($remaining to go), options: $args, log $run_log"
    ( cd "$CORE" && nohup dart run tool/train_es.dart --resume --generations "$remaining" ${=args} > "$run_log" 2>&1 & )
    sleep 15
    pid=$(pgrep -f "dartvm.*train_es[.]dart" | head -1)
    [ -n "$pid" ] && caffeinate -i -s -w "$pid" > /dev/null 2>&1 &
  fi

  now=$(date +%s)
  if [ $(( now - last_push )) -ge $PUSH_EVERY ]; then
    zsh "$CORE/tool/push_checkpoint.sh" >> "$LOG" 2>&1 && say "checkpoint step done"
    last_push=$now
  fi
  sleep $CHECK_EVERY
done
