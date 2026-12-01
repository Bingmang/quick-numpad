#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

./scripts/build-app.sh --universal
app="$PWD/dist/QuickNumpad.app"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")
image="$PWD/dist/QuickNumpad-$version.dmg"

staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT
ditto "$app" "$staging/QuickNumpad.app"
ln -s /Applications "$staging/Applications"

hdiutil create -volname "QuickNumpad $version" -srcfolder "$staging" -format UDZO -ov "$image"
hdiutil verify "$image"
printf '%s\n' "$image"
