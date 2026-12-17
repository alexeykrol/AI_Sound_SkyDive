#!/bin/bash
set -euo pipefail
umask 077
cd "$(dirname "$0")"
out="${VB_BUILD_DIR:-.build}"
if [[ -L "$out" ]]; then echo "Refusing a symlinked build directory" >&2; exit 1; fi
mkdir -p "$out"
stage=$(mktemp -d "$out/.voice.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
bundle="$stage/Voice Bridge.app"
app="$bundle/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
swift make-icon.swift "$stage/VoiceBridge.iconset"
iconutil -c icns -o "$app/Resources/VoiceBridge.icns" "$stage/VoiceBridge.iconset"
cat > "$app/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIconFile</key><string>VoiceBridge.icns</string>
<key>CFBundleName</key><string>Voice Bridge</string>
<key>CFBundleIdentifier</key><string>local.aisound.VoiceBridgeNeural</string>
<key>CFBundleExecutable</key><string>VoiceBridge</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.3.0</string>
<key>CFBundleVersion</key><string>6</string>
<key>LSMultipleInstancesProhibited</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
mkdir "$app/Resources/Speech"
cp worker.py synth.py output_stream.py model-manifest.json "$app/Resources/Speech/"
plutil -insert VoiceBridgeDirectoryID -string "$(stat -f '%i' .)" "$app/Info.plist"
plutil -insert VoiceBridgeRuntime -string "$(pwd -P)" "$app/Info.plist"
swiftc Sources/Placement.swift Sources/Clipboard.swift Sources/Shortcut.swift Sources/main.swift Sources/Neural.swift Sources/Panel.swift Sources/Engine.swift -o "$app/MacOS/VoiceBridge"
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"
target="$out/Voice Bridge.app"
if [[ -L "$target" ]]; then echo "Refusing symlinked app" >&2; exit 1; fi
if [[ -e "$target" ]]; then
    [[ "$(plutil -extract CFBundleIdentifier raw "$target/Contents/Info.plist")" == local.aisound.VoiceBridgeNeural ]] || exit 1
    mv "$target" "$stage/old.app"
fi
if ! mv "$bundle" "$target"; then
    if [[ -d "$stage/old.app" ]]; then mv "$stage/old.app" "$target" || trap - EXIT; fi
    exit 1
fi
