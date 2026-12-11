#!/bin/bash
# Run from any checkout. This does not publish or notarize the image.
set -euo pipefail
cd "$(dirname "$0")/.."
flutter build macos --release --no-pub
app=build/macos/Build/Products/Release/Deckcode.app
out=build/distribution
mkdir -p "$out"
stage=$(mktemp -d)
trap 'rm -r "$stage"' EXIT
ditto "$app" "$stage/Deckcode.app"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -ov -volname Deckcode -srcfolder "$stage" -format UDZO "$out/Deckcode.dmg"
hdiutil verify "$out/Deckcode.dmg"
cd "$out"
shasum -a 256 Deckcode.dmg > Deckcode.dmg.sha256
cat Deckcode.dmg.sha256
