"""Government ID checks and photo uploads for check-in.

The ID number is checked for the right format (Aadhaar also has a built-in check digit), then only
its last 4 characters and a keyed hash are stored. Photos arrive as base64 text from the apps.
"""
import base64
import binascii
import hashlib
import hmac
import re

from app.config import settings
from app.core.errors import ServiceError

ID_LABELS = {
    "AADHAAR": "Aadhaar",
    "PAN": "PAN card",
    "PASSPORT": "Passport",
    "DRIVING_LICENCE": "Driving licence",
    "VOTER_ID": "Voter ID",
    "OTHER": "Other government ID",
}

# Format of each ID after spaces and dashes are removed (upper case).
ID_FORMATS = {
    "AADHAAR": (r"[2-9]\d{11}", "An Aadhaar number has 12 digits."),
    "PAN": (r"[A-Z]{5}\d{4}[A-Z]", "A PAN looks like ABCDE1234F."),
    "PASSPORT": (r"[A-Z0-9]{6,9}", "A passport number has 6 to 9 letters and digits."),
    "DRIVING_LICENCE": (r"[A-Z]{2}[0-9A-Z]{8,14}", "A driving licence number looks like MH1220110012345."),
    "VOTER_ID": (r"[A-Z]{3}\d{7}", "A voter ID looks like ABC1234567."),
    "OTHER": (r"[A-Z0-9]{4,30}", "Enter the ID number (4 to 30 letters and digits)."),
}

MAX_IMAGE_BYTES = 2 * 1024 * 1024  # the apps shrink photos first; this is only a safety limit
IMAGE_TYPES = {
    b"\xff\xd8\xff": "image/jpeg",
    b"\x89PNG\r\n\x1a\n": "image/png",
}

# Verhoeff check digit tables (used by Aadhaar).
_D = [
    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], [1, 2, 3, 4, 0, 6, 7, 8, 9, 5], [2, 3, 4, 0, 1, 7, 8, 9, 5, 6],
    [3, 4, 0, 1, 2, 8, 9, 5, 6, 7], [4, 0, 1, 2, 3, 9, 5, 6, 7, 8], [5, 9, 8, 7, 6, 0, 4, 3, 2, 1],
    [6, 5, 9, 8, 7, 1, 0, 4, 3, 2], [7, 6, 5, 9, 8, 2, 1, 0, 4, 3], [8, 7, 6, 5, 9, 3, 2, 1, 0, 4],
    [9, 8, 7, 6, 5, 4, 3, 2, 1, 0],
]
_P = [
    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], [1, 5, 7, 6, 2, 8, 3, 0, 9, 4], [5, 8, 0, 3, 7, 9, 6, 1, 4, 2],
    [8, 9, 1, 6, 0, 4, 3, 5, 2, 7], [9, 4, 5, 3, 1, 2, 6, 8, 7, 0], [4, 2, 8, 6, 5, 7, 3, 9, 0, 1],
    [2, 7, 9, 3, 8, 0, 6, 4, 1, 5], [7, 0, 4, 6, 9, 1, 3, 2, 5, 8],
]


def verhoeff_ok(number: str) -> bool:
    check = 0
    for i, digit in enumerate(reversed(number)):
        check = _D[check][_P[i % 8][int(digit)]]
    return check == 0


def clean_id(id_type: str, id_number: str) -> str:
    """The ID number in a standard form, or a ServiceError saying what's wrong."""
    number = re.sub(r"[\s\-/]", "", id_number or "").upper()
    pattern, hint = ID_FORMATS[id_type]
    if not re.fullmatch(pattern, number):
        raise ServiceError(f"That {ID_LABELS[id_type]} number doesn't look right. {hint}")
    if id_type == "AADHAAR" and not verhoeff_ok(number):
        raise ServiceError("That Aadhaar number isn't valid. Please check the 12 digits.")
    return number


def id_hash(id_type: str, number: str) -> str:
    """Keyed hash, so the same ID can be matched later without storing the number."""
    return hmac.new(settings.jwt_secret.encode(), f"{id_type}:{number}".encode(), hashlib.sha256).hexdigest()


def masked(last4: str) -> str:
    return f"•••• {last4}"


def read_image(data: str | None, what: str) -> tuple[bytes, str]:
    """Decode a base64 photo (with or without a data: prefix). Returns (bytes, content type)."""
    if not data:
        raise ServiceError(f"Please take the {what}.")
    if data.startswith("data:"):
        data = data.split(",", 1)[-1]
    try:
        raw = base64.b64decode(data, validate=True)
    except (binascii.Error, ValueError):
        raise ServiceError(f"The {what} couldn't be read. Please take it again.")
    if len(raw) > MAX_IMAGE_BYTES:
        raise ServiceError(f"The {what} is too large. Please take it again.")
    for magic, content_type in IMAGE_TYPES.items():
        if raw.startswith(magic):
            return raw, content_type
    raise ServiceError(f"The {what} must be a JPEG or PNG image.")
