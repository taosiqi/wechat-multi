#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="${APP_PATH:-$HOME/Desktop/WeChatMulti.app}"
BIN="$ROOT/build/WeChatMultiManager"

mkdir -p "$ROOT/build" "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -parse-as-library \
  -target arm64-apple-macosx14.0 \
  -O \
  -framework SwiftUI \
  -framework AppKit \
  "$ROOT/Sources/WeChatMultiManager.swift" \
  -o "$BIN"

cp "$BIN" "$APP/Contents/MacOS/WeChatMultiManager"
cp "$ROOT/Info.plist" "$APP/Contents/Info.plist"
codesign --force --deep --sign - --timestamp=none "$APP"

echo "Built: $APP"
