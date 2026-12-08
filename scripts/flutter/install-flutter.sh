#!/usr/bin/env bash
# Installs the pinned Flutter SDK (.flutter-version) for Codespaces, with web
# support only: no Android/iOS toolchains or artifacts are downloaded.
#
# Location: /workspaces/.tools/flutter-<version>, linked as /workspaces/.tools/flutter
# (outside the repository, so it is never committed, and on the persistent
# /workspaces volume, so a container rebuild does not download it again).
# Older versions are removed to save Codespaces storage.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
VERSION="$(tr -d '[:space:]' < "$ROOT/.flutter-version")"
TOOLS="${DISHIP_TOOLS_DIR:-/workspaces/.tools}"
TARGET="$TOOLS/flutter-$VERSION"
LINK="$TOOLS/flutter"

mkdir -p "$TOOLS"
if [ -x "$TARGET/bin/flutter" ]; then
  echo "Flutter $VERSION already installed at $TARGET"
else
  echo "Installing Flutter $VERSION (shallow clone of the release tag)..."
  rm -rf "$TARGET.partial"
  git clone --quiet --depth 1 --branch "$VERSION" https://github.com/flutter/flutter.git "$TARGET.partial"
  mv "$TARGET.partial" "$TARGET"
fi
ln -sfn "$TARGET" "$LINK"
for old in "$TOOLS"/flutter-*; do
  if [ "$old" != "$TARGET" ] && [ -d "$old" ]; then
    echo "Removing old SDK $old"
    rm -rf "$old"
  fi
done

export PATH="$LINK/bin:$PATH"
flutter config --no-analytics --no-cli-animations >/dev/null
dart --disable-analytics >/dev/null 2>&1 || true
# Web artifacts only (Android and iOS apps are built in CI, not here).
flutter precache --web --no-android --no-ios

ACTUAL="$(flutter --version --machine | sed -n 's/.*"frameworkVersion": *"\([^"]*\)".*/\1/p')"
if [ "$ACTUAL" != "$VERSION" ]; then
  echo "WARNING: flutter reports version '$ACTUAL', expected '$VERSION'" >&2
fi
flutter --version
