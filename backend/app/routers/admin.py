"""Administrator: users, backup hosts, settings and reports."""
from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.deps import require_role
from app.database import get_db
from app.models import User
from app.schemas.user import UserIn, UserPatch, user_out
from app.schemas.visit import SettingsIn
from app.services import dashboard_service, settings_service, user_service
from app.services.notify_service import log_activity

router = APIRouter(prefix="/api", tags=["admin"])
admin_only = require_role("ADMIN")


@router.get("/users")
def list_users(db: Session = Depends(get_db), admin: User = Depends(admin_only)):
    return [user_out(u) for u in db.scalars(select(User).order_by(User.id)).all()]


@router.post("/users")
def add_user(data: UserIn, db: Session = Depends(get_db), admin: User = Depends(admin_only)):
    user = user_service.add_user(db, data, admin)
    return {"message": f"User {user.full_name} added."}


@router.patch("/users/{user_id}")
def update_user(user_id: int, data: UserPatch, db: Session = Depends(get_db), admin: User = Depends(admin_only)):
    user = user_service.update_user(db, user_id, data.model_dump(exclude_unset=True), admin)
    return {"message": f"{user.full_name} updated."}


@router.get("/settings")
def get_settings(db: Session = Depends(get_db)):
    """Public: the visitor pages show the company name."""
    return settings_service.get_settings(db)


@router.put("/settings")
def save_settings(data: SettingsIn, db: Session = Depends(get_db), admin: User = Depends(admin_only)):
    settings_service.save_settings(db, data.model_dump())
    log_activity(db, admin, None, "SETTINGS_SAVED", **data.model_dump())
    db.commit()
    return {"message": "Settings saved."}


@router.get("/reports")
def reports(db: Session = Depends(get_db), admin: User = Depends(admin_only)):
    return dashboard_service.reports(db)
