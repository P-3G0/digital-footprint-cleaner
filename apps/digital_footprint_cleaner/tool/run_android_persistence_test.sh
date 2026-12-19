#!/usr/bin/env bash
# Run a standalone, pre-built diagnostic APK on a synthetic emulator. The
# production APK is built separately and is published only on gate success.
set -euo pipefail
cd "$(dirname "$0")/.."

device=emulator-5554
adb_cmd=(adb -s "$device")
apk=build/app/outputs/flutter-apk/app-debug.apk
test -s "$apk"
if [ "$("${adb_cmd[@]}" shell getprop ro.kernel.qemu | tr -d '\r')" != 1 ] &&
   [ "$("${adb_cmd[@]}" shell getprop ro.boot.qemu | tr -d '\r')" != 1 ]; then
  echo "Refusing to run the synthetic persistence test on a non-emulator device."
  exit 1
fi

build_tools="$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -n 1)"
badging="$("$build_tools/aapt" dump badging "$apk")"
package="$(printf '%s\n' "$badging" | sed -n "s/^package: name='\([^']*\)'.*/\1/p")"
activity="$(printf '%s\n' "$badging" | sed -n "s/^launchable-activity: name='\([^']*\)'.*/\1/p")"
test -n "$package"
test -n "$activity"

diagnostics() {
  local status=$?
  if [ "$status" -ne 0 ]; then
    echo "Android persistence probe failed (exit $status). Synthetic emulator logs:"
    timeout 30s "${adb_cmd[@]}" logcat -d -v brief -s flutter AndroidRuntime || true
  fi
}
trap diagnostics EXIT

timeout 5m "${adb_cmd[@]}" install -r "$apk"
"${adb_cmd[@]}" logcat -c
timeout 3m "${adb_cmd[@]}" shell am start -W -n "$package/$activity"

# The host-side deadline is independent of the Dart VM's timer/event loop.
deadline=$((SECONDS + 480))
while [ "$SECONDS" -lt "$deadline" ]; do
  logs="$(timeout 20s "${adb_cmd[@]}" logcat -d -v brief -s flutter AndroidRuntime || true)"
  if grep -Fq 'DFC_ANDROID_PERSISTENCE_FAIL:' <<<"$logs"; then
    printf '%s\n' "$logs"
    exit 1
  fi
  if grep -Eq 'DFC_ANDROID_PERSISTENCE_PASS[[:space:]]*$' <<<"$logs"; then
    printf '%s\n' "$logs"
    echo "Android persistence probe passed."
    exit 0
  fi
  sleep 5
done
echo "Android persistence probe exceeded the host deadline."
exit 124
