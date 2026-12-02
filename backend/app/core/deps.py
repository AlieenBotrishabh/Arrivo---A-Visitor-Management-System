"""current_user() and require_role() dependencies (design PDF, "Security basics")."""
from fastapi import Depends, Request
from sqlalchemy.orm import Session

from app.core.errors import ServiceError
from app.core.security import read_token
from app.database import get_db
from app.models import User
from app.models.user import ROLES

TOKEN_COOKIE = "access_token"


def current_user(request: Request, db: Session = Depends(get_db)) -> User | None:
    """The signed-in user, from "Authorization: Bearer <token>" (app) or the HttpOnly cookie (website)."""
    auth = request.headers.get("Authorization", "")
    token = auth.removeprefix("Bearer ").strip() if auth.startswith("Bearer ") else request.cookies.get(TOKEN_COOKIE)
    user_id = read_token(token) if token else None
    user = db.get(User, user_id) if user_id else None
    return user if user and user.is_active else None


def require_role(*roles: str):
    """Only these roles may call the endpoint, e.g. Depends(require_role("RECEPTIONIST", "SECURITY"))."""

    def check(user: User | None = Depends(current_user)) -> User:
        if user is None:
            raise ServiceError("Please sign in.", 401)
        if user.role not in roles:
            raise ServiceError("You don't have access to this page.", 403)
        return user

    return check


any_staff = require_role(*ROLES)
