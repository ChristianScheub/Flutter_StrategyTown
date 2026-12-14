# Shared by the .command files in this folder. Not meant to be started itself.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:$HOME/flutter/bin"
FOLDER="$(cd "$(dirname "$0")" && pwd)"
PACKAGE="$FOLDER/../packages/game_core"
# Results live next to the project folder, so updating the project never touches them.
RESULTS="${NN_RESULTS:-$FOLDER/../../nn-training}"
RUN="$RESULTS/lauf1"

pause() {
  echo
  read -r "?Fertig. Zum Schließen Enter drücken ... " _
}

if ! command -v dart > /dev/null; then
  echo "Dart wurde nicht gefunden. Bitte Flutter/Dart installieren."
  pause
  exit 1
fi

cd "$PACKAGE" || exit 1
mkdir -p "$RESULTS"
dart pub get > /dev/null 2>&1

# The background loop of this results folder, if it is running.
training_runs() {
  [ -f "$RESULTS/lauf.pid" ] && ps -o command= -p "$(cat "$RESULTS/lauf.pid")" 2>/dev/null | grep -q "_lauf.sh"
}

warn_if_busy() {
  if pgrep -f "nn-messung/bin|bin/nn-train|bin/nn-check" > /dev/null; then
    echo "ACHTUNG: Es läuft schon ein Training, eine Prüfung oder eine Messung."
    echo "Beides gleichzeitig macht alles sehr langsam."
    read -r "?Trotzdem weitermachen? (j/n) " answer
    [ "$answer" = "j" ] || exit 0
  fi
  if pmset -g batt | grep -q "Battery Power"; then
    echo "ACHTUNG: Der Mac läuft auf Akku. Bitte ans Netzteil hängen."
    read -r "?Trotzdem weitermachen? (j/n) " answer
    [ "$answer" = "j" ] || exit 0
  fi
}
