from datetime import datetime

from sqlalchemy import String
from sqlalchemy.orm import Mapped, mapped_column

from app.database import Base
from app.models.common import updated_at_column

# Default values (design PDF, Appendix A seed data).
DEFAULTS = {
    "ack_timeout_minutes": "5",
    "company_name": "Your Company",
    "qr_valid_before_minutes": "60",
}


class Setting(Base):
    """Simple key/value configuration."""

    __tablename__ = "settings"

    setting_key: Mapped[str] = mapped_column(String(60), primary_key=True)
    setting_value: Mapped[str] = mapped_column(String(255))
    updated_at: Mapped[datetime] = updated_at_column()
