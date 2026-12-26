#!/bin/bash
# Builds build/Fiske.app.
#
#   scripts/build.sh              fast build for this Mac
#   scripts/build.sh --release    Apple silicon + Intel, plus build/Fiske.zip
#
# Signing is ad-hoc by default. Set SIGN_IDENTITY to your own certificate so macOS
# keeps the Accessibility permission between rebuilds.
set -euo pipefail
cd "$(dirname "$0")/.."

flags=(-c release)
[[ "${1:-}" == "--release" ]] && flags+=(--arch arm64 --arch x86_64)

swift build "${flags[@]}" --product Fiske
binary="$(swift build "${flags[@]}" --show-bin-path)/Fiske"

app=build/Fiske.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/Fiske"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/Fiske.icns "$app/Contents/Resources/Fiske.icns"
codesign --force --options runtime --sign "${SIGN_IDENTITY:--}" "$app"
codesign --verify --strict "$app"

if [[ "${1:-}" == "--release" ]]; then
    rm -f build/Fiske.zip
    ditto -c -k --keepParent "$app" build/Fiske.zip
fi
echo "Built $app"
