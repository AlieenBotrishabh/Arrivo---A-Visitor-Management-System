"""Test setup. Tests use the TEST_DB_NAME database (arrivo_test), which is emptied for every test."""
import os

os.environ["SCHEDULER_ENABLED"] = "false"  # tests run the escalation job themselves
os.environ["SMTP_HOST"] = ""  # never send real emails from tests (they're printed to the log instead)
os.environ["BREVO_API_KEY"] = ""
os.environ.pop("DATABASE_URL", None)  # tests always use the local TEST_DB_NAME database

from datetime import timedelta  # noqa: E402

import pytest  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402
from sqlalchemy import create_engine  # noqa: E402
from sqlalchemy.orm import sessionmaker  # noqa: E402

from app.config import settings  # noqa: E402
from app.core.clock import now  # noqa: E402
from app.core.security import hash_password  # noqa: E402
from app.database import Base, get_db  # noqa: E402
from app.main import app  # noqa: E402
from app.models import User, Visit, Visitor  # noqa: E402
from app.services.qr_service import new_token  # noqa: E402

PASSWORD = "test-password-1"
engine = create_engine(settings.database_url(settings.test_db_name))
TestSession = sessionmaker(bind=engine, autoflush=False, expire_on_commit=False)


@pytest.fixture
def db():
    Base.metadata.drop_all(engine)
    Base.metadata.create_all(engine)
    session = TestSession()
    yield session
    session.close()


@pytest.fixture
def client(db):
    def test_db():
        session = TestSession()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = test_db
    with TestClient(app) as test_client:
        yield test_client
    app.dependency_overrides.clear()


@pytest.fixture
def users(db) -> dict[str, User]:
    """Staff from the design PDF's demo: Ravi is Priya's backup host."""
    password_hash = hash_password(PASSWORD)
    people = {
        "admin": User(full_name="Asha Admin", email="admin@test.local", role="ADMIN"),
        "reception": User(full_name="Rita Reception", email="reception@test.local", role="RECEPTIONIST"),
        "security": User(full_name="Sam Security", email="security@test.local", role="SECURITY"),
        "priya": User(full_name="Priya Sharma", email="priya@test.local", role="EMPLOYEE"),
        "ravi": User(full_name="Ravi Kumar", email="ravi@test.local", phone="9876543210", role="EMPLOYEE"),
    }
    for user in people.values():
        user.password_hash = password_hash
        db.add(user)
    db.flush()
    people["priya"].backup_user_id = people["ravi"].id
    db.commit()
    return people


@pytest.fixture
def login(client):
    """login(user) -> headers with that user's Bearer token."""

    def sign_in(user: User) -> dict:
        response = client.post("/api/auth/login", json={"email": user.email, "password": PASSWORD})
        assert response.status_code == 200, response.text
        return {"Authorization": f"Bearer {response.json()['token']}"}

    return sign_in


@pytest.fixture
def reload(db):
    """reload(row) -> the row as it is now in MySQL (after an API call changed it)."""

    def fresh(row):
        db.rollback()  # end the test's transaction so it sees the API's committed changes
        db.refresh(row)
        return row

    return fresh


@pytest.fixture
def make_visit(db, users):
    """Add a visit for Priya. make_visit(status="APPROVED", expected_arrival=..., **other columns)."""

    def create(**fields) -> Visit:
        visit = Visit(
            visitor=Visitor(full_name="Client from Acme", company="Acme", email="client@acme.test"),
            host_id=fields.pop("host_id", users["priya"].id),
            created_by=users["priya"].id,
            visit_type=fields.pop("visit_type", "INVITED"),
            purpose="Product demo",
            status=fields.pop("status", "APPROVED"),
            expected_arrival=fields.pop("expected_arrival", now()),
            qr_token=fields.pop("qr_token", new_token()),
            **fields,
        )
        db.add(visit)
        db.commit()
        return visit

    return create
