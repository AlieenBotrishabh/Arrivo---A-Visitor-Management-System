"""Company logo: anyone can see it (login and visitor pages); only an admin can change it."""
from fastapi import APIRouter, Depends, Response
from sqlalchemy.orm import Session

from app.core.deps import require_role
from app.core.errors import ServiceError
from app.database import get_db
from app.models import User
from app.schemas.visit import LogoIn
from app.services import branding_service

router = APIRouter(prefix="/api/branding", tags=["branding"])


@router.get("/logo")
def logo(db: Session = Depends(get_db)):
    stored = branding_service.get_logo(db)
    if stored is None:
        raise ServiceError("No logo has been added.", 404)
    # The link changes (?v=...) whenever the logo does, so it can be cached for a day.
    return Response(stored.data, media_type=stored.content_type, headers={"Cache-Control": "public, max-age=86400"})


@router.put("/logo")
def save_logo(data: LogoIn, db: Session = Depends(get_db), admin: User = Depends(require_role("ADMIN"))):
    branding_service.save_logo(db, data.image, admin)
    return {"message": "Logo saved.", "logo_url": branding_service.logo_url(db)}


@router.delete("/logo")
def remove_logo(db: Session = Depends(get_db), admin: User = Depends(require_role("ADMIN"))):
    branding_service.remove_logo(db, admin)
    return {"message": "Logo removed."}
