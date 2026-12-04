"""Request bodies and JSON output for users and sign-in."""
from typing import Literal, Optional

from pydantic import BaseModel, Field

from app.models import User

Role = Literal["ADMIN", "RECEPTIONIST", "SECURITY", "EMPLOYEE", "MANAGER"]


class LoginIn(BaseModel):
    email: str
    password: str


class UserIn(BaseModel):
    full_name: str = Field(min_length=1, max_length=120)
    email: str = Field(min_length=3, max_length=190)
    password: str = Field(min_length=8, max_length=72)  # bcrypt uses at most 72 bytes
    phone: str = ""
    role: Role = "EMPLOYEE"
    department: str = ""
    backup_user_id: Optional[int] = None


class ForgotPasswordIn(BaseModel):
    email: str = Field(min_length=3, max_length=190)


class ResetPasswordIn(BaseModel):
    email: str = Field(min_length=3, max_length=190)
    code: str = Field(pattern=r"^\d{6}$")  # the 6-digit code from the email
    password: str = Field(min_length=8, max_length=72)


class UserPatch(BaseModel):
    backup_user_id: Optional[int] = None
    is_active: Optional[bool] = None


def user_out(user: User) -> dict:
    """A user as JSON. Never includes the password hash."""
    return {
        "id": user.id,
        "full_name": user.full_name,
        "email": user.email,
        "phone": user.phone or "",
        "role": user.role,
        "department": user.department or "",
        "backup_user_id": user.backup_user_id,
        "is_active": user.is_active,
    }
