#!/bin/zsh
# The training itself, started in the background by 1-training-starten.command.
# Starts the trainer again if it dies; finished games are not played twice.
# Arguments: <results folder> <run folder> [options of the trainer]
RESULTS="$1"
RUN="$2"
shift 2
echo $$ > "$RESULTS/lauf.pid"
restarts=0
while true; do
  started=$(date +%s)
  "$RESULTS/bin/nn-train" --out "$RUN" "$@" 2>&1 \
    | grep --line-buffered -vE "Startposition|Siedler erstellt|Anzahl KI|erfolgreich initialisiert|GameState.empty" \
    >> "$RESULTS/training.log"
  code=${pipestatus[1]}
  [ "$code" = "0" ] && break
  # Only failures in quick succession count towards giving up.
  [ $(($(date +%s) - started)) -gt 3600 ] && restarts=0
  restarts=$((restarts + 1))
  if [ $restarts -gt 5 ]; then
    echo "$(date '+%d.%m. %H:%M') Aufgegeben: das Training ist sechsmal kurz nacheinander abgebrochen (Code $code)." >> "$RESULTS/training.log"
    break
  fi
  echo "$(date '+%d.%m. %H:%M') Training abgebrochen (Code $code), neuer Versuch in einer Minute." >> "$RESULTS/training.log"
  sleep 60
done
rm -f "$RESULTS/lauf.pid"
