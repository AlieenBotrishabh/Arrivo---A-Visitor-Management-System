"""Forgot password: a 6-digit code by email, then a new password."""
import re
from datetime import timedelta

import pytest

from app.core.clock import now
from app.models import PasswordReset
from app.services import user_service
from tests.conftest import PASSWORD

GENERIC = "If that email belongs to an account, we've sent it a 6-digit code."


@pytest.fixture
def sent(monkeypatch) -> list[tuple[str, str, str]]:
    emails = []
    monkeypatch.setattr(user_service, "send_email", lambda to, subject, body: emails.append((to, subject, body)))
    return emails


def ask_for_code(client, sent, email="priya@test.local") -> str:
    response = client.post("/api/auth/forgot-password", json={"email": email})
    assert response.json()["message"] == GENERIC
    return re.search(r"\b(\d{6})\b", sent[-1][2]).group(1)


def reset(client, code, password="brand-new-pass", email="priya@test.local"):
    return client.post("/api/auth/reset-password", json={"email": email, "code": code, "password": password})


def login(client, password, email="priya@test.local"):
    return client.post("/api/auth/login", json={"email": email, "password": password})


def test_code_by_email_then_new_password(client, users, sent):
    code = ask_for_code(client, sent)
    assert sent[-1][:2] == ("priya@test.local", "Your Arrivo password reset code")

    assert reset(client, code).json()["message"] == "Password changed. Sign in with your new password."
    assert login(client, "brand-new-pass").status_code == 200
    assert login(client, PASSWORD).status_code == 401  # the old password no longer works
    assert reset(client, code).status_code == 400  # a code works only once


def test_unknown_email_gets_the_same_answer_and_no_email(client, users, sent):
    response = client.post("/api/auth/forgot-password", json={"email": "nobody@test.local"})
    assert response.json()["message"] == GENERIC
    assert sent == []


def test_wrong_codes_lock_after_five_tries(client, users, sent):
    code = ask_for_code(client, sent)
    wrong = "000000" if code != "000000" else "111111"
    assert reset(client, wrong).json()["detail"] == "That code isn't right. 4 tries left."
    for _ in range(4):
        reset(client, wrong)
    assert reset(client, code).json()["detail"] == user_service.WRONG_CODE  # locked, even with the right code
    assert login(client, PASSWORD).status_code == 200


def test_expired_code_does_not_work(client, db, users, sent):
    code = ask_for_code(client, sent)
    db.query(PasswordReset).update({"expires_at": now() - timedelta(minutes=1)})
    db.commit()
    assert reset(client, code).json()["detail"] == user_service.WRONG_CODE


def test_only_the_newest_code_works(client, db, users, sent, monkeypatch):
    first = ask_for_code(client, sent)
    monkeypatch.setattr(user_service, "RESET_RESEND_SECONDS", 0)  # allow a second code straight away
    second = ask_for_code(client, sent)
    if first != second:
        assert reset(client, first).status_code == 400
    assert reset(client, second).status_code == 200


def test_new_password_must_be_long_enough(client, users, sent):
    code = ask_for_code(client, sent)
    assert reset(client, code, password="short").status_code == 422
