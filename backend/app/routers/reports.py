"""Report generator for admins (every visit) and managers (their department)."""
from datetime import date
from typing import Optional

from fastapi import APIRouter, Depends, Response
from sqlalchemy.orm import Session

from app.core.deps import require_role
from app.database import get_db
from app.models import User
from app.services import report_service
from app.services.notify_service import log_activity

router = APIRouter(prefix="/api/reports", tags=["reports"])
report_viewer = require_role("ADMIN", "MANAGER")


def filters(start: Optional[date] = None, end: Optional[date] = None, host_id: Optional[int] = None,
            status: Optional[str] = None, visit_type: Optional[str] = None) -> report_service.ReportFilter:
    """?start=2026-12-01&end=2026-12-07&host_id=4&status=CHECKED_OUT&visit_type=WALK_IN (all optional)."""
    return report_service.make_filter(start, end, host_id, status, visit_type)


@router.get("")
def report(f=Depends(filters), db: Session = Depends(get_db), user: User = Depends(report_viewer)):
    return report_service.build(db, user, f)


@router.get("/export")
def export(format: str = "csv", f=Depends(filters), db: Session = Depends(get_db),
           user: User = Depends(report_viewer)):
    """Download the report as format=csv (for Excel) or format=pdf (to print or share)."""
    if format == "pdf":
        content, media_type = report_service.to_pdf(db, user, f), "application/pdf"
    else:
        format, content, media_type = "csv", report_service.to_csv(db, user, f), "text/csv; charset=utf-8"
    log_activity(db, user, None, "REPORT_EXPORTED", format=format, start=str(f.start), end=str(f.end))
    db.commit()
    name = report_service.file_name(f, format)
    return Response(content, media_type=media_type, headers={"Content-Disposition": f'attachment; filename="{name}"'})
