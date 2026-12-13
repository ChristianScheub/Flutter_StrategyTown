#!/usr/bin/env bash
# Renders the pictures of docs/pr-screenshots/ with the real screens: the
# widget test flutter_app/test/screenshots/pr_screenshots_test.dart draws a
# seeded game (Medium computer players, a few dozen rounds) with real fonts and
# writes one PNG per view. Then the PNGs above 400 KB are shrunk (256 colours)
# with pngquant or, if that is missing, Pillow.
#
#   tool/pr_screenshots.sh [output directory]
#
# Needs Flutter on the PATH, and the Roboto, MaterialIcons and Noto Color Emoji
# fonts (see flutter_app/test/screenshots/shot_tools.dart for the paths).
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
out="$(mkdir -p "${1:-$root/docs/pr-screenshots}" && cd "${1:-$root/docs/pr-screenshots}" && pwd)"

cd "$root/flutter_app"
flutter test test/screenshots/pr_screenshots_test.dart \
  --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR="$out"

if command -v pngquant >/dev/null 2>&1; then
  find "$out" -name '*.png' -size +400k -exec pngquant --force --ext .png 256 {} \; || true
else
  python3 - "$out" <<'PY'
import os, sys, glob
from PIL import Image
for f in sorted(glob.glob(sys.argv[1] + '/*.png')):
    if os.path.getsize(f) <= 400 * 1024:
        continue
    im = Image.open(f).convert('RGB')
    im.quantize(colors=256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.FLOYDSTEINBERG).save(f, optimize=True)
PY
fi
ls -l "$out"
