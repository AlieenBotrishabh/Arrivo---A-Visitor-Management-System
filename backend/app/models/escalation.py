from datetime import datetime

from sqlalchemy import DateTime, ForeignKey, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base
from app.models.common import UInt, created_at_column


class Escalation(Base):
    """Created when the host doesn't reply in time. At most one per visit."""

    __tablename__ = "escalations"

    id: Mapped[int] = mapped_column(UInt, primary_key=True, autoincrement=True)
    visit_id: Mapped[int] = mapped_column(
        UInt, ForeignKey("visits.id", name="fk_esc_visit", ondelete="CASCADE"), unique=True
    )
    backup_user_id: Mapped[int | None] = mapped_column(UInt, ForeignKey("users.id", name="fk_esc_backup"))
    alternate_contact: Mapped[str | None] = mapped_column(String(160))  # name + phone shown to reception
    created_at: Mapped[datetime] = created_at_column()
    resolved_at: Mapped[datetime | None] = mapped_column(DateTime)
    resolved_by: Mapped[int | None] = mapped_column(UInt, ForeignKey("users.id", name="fk_esc_resolver"))

    visit: Mapped["Visit"] = relationship(back_populates="escalation")
