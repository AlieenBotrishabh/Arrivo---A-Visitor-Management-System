"""Read-only queries for the dashboards, reports and notifications."""
from datetime import datetime, timedelta

from sqlalchemy import and_, func, or_, select, update
from sqlalchemy.orm import Session, selectinload

from app.core.clock import now
from app.models import Escalation, HostAction, Notification, User, Visit, VisitVerification
from app.models.user import HOST_ROLES
from app.schemas.user import user_out
from app.schemas.visit import notification_out, visit_out

ON_SITE = ("CHECKED_IN", "ESCALATED", "WITH_HOST")
WAITING = ("CHECKED_IN", "ESCALATED")


def visits_query():
    """SELECT visits, loading everything visit_out() needs in a few queries."""
    return select(Visit).options(
        selectinload(Visit.visitor),
        selectinload(Visit.host),
        selectinload(Visit.escalation),
        selectinload(Visit.host_actions).selectinload(HostAction.delegate_to),
        selectinload(Visit.verification).selectinload(VisitVerification.verifier),
    )


def _today() -> tuple[datetime, datetime]:
    start = now().replace(hour=0, minute=0, second=0)
    return start, start + timedelta(days=1)


def _list(db: Session, query) -> list[dict]:
    return [visit_out(v) for v in db.scalars(query).all()]


def active_employees(db: Session) -> list[User]:
    """Everyone who can host visitors (employees and managers)."""
    return db.scalars(
        select(User).where(User.role.in_(HOST_ROLES), User.is_active.is_(True)).order_by(User.full_name)
    ).all()


def team_of(db: Session, manager: User) -> list[User]:
    """The hosts in a manager's department (just the manager if no department is set)."""
    if not manager.department:
        return [manager]
    return db.scalars(
        select(User)
        .where(User.role.in_(HOST_ROLES), User.is_active.is_(True), User.department == manager.department)
        .order_by(User.full_name)
    ).all()


def on_site(db: Session) -> list[dict]:
    """The waiting board: visitors waiting for a host or with their host."""
    return _list(db, visits_query().where(Visit.status.in_(ON_SITE)).order_by(Visit.arrived_at))


def expected_today(db: Session, invited_only: bool = False) -> list[dict]:
    start, end = _today()
    query = visits_query().where(
        Visit.status.in_(("INVITED", "APPROVED")),
        Visit.expected_arrival >= start,
        Visit.expected_arrival < end,
    )
    if invited_only:
        query = query.where(Visit.visit_type == "INVITED")
    return _list(db, query.order_by(Visit.expected_arrival))


def reception(db: Session) -> dict:
    start, end = _today()
    walk_ins = visits_query().where(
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
        visits_query()
        .outerjoin(Escalation, Escalation.visit_id == Visit.id)
        .where(Visit.status.in_(WAITING), or_(Visit.host_id == user.id, Escalation.backup_user_id == user.id))
        .order_by(Visit.arrived_at)
    )
    mine = visits_query().where(Visit.host_id == user.id)
    return {
        "alerts": _list(db, alerts),
        "approvals": _list(db, mine.where(Visit.status == "PENDING_APPROVAL").order_by(Visit.expected_arrival)),
        "visits": _list(db, mine.order_by(Visit.expected_arrival.desc()).limit(100)),
        "colleagues": [user_out(u) for u in active_employees(db) if u.id != user.id],
    }


def team(db: Session, manager: User) -> dict:
    """Manager's view: today's visitors for everyone in their department."""
    members = team_of(db, manager)
    ids = [m.id for m in members]
    start, end = _today()
    today = visits_query().where(Visit.host_id.in_(ids), Visit.expected_arrival >= start, Visit.expected_arrival < end)
    visits_today = _list(db, today.order_by(Visit.expected_arrival))
    counts = {m.id: 0 for m in members}
    for v in visits_today:
        counts[v["host_id"]] = counts.get(v["host_id"], 0) + 1
    return {
        "department": manager.department or "",
        "on_site": _list(db, visits_query().where(Visit.host_id.in_(ids), Visit.status.in_(ON_SITE))
                         .order_by(Visit.arrived_at)),
        "pending": [v for v in visits_today if v["status"] == "PENDING_APPROVAL"],
        "today": visits_today,
        "members": [{**user_out(m), "visits_today": counts[m.id]} for m in members],
    }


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
