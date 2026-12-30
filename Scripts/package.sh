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
icon="${4:-$(dirname "$0")/../Brand/AppIcon.icns}"
cp "$icon" "$app/Contents/Resources/AppIcon.icns"
bash "$(dirname "$0")/package-controls.sh" "$app"
sign=(--force --sign "${SIGN_IDENTITY:--}" --options runtime)
if [[ "${SIGN_IDENTITY:--}" != "-" ]]; then sign+=(--timestamp); fi
codesign "${sign[@]}" "$app"
codesign --verify --deep --strict --verbose=1 "$app"
