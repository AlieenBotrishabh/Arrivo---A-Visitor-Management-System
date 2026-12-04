"""Small schema upgrades for databases created by an older version of Arrivo.

create_all() adds new tables (visit_verifications, stored_files) but never changes existing ones,
so changes to existing tables are made here. Each step checks first, so it's safe to run every start.
Called by `python -m app.seed` (the Dockerfile runs it before the server starts).
"""
from sqlalchemy import text
from sqlalchemy.engine import Engine

from app.models.user import ROLES


def upgrade(engine: Engine) -> list[str]:
    """Apply any missing upgrades. Returns a short note for each one applied."""
    done = []
    with engine.begin() as conn:
        # v2: the MANAGER role.
        role_type = conn.scalar(text(
            "SELECT COLUMN_TYPE FROM information_schema.COLUMNS "
            "WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'users' AND COLUMN_NAME = 'role'"
        ))
        if role_type and "'MANAGER'" not in role_type:
            values = ",".join(f"'{role}'" for role in ROLES)
            conn.execute(text(f"ALTER TABLE users MODIFY role ENUM({values}) NOT NULL DEFAULT 'EMPLOYEE'"))
            done.append("Added the MANAGER role.")
    return done
