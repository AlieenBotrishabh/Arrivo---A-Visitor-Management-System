"""Create the tables and add the demo data.

Run from the backend folder:
    python -m app.seed            # create missing tables, add demo data if there are no users yet
    python -m app.seed --reset    # DELETE everything and start again with fresh demo data
"""
import argparse
from datetime import timedelta

from app import migrate
from app.config import settings
from app.core.clock import now
from app.core.security import hash_password
from app.database import Base, SessionLocal, engine
from app.models import HostAction, Notification, Setting, User, Visit, Visitor
from app.models.setting import DEFAULTS
from app.services.qr_service import new_token


def create_tables(reset: bool = False) -> None:
    if reset:
        Base.metadata.drop_all(engine)
    Base.metadata.create_all(engine)
    for note in migrate.upgrade(engine):  # changes to tables made by an older version
        print(note)


def add_demo_data(db) -> bool:
    if db.query(User).first():
        return False
    if not settings.demo_password:
        raise SystemExit("Set DEMO_PASSWORD in backend/.env before adding demo data.")

    for key, value in DEFAULTS.items():
        db.add(Setting(setting_key=key, setting_value=value))

    # Staff. Demo story from the design PDF: Ravi is Priya's backup host.
    password = hash_password(settings.demo_password)

    def staff(name, email, phone, role, department):
        user = User(full_name=name, email=email, phone=phone, role=role, department=department, password_hash=password)
        db.add(user)
        return user

    staff("Asha Admin", "admin@arrivo.test", "9800000001", "ADMIN", "IT")
    rita = staff("Rita Reception", "reception@arrivo.test", "9800000002", "RECEPTIONIST", "Front desk")
    staff("Sam Security", "security@arrivo.test", "9800000003", "SECURITY", "Security")
    priya = staff("Priya Sharma", "priya@arrivo.test", "9811122233", "EMPLOYEE", "Sales")
    ravi = staff("Ravi Kumar", "ravi@arrivo.test", "9876543210", "EMPLOYEE", "Sales")
    staff("Vikram Mehta", "manager@arrivo.test", "9800000004", "MANAGER", "Sales")
    db.flush()
    priya.backup_user_id = ravi.id
    ravi.backup_user_id = priya.id

    # Sample visits, one in most statuses.
    t = now()
    timeout = timedelta(minutes=int(DEFAULTS["ack_timeout_minutes"]))

    def visitor(name, company, email, phone):
        v = Visitor(full_name=name, company=company, email=email, phone=phone)
        db.add(v)
        return v

    def visit(host, **fields):
        v = Visit(host_id=host.id, created_by=fields.pop("created_by", host.id), **fields)
        db.add(v)
        return v

    # Invited for tomorrow, not registered yet: the registration link works.
    visit(priya, visit_type="INVITED", purpose="Product demo", status="INVITED", meeting_room="Room 2",
          expected_arrival=(t + timedelta(days=1)).replace(hour=11, minute=0, second=0),
          invite_email="client@acme.test", invite_token=new_token())

    # Registered and arriving soon: reception can check her in.
    visit(priya, visit_type="INVITED", purpose="Contract review", status="APPROVED", meeting_room="Room 1",
          expected_arrival=t + timedelta(minutes=20), invite_token=new_token(), qr_token=new_token(),
          visitor=visitor("Neha Gupta", "Bluebird Ltd", "neha@bluebird.test", "9811111111"))

    # Checked in 2 minutes ago, Priya hasn't replied yet: the board counts down.
    arrived = t - timedelta(minutes=2)
    visit(priya, visit_type="INVITED", purpose="Partnership talk", status="CHECKED_IN",
          expected_arrival=arrived, arrived_at=arrived, ack_deadline=arrived + timeout, qr_token=new_token(),
          visitor=visitor("John Mathew", "Northstar Labs", "john@northstar.test", "9822222222"))

    # Checked in 7 minutes ago, no reply: the escalation job escalates it within 30 seconds.
    arrived = t - timedelta(minutes=7)
    visit(priya, visit_type="INVITED", purpose="Quarterly review", status="CHECKED_IN",
          expected_arrival=arrived, arrived_at=arrived, ack_deadline=arrived + timeout, qr_token=new_token(),
          visitor=visitor("Meera Iyer", "Greenleaf Co", "meera@greenleaf.test", "9833333333"))

    # With his host now.
    with_host = visit(ravi, visit_type="INVITED", purpose="Supplier meeting", status="WITH_HOST", meeting_room="Room 3",
                      expected_arrival=t - timedelta(minutes=40), arrived_at=t - timedelta(minutes=40),
                      ack_deadline=t - timedelta(minutes=35), acknowledged_at=t - timedelta(minutes=38),
                      acknowledged_by=ravi.id, host_met_at=t - timedelta(minutes=32), qr_token=new_token(),
                      visitor=visitor("Tom Baker", "Hillside Foods", "tom@hillside.test", "9844444444"))

    # Finished earlier today.
    visit(ravi, visit_type="INVITED", purpose="Interview", status="CHECKED_OUT",
          expected_arrival=t - timedelta(hours=3), arrived_at=t - timedelta(hours=3),
          ack_deadline=t - timedelta(hours=3) + timeout, acknowledged_at=t - timedelta(hours=2, minutes=59),
          acknowledged_by=ravi.id, host_met_at=t - timedelta(hours=2, minutes=54),
          checked_out_at=t - timedelta(hours=2), qr_token=new_token(),
          visitor=visitor("Anna Joseph", "Acme Corp", "anna@acme.test", "9855555555"))

    # Walk-in waiting for Priya's approval.
    walk_in = visit(priya, visit_type="WALK_IN", purpose="Parcel delivery", status="PENDING_APPROVAL",
                    expected_arrival=t, created_by=rita.id,
                    visitor=visitor("Ken Lobo", "Quickship Couriers", None, "9866666666"))

    # Walk-in rejected by Ravi.
    visit(ravi, visit_type="WALK_IN", purpose="Sales pitch", status="REJECTED",
          expected_arrival=t - timedelta(minutes=15), created_by=rita.id,
          rejection_reason="Not expecting anyone today",
          visitor=visitor("Bob Fernandes", None, None, "9877777777"))

    db.flush()
    db.add(HostAction(visit_id=with_host.id, user_id=ravi.id, action="COMING_NOW",
                      created_at=t - timedelta(minutes=38)))
    db.add(Notification(user_id=priya.id, visit_id=walk_in.id, type="APPROVAL_REQUEST",
                        message="Walk-in Ken Lobo (Quickship Couriers) wants to see you"))
    db.commit()
    return True


def add_first_admin(db) -> None:
    """For a real install: one administrator, who then adds the other staff in the app."""
    for key, value in DEFAULTS.items():
        db.add(Setting(setting_key=key, setting_value=value))
    db.add(User(full_name=settings.admin_name, email=settings.admin_email.strip().lower(), role="ADMIN",
                password_hash=hash_password(settings.admin_password)))
    db.commit()


def main(argv=None) -> None:
    parser = argparse.ArgumentParser(description="Create the Arrivo tables and the first users.")
    parser.add_argument("--reset", action="store_true", help="delete all tables and data first")
    args = parser.parse_args(argv)

    create_tables(reset=args.reset)
    print("Tables ready.")
    with SessionLocal() as db:
        if db.query(User).first():
            print("Users already exist; nothing added.")
        elif settings.admin_email and settings.admin_password:
            add_first_admin(db)
            print(f"Administrator {settings.admin_email} created. Sign in and add your staff.")
        elif settings.demo_mode and settings.demo_password:
            add_demo_data(db)
            print("Demo data added. Sign in with any demo account and DEMO_PASSWORD.")
        else:
            print("No users yet: set ADMIN_EMAIL and ADMIN_PASSWORD (or DEMO_PASSWORD) and run this again.")


if __name__ == "__main__":
    main()
