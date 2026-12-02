from datetime import datetime

from sqlalchemy import DateTime, Enum, ForeignKey, Index, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base
from app.models.common import UInt, created_at_column

ACTIONS = ("COMING_NOW", "SEND_TO_ROOM", "DELEGATE", "RESCHEDULE")


class HostAction(Base):
    """The host's reply to an arrival alert."""

    __tablename__ = "host_actions"
    __table_args__ = (Index("ix_actions_visit", "visit_id"),)

    id: Mapped[int] = mapped_column(UInt, primary_key=True, autoincrement=True)
    visit_id: Mapped[int] = mapped_column(UInt, ForeignKey("visits.id", name="fk_actions_visit", ondelete="CASCADE"))
    user_id: Mapped[int] = mapped_column(UInt, ForeignKey("users.id", name="fk_actions_user"))
    action: Mapped[str] = mapped_column(Enum(*ACTIONS, name="host_action"))
    room: Mapped[str | None] = mapped_column(String(60))  # SEND_TO_ROOM
    delegate_to_id: Mapped[int | None] = mapped_column(  # DELEGATE
        UInt, ForeignKey("users.id", name="fk_actions_delegate")
    )
    new_time: Mapped[datetime | None] = mapped_column(DateTime)  # RESCHEDULE
    note: Mapped[str | None] = mapped_column(String(255))
    created_at: Mapped[datetime] = created_at_column()

    visit: Mapped["Visit"] = relationship(back_populates="host_actions")
    delegate_to: Mapped["User | None"] = relationship(foreign_keys=[delegate_to_id])
