"""Every visit status change happens here (design PDF, sections 4.1 – 4.4).

Routers only read the request, check the role and call one of these functions.
Each function checks the rules, saves the change, notifies people and commits.
"""
from datetime import timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.config import settings
from app.core.clock import now, to_local
from app.core.errors import ServiceError
from app.models import Escalation, HostAction, User, Visit, VisitVerification, Visitor
from app.models.user import HOST_ROLES
from app.schemas.visit import ActionIn, CheckInIn, InviteIn, RegisterIn, WalkInIn, host_note
from app.services import id_service
from app.services.notify_service import log_activity, notify_reception, notify_user, send_email
from app.services.qr_service import new_token
from app.services.settings_service import get_settings


# ---------------------------------------------------------------- helpers
def get_visit(db: Session, visit_id: int) -> Visit:
    visit = db.get(Visit, visit_id)
    if visit is None:
        raise ServiceError("Visit not found.", 404)
    return visit


def visitor_name(visit: Visit) -> str:
    return visit.visitor.full_name if visit.visitor else (visit.invite_email or "Visitor")


def find_or_create_visitor(db: Session, full_name: str, company: str, email: str, phone: str) -> Visitor:
    """Reuse the visitor's record on repeat visits (matched by email, then phone)."""
    email = email.strip().lower()
    visitor = None
    if email:
        visitor = db.scalar(select(Visitor).where(Visitor.email == email).limit(1))
    if visitor is None and phone:
        visitor = db.scalar(select(Visitor).where(Visitor.phone == phone).limit(1))
    if visitor is None:
        visitor = Visitor()
        db.add(visitor)
    visitor.full_name = full_name.strip()
    visitor.company = company.strip() or None
    visitor.email = email or visitor.email
    visitor.phone = phone.strip() or visitor.phone
    return visitor


def _acknowledge(visit: Visit, user: User) -> None:
    if visit.acknowledged_at is None:
        visit.acknowledged_at = now()
        visit.acknowledged_by = user.id


# ---------------------------------------------------------------- invitation and registration (4.2)
def create_invite(db: Session, host: User, data: InviteIn) -> Visit:
    visit = Visit(
        host_id=host.id,
        created_by=host.id,
        visit_type="INVITED",
        purpose=data.purpose.strip(),
        meeting_room=data.meeting_room.strip() or None,
        expected_arrival=to_local(data.expected_arrival),
        status="INVITED",
        invite_email=data.invite_email.strip().lower(),
        invite_token=new_token(),
    )
    db.add(visit)
    db.flush()
    log_activity(db, host, visit, "VISIT_INVITED", invite_email=visit.invite_email)
    db.commit()

    company = get_settings(db)["company_name"]
    send_email(
        visit.invite_email,
        f"You're invited to {company}",
        f"{host.full_name} has invited you to {company} for '{visit.purpose}' "
        f"on {visit.expected_arrival:%d %b %Y at %H:%M}.\n\n"
        f"Please register here to get your QR pass:\n{settings.web_url}/portal/{visit.invite_token}",
    )
    return visit


def register_visitor(db: Session, visit: Visit, data: RegisterIn) -> Visit:
    """The visitor fills in the form. REGISTERED -> APPROVED at once, because the host invited them."""
    if visit.qr_token:  # already registered: just show the pass again
        return visit
    if visit.status != "INVITED":
        raise ServiceError("This invitation can no longer be used. Please contact your host.")

    visit.visitor = find_or_create_visitor(db, data.full_name, data.company, data.email, data.phone)
    visit.status = "APPROVED"
    visit.qr_token = new_token()
    notify_user(db, visit.host, visit, "STATUS", f"{visitor_name(visit)} registered for '{visit.purpose}'")
    log_activity(db, None, visit, "VISIT_REGISTERED")
    db.commit()

    send_email(
        visit.visitor.email,
        "Your visitor pass",
        f"Thank you for registering. Show this pass at reception:\n{settings.web_url}/portal/pass/{visit.qr_token}",
    )
    return visit


# ---------------------------------------------------------------- walk-ins (4.3)
def create_walk_in(db: Session, receptionist: User, data: WalkInIn) -> Visit:
    host = db.get(User, data.host_id)
    if host is None or not host.is_active or host.role not in HOST_ROLES:
        raise ServiceError("Please choose a host.")

    visit = Visit(
        visitor=find_or_create_visitor(db, data.full_name, data.company, data.email, data.phone),
        host_id=host.id,
        created_by=receptionist.id,
        visit_type="WALK_IN",
        purpose=data.purpose.strip(),
        expected_arrival=now(),
        status="PENDING_APPROVAL",
    )
    db.add(visit)
    db.flush()
    company = f" ({data.company.strip()})" if data.company.strip() else ""
    notify_user(db, host, visit, "APPROVAL_REQUEST", f"Walk-in {visitor_name(visit)}{company} wants to see you")
    log_activity(db, receptionist, visit, "WALK_IN_CREATED")
    db.commit()

    send_email(host.email, "A visitor is asking for you",
               f"{visitor_name(visit)}{company} is at reception for '{visit.purpose}'.\n"
               "Please approve or reject the visit in Arrivo.")
    _email_visitor(db, visit, "You're registered at reception",
                   f"Hello {visitor_name(visit)},\n\n"
                   f"Reception has registered your visit to {host.full_name} for '{visit.purpose}'.\n"
                   "We've asked them to confirm. You'll get your visitor pass by email as soon as they approve.")
    return visit


def _email_visitor(db: Session, visit: Visit, subject: str, body: str) -> None:
    """Email the visitor, if we have their email address."""
    email = (visit.visitor.email if visit.visitor else None) or visit.invite_email
    company = get_settings(db)["company_name"]
    send_email(email, f"{subject} – {company}", f"{body}\n\n{company}")


def _pass_link(visit: Visit) -> str:
    return f"{settings.web_url}/portal/pass/{visit.qr_token}"


def approve_walk_in(db: Session, visit: Visit, host: User) -> None:
    if visit.host_id != host.id or visit.status != "PENDING_APPROVAL":
        raise ServiceError("This walk-in can't be approved.")
    visit.status = "APPROVED"
    visit.approved_by = host.id
    visit.approved_at = now()
    visit.qr_token = new_token()
    notify_reception(db, visit, "STATUS", f"{host.full_name} approved walk-in {visitor_name(visit)}")
    log_activity(db, host, visit, "WALK_IN_APPROVED")
    db.commit()

    _email_visitor(db, visit, "Your visitor pass",
                   f"Hello {visitor_name(visit)},\n\n{host.full_name} has approved your visit. "
                   f"Show this pass at reception to check in:\n{_pass_link(visit)}")


def reject_walk_in(db: Session, visit: Visit, host: User, reason: str) -> None:
    if visit.host_id != host.id or visit.status != "PENDING_APPROVAL":
        raise ServiceError("This walk-in can't be rejected.")
    visit.status = "REJECTED"
    visit.rejection_reason = reason.strip() or "Rejected by host"
    notify_reception(db, visit, "STATUS", f"{host.full_name} rejected walk-in {visitor_name(visit)}")
    log_activity(db, host, visit, "WALK_IN_REJECTED", reason=visit.rejection_reason)
    db.commit()

    _email_visitor(db, visit, "About your visit today",
                   f"Hello {visitor_name(visit)},\n\nSorry, {host.full_name} can't see you today.\n"
                   f"Reason: {visit.rejection_reason}")


# ---------------------------------------------------------------- check-in (4.2) with ID verification
def _visit_for_check_in(db: Session, qr_token: str) -> Visit:
    """The visit for this QR pass, if it can be checked in now (rules from the design PDF, section 4.2)."""
    visit = db.scalar(select(Visit).where(Visit.qr_token == qr_token.strip()))
    if visit is None:
        raise ServiceError("Invalid QR - register as a walk-in.")
    if visit.status != "APPROVED":
        if visit.arrived_at:
            raise ServiceError(f"Already checked in at {visit.arrived_at:%H:%M}.")
        raise ServiceError(f"Can't check in: visit is {visit.status.replace('_', ' ').lower()}.")

    t = now()
    earliest = visit.expected_arrival - timedelta(minutes=get_settings(db)["qr_valid_before_minutes"])
    if visit.expected_arrival.date() != t.date() or t < earliest:
        raise ServiceError("Too early, or wrong date - call the host.")
    return visit


def look_up_pass(db: Session, qr_token: str) -> tuple[Visit, VisitVerification | None]:
    """Step 1 of check-in: is the pass valid? Also returns the ID shown on the visitor's last visit."""
    visit = _visit_for_check_in(db, qr_token)
    return visit, _last_verification(db, visit)


def _last_verification(db: Session, visit: Visit) -> VisitVerification | None:
    if visit.visitor_id is None:
        return None
    return db.scalar(
        select(VisitVerification)
        .join(Visit, Visit.id == VisitVerification.visit_id)
        .where(Visit.visitor_id == visit.visitor_id, Visit.id != visit.id)
        .order_by(VisitVerification.verified_at.desc())
        .limit(1)
    )


def check_in(db: Session, data: CheckInIn, staff: User) -> tuple[Visit, str]:
    """Step 2: three checks before the visitor is let in - the QR pass, a government ID seen by
    reception and a live photo. Returns the visit and a note on whether the ID matches the last visit."""
    visit = _visit_for_check_in(db, data.qr_token)
    if data.id_type is None:
        raise ServiceError("Check-in now needs the visitor's government ID and photo. Please update the Arrivo app.")

    number = id_service.clean_id(data.id_type, data.id_number)
    photo, photo_type = id_service.read_image(data.visitor_photo, "visitor's photo")
    id_photo, id_photo_type = (id_service.read_image(data.id_photo, "photo of the ID")
                               if data.id_photo else (None, None))
    fingerprint = id_service.id_hash(data.id_type, number)

    previous = _last_verification(db, visit)
    note = ""
    if previous and previous.id_type == data.id_type:
        label = id_service.ID_LABELS[data.id_type]
        note = ("ID matches their last visit." if previous.id_hash == fingerprint
                else f"Note: a different {label} was shown on {previous.verified_at:%d %b}.")

    config = get_settings(db)
    t = now()
    visit.verification = VisitVerification(
        id_type=data.id_type, id_last4=number[-4:], id_hash=fingerprint,
        visitor_photo=photo, photo_type=photo_type, id_photo=id_photo, id_photo_type=id_photo_type,
        verified_by=staff.id, verified_at=t,
    )
    visit.status = "CHECKED_IN"
    visit.arrived_at = t
    visit.ack_deadline = t + timedelta(minutes=config["ack_timeout_minutes"])
    notify_user(db, visit.host, visit, "ARRIVAL", f"{visitor_name(visit)} has arrived at reception")
    log_activity(db, staff, visit, "VISIT_CHECKED_IN", id_type=data.id_type, id_last4=number[-4:],
                 id_matches_last_visit=(previous.id_hash == fingerprint) if previous else None)
    db.commit()

    send_email(visit.host.email, f"{visitor_name(visit)} has arrived",
               f"{visitor_name(visit)} is waiting at reception for '{visit.purpose}'.\n"
               f"Their {id_service.ID_LABELS[data.id_type]} was checked and their photo taken at check-in.\n"
               f"Please reply in Arrivo within {config['ack_timeout_minutes']} minutes "
               "(Coming now, Send to meeting room, Delegate or Reschedule).")
    return visit, note


# ---------------------------------------------------------------- host replies (4.4)
def host_action(db: Session, visit: Visit, user: User, data: ActionIn) -> str:
    """Coming now / Send to meeting room / Delegate / Reschedule. Returns a short note for the user."""
    is_backup = visit.escalation is not None and visit.escalation.backup_user_id == user.id
    if (visit.host_id != user.id and not is_backup) or visit.status not in ("CHECKED_IN", "ESCALATED"):
        raise ServiceError("This visit can't be updated.")

    action = HostAction(visit=visit, user_id=user.id, action=data.action)
    name = visitor_name(visit)
    emails = []
    rescheduled = None

    if data.action == "COMING_NOW":
        _acknowledge(visit, user)
    elif data.action == "SEND_TO_ROOM":
        if not data.room.strip():
            raise ServiceError("Please enter a room.")
        action.room = visit.meeting_room = data.room.strip()
        _acknowledge(visit, user)
    elif data.action == "DELEGATE":
        delegate = db.get(User, data.delegate_to_id) if data.delegate_to_id else None
        if delegate is None or not delegate.is_active or delegate.role not in HOST_ROLES or delegate.id == user.id:
            raise ServiceError("Please choose a colleague.")
        action.delegate_to = delegate
        visit.host_id = delegate.id
        visit.ack_deadline = now() + timedelta(minutes=get_settings(db)["ack_timeout_minutes"])
        notify_user(db, delegate, visit, "ARRIVAL",
                    f"{name} is waiting at reception (delegated by {user.full_name})")
        emails.append((delegate.email, f"{name} is waiting for you",
                       f"{user.full_name} asked you to receive {name} at reception."))
    elif data.action == "RESCHEDULE":
        if data.new_time is None:
            raise ServiceError("Please choose a new date and time.")
        when = to_local(data.new_time)
        action.new_time = when
        visit.status = "RESCHEDULED"
        new_visit = Visit(
            visitor=visit.visitor, host_id=visit.host_id, created_by=user.id,
            visit_type=visit.visit_type, purpose=visit.purpose, meeting_room=visit.meeting_room,
            expected_arrival=when, status="APPROVED", qr_token=new_token(), rescheduled_from_id=visit.id,
        )
        db.add(new_visit)
        rescheduled = new_visit

    db.add(action)
    db.flush()  # so visit.host_actions includes this reply
    note = host_note(visit)
    notify_reception(db, visit, "STATUS", f"{user.full_name}: {note} ({name})")
    log_activity(db, user, visit, f"HOST_{data.action}")
    db.commit()

    for email in emails:
        send_email(*email)
    if rescheduled:
        _email_visitor(db, rescheduled, "Your visit has a new time",
                       f"Hello {name},\n\nSorry to keep you waiting. Your visit with {rescheduled.host.full_name} "
                       f"is now on {rescheduled.expected_arrival:%d %b %Y at %H:%M}.\n"
                       f"Your new visitor pass:\n{_pass_link(rescheduled)}")
    return note


# ---------------------------------------------------------------- reception
def host_met(db: Session, visit: Visit, user: User) -> None:
    """The host has collected the visitor: waiting time ends, meeting time starts."""
    if visit.status not in ("CHECKED_IN", "ESCALATED"):
        raise ServiceError("This visitor is not waiting.")
    _acknowledge(visit, user)
    visit.status = "WITH_HOST"
    visit.host_met_at = now()
    log_activity(db, user, visit, "HOST_MET")
    db.commit()


def check_out(db: Session, visit: Visit, user: User) -> None:
    if visit.status != "WITH_HOST":
        raise ServiceError("Only visitors who are with their host can be checked out.")
    visit.status = "CHECKED_OUT"
    visit.checked_out_at = now()
    log_activity(db, user, visit, "VISIT_CHECKED_OUT")
    db.commit()


def resolve_escalation(db: Session, escalation_id: int, user: User) -> None:
    escalation = db.get(Escalation, escalation_id)
    if escalation is None:
        raise ServiceError("Escalation not found.", 404)
    if escalation.resolved_at is None:
        escalation.resolved_at = now()
        escalation.resolved_by = user.id
        log_activity(db, user, escalation.visit, "ESCALATION_RESOLVED")
        db.commit()
