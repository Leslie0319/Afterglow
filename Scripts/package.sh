#!/bin/bash
set -euo pipefail
# Arguments: source Info.plist, executable, .app destination, optional .icns file.
plist="$1"
binary="$2"
app="$3"
executable="$(plutil -extract CFBundleExecutable raw -o - "$plist")"
if [[ "$app" != *.app || ! -x "$binary" || -z "$executable" ]]; then
    echo "Expected a compiled executable and a destination ending in .app" >&2
    exit 1
fi
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$plist" "$app/Contents/Info.plist"
cp "$binary" "$app/Contents/MacOS/$executable"
if [[ $# -ge 4 ]]; then
    cp "$4" "$app/Contents/Resources/AppIcon.icns"
else
    icons="$(mktemp -d)/AppIcon.iconset"
    mkdir -p "$icons"
    swift "$(dirname "$0")/icon.swift" "$icons"
    iconutil --convert icns --output "$app/Contents/Resources/AppIcon.icns" "$icons"
fi
bash "$(dirname "$0")/package-controls.sh" "$app"
codesign --force --sign "${SIGN_IDENTITY:--}" --options runtime "$app"
codesign --verify --deep --strict --verbose=1 "$app"
