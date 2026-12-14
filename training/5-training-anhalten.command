#!/bin/zsh
# Double click: stops the training. Finished games stay saved.
source "$(dirname "$0")/_common.sh"
if ! training_runs; then
  echo "Es läuft kein Training."
  pause
  exit 0
fi
# The loop first, so that it does not start the trainer again.
kill "$(cat "$RESULTS/lauf.pid")"
pkill -f "$RESULTS/bin/nn-train --out"
rm -f "$RESULTS/lauf.pid"
echo "Das Training ist angehalten. Weiter geht es mit 1-training-starten.command."
pause
