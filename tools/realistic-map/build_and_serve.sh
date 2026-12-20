#!/bin/sh
# Builds the web app and serves it. Usage: tools/realistic-map/build_and_serve.sh <build-dir> <port>
# Needs the environment of the project (see docs/realistic-map/contracts.md, "Environment").
set -e
DIR="$1"; PORT="$2"
(cd "$(dirname "$0")/../../flutter_app" && flutter build web --release --no-tree-shake-icons --no-web-resources-cdn -o "$DIR")
(cd "$DIR" && python3 -m http.server "$PORT" >/dev/null 2>&1 &)
echo "serving $DIR on $PORT"
