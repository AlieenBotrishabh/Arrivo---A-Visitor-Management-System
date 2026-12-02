"""Host reply timer and escalation (design PDF, section 4.4 and the demo script)."""
from datetime import timedelta

from app.core.clock import now
from app.models import Escalation, Notification
from app.services.escalation_service import escalate_overdue_visits


def checked_in(make_visit, minutes_ago: int):
    """A visit that checked in `minutes_ago` minutes ago with a 5-minute reply deadline."""
    arrived = now() - timedelta(minutes=minutes_ago)
    return make_visit(status="CHECKED_IN", arrived_at=arrived, ack_deadline=arrived + timedelta(minutes=5))


def test_no_reply_in_five_minutes_escalates_to_backup(db, users, make_visit, reload):
    visit = checked_in(make_visit, minutes_ago=6)
    waiting = checked_in(make_visit, minutes_ago=2)  # still within its 5 minutes

    assert escalate_overdue_visits(db) == 1
    assert reload(visit).status == "ESCALATED"
    assert reload(waiting).status == "CHECKED_IN"

    escalation = db.query(Escalation).filter_by(visit_id=visit.id).one()
    assert escalation.backup_user_id == users["ravi"].id
    assert escalation.alternate_contact == "Ravi Kumar, 9876543210"
    # Reception (user_id NULL) and the backup host are told.
    assert db.query(Notification).filter_by(user_id=None, type="ESCALATION").count() == 1
    assert db.query(Notification).filter_by(user_id=users["ravi"].id, type="ESCALATION").count() == 1

    # Running the job again doesn't escalate the same visit twice.
    assert escalate_overdue_visits(db) == 0
    assert db.query(Escalation).count() == 1


def test_a_reply_stops_the_escalation(client, db, users, login, make_visit, reload):
    visit = checked_in(make_visit, minutes_ago=2)
    response = client.post(f"/api/host/visits/{visit.id}/action", json={"action": "COMING_NOW"},
                           headers=login(users["priya"]))
    assert response.json()["message"] == "Done: Host on the way."

    visit.ack_deadline = now() - timedelta(minutes=1)  # even after the deadline passes...
    db.commit()
    assert escalate_overdue_visits(db) == 0  # ...an acknowledged visit is not escalated
    assert reload(visit).status == "CHECKED_IN"


def test_demo_script_backup_replies_and_wait_time_is_recorded(client, db, users, login, make_visit, reload):
    """Client checks in, Priya doesn't reply, Ravi (backup) comes, reception clicks Host met."""
    visit = checked_in(make_visit, minutes_ago=8)
    escalate_overdue_visits(db)

    ravi = login(users["ravi"])
    alerts = client.get("/api/host", headers=ravi).json()["alerts"]
    assert [a["id"] for a in alerts] == [visit.id]  # Ravi sees it as the backup host
    assert client.post(f"/api/host/visits/{visit.id}/action", json={"action": "COMING_NOW"},
                       headers=ravi).status_code == 200

    reception = login(users["reception"])
    board = client.get("/api/reception", headers=reception).json()["board"]
    assert board[0]["host_note"] == "Host on the way"
    assert board[0]["escalation"]["alternate_contact"] == "Ravi Kumar, 9876543210"

    assert client.post(f"/api/reception/visits/{visit.id}/met", headers=reception).status_code == 200
    visit = reload(visit)
    assert visit.status == "WITH_HOST"
    assert 470 <= visit.wait_seconds <= 490  # about 8 minutes, worked out by MySQL

    assert client.post(f"/api/reception/visits/{visit.id}/checkout", headers=reception).status_code == 200
    assert reload(visit).meeting_seconds is not None


def test_delegate_resets_the_timer(client, db, users, login, make_visit, reload):
    visit = checked_in(make_visit, minutes_ago=4)
    response = client.post(f"/api/host/visits/{visit.id}/action",
                           json={"action": "DELEGATE", "delegate_to_id": users["ravi"].id},
                           headers=login(users["priya"]))
    assert response.json()["message"] == "Done: Delegated to Ravi Kumar."
    visit = reload(visit)
    assert visit.host_id == users["ravi"].id
    assert visit.ack_deadline > now() + timedelta(minutes=4)


def test_reschedule_creates_a_new_visit(client, db, users, login, make_visit, reload):
    visit = checked_in(make_visit, minutes_ago=1)
    tomorrow = (now() + timedelta(days=1)).replace(hour=10, minute=0, second=0)
    response = client.post(f"/api/host/visits/{visit.id}/action",
                           json={"action": "RESCHEDULE", "new_time": tomorrow.isoformat()},
                           headers=login(users["priya"]))
    assert response.status_code == 200
    assert reload(visit).status == "RESCHEDULED"
    visits = client.get("/api/host", headers=login(users["priya"])).json()["visits"]
    new = [v for v in visits if v["rescheduled_from_id"] == visit.id]
    assert len(new) == 1 and new[0]["status"] == "APPROVED"
