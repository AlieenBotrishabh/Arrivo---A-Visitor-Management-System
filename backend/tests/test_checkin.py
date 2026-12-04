"""Invitation -> registration -> QR check-in (design PDF, section 4.2)."""
from datetime import timedelta

from app.core.clock import now
from app.models import ActivityLog, Notification
from tests.helpers import checkin_body


def test_invite_register_and_check_in(client, users, login):
    priya = login(users["priya"])
    when = now().replace(second=0)
    invite = client.post("/api/host/invite", headers=priya, json={
        "invite_email": "client@acme.test", "purpose": "Product demo", "expected_arrival": when.isoformat()})
    assert invite.status_code == 200
    token = invite.json()["invite_token"]

    # The visitor opens the link: purpose, host and time are already filled in.
    page = client.get(f"/api/portal/{token}").json()
    assert page["host_name"] == "Priya Sharma" and page["status"] == "INVITED"

    registered = client.post(f"/api/portal/{token}", json={
        "full_name": "Client from Acme", "company": "Acme", "phone": "9000000000", "email": "client@acme.test"})
    qr_token = registered.json()["qr_token"]
    assert len(qr_token) == 32
    assert client.get(f"/api/portal/pass/{qr_token}").json()["status"] == "APPROVED"
    assert client.get(f"/api/portal/qr/{qr_token}.png").headers["content-type"] == "image/png"

    # Day of the visit: reception scans the QR.
    reception = login(users["reception"])
    checked_in = client.post("/api/reception/checkin", json=checkin_body(qr_token), headers=reception)
    assert checked_in.status_code == 200, checked_in.text
    assert checked_in.json()["message"] == "Client from Acme checked in. Waiting for Priya Sharma."

    board = client.get("/api/reception", headers=reception).json()["board"]
    assert [v["status"] for v in board] == ["CHECKED_IN"]
    visit = board[0]
    assert visit["ack_deadline"] is not None and visit["host"]["full_name"] == "Priya Sharma"

    # Priya gets an arrival alert.
    alerts = client.get("/api/host", headers=priya).json()["alerts"]
    assert [a["id"] for a in alerts] == [visit["id"]]
    notes = client.get("/api/notifications", headers=priya).json()
    assert any(n["type"] == "ARRIVAL" for n in notes["items"])


def test_check_in_sets_the_five_minute_deadline(client, db, users, login, make_visit, reload):
    visit = make_visit()
    reception = login(users["reception"])
    assert client.post("/api/reception/checkin", json=checkin_body(visit.qr_token), headers=reception).status_code == 200

    visit = reload(visit)
    assert visit.status == "CHECKED_IN"
    assert visit.ack_deadline - visit.arrived_at == timedelta(minutes=5)
    assert db.query(Notification).filter_by(user_id=users["priya"].id, type="ARRIVAL").count() == 1
    assert db.query(ActivityLog).filter_by(visit_id=visit.id, action="VISIT_CHECKED_IN").count() == 1


def test_qr_check_rules(client, users, login, make_visit):
    reception = login(users["reception"])

    def scan(token):
        return client.post("/api/reception/checkin", json=checkin_body(token), headers=reception)

    assert scan("0" * 32).json()["detail"] == "Invalid QR - register as a walk-in."

    visit = make_visit()
    assert scan(visit.qr_token).status_code == 200
    assert scan(visit.qr_token).json()["detail"].startswith("Already checked in at ")

    too_early = make_visit(expected_arrival=now() + timedelta(hours=3))
    assert scan(too_early.qr_token).json()["detail"] == "Too early, or wrong date - call the host."

    wrong_day = make_visit(expected_arrival=now() + timedelta(days=1))
    assert scan(wrong_day.qr_token).json()["detail"] == "Too early, or wrong date - call the host."

    rejected = make_visit(status="REJECTED")
    assert scan(rejected.qr_token).json()["detail"] == "Can't check in: visit is rejected."


def test_security_can_scan_but_employees_cannot(client, users, login, make_visit):
    visit = make_visit()
    priya = login(users["priya"])
    assert client.post("/api/reception/checkin", json=checkin_body(visit.qr_token), headers=priya).status_code == 403
    security = login(users["security"])
    assert client.post("/api/reception/checkin", json=checkin_body(visit.qr_token), headers=security).status_code == 200
