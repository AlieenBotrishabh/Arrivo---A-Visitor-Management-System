"""Read and save the settings table (reply timeout, company name, QR window)."""
from sqlalchemy.orm import Session

from app.models import Setting
from app.models.setting import DEFAULTS


def get_settings(db: Session) -> dict:
    stored = {row.setting_key: row.setting_value for row in db.query(Setting).all()}
    values = {**DEFAULTS, **stored}
    return {
        "company_name": values["company_name"],
        "ack_timeout_minutes": int(values["ack_timeout_minutes"]),
        "qr_valid_before_minutes": int(values["qr_valid_before_minutes"]),
    }


def save_settings(db: Session, values: dict) -> None:
    for key, value in values.items():
        row = db.get(Setting, key)
        if row is None:
            db.add(Setting(setting_key=key, setting_value=str(value)))
        else:
            row.setting_value = str(value)
