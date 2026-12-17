#!/bin/bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
out="${VB_BUILD_DIR:-.build}"
lab=.build/lab
helper="$lab/.build/release/NativeVoice"
[[ -x "$helper" && -s "$lab/Notices.txt" ]] || { echo "Build NativeVoice and Notices.txt first" >&2; exit 1; }
[[ ! -L "$out" ]] || exit 1
mkdir -p "$out"
stage=$(mktemp -d "$out/.native.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
bundle="$stage/Voice Bridge Native.app"
app="$bundle/Contents"
bin="$app/MacOS"
res="$app/Resources"
mkdir -p "$bin" "$res"
swift make-icon.swift "$stage/VoiceBridge.iconset"
iconutil -c icns -o "$res/VoiceBridge.icns" "$stage/VoiceBridge.iconset"
cat > "$app/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIconFile</key><string>VoiceBridge.icns</string>
<key>CFBundleName</key><string>Voice Bridge Native</string>
<key>CFBundleIdentifier</key><string>local.aisound.VoiceBridgeNative</string>
<key>CFBundleExecutable</key><string>VoiceBridgeNative</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.2.0</string>
<key>CFBundleVersion</key><string>2</string>
<key>LSMinimumSystemVersion</key><string>26.2</string>
<key>LSMultipleInstancesProhibited</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
swiftc -O -D NATIVE_MLX Native/{ModelStore,Setup}.swift Sources/{Placement,Clipboard,Shortcut,main,Neural,Panel,Engine}.swift -o "$bin/VoiceBridgeNative"
cp model-manifest.json "$lab/Notices.txt" "$res/"
cp "$helper" "$lab"/Runtime/lib/{libmlx.dylib,libjaccl.dylib} "$bin/"
# Keep non-executable Metal data in Resources for strict bundle signing.
cp "$lab/Runtime/lib/mlx.metallib" "$res/"
ln -s ../Resources/mlx.metallib "$bin/mlx.metallib"
otool -l "$bin/NativeVoice" | grep -F 'path @executable_path (offset' >/dev/null
# Finder copies may be installed for other accounts on the same Mac.
chmod 755 "$bundle" "$app" "$bin" "$res" "$bin"/{libjaccl.dylib,libmlx.dylib,NativeVoice,VoiceBridgeNative}
chmod 644 "$app/Info.plist" "$res"/*
sign=(--force --sign "${VB_SIGN_IDENTITY:--}")
if [[ -n "${VB_SIGN_IDENTITY:-}" ]]; then sign+=(--options runtime --timestamp); fi
for code in "$bin"/{libjaccl.dylib,libmlx.dylib,NativeVoice}; do
    codesign "${sign[@]}" "$code"
done
codesign "${sign[@]}" "$bundle"
chmod -R a+rX "$bundle"
codesign --verify --deep --strict "$bundle"
target="$out/Voice Bridge Native.app"
[[ ! -L "$target" ]] || exit 1
if [[ -e "$target" ]]; then
    [[ "$(plutil -extract CFBundleIdentifier raw "$target/Contents/Info.plist")" == local.aisound.VoiceBridgeNative ]] || exit 1
    mv "$target" "$stage/old.app"
fi
if ! mv "$bundle" "$target"; then
    if [[ -d "$stage/old.app" ]]; then mv "$stage/old.app" "$target" || trap - EXIT; fi
    exit 1
fi
echo "$target"
