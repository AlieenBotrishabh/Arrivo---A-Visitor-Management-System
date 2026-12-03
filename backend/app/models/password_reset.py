from datetime import datetime

from sqlalchemy import CHAR, DateTime, ForeignKey, Index, Integer, text
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base
from app.models.common import UInt, created_at_column


class PasswordReset(Base):
    """A 6-digit code emailed to a staff member who forgot their password.

    Only a keyed hash of the code is stored. A code works once, for 15 minutes, with 5 tries.
    """

    __tablename__ = "password_resets"
    __table_args__ = (Index("ix_resets_user", "user_id", "used_at"),)

    id: Mapped[int] = mapped_column(UInt, primary_key=True, autoincrement=True)
    user_id: Mapped[int] = mapped_column(UInt, ForeignKey("users.id", name="fk_resets_user", ondelete="CASCADE"))
    code_hash: Mapped[str] = mapped_column(CHAR(64))
    expires_at: Mapped[datetime] = mapped_column(DateTime)
    attempts: Mapped[int] = mapped_column(Integer, default=0, server_default=text("0"))
    used_at: Mapped[datetime | None] = mapped_column(DateTime)
    created_at: Mapped[datetime] = created_at_column()
