from datetime import datetime

from sqlalchemy import CHAR, DateTime, Enum, ForeignKey, String
from sqlalchemy.dialects.mysql import MEDIUMBLOB
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base
from app.models.common import UInt, created_at_column

ID_TYPES = ("AADHAAR", "PAN", "PASSPORT", "DRIVING_LICENCE", "VOTER_ID", "OTHER")


class VisitVerification(Base):
    """Identity check done at reception during check-in: government ID and photos.

    Check-in needs three things: the QR pass (sent to the visitor), a government ID checked by
    reception, and a live photo. For privacy only the last 4 characters of the ID number are kept,
    plus a keyed hash so the same ID can be recognised later without storing the number.
    """

    __tablename__ = "visit_verifications"

    id: Mapped[int] = mapped_column(UInt, primary_key=True, autoincrement=True)
    visit_id: Mapped[int] = mapped_column(
        UInt, ForeignKey("visits.id", name="fk_verifications_visit", ondelete="CASCADE"), unique=True
    )
    id_type: Mapped[str] = mapped_column(Enum(*ID_TYPES, name="id_type"))
    id_last4: Mapped[str] = mapped_column(String(4))
    id_hash: Mapped[str] = mapped_column(CHAR(64))
    # Photos are only loaded when asked for (deferred), so dashboard lists stay fast.
    visitor_photo: Mapped[bytes] = mapped_column(MEDIUMBLOB, deferred=True)
    photo_type: Mapped[str] = mapped_column(String(20))
    id_photo: Mapped[bytes | None] = mapped_column(MEDIUMBLOB, deferred=True)
    id_photo_type: Mapped[str | None] = mapped_column(String(20))
    verified_by: Mapped[int] = mapped_column(UInt, ForeignKey("users.id", name="fk_verifications_user"))
    verified_at: Mapped[datetime] = mapped_column(DateTime)
    created_at: Mapped[datetime] = created_at_column()

    visit: Mapped["Visit"] = relationship(back_populates="verification")
    verifier: Mapped["User"] = relationship()
