#!/usr/bin/env bash
# Puts the Flutter SDK (which carries the Dart SDK) on the PATH, and installs it first when it is missing.
# For a container that has neither (Linux x64, `curl` and `tar` with xz). Source it, do not run it:
#
#   . tool/sdk_env.sh
#   dart --version && flutter --version
#
# The SDK lives outside the repository (default /opt/flutter, override with FLUTTER_ROOT). CI uses the
# `stable` channel (`.github/workflows/tests.yml`: dart-lang/setup-dart and subosito/flutter-action, no
# pinned version); FLUTTER_VERSION is the stable release that was current when this file was written and
# is recorded in docs/concept/arsenal/analysis/baseline-*.md. The archives come from storage.googleapis.com.
FLUTTER_VERSION=${FLUTTER_VERSION:-3.50.3}
FLUTTER_ROOT=${FLUTTER_ROOT:-/opt/flutter}

if [ ! -x "$FLUTTER_ROOT/bin/flutter" ]; then
  _archive=flutter_linux_${FLUTTER_VERSION}-stable.tar.xz
  _dir=$(mktemp -d)
  echo "installing Flutter $FLUTTER_VERSION into $FLUTTER_ROOT ..."
  curl -fsS -o "$_dir/$_archive" "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/$_archive" \
    && tar -xJf "$_dir/$_archive" -C "$(dirname "$FLUTTER_ROOT")" \
    || echo "could not install Flutter (see /root/.ccr/README.md when the proxy refuses a host)" >&2
  rm -rf "$_dir"; unset _archive _dir
  # Flutter refuses to run in a checkout owned by another user and warns when it runs as root.
  git config --global --add safe.directory "$FLUTTER_ROOT" 2>/dev/null
fi

export PATH="$FLUTTER_ROOT/bin:$PATH"
export BOT=true                      # no "running as root" warning in a container
export FLUTTER_SUPPRESS_ANALYTICS=true
