#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
stage=$(mktemp -d .build/.dmg.XXXXXXXX)
trap 'rm -rf -- "$stage"' EXIT
app="Voice Bridge Native.app"
dmg=.build/Voice-Bridge-Native-arm64.dmg
ditto ".build/$app" "$stage/$app"
codesign --verify --strict --deep "$stage/$app"
ln -s /Applications "$stage/Applications"
hdiutil create -ov -format UDZO -volname "Voice Bridge Native" -srcfolder "$stage" "$dmg"
if [[ -n "${VB_SIGN_IDENTITY:-}" ]]; then
    codesign --force --timestamp --sign "$VB_SIGN_IDENTITY" "$dmg"
    codesign --verify --strict "$dmg"
fi
hdiutil verify "$dmg"
shasum -a 256 "$dmg"
