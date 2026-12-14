#!/bin/zsh
# Double click: shows how far the training is.
source "$(dirname "$0")/_common.sh"
if training_runs; then
  echo "Das Training läuft."
else
  echo "Das Training läuft NICHT."
fi
echo
dart run tool/training/status.dart "$RUN"
if [ -f "$RESULTS/training.log" ]; then
  echo
  echo "Letzte Meldungen:"
  tail -5 "$RESULTS/training.log"
fi
pause
