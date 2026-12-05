import unittest
from app.classifier import classify_message

class ClassifierTests(unittest.TestCase):
    def test_explicit_account_confirmation_beats_footer(self):
        r = classify_message("Verify your email address", "Please verify your email address to activate your account. Unsubscribe from updates.", {"List-Unsubscribe": "<https://example.test/unsub>"})
        self.assertEqual(r["category"], "Possibile account")
        self.assertGreaterEqual(r["confidence"], 75)
    def test_newsletter(self):
        r = classify_message("Your weekly newsletter", "Read this week's news. Unsubscribe here.", {"List-Id": "weekly.example.test"})
        self.assertEqual(r["category"], "Newsletter")
    def test_marketing(self):
        r = classify_message("Limited time offer", "Shop now and save today. Special offer for you.", {})
        self.assertEqual(r["category"], "Comunicazione commerciale")
    def test_transactional(self):
        r = classify_message("Order confirmation", "Your order confirmation and receipt.", {})
        self.assertEqual(r["category"], "Servizio transazionale")
    def test_unknown(self):
        r = classify_message("Hello", "Just checking in.", {})
        self.assertEqual(r["category"], "Da verificare")

if __name__ == "__main__": unittest.main()
