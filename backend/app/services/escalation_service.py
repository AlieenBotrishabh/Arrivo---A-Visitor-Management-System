"""The 5-minute escalation job (design PDF, section 4.4, "The escalation job").

Runs inside the app every 30 seconds. The row lock (SELECT ... FOR UPDATE) and the UNIQUE key on
escalations.visit_id stop the same visit from being escalated twice. (The PDF adds SKIP LOCKED; it's
left out so the job also runs on MySQL-compatible cloud databases such as TiDB, which don't support it.)
"""
import logging

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.clock import now
from app.database import SessionLocal
from app.models import Escalation, User, Visit
from app.services.notify_service import log_activity, notify_reception, notify_user, send_email
from app.services.settings_service import get_settings
from app.services.visit_service import visitor_name

logger = logging.getLogger("arrivo.escalation")


def escalate_overdue_visits(db: Session) -> int:
    """Escalate checked-in visits whose host hasn't replied by the deadline. Returns how many."""
    overdue = db.scalars(
        select(Visit)
        .where(Visit.status == "CHECKED_IN", Visit.acknowledged_at.is_(None), Visit.ack_deadline <= now())
        .with_for_update()
    ).all()
    if not overdue:
        db.rollback()  # release the (empty) lock
        return 0

    minutes = get_settings(db)["ack_timeout_minutes"]
    emails = []
    for visit in overdue:
        host = visit.host
        backup = host.backup_user if host.backup_user and host.backup_user.is_active else None
        name = visitor_name(visit)
        contact = f"{backup.full_name}, {backup.phone}" if backup and backup.phone else (backup.full_name if backup else None)

        visit.status = "ESCALATED"
        db.add(Escalation(visit_id=visit.id, backup_user_id=backup.id if backup else None, alternate_contact=contact))
        notify_reception(db, visit, "ESCALATION",
                         f"{name} waiting {minutes}+ min for {host.full_name}" + (f" - call {contact}" if contact else ""))
        if backup:
            notify_user(db, backup, visit, "ESCALATION", f"Please receive {name} (visitor for {host.full_name})")
            emails.append((backup.email, f"Please receive {name}",
                           f"{name} has waited {minutes}+ minutes for {host.full_name}, who hasn't replied.\n"
                           "As the backup host, please go to reception or reply in Arrivo."))
        # The host's department manager hears about it too.
        for manager in _managers_of(db, host):
            notify_user(db, manager, visit, "ESCALATION", f"{name} waited {minutes}+ min for {host.full_name}")
        log_activity(db, None, visit, "VISIT_ESCALATED", backup_user_id=backup.id if backup else None)

    db.commit()
    for email in emails:
        send_email(*email)
    logger.info("Escalated %d visit(s)", len(overdue))
    return len(overdue)


def _managers_of(db: Session, host: User) -> list[User]:
    if not host.department:
        return []
    return db.scalars(select(User).where(User.role == "MANAGER", User.is_active.is_(True),
                                         User.department == host.department, User.id != host.id)).all()


def run_escalation_job() -> None:
    """Called by APScheduler. Uses its own database session."""
    with SessionLocal() as db:
        try:
            escalate_overdue_visits(db)
        except Exception:
            db.rollback()
            logger.exception("Escalation job failed")
