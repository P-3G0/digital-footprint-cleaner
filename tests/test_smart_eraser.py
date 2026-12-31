import datetime as dt
from pathlib import Path
import tempfile
import unittest

from app.smart_eraser.engine import (
    Store, load_catalog, require_automation_permission, can_transition,
    classify_subject, privacy_draft,
)


class SmartEraserTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.store = Store(Path(self.temp.name) / "test.sqlite",
                           lambda: dt.datetime(2027, 1, 31, tzinfo=dt.timezone.utc))

    def test_catalog_and_all_automation_denied(self):
        catalog = load_catalog()
        self.assertEqual(len(catalog), 21)
        self.assertIn("experteer.it", catalog)
        self.assertEqual(catalog["experteer.it"]["privacyContact"], "privacy@experteer.it")
        self.assertEqual(sum(r["policy"] == "prohibited" for r in catalog.values()), 3)
        for recipe in catalog.values():
            with self.assertRaises(PermissionError):
                require_automation_permission(recipe)

    def test_consent_deduplication_and_distinct_accounts(self):
        with self.assertRaises(ValueError):
            self.store.prepare("duolingo.com", "one", False, True)
        with self.assertRaises(ValueError):
            self.store.prepare("duolingo.com", "me@example.com", True, True)
        a = self.store.prepare("duolingo.com", "one", True, True)
        self.assertEqual(a, self.store.prepare("duolingo.com", " ONE ", True, True))
        b = self.store.prepare("duolingo.com", "two", True, True)
        self.assertNotEqual(a, b)
        self.assertEqual(len(self.store.history(a)), 1)
        self.assertEqual(len(Store(self.store.path).list()), 2)

    def test_state_and_reminders(self):
        a = self.store.prepare("duolingo.com", "one", True, True)
        with self.assertRaises(ValueError):
            self.store.transition(a, "prepared", "reportedErased", True)
        self.store.transition(a, "prepared", "awaitingEmail", True)
        with self.assertRaises(ValueError):
            self.store.transition(a, "prepared", "waitingProvider", True)
        self.store.transition(a, "awaitingEmail", "privacyPending", True)
        self.assertEqual(self.store.list()[0]["due_at"][:10], "2027-02-28")
        self.store.transition(a, "privacyPending", "reportedErased", True)
        self.assertFalse(can_transition("reportedErased", "prepared"))
        self.assertEqual(len(self.store.history(a)), 4)
        self.store.forget(a)
        self.assertFalse(self.store.history(a))
        self.assertFalse(self.store.list())

    def test_email_hints_are_not_proof(self):
        self.assertEqual(classify_subject("Confirm account deletion"), "confirmation")
        self.assertEqual(classify_subject("Cancel your deletion request"), "cancellationUndo")
        self.assertEqual(classify_subject("Your account has been deleted"), "completion")
        self.assertEqual(classify_subject("Your request was received"), "received")
        self.assertEqual(classify_subject("Welcome"), "unknown")
        self.assertEqual(self.store.list(), [])

    def test_gdpr_is_draft(self):
        text = privacy_draft(load_catalog()["duolingo.com"])
        self.assertIn("art. 17", text)
        self.assertIn("[identificativo", text)
        self.assertFalse(self.store.list())


if __name__ == "__main__":
    unittest.main()
