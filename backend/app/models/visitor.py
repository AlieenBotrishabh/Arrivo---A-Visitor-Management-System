from datetime import datetime

from sqlalchemy import Index, String
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base
from app.models.common import UInt, created_at_column, updated_at_column


class Visitor(Base):
    """A person who visits. Reused when they visit again (matched by email or phone)."""

    __tablename__ = "visitors"
    __table_args__ = (
        Index("ix_visitors_email", "email"),
        Index("ix_visitors_phone", "phone"),
    )

    id: Mapped[int] = mapped_column(UInt, primary_key=True, autoincrement=True)
    full_name: Mapped[str] = mapped_column(String(120))
    company: Mapped[str | None] = mapped_column(String(120))
    email: Mapped[str | None] = mapped_column(String(190))
    phone: Mapped[str | None] = mapped_column(String(20))
    created_at: Mapped[datetime] = created_at_column()
    updated_at: Mapped[datetime] = updated_at_column()
