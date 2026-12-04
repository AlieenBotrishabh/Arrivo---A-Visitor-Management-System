"""Request bodies and JSON output for visits, settings and notifications."""
from datetime import datetime
from typing import Literal, Optional

from pydantic import BaseModel, Field

from app.models import Escalation, Notification, Visit, VisitVerification
from app.models.visit_verification import ID_TYPES
from app.schemas.user import user_out
from app.services.id_service import ID_LABELS, masked


# ---------------------------------------------------------------- request bodies
class SettingsIn(BaseModel):
    company_name: str = Field(min_length=1, max_length=255)
    ack_timeout_minutes: int = Field(ge=1)
    qr_valid_before_minutes: int = Field(ge=0)


class InviteIn(BaseModel):
    invite_email: str = Field(min_length=3, max_length=190)
    purpose: str = Field(min_length=1, max_length=255)
    expected_arrival: datetime
    meeting_room: str = Field(default="", max_length=60)


class RejectIn(BaseModel):
    reason: str = Field(default="", max_length=255)


class ActionIn(BaseModel):
    action: Literal["COMING_NOW", "SEND_TO_ROOM", "DELEGATE", "RESCHEDULE"]
    room: str = Field(default="", max_length=60)
    delegate_to_id: Optional[int] = None
    new_time: Optional[datetime] = None


class WalkInIn(BaseModel):
    full_name: str = Field(min_length=1, max_length=120)
    company: str = Field(default="", max_length=120)
    phone: str = Field(min_length=1, max_length=20)
    email: str = Field(default="", max_length=190)
    host_id: int
    purpose: str = Field(min_length=1, max_length=255)


class LookupIn(BaseModel):
    qr_token: str = Field(min_length=1, max_length=64)


class CheckInIn(BaseModel):
    """QR pass + government ID + live photo. The ID photo is optional.

    The photos are base64 JPEG/PNG text. The ID fields are optional here only so an old app gets
    a clear "please update" message instead of a form error.
    """
    qr_token: str = Field(min_length=1, max_length=64)
    id_type: Optional[Literal[ID_TYPES]] = None
    id_number: str = Field(default="", max_length=40)
    visitor_photo: str = Field(default="", max_length=3_000_000)
    id_photo: str = Field(default="", max_length=3_000_000)


class LogoIn(BaseModel):
    image: str = Field(min_length=1, max_length=3_000_000)  # base64 PNG or JPEG


class RegisterIn(BaseModel):
    full_name: str = Field(min_length=1, max_length=120)
    company: str = Field(default="", max_length=120)
    phone: str = Field(min_length=1, max_length=20)
    email: str = Field(min_length=3, max_length=190)


# ---------------------------------------------------------------- JSON output
def host_note(visit: Visit) -> str | None:
    """Short text for reception, from the host's latest reply (e.g. "Host on the way")."""
    if not visit.host_actions:
        return None
    last = visit.host_actions[-1]
    if last.action == "COMING_NOW":
        return "Host on the way"
    if last.action == "SEND_TO_ROOM":
        return f"Take visitor to {last.room}"
    if last.action == "DELEGATE":
        return f"Delegated to {last.delegate_to.full_name}" if last.delegate_to else "Delegated"
    return f"Rescheduled to {last.new_time:%d %b, %H:%M}" if last.new_time else "Rescheduled"


def escalation_out(escalation: Escalation | None) -> dict | None:
    if escalation is None:
        return None
    return {
        "id": escalation.id,
        "visit_id": escalation.visit_id,
        "backup_user_id": escalation.backup_user_id,
        "alternate_contact": escalation.alternate_contact,
        "created_at": escalation.created_at,
        "resolved_at": escalation.resolved_at,
        "resolved_by": escalation.resolved_by,
    }


def verification_out(visit: Visit) -> dict | None:
    """The ID check done at check-in: ID type, masked number, who checked it, and photo links."""
    check: VisitVerification | None = visit.verification
    if check is None:
        return None
    return {
        "id_type": check.id_type,
        "id_label": ID_LABELS[check.id_type],
        "id_number": masked(check.id_last4),
        "verified_at": check.verified_at,
        "verified_by": check.verifier.full_name if check.verifier else "",
        "photo_url": f"/api/visits/{visit.id}/photo",
        "id_photo_url": f"/api/visits/{visit.id}/photo?kind=id" if check.id_photo_type else None,
    }


def visit_out(visit: Visit) -> dict:
    """A visit with its visitor, host and escalation, in the shape the website and app expect."""
    visitor = visit.visitor
    return {
        "id": visit.id,
        "visitor_id": visit.visitor_id,
        "host_id": visit.host_id,
        "created_by": visit.created_by,
        "visit_type": visit.visit_type,
        "purpose": visit.purpose,
        "meeting_room": visit.meeting_room,
        "expected_arrival": visit.expected_arrival,
        "status": visit.status,
        "invite_email": visit.invite_email,
        "invite_token": visit.invite_token,
        "qr_token": visit.qr_token,
        "approved_by": visit.approved_by,
        "approved_at": visit.approved_at,
        "rejection_reason": visit.rejection_reason,
        "arrived_at": visit.arrived_at,
        "ack_deadline": visit.ack_deadline,
        "acknowledged_at": visit.acknowledged_at,
        "acknowledged_by": visit.acknowledged_by,
        "host_met_at": visit.host_met_at,
        "checked_out_at": visit.checked_out_at,
        "rescheduled_from_id": visit.rescheduled_from_id,
        "wait_seconds": visit.wait_seconds,
        "meeting_seconds": visit.meeting_seconds,
        "host_note": host_note(visit),
        "visitor": {
            "full_name": visitor.full_name,
            "company": visitor.company or "",
            "email": visitor.email or "",
            "phone": visitor.phone or "",
        } if visitor else {"full_name": visit.invite_email or "Not registered", "company": "", "email": "", "phone": ""},
        "host": user_out(visit.host),
        "escalation": escalation_out(visit.escalation),
        "verification": verification_out(visit),
    }


def notification_out(n: Notification) -> dict:
    return {
        "id": n.id,
        "user_id": n.user_id,
        "visit_id": n.visit_id,
        "type": n.type,
        "message": n.message,
        "is_read": n.is_read,
        "created_at": n.created_at,
    }
