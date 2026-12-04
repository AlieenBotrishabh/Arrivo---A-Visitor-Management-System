"""Employee or manager (host): my visits, invitations, walk-in approvals and replies to arrival alerts."""
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.deps import require_role
from app.database import get_db
from app.models import User
from app.schemas.visit import ActionIn, InviteIn, RejectIn
from app.services import dashboard_service, visit_service

router = APIRouter(prefix="/api/host", tags=["host"])
employee = require_role("EMPLOYEE", "MANAGER")


@router.get("")
def dashboard(db: Session = Depends(get_db), user: User = Depends(employee)):
    return dashboard_service.host(db, user)


@router.post("/invite")
def invite(data: InviteIn, db: Session = Depends(get_db), user: User = Depends(employee)):
    visit = visit_service.create_invite(db, user, data)
    return {"message": f"Invitation created for {visit.invite_email}.", "invite_token": visit.invite_token}


@router.post("/visits/{visit_id}/approve")
def approve(visit_id: int, db: Session = Depends(get_db), user: User = Depends(employee)):
    visit = visit_service.get_visit(db, visit_id)
    visit_service.approve_walk_in(db, visit, user)
    return {"message": f"Approved {visit_service.visitor_name(visit)}. Reception can check them in."}


@router.post("/visits/{visit_id}/reject")
def reject(visit_id: int, data: RejectIn, db: Session = Depends(get_db), user: User = Depends(employee)):
    visit = visit_service.get_visit(db, visit_id)
    visit_service.reject_walk_in(db, visit, user, data.reason)
    return {"message": f"Rejected {visit_service.visitor_name(visit)}."}


@router.post("/visits/{visit_id}/action")
def action(visit_id: int, data: ActionIn, db: Session = Depends(get_db), user: User = Depends(employee)):
    """Coming now / Send to meeting room / Delegate / Reschedule."""
    visit = visit_service.get_visit(db, visit_id)
    note = visit_service.host_action(db, visit, user, data)
    return {"message": f"Done: {note}."}
