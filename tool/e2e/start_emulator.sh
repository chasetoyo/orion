#!/usr/bin/env bash
# Makes and boots an Android emulator with no window, on a Linux machine with
# the Android SDK and KVM.
#
#   tool/e2e/start_emulator.sh [work directory]
set -euo pipefail

work=${1:-/tmp/orion-e2e}
mkdir -p "$work"
sdk=${ANDROID_HOME:?the Android SDK}
tools=$sdk/cmdline-tools/latest/bin
image="system-images;android-34;google_apis;x86_64"

# GitHub's runners have KVM, but only for root.
if [[ -e /dev/kvm && ! -w /dev/kvm ]]; then
  sudo chmod 666 /dev/kvm
fi

# `yes` is cut off when sdkmanager has heard enough, which is not a failure.
(yes || true) | "$tools/sdkmanager" --licenses > /dev/null
"$tools/sdkmanager" --install emulator platform-tools "$image" > "$work/sdk.log"

echo no | "$tools/avdmanager" create avd --force \
  --name orion-e2e --package "$image" --device pixel_6

# Empty means the emulator's console wants no password, which is how the tests
# move the phone round a track. See integration_test/support/replayed_gps.dart.
: > "$HOME/.emulator_console_auth_token"

nohup "$sdk/emulator/emulator" -avd orion-e2e -port 5554 \
  -no-window -no-audio -no-boot-anim -no-snapshot -camera-back none \
  -gpu swiftshader_indirect > "$work/emulator.log" 2>&1 &

adb=$sdk/platform-tools/adb
if ! timeout 300 bash -c "
  '$adb' -s emulator-5554 wait-for-device
  until [[ \$('$adb' -s emulator-5554 shell getprop sys.boot_completed | tr -d '\r') == 1 ]]; do
    sleep 2
  done
"; then
  echo "The emulator did not boot. Its log:" >&2
  tail -50 "$work/emulator.log" >&2
  exit 1
fi

"$adb" -s emulator-5554 shell settings put global window_animation_scale 0
"$adb" -s emulator-5554 shell settings put global transition_animation_scale 0
"$adb" -s emulator-5554 shell cmd location set-location-enabled true
echo "The emulator is ready."
