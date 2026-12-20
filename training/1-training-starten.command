#!/bin/zsh
# Double click: starts the training in the background, or goes on where it stopped.
source "$(dirname "$0")/_common.sh"
if training_runs; then
  echo "Das Training läuft schon. Du musst nichts tun."
  echo "Stand ansehen: 2-stand-ansehen.command"
  pause
  exit 0
fi
warn_if_busy
echo "Training wird vorbereitet (etwa eine Minute) ..."
mkdir -p "$RESULTS/bin"
dart compile exe tool/training/train.dart -o "$RESULTS/bin/nn-train" > /dev/null || { echo "Fehler beim Bauen."; pause; exit 1; }
nohup caffeinate -i -s zsh "$FOLDER/_lauf.sh" "$RESULTS" "$RUN" --generations 1000 --mix full --games 10 --sigma 0.1 --lr 0.02 --from "$RESULTS/lauf3/state.json" "$@" > /dev/null 2>&1 &!
sleep 2
echo
if training_runs; then
  echo "Das Training läuft jetzt im Hintergrund."
  echo "Du kannst dieses Fenster schließen, es läuft trotzdem weiter."
  echo "Stand ansehen: 2-stand-ansehen.command"
  echo "Anhalten:      5-training-anhalten.command"
  echo "Nach einem Neustart des Macs einfach wieder diese Datei doppelklicken."
else
  echo "Das Training ist nicht gestartet. Bitte nachsehen: $RESULTS/training.log"
fi
pause
