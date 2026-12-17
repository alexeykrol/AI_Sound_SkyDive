#!/bin/bash
# Synthetic checkout only. No user app, pasteboard, network or real voices.
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
src="$tmp/Test Project/skydive-voice-bridge"
mkdir -p "$src"
cp ../install.sh "$src/.."
cp -R Sources build-voice.sh make-icon.swift worker.py synth.py output_stream.py model-manifest.json "$src/"
cd "$src"
mkdir "$tmp/untouched"
ln -s "$tmp/untouched" .build
if bash build-voice.sh; then exit 1; fi
test -z "$(ls -A "$tmp/untouched")"
unlink .build
mkdir "$tmp/Apps"
app="$tmp/Apps/Voice Bridge.app"
ln -s "$tmp/untouched" "$app"
if bash ../install.sh "$tmp/Apps"; then exit 1; fi
test -z "$(ls -A "$tmp/untouched")"
unlink "$app"
bash ../install.sh "$tmp/Apps"
codesign --verify --strict "$app"
if bash ../install.sh "$tmp/Apps"; then exit 1; fi
for file in worker.py synth.py output_stream.py model-manifest.json; do
    cmp "$file" "$app/Contents/Resources/Speech/$file"
done
mkdir -p .venv/bin
chmod 0777 .venv
# Rejection must happen before any interpreter invocation.
printf '#!/bin/sh\ntouch "%s"\n' "$tmp/invoked" > .venv/bin/python
chmod 700 .venv/bin/python
if "$app/Contents/MacOS/VoiceBridge" --silent-test; then exit 1; fi
test ! -e "$tmp/invoked"
chmod 0700 .venv
cd ..
mv skydive-voice-bridge original
mkdir -p skydive-voice-bridge/.build
mv original/.venv skydive-voice-bridge/
if "$app/Contents/MacOS/VoiceBridge" --silent-test; then exit 1; fi
test ! -e "$tmp/invoked"
echo "OK installer, bundle resources, runtime guards"
