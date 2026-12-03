"""Sign in / out. The token is returned for the app and set as an HttpOnly cookie for the website."""
from fastapi import APIRouter, Depends, Response
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.config import settings
from app.core.deps import TOKEN_COOKIE, any_staff
from app.core.security import create_token
from app.database import get_db
from app.models import User
from app.schemas.user import ForgotPasswordIn, LoginIn, ResetPasswordIn, user_out
from app.services import user_service

router = APIRouter(prefix="/api", tags=["auth"])


@router.post("/auth/login")
def login(data: LoginIn, response: Response, db: Session = Depends(get_db)):
    user = user_service.authenticate(db, data.email, data.password)
    token = create_token(user.id)
    response.set_cookie(TOKEN_COOKIE, token, httponly=True, samesite="lax", secure=settings.cookie_secure,
                        max_age=settings.jwt_expire_hours * 3600)
    return {"token": token, "user": user_out(user)}


@router.post("/auth/forgot-password")
def forgot_password(data: ForgotPasswordIn, db: Session = Depends(get_db)):
    user_service.start_password_reset(db, data.email)
    # The same answer whether or not the email has an account.
    return {"message": "If that email belongs to an account, we've sent it a 6-digit code."}


@router.post("/auth/reset-password")
def reset_password(data: ResetPasswordIn, db: Session = Depends(get_db)):
    user_service.finish_password_reset(db, data.email, data.code, data.password)
    return {"message": "Password changed. Sign in with your new password."}


@router.post("/auth/logout")
def logout(response: Response):
    response.delete_cookie(TOKEN_COOKIE)
    return {"ok": True}


@router.get("/auth/me")
def me(user: User = Depends(any_staff)):
    return user_out(user)


@router.get("/demo-users")
def demo_users(db: Session = Depends(get_db)):
    """Accounts listed on the login screens while DEMO_MODE=true. Set it to false in production."""
    if not settings.demo_mode:
        return []
    users = db.scalars(select(User).where(User.is_active.is_(True)).order_by(User.id)).all()
    return [{"full_name": u.full_name, "email": u.email, "role": u.role} for u in users]
