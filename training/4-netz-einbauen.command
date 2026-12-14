#!/bin/zsh
# Double click: puts the trained network into the game (in this folder only).
source "$(dirname "$0")/_common.sh"
echo "Damit ersetzt du das Netz im Spiel durch das trainierte."
echo "Mach das nur, wenn die Prüfung (Datei 3) 'klar besser' gesagt hat."
read -r "?Wirklich einbauen? (j/n) " answer
[ "$answer" = "j" ] && dart run tool/training/install.dart "$RUN"
pause
