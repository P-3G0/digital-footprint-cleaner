"""Host-side regression tests for the Android diagnostic gate."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


SOURCE = (
    Path(__file__).resolve().parents[1]
    / "apps" / "digital_footprint_cleaner" / "tool" / "run_android_persistence_test.sh"
)


@unittest.skipUnless(os.name == "posix" and shutil.which("bash") and shutil.which("timeout"),
                     "requires the Linux CI shell")
class AndroidPersistenceGateTests(unittest.TestCase):
    def run_gate(self, marker, emulator="1"):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            tool = root / "tool"
            tool.mkdir()
            script = tool / SOURCE.name
            shutil.copyfile(SOURCE, script)

            apk = root / "build/app/outputs/flutter-apk/app-debug.apk"
            apk.parent.mkdir(parents=True)
            apk.write_bytes(b"synthetic APK")

            sdk = root / "sdk"
            build_tools = sdk / "build-tools/99.0.0"
            build_tools.mkdir(parents=True)
            aapt = build_tools / "aapt"
            aapt.write_text(
                "#!/bin/sh\n"
                "printf \"%s\\n\" \"package: name='com.example.probe' versionCode='1'\"\n"
                "printf \"%s\\n\" \"launchable-activity: name='com.example.probe.MainActivity'\"\n",
                encoding="utf-8",
            )
            aapt.chmod(0o755)
            bin_dir = root / "bin"
            bin_dir.mkdir()
            adb = bin_dir / "adb"
            adb.write_text(
                "#!/bin/sh\n"
                "test \"$1\" = '-s' && test \"$2\" = 'emulator-5554' || exit 99\n"
                "shift 2\n"
                "printf '%s\\n' \"$*\" >> \"$MOCK_CALLS\"\n"
                "case \"$*\" in\n"
                "  'shell getprop '*) printf '%s\\n' \"$MOCK_EMULATOR\";;\n"
                "  'logcat -d '*) printf '%s\\n' \"$MOCK_MARKER\";;\n"
                "esac\n",
                encoding="utf-8",
            )
            adb.chmod(0o755)
            calls = root / "calls"
            env = dict(os.environ, PATH=str(bin_dir) + os.pathsep + os.environ["PATH"],
                       ANDROID_HOME=str(sdk), MOCK_MARKER=marker, MOCK_EMULATOR=emulator,
                       MOCK_CALLS=str(calls))
            result = subprocess.run(
                ["bash", str(script)], env=env, text=True, capture_output=True, timeout=15,
            )
            return result, calls.read_text(encoding="utf-8")

    def test_explicit_success_passes(self):
        result, calls = self.run_gate("I/flutter: DFC_ANDROID_PERSISTENCE_PASS")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("shell am start -W -n com.example.probe/com.example.probe.MainActivity", calls)

    def test_failure_overrides_success(self):
        result, _ = self.run_gate(
            "I/flutter: DFC_ANDROID_PERSISTENCE_PASS\nI/flutter: DFC_ANDROID_PERSISTENCE_FAIL: SQL"
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("failed (exit 1)", result.stdout)

    def test_refuses_non_emulator_before_install(self):
        result, calls = self.run_gate("I/flutter: DFC_ANDROID_PERSISTENCE_PASS", emulator="0")
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn("install", calls)


if __name__ == "__main__":
    unittest.main()
