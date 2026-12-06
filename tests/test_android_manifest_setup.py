import importlib.util
from pathlib import Path
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "apps" / "digital_footprint_cleaner" / "tool" / "prepare_android_credential_manager_poc.py"
SPEC = importlib.util.spec_from_file_location("android_poc_setup", SCRIPT)
MODULE = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(MODULE)


class AndroidManifestPermissionTests(unittest.TestCase):
    def test_adds_internet_permission_to_release_manifest(self):
        with tempfile.TemporaryDirectory() as directory:
            manifest = Path(directory) / "AndroidManifest.xml"
            manifest.write_text(
                '<manifest xmlns:android="http://schemas.android.com/apk/res/android">\n'
                '    <application android:label="DFC"></application>\n'
                '</manifest>\n',
                encoding="utf-8",
            )
            MODULE.ensure_internet_permission(manifest)
            content = manifest.read_text(encoding="utf-8")
            self.assertIn(
                '<uses-permission android:name="android.permission.INTERNET" />',
                content,
            )
            self.assertLess(content.index("uses-permission"), content.index("<application"))

    def test_does_not_duplicate_existing_internet_permission(self):
        with tempfile.TemporaryDirectory() as directory:
            manifest = Path(directory) / "AndroidManifest.xml"
            manifest.write_text(
                '<manifest xmlns:android="http://schemas.android.com/apk/res/android">\n'
                '    <uses-permission android:name="android.permission.INTERNET" />\n'
                '    <application android:label="DFC"></application>\n'
                '</manifest>\n',
                encoding="utf-8",
            )
            MODULE.ensure_internet_permission(manifest)
            content = manifest.read_text(encoding="utf-8")
            self.assertEqual(content.count("android.permission.INTERNET"), 1)


if __name__ == "__main__":
    unittest.main()
