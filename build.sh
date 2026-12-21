#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="build/SideClip.app"
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/Info.plist"
sdk="$(xcrun --sdk macosx --show-sdk-path)"
xcrun swiftc -O -sdk "$sdk" -target "$(uname -m)-apple-macosx13.0" \
  Sources/main.swift -o "$app/Contents/MacOS/SideClip"
codesign --force --sign - "$app"
printf '%s\n' "$PWD/$app"
