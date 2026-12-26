#!/usr/bin/env bash
# Renders the pictures of the concept. Works on a throwaway copy of the repository: nothing in this checkout's app changes.
# Needs the Flutter SDK (. tool/sdk_env.sh), Python with Pillow and the DejaVu fonts.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../../../.." && pwd)"
work="$(mktemp -d)"
git -C "$root" worktree add -q --detach "$work/app" HEAD
trap 'git -C "$root" worktree remove --force "$work/app"' EXIT
cp "$here/map_editor_mock.dart" "$here/map_editor_shots_test.dart" "$work/app/flutter_app/test/screenshots/"
git -C "$work/app" apply "$here/setup_screen_mock.patch"
# The screenshot tools look for the fonts of a Flutter SDK in /opt/fl/flutter.
flutter_root="$(dirname "$(dirname "$(command -v flutter)")")"
sed -i "s#/opt/fl/flutter#$flutter_root#" "$work/app/flutter_app/test/screenshots/shot_tools.dart"
(cd "$work/app/flutter_app" && flutter pub get && flutter test test/screenshots/map_editor_shots_test.dart \
  --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR="$work/raw")
python3 "$here/compose.py" "$work/raw" "$here/../images"
