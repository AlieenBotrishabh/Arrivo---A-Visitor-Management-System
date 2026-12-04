"""Report generator: visits in a date range, with totals, per host and per day; as JSON, CSV or PDF.

Admins see every visit. Managers see the visits of their own department.
"""
import csv
import io
from collections import Counter
from dataclasses import dataclass
from datetime import date, datetime, timedelta

from fpdf import FPDF
from fpdf.fonts import FontFace
from PIL import Image  # installed with fpdf2
from sqlalchemy.orm import Session

from app.core.clock import now
from app.core.errors import ServiceError
from app.models import StoredFile, User, Visit
from app.models.stored_file import COMPANY_LOGO
from app.models.visit import STATUSES, VISIT_TYPES
from app.schemas.user import user_out
from app.schemas.visit import visit_out
from app.services import dashboard_service
from app.services.id_service import ID_LABELS
from app.services.settings_service import get_settings

MAX_DAYS = 366
MAX_ROWS = 5000  # per report; plenty for one site
SCREEN_ROWS = 500  # rows sent to the screen (the downloads have them all)


@dataclass
class ReportFilter:
    start: date
    end: date
    host_id: int | None = None
    status: str | None = None
    visit_type: str | None = None


def make_filter(start: date | None, end: date | None, host_id: int | None,
                status: str | None, visit_type: str | None) -> ReportFilter:
    """Check the filters. With no dates: the last 7 days, today included."""
    end = end or now().date()
    start = start or end - timedelta(days=6)
    if start > end:
        raise ServiceError("The start date must be on or before the end date.")
    if (end - start).days >= MAX_DAYS:
        raise ServiceError("Please choose a range of one year or less.")
    if status and status not in STATUSES:
        raise ServiceError("Unknown status.")
    if visit_type and visit_type not in VISIT_TYPES:
        raise ServiceError("Unknown visit type.")
    return ReportFilter(start, end, host_id, status or None, visit_type or None)


def _hosts_in_scope(db: Session, user: User) -> list[User] | None:
    """None means every host (admin)."""
    return None if user.role == "ADMIN" else dashboard_service.team_of(db, user)


def _load(db: Session, user: User, f: ReportFilter) -> list[dict]:
    query = dashboard_service.visits_query().where(
        Visit.expected_arrival >= datetime.combine(f.start, datetime.min.time()),
        Visit.expected_arrival < datetime.combine(f.end + timedelta(days=1), datetime.min.time()),
    )
    hosts = _hosts_in_scope(db, user)
    if hosts is not None:
        ids = [h.id for h in hosts]
        if f.host_id and f.host_id not in ids:
            raise ServiceError("You can only see reports for your own team.", 403)
        query = query.where(Visit.host_id.in_(ids))
    if f.host_id:
        query = query.where(Visit.host_id == f.host_id)
    if f.status:
        query = query.where(Visit.status == f.status)
    if f.visit_type:
        query = query.where(Visit.visit_type == f.visit_type)
    return [visit_out(v) for v in
            db.scalars(query.order_by(Visit.expected_arrival.desc()).limit(MAX_ROWS)).all()]


def _average(values: list) -> float | None:
    values = [v for v in values if v is not None]
    return sum(values) / len(values) if values else None


def _summary(visits: list[dict]) -> dict:
    t = now()
    arrived = [v for v in visits if v["arrived_at"]]
    return {
        "total": len(visits),
        "invited": sum(v["visit_type"] == "INVITED" for v in visits),
        "walk_ins": sum(v["visit_type"] == "WALK_IN" for v in visits),
        "arrived": len(arrived),
        "completed": sum(v["status"] == "CHECKED_OUT" for v in visits),
        "no_shows": sum(v["status"] in ("INVITED", "APPROVED") and v["expected_arrival"] < t for v in visits),
        "rejected": sum(v["status"] == "REJECTED" for v in visits),
        "escalations": sum(v["escalation"] is not None for v in visits),
        "id_verified": sum(v["verification"] is not None for v in visits),
        "avg_wait_seconds": _average([v["wait_seconds"] for v in arrived]),
        "avg_meeting_seconds": _average([v["meeting_seconds"] for v in arrived]),
    }


def _per_host(visits: list[dict]) -> list[dict]:
    rows: dict[int, dict] = {}
    for v in visits:
        row = rows.setdefault(v["host_id"], {"host": v["host"], "visits": 0, "arrived": 0, "escalated": 0, "waits": []})
        row["visits"] += 1
        row["arrived"] += bool(v["arrived_at"])
        row["escalated"] += v["escalation"] is not None
        row["waits"].append(v["wait_seconds"])
    result = [{**{k: r[k] for k in ("host", "visits", "arrived", "escalated")},
               "avg_wait_seconds": _average(r["waits"])} for r in rows.values()]
    return sorted(result, key=lambda r: (-r["visits"], r["host"]["full_name"]))


def _per_day(visits: list[dict], f: ReportFilter) -> list[dict]:
    counts = Counter(v["expected_arrival"].date() for v in visits)
    days = (f.end - f.start).days + 1
    return [{"date": d, "visits": counts.get(d, 0)} for d in (f.start + timedelta(days=i) for i in range(days))]


def _scope_name(user: User) -> str:
    return "All departments" if user.role == "ADMIN" else (user.department or user.full_name)


def build(db: Session, user: User, f: ReportFilter) -> dict:
    visits = _load(db, user, f)
    hosts = _hosts_in_scope(db, user)
    return {
        "filters": {"start": f.start, "end": f.end, "host_id": f.host_id, "status": f.status, "visit_type": f.visit_type},
        "scope": _scope_name(user),
        "hosts": [user_out(h) for h in (dashboard_service.active_employees(db) if hosts is None else hosts)],
        "summary": _summary(visits),
        "per_host": _per_host(visits),
        "per_day": _per_day(visits, f),
        "id_types": [{"id_type": k, "label": ID_LABELS[k], "count": n}
                     for k, n in Counter(v["verification"]["id_type"] for v in visits if v["verification"]).most_common()],
        "visits": visits[:SCREEN_ROWS],
        "truncated": len(visits) > SCREEN_ROWS,
    }


# ---------------------------------------------------------------- downloads
def _minutes(seconds) -> str:
    return "" if seconds is None else str(round(seconds / 60))


def _time(value) -> str:
    return value.strftime("%H:%M") if value else ""


def _row(v: dict) -> list[str]:
    check = v["verification"]
    return [
        str(v["id"]),
        v["expected_arrival"].strftime("%Y-%m-%d"),
        _time(v["expected_arrival"]),
        v["visitor"]["full_name"],
        v["visitor"]["company"],
        v["visitor"]["phone"],
        v["visitor"]["email"],
        v["host"]["full_name"],
        v["host"]["department"],
        "Walk-in" if v["visit_type"] == "WALK_IN" else "Invited",
        v["purpose"],
        v["status"].replace("_", " ").title(),
        _time(v["arrived_at"]),
        _time(v["host_met_at"]),
        _time(v["checked_out_at"]),
        _minutes(v["wait_seconds"]),
        _minutes(v["meeting_seconds"]),
        "Yes" if v["escalation"] else "",
        check["id_label"] if check else "",
        check["id_number"] if check else "",
        check["verified_by"] if check else "",
    ]


CSV_HEADER = ["Visit ID", "Date", "Expected", "Visitor", "Company", "Phone", "Email", "Host", "Department",
              "Type", "Purpose", "Status", "Arrived", "Host met", "Checked out", "Waited (min)", "Meeting (min)",
              "Escalated", "ID type", "ID number", "Verified by"]


def _safe_cell(value: str) -> str:
    """Stop spreadsheet apps from running a cell as a formula (CSV injection)."""
    return f"'{value}" if value[:1] in ("=", "+", "-", "@", "\t", "\r") else value


def to_csv(db: Session, user: User, f: ReportFilter) -> bytes:
    out = io.StringIO()
    writer = csv.writer(out)
    writer.writerow(CSV_HEADER)
    for v in _load(db, user, f):
        writer.writerow([_safe_cell(cell) for cell in _row(v)])
    return ("﻿" + out.getvalue()).encode("utf-8")  # the BOM makes Excel read it as UTF-8


def _latin(text: str) -> str:
    """The PDF's built-in font only has Western European letters."""
    return (text or "").replace("•", "*").replace("–", "-").encode("latin-1", "replace").decode("latin-1")


def to_pdf(db: Session, user: User, f: ReportFilter) -> bytes:
    visits = _load(db, user, f)
    company = get_settings(db)["company_name"]
    s = _summary(visits)

    pdf = FPDF(orientation="L", format="A4")
    pdf.set_auto_page_break(auto=True, margin=12)
    pdf.set_title(f"Visitor report - {company}")
    pdf.add_page()

    # Header: logo, company, title, range
    logo = db.get(StoredFile, COMPANY_LOGO)
    x = pdf.l_margin
    if logo:
        try:
            # Fit the logo in a 45 x 16 mm box and start the title just after it.
            width, height = Image.open(io.BytesIO(logo.data)).size
            logo_w = min(45, 16 * width / height)
            pdf.image(io.BytesIO(logo.data), x=x, y=10, w=logo_w)
            x += logo_w + 5
        except Exception:  # a logo the PDF library can't read: leave it out
            pass
    pdf.set_xy(x, 10)
    pdf.set_font("Helvetica", "B", 18)
    pdf.cell(0, 8, _latin(f"{company} - Visitor report"), new_x="LMARGIN", new_y="NEXT")
    pdf.set_x(x)
    pdf.set_font("Helvetica", "", 10)
    pdf.set_text_color(100, 100, 110)
    pdf.cell(0, 6, _latin(f"{f.start:%d %b %Y} to {f.end:%d %b %Y} | {_scope_name(user)} | "
                          f"generated {now():%d %b %Y %H:%M} by {user.full_name}"),
             new_x="LMARGIN", new_y="NEXT")
    pdf.set_text_color(0, 0, 0)
    pdf.ln(6)

    # Totals
    def minutes(seconds):
        return "-" if seconds is None else f"{round(seconds / 60)} min"

    totals = [("Visits", s["total"]), ("Arrived", s["arrived"]), ("Completed", s["completed"]),
              ("Walk-ins", s["walk_ins"]), ("No-shows", s["no_shows"]), ("Escalations", s["escalations"]),
              ("ID verified", s["id_verified"]), ("Average wait", minutes(s["avg_wait_seconds"])),
              ("Average meeting", minutes(s["avg_meeting_seconds"]))]
    width = (pdf.w - pdf.l_margin - pdf.r_margin) / len(totals)
    y = pdf.get_y()
    for i, (label, value) in enumerate(totals):
        pdf.set_xy(pdf.l_margin + i * width, y)
        pdf.set_fill_color(238, 240, 255)
        pdf.set_font("Helvetica", "B", 13)
        pdf.cell(width - 2, 9, str(value), fill=True, align="C")
        pdf.set_xy(pdf.l_margin + i * width, y + 9)
        pdf.set_font("Helvetica", "", 8)
        pdf.cell(width - 2, 5, label, fill=True, align="C")
    pdf.set_y(y + 18)

    heading = FontFace(emphasis="BOLD", color=(255, 255, 255), fill_color=(79, 70, 229))

    # Per host
    pdf.set_font("Helvetica", "B", 12)
    pdf.cell(0, 8, "Per host", new_x="LMARGIN", new_y="NEXT")
    pdf.set_font("Helvetica", "", 9)
    with pdf.table(col_widths=(60, 40, 25, 25, 30, 25), text_align=("LEFT", "LEFT", "RIGHT", "RIGHT", "RIGHT", "RIGHT"),
                   headings_style=heading, line_height=6, width=205, align="LEFT") as table:
        table.row(["Host", "Department", "Visits", "Arrived", "Average wait", "Escalated"])
        for r in _per_host(visits):
            table.row([_latin(r["host"]["full_name"]), _latin(r["host"]["department"]), str(r["visits"]),
                       str(r["arrived"]), minutes(r["avg_wait_seconds"]), str(r["escalated"])])
    pdf.ln(4)

    # Visits
    pdf.set_font("Helvetica", "B", 12)
    pdf.cell(0, 8, f"Visits ({len(visits)})", new_x="LMARGIN", new_y="NEXT")
    pdf.set_font("Helvetica", "", 8)
    with pdf.table(col_widths=(24, 40, 36, 34, 16, 30, 14, 14, 16, 16, 37),
                   headings_style=heading, line_height=5) as table:
        table.row(["Date", "Visitor", "Company", "Host", "Type", "Status", "In", "Out", "Wait", "Meeting", "ID checked"])
        for v in visits:
            check = v["verification"]
            table.row([
                v["expected_arrival"].strftime("%d %b %H:%M"),
                _latin(v["visitor"]["full_name"]),
                _latin(v["visitor"]["company"]),
                _latin(v["host"]["full_name"]),
                "Walk-in" if v["visit_type"] == "WALK_IN" else "Invited",
                v["status"].replace("_", " ").title(),
                _time(v["arrived_at"]),
                _time(v["checked_out_at"]),
                _minutes(v["wait_seconds"]),
                _minutes(v["meeting_seconds"]),
                _latin(f"{check['id_label']} {check['id_number']}") if check else "",
            ])
    return bytes(pdf.output())


def file_name(f: ReportFilter, extension: str) -> str:
    return f"arrivo-visits-{f.start:%Y%m%d}-{f.end:%Y%m%d}.{extension}"
