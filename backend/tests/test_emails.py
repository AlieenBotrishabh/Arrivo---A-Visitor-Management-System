"""Visitors and hosts get the right emails (captured here instead of being sent)."""
from datetime import timedelta

import pytest

from app.core.clock import now
from app.services import visit_service


@pytest.fixture
def sent(monkeypatch) -> list[tuple[str, str, str]]:
    emails = []
    monkeypatch.setattr(visit_service, "send_email", lambda to, subject, body: emails.append((to, subject, body)))
    return emails


def to(sent, address):
    return [subject for recipient, subject, _ in sent if recipient == address]


def test_invited_visitor_gets_the_registration_link(client, users, login, sent):
    when = (now() + timedelta(days=1)).isoformat()
    response = client.post("/api/host/invite", headers=login(users["priya"]), json={
        "invite_email": "Client@Acme.test", "purpose": "Product demo", "expected_arrival": when})
    token = response.json()["invite_token"]

    recipient, subject, body = sent[-1]
    assert recipient == "client@acme.test"
    assert subject.startswith("You're invited to")
    assert f"/portal/{token}" in body


def test_walk_in_visitor_is_emailed_and_gets_the_pass_on_approval(client, users, login, sent):
    reception = login(users["reception"])
    client.post("/api/reception/walkin", headers=reception, json={
        "full_name": "Ken Lobo", "phone": "9866666666", "email": "ken@quickship.test",
        "host_id": users["priya"].id, "purpose": "Parcel delivery"})
    assert to(sent, "ken@quickship.test") == ["You're registered at reception – Your Company"]
    assert to(sent, "priya@test.local") == ["A visitor is asking for you"]

    priya = login(users["priya"])
    visit_id = client.get("/api/host", headers=priya).json()["approvals"][0]["id"]
    client.post(f"/api/host/visits/{visit_id}/approve", headers=priya)
    recipient, subject, body = sent[-1]
    assert (recipient, subject) == ("ken@quickship.test", "Your visitor pass – Your Company")
    assert "/portal/pass/" in body


def test_rescheduled_visitor_gets_the_new_time_and_pass(client, users, login, make_visit, sent):
    arrived = now() - timedelta(minutes=1)
    visit = make_visit(status="CHECKED_IN", arrived_at=arrived, ack_deadline=arrived + timedelta(minutes=5))
    tomorrow = (now() + timedelta(days=1)).replace(hour=10, minute=0, second=0)
    client.post(f"/api/host/visits/{visit.id}/action", headers=login(users["priya"]),
                json={"action": "RESCHEDULE", "new_time": tomorrow.isoformat()})

    recipient, subject, body = sent[-1]
    assert (recipient, subject) == ("client@acme.test", "Your visit has a new time – Your Company")
    assert f"{tomorrow:%d %b %Y at %H:%M}" in body and "/portal/pass/" in body
