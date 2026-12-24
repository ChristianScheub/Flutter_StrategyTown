#!/usr/bin/env bash
# Renders the pictures of docs/pr-screenshots/map/ with the real screens: the
# widget test flutter_app/test/screenshots/map_screenshots_test.dart draws the
# world (rivers, a sea with islands, the home land) with real fonts. Then the
# PNGs above 400 KB are shrunk (256 colours) with Pillow.
#
#   tool/map_screenshots.sh [output directory]
#
# Needs Flutter on the PATH, Python with Pillow, and the fonts named in
# flutter_app/test/screenshots/shot_tools.dart.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
out="$(mkdir -p "${1:-$root/docs/pr-screenshots/map}" && cd "${1:-$root/docs/pr-screenshots/map}" && pwd)"

cd "$root/flutter_app"
flutter test test/screenshots/map_screenshots_test.dart \
  --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR="$out"

python3 - "$out" <<'PY'
import glob, os, sys
from PIL import Image
out = sys.argv[1]
for f in sorted(glob.glob(out + '/*.png')):
    if os.path.getsize(f) <= 400 * 1024:
        continue
    im = Image.open(f).convert('RGB')
    im.quantize(colors=256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.FLOYDSTEINBERG).save(f, optimize=True)
PY
ls -l "$out"
