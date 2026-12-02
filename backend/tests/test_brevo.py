"""Emails go through the Brevo API (https) when BREVO_API_KEY is set."""
import json

from app.config import settings
from app.services import notify_service


def test_brevo_request(monkeypatch):
    sent = {}

    class FakeResponse:
        def __enter__(self):
            return self

        def __exit__(self, *args):
            return False

    def fake_urlopen(request, timeout):
        sent["url"] = request.full_url
        sent["key"] = request.get_header("Api-key")
        sent["body"] = json.loads(request.data)
        return FakeResponse()

    monkeypatch.setattr(settings, "brevo_api_key", "test-key")
    monkeypatch.setattr(settings, "smtp_from", "Arrivo <owner@example.com>")
    monkeypatch.setattr(notify_service.urllib.request, "urlopen", fake_urlopen)

    notify_service.deliver("visitor@example.com", "You're invited", "Hello <Ken>\nRegister here: https://x/portal/abc")

    assert sent["url"] == "https://api.brevo.com/v3/smtp/email"
    assert sent["key"] == "test-key"
    body = sent["body"]
    assert body["sender"] == {"name": "Arrivo", "email": "owner@example.com"}
    assert body["to"] == [{"email": "visitor@example.com"}]
    assert body["subject"] == "You're invited"
    assert "https://x/portal/abc" in body["textContent"]
    assert "&lt;Ken&gt;<br>" in body["htmlContent"]  # text is escaped for the HTML version
