#!/usr/bin/env bash
set -euo pipefail

# The integration tests use a debug APK. Remove ONLY the CI emulator install
# so the exact release artifact can be installed with its different signature.
package=com.example.digital_footprint_cleaner
adb uninstall "$package" >/dev/null 2>&1 || true
adb install build/app/outputs/flutter-apk/app-release.apk
adb logcat -c
adb shell am start -n "$package/.MainActivity"
for attempt in $(seq 1 45); do
  logs="$(adb logcat -d -s flutter:I)"
  if grep -q 'DFC_LOCAL_DB_ERROR' <<< "$logs"; then
    grep 'DFC_LOCAL_DB_ERROR' <<< "$logs"
    exit 1
  fi
  if grep -q 'DFC_LOCAL_DB_READY' <<< "$logs"; then
    echo 'Signed release APK local database health check passed.'
    exit 0
  fi
  sleep 2
done
echo 'Signed release APK did not report database readiness.'
exit 1
