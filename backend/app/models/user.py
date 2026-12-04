from datetime import datetime

from sqlalchemy import Boolean, Enum, ForeignKey, String, text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base
from app.models.common import UInt, created_at_column, updated_at_column

ROLES = ("ADMIN", "RECEPTIONIST", "SECURITY", "EMPLOYEE", "MANAGER")
# Roles that can host visitors. A manager is a host who also sees their department's visits and reports.
HOST_ROLES = ("EMPLOYEE", "MANAGER")


class User(Base):
    """Staff who sign in. Visitors don't sign in; they use a link."""

    __tablename__ = "users"

    id: Mapped[int] = mapped_column(UInt, primary_key=True, autoincrement=True)
    full_name: Mapped[str] = mapped_column(String(120))
    email: Mapped[str] = mapped_column(String(190), unique=True)
    phone: Mapped[str | None] = mapped_column(String(20))
    password_hash: Mapped[str] = mapped_column(String(255))
    role: Mapped[str] = mapped_column(Enum(*ROLES, name="user_role"), default="EMPLOYEE", server_default="EMPLOYEE")
    department: Mapped[str | None] = mapped_column(String(80))
    # Alternate contact used when this host doesn't reply in time.
    backup_user_id: Mapped[int | None] = mapped_column(
        UInt, ForeignKey("users.id", name="fk_users_backup", ondelete="SET NULL")
    )
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, server_default=text("1"))
    created_at: Mapped[datetime] = created_at_column()
    updated_at: Mapped[datetime] = updated_at_column()

    backup_user: Mapped["User | None"] = relationship(remote_side=[id])
