"""Sign-in, roles and staff accounts."""
from tests.conftest import PASSWORD


def test_login_checks_the_password(client, users):
    wrong = client.post("/api/auth/login", json={"email": "priya@test.local", "password": "wrong-password"})
    assert wrong.status_code == 401
    assert wrong.json()["detail"] == "Wrong email or password."

    right = client.post("/api/auth/login", json={"email": "PRIYA@test.local", "password": PASSWORD})
    assert right.status_code == 200
    body = right.json()
    assert body["user"]["full_name"] == "Priya Sharma"
    assert "password_hash" not in body["user"]
    assert "access_token" in right.cookies  # the website signs in with the cookie


def test_bearer_token_and_role_checks(client, users, login):
    assert client.get("/api/auth/me").status_code == 401
    security = login(users["security"])
    assert client.get("/api/auth/me", headers=security).json()["role"] == "SECURITY"
    # Only receptionists see the reception dashboard.
    assert client.get("/api/reception", headers=security).status_code == 403
    assert client.get("/api/security", headers=security).status_code == 200


def test_disabled_user_cannot_sign_in(client, users, login):
    admin = login(users["admin"])
    response = client.patch(f"/api/users/{users['ravi'].id}", json={"is_active": False}, headers=admin)
    assert response.status_code == 200
    blocked = client.post("/api/auth/login", json={"email": "ravi@test.local", "password": PASSWORD})
    assert blocked.status_code == 401
    # The admin can't disable their own account.
    self_disable = client.patch(f"/api/users/{users['admin'].id}", json={"is_active": False}, headers=admin)
    assert self_disable.status_code == 400


def test_admin_adds_a_user_who_can_sign_in(client, users, login):
    admin = login(users["admin"])
    new_user = {"full_name": "Dev Patel", "email": "dev@test.local", "password": "a-new-password",
                "role": "EMPLOYEE", "backup_user_id": users["priya"].id}
    assert client.post("/api/users", json=new_user, headers=admin).status_code == 200
    assert client.post("/api/users", json=new_user, headers=admin).status_code == 400  # same email again

    signed_in = client.post("/api/auth/login", json={"email": "dev@test.local", "password": "a-new-password"})
    assert signed_in.status_code == 200
    assert signed_in.json()["user"]["backup_user_id"] == users["priya"].id


def test_settings_are_saved(client, users, login):
    admin = login(users["admin"])
    assert client.get("/api/settings").json()["ack_timeout_minutes"] == 5  # default
    new = {"company_name": "Acme Corp", "ack_timeout_minutes": 3, "qr_valid_before_minutes": 30}
    assert client.put("/api/settings", json=new, headers=admin).status_code == 200
    assert client.get("/api/settings").json() == {**new, "logo_url": None}
