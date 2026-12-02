"""SQLAlchemy engine, session and get_db() dependency."""
import ssl
from datetime import datetime

from sqlalchemy import create_engine, event
from sqlalchemy.engine import Engine
from sqlalchemy.orm import DeclarativeBase, sessionmaker

from app.config import settings


def connect_args() -> dict:
    """Encrypted connection with certificate checks when DB_SSL=true (cloud databases)."""
    return {"ssl": ssl.create_default_context()} if settings.db_ssl else {}


@event.listens_for(Engine, "connect")
def use_app_time_zone(connection, _record) -> None:
    """Make MySQL's clock (CURRENT_TIMESTAMP, used for created_at) match the app's clock.

    All times are the office's local time. The app gets it from the server's time zone
    (set TZ, e.g. TZ=Asia/Kolkata, on a cloud host that runs on UTC). The database server
    may be in another zone, so each connection is told the same offset, e.g. +05:30.
    """
    offset = datetime.now().astimezone().strftime("%z")  # e.g. "+0530"
    with connection.cursor() as cursor:
        cursor.execute(f"SET time_zone = '{offset[:3]}:{offset[3:]}'")


engine = create_engine(settings.database_url(), pool_pre_ping=True, pool_recycle=280, connect_args=connect_args())
SessionLocal = sessionmaker(bind=engine, autoflush=False, expire_on_commit=False)


class Base(DeclarativeBase):
    pass


def get_db():
    """One database session per request."""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
