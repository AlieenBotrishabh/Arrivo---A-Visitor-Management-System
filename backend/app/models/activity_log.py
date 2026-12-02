from datetime import datetime

from sqlalchemy import JSON, ForeignKey, Index, String
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base
from app.models.common import UBigInt, UInt, created_at_column


class ActivityLog(Base):
    """Audit trail: who did what. user_id NULL = visitor or system."""

    __tablename__ = "activity_logs"
    __table_args__ = (Index("ix_logs_visit", "visit_id"),)

    id: Mapped[int] = mapped_column(UBigInt, primary_key=True, autoincrement=True)
    user_id: Mapped[int | None] = mapped_column(
        UInt, ForeignKey("users.id", name="fk_logs_user", ondelete="SET NULL")
    )
    visit_id: Mapped[int | None] = mapped_column(
        UInt, ForeignKey("visits.id", name="fk_logs_visit", ondelete="SET NULL")
    )
    action: Mapped[str] = mapped_column(String(60))  # e.g. VISIT_CHECKED_IN
    details: Mapped[dict | None] = mapped_column(JSON)
    created_at: Mapped[datetime] = created_at_column()
