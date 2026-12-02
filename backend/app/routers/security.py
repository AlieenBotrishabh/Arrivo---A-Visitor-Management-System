"""Security guard: visitors on site and expected today (check-in is in reception.py)."""
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.deps import require_role
from app.database import get_db
from app.models import User
from app.services import dashboard_service

router = APIRouter(prefix="/api/security", tags=["security"])


@router.get("")
def dashboard(db: Session = Depends(get_db), user: User = Depends(require_role("SECURITY"))):
    return {"board": dashboard_service.on_site(db), "expected": dashboard_service.expected_today(db)}
