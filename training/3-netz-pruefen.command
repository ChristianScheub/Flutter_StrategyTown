#!/bin/zsh
# Double click: lets the trained network play every kind of opponent and
# compares it with the network in the game.
source "$(dirname "$0")/_common.sh"
warn_if_busy
echo "Wie gründlich?"
echo "  1 = schnell   (etwa 140 Partien je Netz, grobes Bild)"
echo "  2 = normal    (etwa 280 Partien je Netz)"
echo "  3 = gründlich (etwa 700 Partien je Netz, dauert viele Stunden)"
read -r "?Zahl eingeben und Enter: " choice
case "$choice" in
  1) games=10 ;;
  3) games=50 ;;
  *) games=20 ;;
esac
echo "Prüfung wird vorbereitet ..."
mkdir -p "$RESULTS/bin"
dart compile exe tool/training/check.dart -o "$RESULTS/bin/nn-check" > /dev/null || { echo "Fehler beim Bauen."; pause; exit 1; }
report="$RESULTS/pruefung-$(date +%Y-%m-%d-%H%M).txt"
caffeinate -i -s "$RESULTS/bin/nn-check" --net "$RUN" --games "$games" "$@" 2>&1 | grep --line-buffered -vE "Startposition|Siedler erstellt|Anzahl KI|erfolgreich initialisiert|GameState.empty" | tee "$report"
echo
echo "Das Ergebnis steht auch in: $report"
pause
