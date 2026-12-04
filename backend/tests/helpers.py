"""Shared test data for check-in: a valid (made-up) Aadhaar number and a tiny JPEG."""
import base64

AADHAAR = "2345 6789 0124"  # passes the Aadhaar check digit; not a real person's number
OTHER_AADHAAR = "987654321012"
JPEG = base64.b64encode(b"\xff\xd8\xff\xe0" + b"\x00" * 64).decode()


def checkin_body(qr_token: str, **changes) -> dict:
    """Everything POST /api/reception/checkin needs: QR pass, government ID and live photo."""
    return {"qr_token": qr_token, "id_type": "AADHAAR", "id_number": AADHAAR, "visitor_photo": JPEG, **changes}
