import unittest
from app.service_resolver import resolve_service

class ServiceResolverTests(unittest.TestCase):
    def test_known_sender_domain_matches_catalog(self):
        r = resolve_service("noreply@spotify.com", "Spotify", {}, "Welcome")
        self.assertEqual(r["service_domain"], "spotify.com")
        self.assertIsNotNone(r["deletion_url"])
        self.assertGreaterEqual(r["match_confidence"], 90)

    def test_mailchimp_sender_resolves_brand_from_link(self):
        body = "Welcome to your account https://www.dropbox.com/account and https://www.dropbox.com/help"
        r = resolve_service("campaign@mailchimp.com", "Campaign", {}, body)
        self.assertEqual(r["service_domain"], "dropbox.com")
        self.assertEqual(r["service_name"], "Dropbox")
        self.assertEqual(r["sender_domain"], "mailchimp.com")

    def test_unknown_link_is_low_confidence_not_catalog_claim(self):
        r = resolve_service("news@mailer.example", "News", {}, "Visit https://unknown-service.example.org/profile")
        self.assertEqual(r["catalog_source"], "Link email non verificato")
        self.assertIsNone(r["deletion_url"])

    def test_fallback_is_explicitly_unverified(self):
        r = resolve_service("noreply@mailer.example", "Mailer", {}, "No useful links")
        self.assertEqual(r["catalog_source"], "Mittente non verificato")
        self.assertIsNone(r["deletion_url"])

if __name__ == "__main__": unittest.main()
