#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
args=(-c release --product QuickNumpad)
if [[ "${1:-}" == --universal ]]; then args+=(--arch arm64 --arch x86_64); fi
swift build "${args[@]}"
bin=$(swift build "${args[@]}" --show-bin-path)
app="$PWD/dist/QuickNumpad.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/QuickNumpad" "$app/Contents/MacOS/QuickNumpad"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp LICENSE "$app/Contents/Resources/LICENSE"
codesign --force --options runtime --sign "${SIGN_IDENTITY:--}" "$app"
codesign --verify --strict "$app"
printf '%s\n' "$app"
