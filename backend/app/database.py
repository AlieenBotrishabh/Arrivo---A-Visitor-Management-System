"""SQLAlchemy engine, session and get_db() dependency."""
import ssl

from sqlalchemy import create_engine
from sqlalchemy.orm import DeclarativeBase, sessionmaker

from app.config import settings


def connect_args() -> dict:
    """Encrypted connection with certificate checks when DB_SSL=true (cloud databases)."""
    return {"ssl": ssl.create_default_context()} if settings.db_ssl else {}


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
