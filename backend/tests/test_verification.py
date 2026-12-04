"""Check-in needs three things: the QR pass, a government ID and a live photo."""
from app.models import ActivityLog, Visit, VisitVerification
from tests.helpers import JPEG, OTHER_AADHAAR, checkin_body


def test_lookup_then_check_in_with_id_and_photo(client, users, login, make_visit, db):
    visit = make_visit()
    reception = login(users["reception"])

    # Step 1: the pass is valid; nothing changes yet.
    looked_up = client.post("/api/reception/checkin/lookup", json={"qr_token": visit.qr_token}, headers=reception)
    assert looked_up.status_code == 200, looked_up.text
    assert looked_up.json()["visit"]["visitor"]["full_name"] == "Client from Acme"
    assert looked_up.json()["last_verification"] is None
    assert db.get(Visit, visit.id).status == "APPROVED"

    # Step 2: ID + photo (+ optional ID card photo).
    done = client.post("/api/reception/checkin", headers=reception,
                       json=checkin_body(visit.qr_token, id_photo=f"data:image/jpeg;base64,{JPEG}"))
    assert done.status_code == 200, done.text

    db.expire_all()
    check = db.query(VisitVerification).one()
    assert (check.id_type, check.id_last4, check.verified_by) == ("AADHAAR", "0124", users["reception"].id)
    assert "2345" not in check.id_hash  # the full number is never stored
    log = db.query(ActivityLog).filter_by(action="VISIT_CHECKED_IN").one()
    assert log.details["id_last4"] == "0124"

    # The board shows the masked ID and a photo link; the photo needs a sign-in.
    board = client.get("/api/reception", headers=reception).json()["board"]
    shown = board[0]["verification"]
    assert shown["id_label"] == "Aadhaar" and shown["id_number"].endswith("0124")
    assert shown["verified_by"] == "Rita Reception" and shown["id_photo_url"]
    photo = client.get(shown["photo_url"], headers=reception)
    assert photo.status_code == 200 and photo.headers["content-type"] == "image/jpeg"
    client.cookies.clear()  # signed out
    assert client.get(shown["photo_url"]).status_code == 401
    assert client.get(shown["photo_url"], headers=login(users["ravi"])).status_code == 403  # not his visitor
    assert client.get(shown["photo_url"], headers=login(users["priya"])).status_code == 200  # her visitor


def test_id_and_photo_are_required_and_checked(client, users, login, make_visit, db):
    visit = make_visit()
    reception = login(users["reception"])

    def check_in(**changes):
        return client.post("/api/reception/checkin", json=checkin_body(visit.qr_token, **changes), headers=reception)

    assert "update the Arrivo app" in check_in(id_type=None).json()["detail"]  # old app without the ID step
    assert "isn't valid" in check_in(id_number="234567890123").json()["detail"]  # wrong Aadhaar check digit
    assert "doesn't look right" in check_in(id_type="PAN", id_number="12345").json()["detail"]
    assert "take the visitor's photo" in check_in(visitor_photo="").json()["detail"]
    assert "JPEG or PNG" in check_in(visitor_photo="aGVsbG8=").json()["detail"]
    assert db.get(Visit, visit.id).status == "APPROVED"  # nothing was saved

    assert check_in(id_type="PAN", id_number="abcde 1234 f").status_code == 200  # spaces and case are fine


def test_repeat_visitor_id_is_compared(client, users, login, make_visit, db):
    first = make_visit()
    reception = login(users["reception"])
    assert client.post("/api/reception/checkin", json=checkin_body(first.qr_token), headers=reception).status_code == 200

    # Same visitor again: the lookup shows last time's ID and photo, and the result says if it matches.
    second = make_visit()
    second.visitor_id = first.visitor_id
    db.commit()
    last = client.post("/api/reception/checkin/lookup", json={"qr_token": second.qr_token},
                       headers=reception).json()["last_verification"]
    assert last["id_label"] == "Aadhaar" and last["photo_url"] == f"/api/visits/{first.id}/photo"
    done = client.post("/api/reception/checkin", json=checkin_body(second.qr_token, id_number=OTHER_AADHAAR),
                       headers=reception)
    assert "a different Aadhaar was shown" in done.json()["message"]
