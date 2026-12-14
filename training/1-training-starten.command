#!/bin/zsh
# Double click: starts the training, or goes on where it stopped.
source "$(dirname "$0")/_common.sh"
warn_if_busy
echo "Training wird vorbereitet (etwa eine Minute) ..."
mkdir -p "$RESULTS/bin"
dart compile exe tool/training/train.dart -o "$RESULTS/bin/nn-train" > /dev/null || { echo "Fehler beim Bauen."; pause; exit 1; }
echo
echo "Das Training läuft jetzt. Du kannst den Mac in Ruhe lassen."
echo "Anhalten: dieses Fenster schließen. Beim nächsten Start geht es weiter."
echo "Ergebnisse: $RUN"
echo
caffeinate -i -s "$RESULTS/bin/nn-train" --out "$RUN" "$@" --generations 1000 2>&1 | grep --line-buffered -vE "Startposition|Siedler erstellt|Anzahl KI|erfolgreich initialisiert|GameState.empty" | tee -a "$RESULTS/training.log"
pause
