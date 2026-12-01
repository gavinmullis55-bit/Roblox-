"""Test upload construction and result handling without contacting Roblox."""
import importlib.util
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("publish", "scripts/publish.py")
publisher = importlib.util.module_from_spec(spec)
spec.loader.exec_module(publisher)

class PublishingTests(unittest.TestCase):
    def test_multipart_uses_xml_and_explicit_publish(self):
        body = publisher.multipart("123", b"<roblox/>", "boundary")
        self.assertIn(b'"published": true', body)
        self.assertIn(b"Content-Type: application/xml\r\n\r\n<roblox/>", body)
        self.assertTrue(body.endswith(b"--boundary--\r\n"))

    def test_requires_destination_and_secret(self):
        with patch.dict(os.environ, {}, clear=True):
            with self.assertRaisesRegex(RuntimeError, "Set ROBLOX_API_KEY"):
                publisher.publish()

    def exercise(self, responses):
        prior = Path.cwd()
        with tempfile.TemporaryDirectory() as tmp:
            try:
                os.chdir(tmp)
                Path("dist").mkdir()
                Path("dist/StormHatchers.rbxlx").write_text("<roblox/>")
                with patch.dict(os.environ, {"ROBLOX_API_KEY": "unit-test-secret", "ROBLOX_PLACE_ID": "123"}):
                    with patch.object(publisher, "request_json", side_effect=responses) as request:
                        with patch.object(publisher.time, "sleep"):
                            publisher.publish()
                        receipt = json.loads(Path("dist/publish-receipt.json").read_text())
                        self.assertNotIn("unit-test-secret", json.dumps(receipt))
                        self.assertEqual(request.call_count, len(responses))
                        return receipt
            finally:
                os.chdir(prior)

    def test_waits_for_confirmed_publication(self):
        receipt = self.exercise([
            {"path": "operations/abc-123"},
            {"done": False},
            {"done": True, "response": {"isPublished": True, "revisionId": "7"}},
        ])
        self.assertEqual(receipt["response"]["revisionId"], "7")

    def test_rejects_unpublished_result(self):
        with self.assertRaisesRegex(RuntimeError, "without confirming"):
            self.exercise([{"path": "operations/abc"}, {"done": True, "response": {"isPublished": False}}])

    def test_rejects_failed_operation(self):
        with self.assertRaisesRegex(RuntimeError, "code 7"):
            self.exercise([{"path": "operations/abc"}, {"done": True, "error": {"code": 7}}])

    def test_rejects_untrusted_operation_path(self):
        with self.assertRaisesRegex(RuntimeError, "valid operation path"):
            self.exercise([{"path": "https://example.com/steal-key"}])

if __name__ == "__main__":
    unittest.main()
