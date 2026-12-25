#!/bin/bash
# Builds build/distribution/Deckcode.dmg and its checksum. Publishes nothing.
#
# To sign and notarize it, so macOS opens it without a warning, set:
#   SIGN_IDENTITY   a "Developer ID Application: …" certificate in the keychain
#   NOTARY_PROFILE  credentials stored once with:
#                   xcrun notarytool store-credentials <profile>
# Both need a paid Apple Developer account. Without them the image still
# builds, and macOS blocks its first launch.
set -euo pipefail
cd "$(dirname "$0")/.."

identity=${SIGN_IDENTITY:-}
profile=${NOTARY_PROFILE:-}
if [[ -n $profile && -z $identity ]]; then
  echo "NOTARY_PROFILE needs SIGN_IDENTITY: Apple only notarizes signed apps." >&2
  exit 1
fi

flutter build macos --release --no-pub
out=build/distribution
mkdir -p "$out"
stage=$(mktemp -d)
trap 'rm -r "$stage"' EXIT
app="$stage/Deckcode.app"
dmg="$out/Deckcode.dmg"
ditto build/macos/Build/Products/Release/Deckcode.app "$app"

if [[ -n $identity ]]; then
  # Inside out: the app's signature covers the code nested in it.
  find "$app/Contents/Frameworks" -depth \
    \( -name '*.framework' -o -name '*.dylib' \) -print0 |
    xargs -0 -n 1 codesign --force --timestamp --options runtime --sign "$identity"
  codesign --force --timestamp --options runtime \
    --entitlements macos/Runner/Release.entitlements --sign "$identity" "$app"
  codesign --verify --deep --strict "$app"
fi

ln -s /Applications "$stage/Applications"
hdiutil create -quiet -ov -volname Deckcode -srcfolder "$stage" -format UDZO "$dmg"
if [[ -n $identity ]]; then
  codesign --force --timestamp --sign "$identity" "$dmg"
fi
if [[ -n $profile ]]; then
  xcrun notarytool submit "$dmg" --keychain-profile "$profile" --wait
  xcrun stapler staple "$dmg"
fi
hdiutil verify "$dmg"

# Last, because signing and stapling change the file.
cd "$out"
shasum -a 256 Deckcode.dmg > Deckcode.dmg.sha256
cat Deckcode.dmg.sha256
[[ -n $profile ]] || echo "Not notarized. See the top of tool/package_macos.sh."
