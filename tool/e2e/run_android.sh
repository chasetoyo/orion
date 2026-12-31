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

# Google Play services can ask to turn on "Location Accuracy" the first time an
# app wants a precise position. Like a permission prompt, nothing in a Flutter
# test can tap it. The screen is only read while the prompt is up, because
# reading it switches on accessibility in whatever is showing.
agree_to_location() {
  local screen tap
  while sleep 2; do
    "$adb" -s emulator-5554 shell dumpsys window 2>/dev/null |
      grep mCurrentFocus | grep -q LocationSettingsChecker || continue
    echo "Google's location prompt is up."
    screen=$("$adb" -s emulator-5554 exec-out uiautomator dump /dev/tty 2>/dev/null) || continue
    tap=$(tr '>' '\n' <<< "$screen" |
      sed -nE 's/.* text="(Turn on|OK|Yes|Agree)".* bounds="\[([0-9]+),([0-9]+)\]\[([0-9]+),([0-9]+)\]".*/\2 \3 \4 \5/p' |
      awk 'NR == 1 { print int(($1 + $3) / 2), int(($2 + $4) / 2) }')
    [[ -n $tap ]] || continue
    echo "Agreeing to Google's location prompt."
    # shellcheck disable=SC2086 # two numbers
    "$adb" -s emulator-5554 shell input tap $tap
  done
}
agree_to_location &
prompts=$!
trap 'kill $logcat $prompts 2>/dev/null || true' EXIT

timeout 40m flutter drive \
  --driver=test_driver/integration_test.dart \
  --use-application-binary="$apk" \
  --device-id emulator-5554
