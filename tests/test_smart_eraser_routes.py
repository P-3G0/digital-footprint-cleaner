import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from fastapi import FastAPI
from fastapi.testclient import TestClient

from app.smart_eraser.engine import Store
from app.smart_eraser.routes import router, TOKEN


class RouteTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        store = Store(Path(tmp.name) / "fixture.sqlite")
        patcher = patch("app.smart_eraser.routes.Store", return_value=store)
        patcher.start()
        self.addCleanup(patcher.stop)
        app = FastAPI()
        app.include_router(router)
        self.client = TestClient(app, base_url="http://localhost")
        self.addCleanup(self.client.close)

    def test_local_authorization_and_state(self):
        payload = {"domain": "duolingo.com", "label": "test one", "ownership": True, "impact": True}
        self.assertEqual(self.client.post("/eraser/jobs", json=payload).status_code, 403)
        header = {"X-DFC-CSRF": TOKEN}
        self.assertEqual(self.client.post("/eraser/jobs", json=payload,
                         headers={**header, "Origin": "https://example.com"}).status_code, 403)
        self.assertEqual(self.client.get("/eraser/catalog", headers={"Host": "example.com"}).status_code, 403)
        self.assertEqual(self.client.get("/eraser").status_code, 200)
        result = self.client.post("/eraser/jobs", json=payload, headers=header)
        self.assertEqual(result.status_code, 200)
        job = result.json()["id"]
        result = self.client.post(f"/eraser/jobs/{job}/state", headers=header,
                                  json={"expected": "prepared", "target": "reportedErased", "attested": True})
        self.assertEqual(result.status_code, 409)
        self.assertEqual(self.client.get("/eraser/jobs").json()[0]["state"], "prepared")
        hint = self.client.post("/eraser/email-hint", headers=header,
                                json={"subject": "Your account has been deleted"})
        self.assertEqual(hint.json(), {"hint": "completion", "verified": False})
        self.assertEqual(self.client.get("/eraser/jobs").json()[0]["state"], "prepared")
        self.assertEqual(self.client.delete(f"/eraser/jobs/{job}", headers=header).status_code, 200)
        self.assertEqual(self.client.get("/eraser/jobs").json(), [])


if __name__ == "__main__":
    unittest.main()
