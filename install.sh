#!/bin/bash
# Build on the destination Mac so the worker path points at this checkout.
set -euo pipefail
umask 077
cd "$(dirname "$0")/skydive-voice-bridge"
if [[ "$(uname -s)" != Darwin || "$(uname -m)" != arm64 ]]; then
    echo "Use a native Apple silicon Terminal on macOS." >&2
    exit 1
fi
if ! xcrun --find swiftc >/dev/null 2>&1; then
    echo "Install the Xcode Command Line Tools with xcode-select --install first." >&2
    exit 1
fi
folder="${1:-$HOME/Applications}"
target="$folder/Voice Bridge.app"
if [[ -e "$target" || -L "$target" ]]; then
    echo "Already installed at $target. Quit Voice Bridge and move the old app aside first." >&2
    exit 1
fi
unset VB_BUILD_DIR
bash build-voice.sh
codesign --verify --strict ".build/Voice Bridge.app"
mkdir -p "$folder"
# Atomically reserve the destination before copying. Never merge into an existing app.
mkdir "$target"
ditto ".build/Voice Bridge.app" "$target"
codesign --verify --strict "$target"
echo "Installed at $target"
echo "Open the app and select macOS for system voices. Keep this folder in place for Qwen."
