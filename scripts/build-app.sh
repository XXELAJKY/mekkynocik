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

# Media module (BSD-3-Clause), pinned to a reviewed commit.
MRA_COMMIT=9e9dcbe4f05e322a35e818c256b3e960c3a74f28
MRA=.build/mediaremote-adapter
rm -rf "$MRA"
git clone -q https://github.com/ungive/mediaremote-adapter "$MRA"
git -C "$MRA" checkout -q "$MRA_COMMIT"
cmake -S "$MRA" -B "$MRA/build" -DCMAKE_BUILD_TYPE=Release >/dev/null
cmake --build "$MRA/build" --target MediaRemoteAdapter >/dev/null
mkdir -p "$APP/Contents/Frameworks" "$APP/Contents/Resources"

# App icon from the 1024 px drawing.
ICONSET=.build/AppIcon.iconset
rm -rf "$ICONSET" && mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z $s $s assets/icon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) assets/icon.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
cp -R "$MRA/build/MediaRemoteAdapter.framework" "$APP/Contents/Frameworks/"
cp "$MRA/bin/mediaremote-adapter.pl" "$APP/Contents/Resources/"
cp "$MRA/LICENSE" "$APP/Contents/Resources/mediaremote-adapter-LICENSE.txt"

codesign --force --sign - "$APP/Contents/Frameworks/MediaRemoteAdapter.framework"
codesign --force --sign - "$APP"
ditto -c -k --keepParent "$APP" dist/Mekkynocik.zip
