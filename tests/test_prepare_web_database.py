import importlib.util
import unittest
from pathlib import Path


MODULE = Path(__file__).resolve().parents[1] / "apps" / "digital_footprint_cleaner" / "tool" / "prepare_web_database.py"
SPEC = importlib.util.spec_from_file_location("prepare_web_database", MODULE)
web = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(web)


class WebDatabaseAssetsTest(unittest.TestCase):
    def test_extracts_exact_resolved_versions(self):
        lock = """packages:
  drift:
    dependency: "direct main"
    description:
      name: drift
      sha256: xyz
    source: hosted
    version: "2.32.1"
  drift_dev:
    dependency: "direct dev"
    version: "2.32.1"
  sqlite3:
    dependency: transitive
    version: "3.1.1"
sdks:
  dart: ">=3.8.0 <4.0.0"
"""
        self.assertEqual(web.resolved_version(lock, "drift"), "2.32.1")
        self.assertEqual(web.resolved_version(lock, "sqlite3"), "3.1.1")
        with self.assertRaises(ValueError):
            web.resolved_version(lock, "unknown")

    def test_does_not_interpret_an_unexpected_version_as_a_url(self):
        with self.assertRaises(ValueError):
            web.resolved_version('  drift:\n    version: "../../invalid"\n', "drift")


if __name__ == "__main__":
    unittest.main()
