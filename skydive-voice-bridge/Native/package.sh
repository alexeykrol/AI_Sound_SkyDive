#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
stage=$(mktemp -d .build/.dmg.XXXXXXXX)
app="Voice Bridge Native.app"
dmg=.build/Voice-Bridge-Native-arm64.dmg
ditto ".build/$app" "$stage/$app"
codesign --verify --strict --deep "$stage/$app"
ln -s /Applications "$stage/Applications"
hdiutil create -ov -format UDZO -volname "Voice Bridge Native" -srcfolder "$stage" "$dmg"
hdiutil verify "$dmg"
shasum -a 256 "$dmg"
