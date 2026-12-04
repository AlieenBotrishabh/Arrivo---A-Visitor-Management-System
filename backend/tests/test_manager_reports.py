"""Manager role, report generator and company logo."""
import base64

from app.models import User
from app.core.security import hash_password
from tests.conftest import PASSWORD
from tests.helpers import checkin_body

PNG = base64.b64encode(b"\x89PNG\r\n\x1a\n" + b"\x00" * 32).decode()


def add_manager(db, users, department="Sales"):
    for name in ("priya", "ravi"):
        users[name].department = "Sales"
    manager = User(full_name="Vikram Mehta", email="manager@test.local", role="MANAGER", department=department,
                   password_hash=hash_password(PASSWORD))
    db.add(manager)
    db.commit()
    return manager


def test_manager_hosts_and_sees_the_team(client, users, login, make_visit, db):
    manager = add_manager(db, users)
    headers = login(manager)
    make_visit()  # Priya's visitor, expected today

    # A manager is a host: can invite visitors, and reception can pick them.
    assert client.get("/api/host", headers=headers).status_code == 200
    hosts = client.get("/api/reception", headers=login(users["reception"])).json()["hosts"]
    assert "Vikram Mehta" in [h["full_name"] for h in hosts]

    team = client.get("/api/manager/team", headers=headers).json()
    assert team["department"] == "Sales"
    assert {m["full_name"]: m["visits_today"] for m in team["members"]} == \
        {"Priya Sharma": 1, "Ravi Kumar": 0, "Vikram Mehta": 0}
    assert [v["visitor"]["full_name"] for v in team["today"]] == ["Client from Acme"]
    assert client.get("/api/manager/team", headers=login(users["priya"])).status_code == 403


def test_reports_for_admin_and_manager(client, users, login, make_visit, db):
    manager = add_manager(db, users, department="Support")  # Priya and Ravi are in Sales
    visit = make_visit()
    reception = login(users["reception"])
    client.post("/api/reception/checkin", json=checkin_body(visit.qr_token), headers=reception)

    admin = login(users["admin"])
    report = client.get("/api/reports", headers=admin).json()
    assert report["summary"]["total"] == 1 and report["summary"]["arrived"] == 1
    assert report["summary"]["id_verified"] == 1 and report["id_types"][0]["label"] == "Aadhaar"
    assert report["per_host"][0]["host"]["full_name"] == "Priya Sharma"
    assert len(report["per_day"]) == 7 and sum(d["visits"] for d in report["per_day"]) == 1
    assert client.get("/api/reports?status=CHECKED_OUT", headers=admin).json()["summary"]["total"] == 0

    # The manager of another department sees none of it, and can't ask for Priya's visits.
    headers = login(manager)
    assert client.get("/api/reports", headers=headers).json()["summary"]["total"] == 0
    assert client.get(f"/api/reports?host_id={users['priya'].id}", headers=headers).status_code == 403
    assert client.get("/api/reports", headers=login(users["priya"])).status_code == 403
    assert client.get("/api/reports?start=2026-12-10&end=2026-12-01", headers=admin).status_code == 400

    csv = client.get("/api/reports/export?format=csv", headers=admin)
    assert csv.status_code == 200 and "attachment" in csv.headers["content-disposition"]
    text = csv.content.decode("utf-8-sig")
    assert text.startswith("Visit ID,Date") and "Client from Acme" in text and "0124" in text
    pdf = client.get("/api/reports/export?format=pdf", headers=admin)
    assert pdf.status_code == 200 and pdf.content.startswith(b"%PDF")


def test_company_logo(client, users, login):
    assert client.get("/api/branding/logo").status_code == 404
    assert client.put("/api/branding/logo", json={"image": PNG}, headers=login(users["priya"])).status_code == 403

    admin = login(users["admin"])
    saved = client.put("/api/branding/logo", json={"image": PNG}, headers=admin)
    assert saved.status_code == 200, saved.text
    url = client.get("/api/settings").json()["logo_url"]
    assert url.startswith("/api/branding/logo?v=")
    logo = client.get(url)  # public: shown on the login and visitor pages
    assert logo.status_code == 200 and logo.headers["content-type"] == "image/png"

    assert client.put("/api/branding/logo", json={"image": "aGVsbG8="}, headers=admin).status_code == 400
    assert client.delete("/api/branding/logo", headers=admin).status_code == 200
    assert client.get("/api/settings").json()["logo_url"] is None


def test_security_headers_and_https_redirect(client, monkeypatch):
    from app.config import settings
    response = client.get("/api/settings")
    assert response.headers["x-content-type-options"] == "nosniff"
    assert "strict-transport-security" not in response.headers

    monkeypatch.setattr(settings, "force_https", True)
    redirected = client.get("/api/settings", headers={"x-forwarded-proto": "http"}, follow_redirects=False)
    assert redirected.status_code == 308 and redirected.headers["location"].startswith("https://")
    ok = client.get("/api/settings")  # e.g. Render's health check, straight to the container
    assert ok.status_code == 200 and "max-age" in ok.headers["strict-transport-security"]
