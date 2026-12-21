#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="build/ClipNook.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Assets/ClipNook.icns "$app/Contents/Resources/"
cp Info.plist "$app/Contents/Info.plist"
sdk="$(xcrun --sdk macosx --show-sdk-path)"
xcrun swiftc -O -sdk "$sdk" -target "$(uname -m)-apple-macosx13.0" \
  Sources/main.swift Sources/ImageShelf.swift -o "$app/Contents/MacOS/ClipNook"
codesign --force --sign - "$app"
printf '%s\n' "$PWD/$app"
