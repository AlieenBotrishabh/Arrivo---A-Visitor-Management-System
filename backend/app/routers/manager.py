"""Manager: today's visitors for the whole department. (A manager is also a host: see host.py.)"""
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.deps import require_role
from app.database import get_db
from app.models import User
from app.services import dashboard_service

router = APIRouter(prefix="/api/manager", tags=["manager"])


@router.get("/team")
def team(db: Session = Depends(get_db), user: User = Depends(require_role("MANAGER"))):
    return dashboard_service.team(db, user)
