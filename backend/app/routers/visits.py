"""Photos taken at check-in. Only staff who deal with the visit may see them."""
from typing import Literal

from fastapi import APIRouter, Depends, Response
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.deps import any_staff
from app.core.errors import ServiceError
from app.database import get_db
from app.models import User, VisitVerification
from app.services import dashboard_service
from app.services.visit_service import get_visit

router = APIRouter(prefix="/api/visits", tags=["visits"])


def _may_see(db: Session, user: User, host_id: int) -> bool:
    if user.role in ("ADMIN", "RECEPTIONIST", "SECURITY"):
        return True
    if user.role == "MANAGER" and host_id in {m.id for m in dashboard_service.team_of(db, user)}:
        return True
    return user.id == host_id  # the visitor's own host


@router.get("/{visit_id}/photo")
def photo(visit_id: int, kind: Literal["visitor", "id"] = "visitor", db: Session = Depends(get_db),
          user: User = Depends(any_staff)):
    """kind=visitor (the live photo) or kind=id (the photo of the ID card)."""
    visit = get_visit(db, visit_id)
    if not _may_see(db, user, visit.host_id):
        raise ServiceError("You can't see this visitor's photos.", 403)
    columns = ((VisitVerification.id_photo, VisitVerification.id_photo_type) if kind == "id"
               else (VisitVerification.visitor_photo, VisitVerification.photo_type))
    row = db.execute(select(*columns).where(VisitVerification.visit_id == visit.id)).first()
    if row is None or row[0] is None:
        raise ServiceError("No photo for this visit.", 404)
    # Personal data: the browser may keep it briefly, shared caches never.
    return Response(row[0], media_type=row[1], headers={"Cache-Control": "private, max-age=3600"})
