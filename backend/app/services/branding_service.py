"""The company logo, shown on the website, the app, visitor pages and report PDFs."""
from sqlalchemy.orm import Session

from app.core.clock import now
from app.core.errors import ServiceError
from app.models import StoredFile, User
from app.models.stored_file import COMPANY_LOGO
from app.services.id_service import read_image
from app.services.notify_service import log_activity

MAX_LOGO_BYTES = 512 * 1024


def get_logo(db: Session) -> StoredFile | None:
    return db.get(StoredFile, COMPANY_LOGO)


def logo_url(db: Session) -> str | None:
    """Link to the logo. ?v= changes when a new logo is saved, so browsers don't show the old one."""
    logo = get_logo(db)
    return f"/api/branding/logo?v={logo.updated_at:%Y%m%d%H%M%S}" if logo else None


def save_logo(db: Session, image: str, admin: User) -> None:
    data, content_type = read_image(image, "logo")
    if len(data) > MAX_LOGO_BYTES:
        raise ServiceError("Please use a logo smaller than 512 KB.")
    logo = get_logo(db) or StoredFile(file_key=COMPANY_LOGO)
    logo.data, logo.content_type, logo.updated_at = data, content_type, now()
    db.add(logo)
    log_activity(db, admin, None, "LOGO_SAVED", bytes=len(data))
    db.commit()


def remove_logo(db: Session, admin: User) -> None:
    logo = get_logo(db)
    if logo:
        db.delete(logo)
        log_activity(db, admin, None, "LOGO_REMOVED")
        db.commit()
