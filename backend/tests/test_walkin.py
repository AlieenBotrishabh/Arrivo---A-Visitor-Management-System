"""Walk-in approval (design PDF, section 4.3)."""
from app.models import Visitor
from tests.helpers import checkin_body

WALK_IN = {"full_name": "Ken Lobo", "company": "Quickship", "phone": "9866666666", "purpose": "Parcel delivery"}


def test_host_approves_and_reception_checks_in(client, users, login):
    reception = login(users["reception"])
    priya = login(users["priya"])

    sent = client.post("/api/reception/walkin", json={**WALK_IN, "host_id": users["priya"].id}, headers=reception)
    assert sent.json()["message"] == "Walk-in request sent to Priya Sharma."

    approvals = client.get("/api/host", headers=priya).json()["approvals"]
    assert [v["visitor"]["full_name"] for v in approvals] == ["Ken Lobo"]
    assert client.post(f"/api/host/visits/{approvals[0]['id']}/approve", headers=priya).status_code == 200

    # Reception's next poll shows "approved" with a QR token to check in with.
    walk_ins = client.get("/api/reception", headers=reception).json()["walk_ins"]
    assert walk_ins[0]["status"] == "APPROVED"
    checked_in = client.post("/api/reception/checkin", json=checkin_body(walk_ins[0]["qr_token"]), headers=reception)
    assert checked_in.status_code == 200


def test_host_rejects_with_a_reason(client, users, login):
    reception = login(users["reception"])
    priya = login(users["priya"])
    client.post("/api/reception/walkin", json={**WALK_IN, "host_id": users["priya"].id}, headers=reception)
    visit_id = client.get("/api/host", headers=priya).json()["approvals"][0]["id"]

    client.post(f"/api/host/visits/{visit_id}/reject", json={"reason": "Not expecting anyone"}, headers=priya)
    walk_in = client.get("/api/reception", headers=reception).json()["walk_ins"][0]
    assert walk_in["status"] == "REJECTED"
    assert walk_in["rejection_reason"] == "Not expecting anyone"


def test_only_the_named_host_can_approve(client, users, login):
    reception = login(users["reception"])
    client.post("/api/reception/walkin", json={**WALK_IN, "host_id": users["priya"].id}, headers=reception)
    visit_id = client.get("/api/host", headers=login(users["priya"])).json()["approvals"][0]["id"]

    ravi = login(users["ravi"])
    response = client.post(f"/api/host/visits/{visit_id}/approve", headers=ravi)
    assert response.status_code == 400
    assert response.json()["detail"] == "This walk-in can't be approved."


def test_repeat_visitor_is_reused(client, db, users, login):
    reception = login(users["reception"])
    for _ in range(2):
        client.post("/api/reception/walkin", json={**WALK_IN, "host_id": users["priya"].id}, headers=reception)
    db.rollback()
    assert db.query(Visitor).filter_by(phone="9866666666").count() == 1
