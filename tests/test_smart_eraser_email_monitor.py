import unittest
from unittest.mock import Mock
from app.smart_eraser.email_monitor import monitor, execute


class MonitorTests(unittest.TestCase):
    def service(self):
        client = Mock()
        users = client.users.return_value
        users.getProfile.return_value.execute.return_value = {"emailAddress": "owner@example.test"}
        messages = users.messages.return_value
        messages.list.return_value.execute.return_value = {"messages": [{"id": "test1"}, {"id": "test2"}]}
        messages.get.return_value.execute.side_effect = [
            {"internalDate": "1800000000000", "payload": {"headers": [
                {"name": "From", "value": "Service <notice@duolingo.com>"},
                {"name": "Subject", "value": "Confirm account deletion"},
            ]}},
            {"internalDate": "1800000000000", "payload": {"headers": [
                {"name": "From", "value": "notice@duolingo.com.attacker.test"},
                {"name": "Subject", "value": "Your account has been deleted"},
            ]}},
        ]
        return client, users, messages

    def job(self):
        return {"state": "awaitingEmail", "domain": "duolingo.com",
                "consent_at": "2026-12-28T00:00:00+00:00"}

    def test_metadata_only_with_deceptive_domain(self):
        service, _, messages = self.service()
        result = monitor(service, self.job(), "owner@example.test", sleep=lambda _: None)
        self.assertEqual(result["examined"], 1)
        self.assertEqual(result["hints"]["confirmation"], 1)
        self.assertEqual(result["hints"]["completion"], 0)
        self.assertFalse(result["verified"])
        self.assertEqual(messages.list.call_args.kwargs["maxResults"], 20)
        self.assertEqual(messages.get.call_args.kwargs["format"], "metadata")

    def test_mailbox_mismatch_no_read(self):
        service, _, messages = self.service()
        with self.assertRaises(ValueError):
            monitor(service, self.job(), "other@example.test")
        messages.list.assert_not_called()

    def test_limits_retry_on_quota(self):
        request = Mock()
        exc = Exception()
        exc.resp = Mock(status=429)
        request.execute.side_effect = [exc, exc, {"ok": True}]
        sleeper = Mock()
        self.assertEqual(execute(request, sleeper), {"ok": True})
        self.assertEqual(request.execute.call_count, 3)
        self.assertEqual(sleeper.call_count, 2)


if __name__ == "__main__":
    unittest.main()
