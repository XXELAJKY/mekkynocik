#!/bin/bash
# Builds dist/Mekkynocik.app and a zip of it (Apple Silicon).
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
BIN="$(swift build -c release --show-bin-path)/Mekkynocik"
APP="dist/Mekkynocik.app"
rm -rf dist
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/Mekkynocik"
cp scripts/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"
ditto -c -k --keepParent "$APP" dist/Mekkynocik.zip
