"""Tokens for invitation links and QR passes, and QR images."""
import io
import secrets

import qrcode


def new_token() -> str:
    """32 random hex characters, so links and QR codes can't be guessed."""
    return secrets.token_hex(16)


def qr_png(token: str) -> bytes:
    """PNG image of a QR code. It holds only the token, never personal data."""
    buffer = io.BytesIO()
    qrcode.make(token).save(buffer)
    return buffer.getvalue()
