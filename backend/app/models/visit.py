from datetime import datetime

from sqlalchemy import CHAR, Computed, DateTime, Enum, ForeignKey, Index, Integer, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base
from app.models.common import UInt, created_at_column, updated_at_column

VISIT_TYPES = ("INVITED", "WALK_IN")
STATUSES = (
    "INVITED", "REGISTERED", "PENDING_APPROVAL", "APPROVED", "REJECTED",
    "CHECKED_IN", "ESCALATED", "WITH_HOST", "CHECKED_OUT", "CANCELLED", "RESCHEDULED",
)


class Visit(Base):
    """One row per visit, with its status and all its times (design PDF, section 4.1)."""

    __tablename__ = "visits"
    __table_args__ = (
        Index("ix_visits_status_arrival", "status", "expected_arrival"),
        Index("ix_visits_host", "host_id", "expected_arrival"),
        Index("ix_visits_deadline", "status", "ack_deadline"),
    )

    id: Mapped[int] = mapped_column(UInt, primary_key=True, autoincrement=True)
    visitor_id: Mapped[int | None] = mapped_column(UInt, ForeignKey("visitors.id", name="fk_visits_visitor"))
    host_id: Mapped[int] = mapped_column(UInt, ForeignKey("users.id", name="fk_visits_host"))
    created_by: Mapped[int] = mapped_column(UInt, ForeignKey("users.id", name="fk_visits_creator"))
    visit_type: Mapped[str] = mapped_column(Enum(*VISIT_TYPES, name="visit_type"))
    purpose: Mapped[str] = mapped_column(String(255))
    meeting_room: Mapped[str | None] = mapped_column(String(60))
    expected_arrival: Mapped[datetime] = mapped_column(DateTime)
    status: Mapped[str] = mapped_column(Enum(*STATUSES, name="visit_status"))

    invite_email: Mapped[str | None] = mapped_column(String(190))
    invite_token: Mapped[str | None] = mapped_column(CHAR(32), unique=True)  # registration link
    qr_token: Mapped[str | None] = mapped_column(CHAR(32), unique=True)  # inside the QR code

    approved_by: Mapped[int | None] = mapped_column(UInt, ForeignKey("users.id", name="fk_visits_approver"))
    approved_at: Mapped[datetime | None] = mapped_column(DateTime)
    rejection_reason: Mapped[str | None] = mapped_column(String(255))

    arrived_at: Mapped[datetime | None] = mapped_column(DateTime)  # check-in; the timer starts here
    ack_deadline: Mapped[datetime | None] = mapped_column(DateTime)  # arrived_at + reply timeout
    acknowledged_at: Mapped[datetime | None] = mapped_column(DateTime)
    acknowledged_by: Mapped[int | None] = mapped_column(UInt, ForeignKey("users.id", name="fk_visits_acker"))
    host_met_at: Mapped[datetime | None] = mapped_column(DateTime)
    checked_out_at: Mapped[datetime | None] = mapped_column(DateTime)
    rescheduled_from_id: Mapped[int | None] = mapped_column(UInt, ForeignKey("visits.id", name="fk_visits_resched"))

    # Worked out by MySQL, so waiting and meeting time never need computing in code.
    wait_seconds: Mapped[int | None] = mapped_column(
        Integer, Computed("TIMESTAMPDIFF(SECOND, arrived_at, host_met_at)", persisted=True)
    )
    meeting_seconds: Mapped[int | None] = mapped_column(
        Integer, Computed("TIMESTAMPDIFF(SECOND, host_met_at, checked_out_at)", persisted=True)
    )

    created_at: Mapped[datetime] = created_at_column()
    updated_at: Mapped[datetime] = updated_at_column()

    visitor: Mapped["Visitor | None"] = relationship()
    host: Mapped["User"] = relationship(foreign_keys=[host_id])
    escalation: Mapped["Escalation | None"] = relationship(back_populates="visit")
    host_actions: Mapped[list["HostAction"]] = relationship(back_populates="visit", order_by="HostAction.id")
    verification: Mapped["VisitVerification | None"] = relationship(back_populates="visit")
