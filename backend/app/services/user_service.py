"""Staff accounts: sign-in, forgotten passwords, adding users, backup hosts, enabling and disabling."""
import hashlib
import hmac
import secrets
from datetime import timedelta

from sqlalchemy import select, update
from sqlalchemy.orm import Session

from app.config import settings
from app.core.clock import now
from app.core.errors import ServiceError
from app.core.security import hash_password, verify_password
from app.models import PasswordReset, User
from app.models.user import HOST_ROLES
from app.schemas.user import UserIn
from app.services.notify_service import log_activity, send_email

RESET_CODE_MINUTES = 15
RESET_MAX_ATTEMPTS = 5
RESET_RESEND_SECONDS = 60  # don't email a new code more often than this
WRONG_CODE = "This code is wrong or has expired. Ask for a new one."


def authenticate(db: Session, email: str, password: str) -> User:
    user = db.scalar(select(User).where(User.email == email.strip().lower()))
    if user is None or not user.is_active or not verify_password(password, user.password_hash):
        raise ServiceError("Wrong email or password.", 401)
    return user


# ---------------------------------------------------------------- forgotten password
def _hash_code(code: str) -> str:
    """Keyed hash, so a leaked database row can't be turned back into the code."""
    return hmac.new(settings.jwt_secret.encode(), code.encode(), hashlib.sha256).hexdigest()


def _active_user(db: Session, email: str) -> User | None:
    user = db.scalar(select(User).where(User.email == email.strip().lower()))
    return user if user and user.is_active else None


def start_password_reset(db: Session, email: str) -> None:
    """Email a 6-digit code. Says nothing about whether the email has an account."""
    user = _active_user(db, email)
    if user is None:
        return
    latest = db.scalar(select(PasswordReset).where(PasswordReset.user_id == user.id)
                       .order_by(PasswordReset.id.desc()).limit(1))
    if latest and latest.used_at is None and now() - latest.created_at < timedelta(seconds=RESET_RESEND_SECONDS):
        return  # a code was just sent; don't flood the inbox

    # Only the newest code works.
    db.execute(update(PasswordReset).where(PasswordReset.user_id == user.id, PasswordReset.used_at.is_(None))
               .values(used_at=now()))
    code = f"{secrets.randbelow(1_000_000):06d}"
    db.add(PasswordReset(user_id=user.id, code_hash=_hash_code(code),
                         expires_at=now() + timedelta(minutes=RESET_CODE_MINUTES), created_at=now()))
    log_activity(db, user, None, "PASSWORD_RESET_REQUESTED")
    db.commit()

    send_email(user.email, "Your Arrivo password reset code",
               f"Hello {user.full_name},\n\nYour code to reset your Arrivo password is:\n\n    {code}\n\n"
               f"It works for {RESET_CODE_MINUTES} minutes. If you didn't ask for it, you can ignore this email; "
               "your password stays the same.")


def finish_password_reset(db: Session, email: str, code: str, new_password: str) -> None:
    user = _active_user(db, email)
    reset = None
    if user:
        reset = db.scalar(select(PasswordReset).where(
            PasswordReset.user_id == user.id, PasswordReset.used_at.is_(None), PasswordReset.expires_at > now(),
        ).order_by(PasswordReset.id.desc()).limit(1))
    if reset is None or reset.attempts >= RESET_MAX_ATTEMPTS:
        raise ServiceError(WRONG_CODE)

    if not hmac.compare_digest(reset.code_hash, _hash_code(code)):
        reset.attempts += 1
        db.commit()
        left = RESET_MAX_ATTEMPTS - reset.attempts
        raise ServiceError(f"That code isn't right. {left} {'try' if left == 1 else 'tries'} left."
                           if left else WRONG_CODE)

    user.password_hash = hash_password(new_password)
    reset.used_at = now()
    log_activity(db, user, None, "PASSWORD_RESET")
    db.commit()


# ---------------------------------------------------------------- staff accounts (admin)
def _check_backup(db: Session, user_id: int | None, backup_user_id: int | None) -> None:
    if backup_user_id is None:
        return
    backup = db.get(User, backup_user_id)
    if backup is None or backup.role not in HOST_ROLES or backup.id == user_id:
        raise ServiceError("Please choose another employee as the backup host.")


def add_user(db: Session, data: UserIn, admin: User) -> User:
    email = data.email.strip().lower()
    if db.scalar(select(User).where(User.email == email)):
        raise ServiceError(f"A user with email {email} already exists.")
    _check_backup(db, None, data.backup_user_id)

    user = User(
        full_name=data.full_name.strip(),
        email=email,
        phone=data.phone.strip() or None,
        password_hash=hash_password(data.password),
        role=data.role,
        department=data.department.strip() or None,
        backup_user_id=data.backup_user_id,
    )
    db.add(user)
    db.flush()
    log_activity(db, admin, None, "USER_ADDED", user_id=user.id, role=user.role)
    db.commit()
    return user


def update_user(db: Session, user_id: int, changes: dict, admin: User) -> User:
    user = db.get(User, user_id)
    if user is None:
        raise ServiceError("User not found.", 404)
    if changes.get("is_active") is False and user.id == admin.id:
        raise ServiceError("You can't disable your own account.")
    if "backup_user_id" in changes:
        _check_backup(db, user.id, changes["backup_user_id"])

    for key, value in changes.items():
        setattr(user, key, value)
    log_activity(db, admin, None, "USER_UPDATED", user_id=user.id, **changes)
    db.commit()
    return user
