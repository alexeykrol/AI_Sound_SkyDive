#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
bin="${VB_BUILD_DIR:-.build}/Voice Bridge.app/Contents/MacOS/VoiceBridge"
export VB_TEST_ID="$(uuidgen)"
for step in choose restore verify; do
    VB_PREF_STEP="$step" "$bin" --silent-test
done
"$bin" --layout-test
"$bin" --silent-test --compare-test
"$bin" --silent-test
"$bin" --silent-test --cancel-test
