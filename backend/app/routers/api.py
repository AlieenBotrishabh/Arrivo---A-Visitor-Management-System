"""JSON polled by the website and app every 10 seconds: notifications.

(The waiting board is polled through /api/reception and /api/security.)
"""
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.deps import any_staff
from app.database import get_db
from app.models import User
from app.services import dashboard_service

router = APIRouter(prefix="/api", tags=["notifications"])


@router.get("/notifications")
def notifications(db: Session = Depends(get_db), user: User = Depends(any_staff)):
    return dashboard_service.notifications(db, user)


@router.post("/notifications/read")
def mark_read(db: Session = Depends(get_db), user: User = Depends(any_staff)):
    dashboard_service.mark_all_read(db, user)
    return {"ok": True}
