#!/usr/bin/env bash
set -euo pipefail

BORDERS_DIR="$HOME/.config/borders"
BINARY="$BORDERS_DIR/borders-appearance-watcher"
SOURCE="$BORDERS_DIR/appearance-watcher.swift"

SIGN_IDENTITY="${CODESIGN_IDENTITY:-}"
if [[ -z "$SIGN_IDENTITY" ]]; then
  # `|| true` so a missing identity (or SIGPIPE from head) does not abort before ad-hoc signing.
  SIGN_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null \
    | sed -n 's/.*"\(Apple Development:.*\)".*/\1/p' \
    | head -1 || true)"
fi

swiftc -O -o "$BINARY" "$SOURCE" -framework AppKit -framework Foundation

if [[ -n "$SIGN_IDENTITY" ]]; then
  codesign --force --sign "$SIGN_IDENTITY" --options runtime --timestamp "$BINARY"
else
  echo "No Apple Development signing identity found; ad-hoc signing the watcher." >&2
  echo "If macOS blocks it, create a development certificate in Xcode and re-run install-watcher.sh." >&2
  codesign --force --sign - "$BINARY"
fi

echo "Built and signed: $BINARY"
codesign -dv --verbose=2 "$BINARY" 2>&1 | sed -n '1,3p'
