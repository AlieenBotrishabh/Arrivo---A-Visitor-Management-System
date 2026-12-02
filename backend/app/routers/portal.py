"""Visitor pages (no sign-in): registration link and QR pass."""
from fastapi import APIRouter, Depends, Response
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.errors import ServiceError
from app.database import get_db
from app.models import Visit
from app.schemas.visit import RegisterIn
from app.services import qr_service, visit_service
from app.services.settings_service import get_settings

router = APIRouter(prefix="/api/portal", tags=["portal"])


def _portal_view(db: Session, visit: Visit) -> dict:
    """Only what the visitor needs to see."""
    config = get_settings(db)
    return {
        "status": visit.status,
        "purpose": visit.purpose,
        "meeting_room": visit.meeting_room,
        "expected_arrival": visit.expected_arrival,
        "invite_email": visit.invite_email,
        "qr_token": visit.qr_token,
        "host_name": visit.host.full_name,
        "visitor": {
            "full_name": visit_service.visitor_name(visit),
            "company": (visit.visitor.company or "") if visit.visitor else "",
        },
        "company_name": config["company_name"],
        "qr_valid_before_minutes": config["qr_valid_before_minutes"],
    }


def _find(db: Session, column, token: str, message: str) -> Visit:
    visit = db.scalar(select(Visit).where(column == token))
    if visit is None:
        raise ServiceError(message, 404)
    return visit


@router.get("/pass/{qr_token}")
def visitor_pass(qr_token: str, db: Session = Depends(get_db)):
    visit = _find(db, Visit.qr_token, qr_token, "This pass link is not valid. Please contact your host.")
    return _portal_view(db, visit)


@router.get("/qr/{qr_token}.png")
def qr_image(qr_token: str, db: Session = Depends(get_db)):
    _find(db, Visit.qr_token, qr_token, "Not found.")
    return Response(qr_service.qr_png(qr_token), media_type="image/png")


@router.get("/{invite_token}")
def registration_info(invite_token: str, db: Session = Depends(get_db)):
    visit = _find(db, Visit.invite_token, invite_token,
                  "This registration link is not valid. Please contact your host.")
    return _portal_view(db, visit)


@router.post("/{invite_token}")
def register(invite_token: str, data: RegisterIn, db: Session = Depends(get_db)):
    visit = _find(db, Visit.invite_token, invite_token, "Registration link not found.")
    visit = visit_service.register_visitor(db, visit, data)
    return {"qr_token": visit.qr_token}
