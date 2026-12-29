#!/usr/bin/env bash
set -euo pipefail

# ONLY the disposable CI emulator. Install and launch the exact signed artifact.
package=com.example.digital_footprint_cleaner
adb uninstall "$package" >/dev/null 2>&1 || true
adb install build/app/outputs/flutter-apk/app-release.apk

check_startup() {
  local required="$1"
  adb logcat -c
  adb shell am start -n "$package/.MainActivity"
  for attempt in $(seq 1 45); do
    logs="$(adb logcat -d -s flutter:I)"
    if grep -q 'DFC_LOCAL_DB_ERROR' <<< "$logs"; then
      grep 'DFC_LOCAL_DB_ERROR' <<< "$logs"
      return 1
    fi
    if grep -q 'DFC_LOCAL_DB_READY' <<< "$logs" && grep -q "$required" <<< "$logs"; then
      return 0
    fi
    sleep 2
  done
  echo "Signed release APK did not report required database health marker: $required"
  return 1
}

check_startup 'DFC_LOCAL_DB_READY'
echo 'Signed release APK clean database health check passed.'

# Reproduce the exact historical-enum regression on the same release APK.
# Root is only used on the ephemeral emulator to install a synthetic fixture.
adb root
adb wait-for-device
test "$(adb shell id -u | tr -d '\r')" = 0
adb shell am force-stop "$package"
db="/data/user/0/$package/app_flutter/digital_footprint_cleaner.sqlite"
owner="$(adb shell stat -c '%u:%g' "$db" | tr -d '\r')"
test -n "$owner"
fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT
adb pull "$db" "$fixture/legacy.sqlite"
python3 - "$fixture/legacy.sqlite" <<'PY_FIXTURE'
import sqlite3, sys
with sqlite3.connect(sys.argv[1]) as db:
    db.execute("INSERT INTO account_findings (service_name, primary_domain, category, confidence, status) VALUES ('CI legacy fixture', 'fixture.invalid', 'Test', 0.8, 'unknown_status')")
    db.execute("INSERT INTO account_findings (service_name, primary_domain, category, confidence, status) VALUES ('CI canonical fixture', 'canonical.invalid', 'Test', 0.6, 'needsReview')")
    db.execute("INSERT INTO account_evidence_entries (finding_id, type, description, semantic_category) SELECT id, 'unknown_evidence', 'Synthetic legacy evidence', 'unknown_semantic' FROM account_findings WHERE primary_domain = 'fixture.invalid'")
PY_FIXTURE
adb push "$fixture/legacy.sqlite" "$db"
adb shell chown "$owner" "$db"
adb shell chmod 600 "$db"
adb shell restorecon "$db"
# Remove only stale journal files in the disposable fixture, never a real user's database.
adb shell rm -f "$db-wal" "$db-shm" "$db-journal"
check_startup 'DFC_LOCAL_DB_LEGACY_RECOVERED'
status_logs="$(adb logcat -d -s flutter:I)"
grep -q 'DFC_LOCAL_DB_STATUS_COUNTS pending=1 legacy=1' <<< "$status_logs"
echo 'Signed release APK historical enum regression passed.'
