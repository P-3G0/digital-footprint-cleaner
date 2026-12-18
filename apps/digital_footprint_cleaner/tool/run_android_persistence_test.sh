#!/usr/bin/env bash
# The emulator action runs each line of its script input in a separate shell.
# Keep the integration gate and its diagnostics together in a single process.
set -euo pipefail
cd "$(dirname "$0")/.."
adb devices -l
flutter devices
adb logcat -c || true
if timeout --signal=TERM --kill-after=30s 18m \
    flutter test integration_test/app_persistence_test.dart -d emulator-5554 --reporter expanded; then
  echo "Android persistence integration test passed."
else
  status=$?
  echo "Android persistence test failed (exit $status). Synthetic emulator Flutter logs:"
  adb logcat -d -s flutter AndroidRuntime || true
  exit "$status"
fi
