"""Staff accounts: sign-in, adding users, backup hosts, enabling and disabling."""
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.errors import ServiceError
from app.core.security import hash_password, verify_password
from app.models import User
from app.schemas.user import UserIn
from app.services.notify_service import log_activity


def authenticate(db: Session, email: str, password: str) -> User:
    user = db.scalar(select(User).where(User.email == email.strip().lower()))
    if user is None or not user.is_active or not verify_password(password, user.password_hash):
        raise ServiceError("Wrong email or password.", 401)
    return user


def _check_backup(db: Session, user_id: int | None, backup_user_id: int | None) -> None:
    if backup_user_id is None:
        return
    backup = db.get(User, backup_user_id)
    if backup is None or backup.role != "EMPLOYEE" or backup.id == user_id:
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
