#!/bin/bash
set -eu
cd "$(dirname "$0")"
bundle="${VB_BUILD_DIR:-.build}/Voice Bridge.app"
app="$bundle/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
swift make-icon.swift .build/VoiceBridge.iconset
iconutil -c icns -o "$app/Resources/VoiceBridge.icns" .build/VoiceBridge.iconset
cat > "$app/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIconFile</key><string>VoiceBridge.icns</string>
<key>CFBundleName</key><string>Voice Bridge</string>
<key>CFBundleIdentifier</key><string>local.aisound.VoiceBridgeNeural</string>
<key>CFBundleExecutable</key><string>VoiceBridge</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.2.0</string>
<key>CFBundleVersion</key><string>4</string>
<key>LSMultipleInstancesProhibited</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
plutil -insert VoiceBridgeRuntime -string "$(pwd -P)" "$app/Info.plist"
swiftc Sources/Clipboard.swift Sources/Shortcut.swift Sources/main.swift Sources/Neural.swift Sources/Panel.swift Sources/Engine.swift -o "$app/MacOS/VoiceBridge"
codesign --force --sign - "$bundle"
