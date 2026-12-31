#!/usr/bin/env bash
# Runs the debug APK built from integration_test/nightly_test.dart on the
# emulator. Screenshots land in build/screenshots.
#
#   tool/e2e/run_android.sh [work directory]
set -euo pipefail
cd "$(dirname "$0")/../.."

work=${1:-/tmp/orion-e2e}
mkdir -p "$work"
adb=${ANDROID_HOME:?the Android SDK}/platform-tools/adb
apk=build/app/outputs/flutter-apk/app-debug.apk

# -g grants every permission up front. Nothing in a Flutter test can tap
# Android's own permission prompt, so a prompt would hang the run.
"$adb" -s emulator-5554 install -r -g "$apk"

"$adb" -s emulator-5554 logcat -c
"$adb" -s emulator-5554 logcat > "$work/device.log" &
logcat=$!

trap 'kill $logcat 2>/dev/null || true' EXIT

timeout 40m flutter drive \
  --driver=test_driver/integration_test.dart \
  --use-application-binary="$apk" \
  --device-id emulator-5554
