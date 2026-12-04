from datetime import datetime

from sqlalchemy import String
from sqlalchemy.dialects.mysql import MEDIUMBLOB
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base
from app.models.common import updated_at_column

COMPANY_LOGO = "company_logo"


class StoredFile(Base):
    """Small files kept in the database, such as the company logo.

    Kept in MySQL rather than on disk because free cloud hosts wipe their disk on every restart.
    """

    __tablename__ = "stored_files"

    file_key: Mapped[str] = mapped_column(String(60), primary_key=True)
    content_type: Mapped[str] = mapped_column(String(40))
    data: Mapped[bytes] = mapped_column(MEDIUMBLOB, deferred=True)
    updated_at: Mapped[datetime] = updated_at_column()
