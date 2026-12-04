"""Reception: waiting board, walk-ins, QR check-in, host met, check-out, escalations."""
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.deps import require_role
from app.database import get_db
from app.models import User
from app.schemas.visit import CheckInIn, LookupIn, WalkInIn, visit_out, verification_out
from app.services import dashboard_service, visit_service

router = APIRouter(prefix="/api/reception", tags=["reception"])
receptionist = require_role("RECEPTIONIST")


@router.get("")
def dashboard(db: Session = Depends(get_db), user: User = Depends(receptionist)):
    return dashboard_service.reception(db)


@router.post("/walkin")
def walk_in(data: WalkInIn, db: Session = Depends(get_db), user: User = Depends(receptionist)):
    visit = visit_service.create_walk_in(db, user, data)
    return {"message": f"Walk-in request sent to {visit.host.full_name}."}


front_desk = require_role("RECEPTIONIST", "SECURITY")


@router.post("/checkin/lookup")
def look_up_pass(data: LookupIn, db: Session = Depends(get_db), user: User = Depends(front_desk)):
    """Step 1: check the QR pass. Shows who the visitor is, and the ID they showed last time (if any)."""
    visit, last = visit_service.look_up_pass(db, data.qr_token)
    return {"visit": visit_out(visit), "last_verification": verification_out(last.visit) if last else None}


@router.post("/checkin")
def check_in(data: CheckInIn, db: Session = Depends(get_db), user: User = Depends(front_desk)):
    """Step 2: QR pass + government ID + live photo. Only then is the visitor checked in."""
    visit, note = visit_service.check_in(db, data, user)
    message = f"{visit_service.visitor_name(visit)} checked in. Waiting for {visit.host.full_name}."
    return {"message": f"{message} {note}".strip(), "id_note": note}


@router.post("/visits/{visit_id}/met")
def host_met(visit_id: int, db: Session = Depends(get_db),
             user: User = Depends(require_role("RECEPTIONIST", "EMPLOYEE", "MANAGER"))):
    visit = visit_service.get_visit(db, visit_id)
    visit_service.host_met(db, visit, user)
    return {"message": f"{visit_service.visitor_name(visit)} is now with the host."}


@router.post("/visits/{visit_id}/checkout")
def check_out(visit_id: int, db: Session = Depends(get_db),
              user: User = Depends(require_role("RECEPTIONIST", "EMPLOYEE", "MANAGER"))):
    visit = visit_service.get_visit(db, visit_id)
    visit_service.check_out(db, visit, user)
    return {"message": f"{visit_service.visitor_name(visit)} checked out."}


@router.post("/escalations/{escalation_id}/resolve")
def resolve_escalation(escalation_id: int, db: Session = Depends(get_db), user: User = Depends(receptionist)):
    visit_service.resolve_escalation(db, escalation_id, user)
    return {"message": "Escalation resolved."}
