#!/bin/zsh
# Double click: shows how far the training is. Safe while it runs.
source "$(dirname "$0")/_common.sh"
dart run tool/training/status.dart "$RUN"
pause
