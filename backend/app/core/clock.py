from datetime import datetime


def now() -> datetime:
    """Current time, stored without a time zone.

    The basic version serves one site, so all times are the office's local time: the server's
    time zone, set with TZ on cloud hosts (e.g. TZ=Asia/Kolkata). database.py gives MySQL the same zone.
    """
    return datetime.now().replace(microsecond=0)


def to_local(value: datetime) -> datetime:
    """Times from the apps arrive without a zone (local time). If one has a zone, convert it."""
    if value.tzinfo is not None:
        value = value.astimezone().replace(tzinfo=None)
    return value.replace(microsecond=0)
