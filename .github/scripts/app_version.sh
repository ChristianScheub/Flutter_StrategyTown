#!/usr/bin/env bash
# Version for app builds, written to $GITHUB_ENV:
#   VERSION_NAME  from a tag vX.Y.Z, otherwise from flutter_app/pubspec.yaml (without +build)
#   BUILD_NUMBER  the workflow run number (always increases, Android versionCode / iOS build)
#   VERSION_LABEL for file names: the tag, or <version>-<short sha>
set -euo pipefail
if [[ "${GITHUB_REF_TYPE:-}" == "tag" && "${GITHUB_REF_NAME:-}" == v* ]]; then
  name="${GITHUB_REF_NAME#v}"
  label="$GITHUB_REF_NAME"
else
  name=$(sed -n 's/^version:[[:space:]]*\([^+[:space:]]*\).*/\1/p' flutter_app/pubspec.yaml)
  label="v${name}-${GITHUB_SHA::7}"
fi
{
  echo "VERSION_NAME=$name"
  echo "BUILD_NUMBER=${GITHUB_RUN_NUMBER:-1}"
  echo "VERSION_LABEL=$label"
} >> "$GITHUB_ENV"
echo "version $name, build ${GITHUB_RUN_NUMBER:-1}, label $label"
