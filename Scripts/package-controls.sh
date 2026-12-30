#!/bin/bash
# Build the macOS 27 control and produce matching App Intents metadata for
# the two processes. The host owns the driver, credentials and permissions.
set -euo pipefail
host="$1/Contents"
sdkver="$(xcrun --sdk macosx --show-sdk-version)"
if (( ${sdkver%%.*} < 27 )); then
    echo "Skipping Control Center. It requires the macOS 27 SDK."
    exit 0
fi
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
plugin="$host/PlugIns/AfterglowControls.appex"
ext="$plugin/Contents"
mkdir -p "$ext/MacOS" "$ext/Resources" "$host/Resources"
cp "$root/Controls/Info.plist" "$ext/Info.plist"
for field in CFBundleShortVersionString CFBundleVersion CFBundleDisplayName CFBundleIdentifier; do
    value="$(plutil -extract "$field" raw -o - "$host/Info.plist")"
    if [[ "$field" == CFBundleIdentifier ]]; then value="$value.Controls"; fi
    plutil -insert "$field" -string "$value" "$ext/Info.plist"
done
arch="$(uname -m)"
sdk="$(xcrun --sdk macosx --show-sdk-path)"
tools="$(xcode-select -p)/Toolchains/XcodeDefault.xctoolchain"
xcbuild="$(xcodebuild -version | awk '/Build version/ {print $3}')"
intent="$root/Sources/LumenUI/ToggleLidIntent.swift"
control="$root/Controls/Control.swift"
printf '%s\n' '["AppIntent"]' > "$tmp/protocols.json"

# SwiftPM already linked LumenUI into the app. Re-extract just its shared
# intent so packaging is independent of the SwiftPM build directory layout.
extract_metadata() {
    local module="$1" target="$2" resources="$3"
    shift 3
    local triple="$arch-apple-macosx$target"
    local flags=(-target "$triple" -sdk "$sdk" -module-name "$module" -parse-as-library
        -O -whole-module-optimization -Xfrontend -const-gather-protocols-file
        -Xfrontend "$tmp/protocols.json" -emit-const-values-path "$tmp/$module.swiftconstvalues")
    if [[ "$module" == LumenUI ]]; then
        xcrun swiftc "${flags[@]}" -emit-object "$@" -o "$tmp/$module.o"
    else
        xcrun swiftc "${flags[@]}" -application-extension "$@" -o "$ext/MacOS/$module"
    fi
    printf '%s\n' "$@" > "$tmp/sources.list"
    printf '%s\n' "$tmp/$module.swiftconstvalues" > "$tmp/values.list"
    xcrun appintentsmetadataprocessor --output "$resources" --toolchain-dir "$tools" \
        --module-name "$module" --sdk-root "$sdk" --xcode-version "$xcbuild" \
        --platform-family macOS --deployment-target "$target" --target-triple "$triple" \
        --source-file-list "$tmp/sources.list" --swift-const-vals-list "$tmp/values.list" \
        --deployment-aware-processing
    grep -q "$module.ToggleLidIntent" "$resources/Metadata.appintents/extract.actionsdata"
    mkdir -p "$resources/zh-Hans.lproj"
    cp "$root/Controls/zh-Hans.lproj/Localizable.strings" "$resources/zh-Hans.lproj/"
}
minimum="$(plutil -extract LSMinimumSystemVersion raw -o - "$host/Info.plist")"
extract_metadata LumenUI "$minimum" "$host/Resources" "$intent"
extract_metadata AfterglowControls 27.0 "$ext/Resources" "$intent" "$control"
sign=(--force --sign "${SIGN_IDENTITY:--}" --options runtime)
if [[ "${SIGN_IDENTITY:--}" != "-" ]]; then sign+=(--timestamp); fi
codesign "${sign[@]}" \
    --entitlements "$root/Controls/Sandbox.entitlements" "$plugin"
