"""Read-only queries for the dashboards, reports and notifications."""
from datetime import datetime, timedelta

from sqlalchemy import and_, func, or_, select, update
from sqlalchemy.orm import Session, selectinload

from app.core.clock import now
from app.models import Escalation, HostAction, Notification, User, Visit
from app.schemas.user import user_out
from app.schemas.visit import notification_out, visit_out

ON_SITE = ("CHECKED_IN", "ESCALATED", "WITH_HOST")
WAITING = ("CHECKED_IN", "ESCALATED")


def _visits():
    """SELECT visits, loading everything visit_out() needs in a few queries."""
    return select(Visit).options(
        selectinload(Visit.visitor),
        selectinload(Visit.host),
        selectinload(Visit.escalation),
        selectinload(Visit.host_actions).selectinload(HostAction.delegate_to),
    )


def _today() -> tuple[datetime, datetime]:
    start = now().replace(hour=0, minute=0, second=0)
    return start, start + timedelta(days=1)


def _list(db: Session, query) -> list[dict]:
    return [visit_out(v) for v in db.scalars(query).all()]


def active_employees(db: Session) -> list[User]:
    return db.scalars(
        select(User).where(User.role == "EMPLOYEE", User.is_active.is_(True)).order_by(User.full_name)
    ).all()


def on_site(db: Session) -> list[dict]:
    """The waiting board: visitors waiting for a host or with their host."""
    return _list(db, _visits().where(Visit.status.in_(ON_SITE)).order_by(Visit.arrived_at))


def expected_today(db: Session, invited_only: bool = False) -> list[dict]:
    start, end = _today()
    query = _visits().where(
        Visit.status.in_(("INVITED", "APPROVED")),
        Visit.expected_arrival >= start,
        Visit.expected_arrival < end,
    )
    if invited_only:
        query = query.where(Visit.visit_type == "INVITED")
    return _list(db, query.order_by(Visit.expected_arrival))


def reception(db: Session) -> dict:
    start, end = _today()
    walk_ins = _visits().where(
        Visit.visit_type == "WALK_IN",
        Visit.status.in_(("PENDING_APPROVAL", "APPROVED", "REJECTED")),
        Visit.expected_arrival >= start,
        Visit.expected_arrival < end,
    ).order_by(Visit.expected_arrival.desc())
    return {
        "board": on_site(db),
        "walk_ins": _list(db, walk_ins),
        "expected": expected_today(db, invited_only=True),
        "hosts": [user_out(u) for u in active_employees(db)],
    }


def host(db: Session, user: User) -> dict:
    # Visitors waiting for me, or for me as the backup host after an escalation.
    alerts = (
        _visits()
        .outerjoin(Escalation, Escalation.visit_id == Visit.id)
        .where(Visit.status.in_(WAITING), or_(Visit.host_id == user.id, Escalation.backup_user_id == user.id))
        .order_by(Visit.arrived_at)
    )
    mine = _visits().where(Visit.host_id == user.id)
    return {
        "alerts": _list(db, alerts),
        "approvals": _list(db, mine.where(Visit.status == "PENDING_APPROVAL").order_by(Visit.expected_arrival)),
        "visits": _list(db, mine.order_by(Visit.expected_arrival.desc()).limit(100)),
        "colleagues": [user_out(u) for u in active_employees(db) if u.id != user.id],
    }


def reports(db: Session) -> dict:
    # Per host: visits that arrived, average wait (MySQL's wait_seconds column) and escalations.
    stats = db.execute(
        select(
            Visit.host_id,
            func.count(Visit.id),
            func.avg(Visit.wait_seconds),
            func.count(Escalation.id),
        )
        .outerjoin(Escalation, Escalation.visit_id == Visit.id)
        .where(Visit.arrived_at.is_not(None))
        .group_by(Visit.host_id)
    ).all()
    by_host = {host_id: (count, avg, escalated) for host_id, count, avg, escalated in stats}

    per_host = []
    for employee in active_employees(db):
        count, avg, escalated = by_host.get(employee.id, (0, None, 0))
        per_host.append({
            "host": user_out(employee),
            "visits": count,
            "avg_wait_seconds": float(avg) if avg is not None else None,
            "escalated": escalated,
        })

    recent = _visits().order_by(Visit.expected_arrival.desc()).limit(200)
    return {"visits": _list(db, recent), "per_host": per_host}


# ---------------------------------------------------------------- notifications
def _mine(user: User):
    condition = Notification.user_id == user.id
    if user.role == "RECEPTIONIST":
        condition = or_(condition, Notification.user_id.is_(None))
    return condition


def notifications(db: Session, user: User) -> dict:
    items = db.scalars(select(Notification).where(_mine(user)).order_by(Notification.id.desc()).limit(15)).all()
    unread = db.scalar(select(func.count()).select_from(Notification).where(_mine(user), Notification.is_read.is_(False)))
    return {"unread": unread, "items": [notification_out(n) for n in items]}


def mark_all_read(db: Session, user: User) -> None:
    db.execute(
        update(Notification)
        .where(and_(_mine(user), Notification.is_read.is_(False)))
        .values(is_read=True, read_at=now())
    )
    db.commit()
