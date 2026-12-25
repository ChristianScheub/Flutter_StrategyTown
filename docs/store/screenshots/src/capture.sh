#!/usr/bin/env bash
# All store pictures from scratch: builds the web app, makes the seeded game, photographs it and adds the captions.
# Needs Flutter on the PATH (. tool/sdk_env.sh), Node with Playwright and Chromium, Python 3.
#   docs/store/screenshots/src/capture.sh
# A new name or new lines only: edit captions.json and run `node compose.mjs` (the raw pictures are kept in ../raw).
set -euo pipefail
src="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$src/../../../.." && pwd)"
raw="$src/../raw"
work="$(mktemp -d)"
test_copy="$root/flutter_app/test/screenshots/zz_store_export_test.dart"
server=""
trap 'rm -rf "$work" "$test_copy"; [ -z "$server" ] || kill "$server"' EXIT

(cd "$root/flutter_app" && flutter pub get && flutter build web --release --no-web-resources-cdn)
cp "$src/export_save_test.dart" "$test_copy"
(cd "$root/flutter_app" && flutter test test/screenshots/zz_store_export_test.dart --dart-define=OUT="$work")
python3 -m http.server 8799 -d "$root/flutter_app/build/web" >/dev/null 2>&1 &
server=$!
sleep 2
for lang in de en; do node "$src/shoot.mjs" http://localhost:8799/ "$work" "$raw/$lang" "$lang"; done
node "$src/compose.mjs" "$raw"
