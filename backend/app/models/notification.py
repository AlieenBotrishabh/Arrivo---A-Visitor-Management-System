from datetime import datetime

from sqlalchemy import Boolean, DateTime, Enum, ForeignKey, Index, String, text
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base
from app.models.common import UInt, created_at_column

TYPES = ("ARRIVAL", "APPROVAL_REQUEST", "ESCALATION", "STATUS")


class Notification(Base):
    """In-app inbox (an email is sent alongside). user_id NULL = all receptionists."""

    __tablename__ = "notifications"
    __table_args__ = (Index("ix_notif_user", "user_id", "is_read"),)

    id: Mapped[int] = mapped_column(UInt, primary_key=True, autoincrement=True)
    user_id: Mapped[int | None] = mapped_column(
        UInt, ForeignKey("users.id", name="fk_notif_user", ondelete="CASCADE")
    )
    visit_id: Mapped[int | None] = mapped_column(
        UInt, ForeignKey("visits.id", name="fk_notif_visit", ondelete="CASCADE")
    )
    type: Mapped[str] = mapped_column(Enum(*TYPES, name="notification_type"))
    message: Mapped[str] = mapped_column(String(255))
    is_read: Mapped[bool] = mapped_column(Boolean, default=False, server_default=text("0"))
    created_at: Mapped[datetime] = created_at_column()
    read_at: Mapped[datetime | None] = mapped_column(DateTime)
