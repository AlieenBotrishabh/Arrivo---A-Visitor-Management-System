"""Check the email settings in backend/.env by sending one test email.

Run from the backend folder:
    python -m app.email_test you@example.com
"""
import smtplib
import sys

from app.config import settings
from app.services.notify_service import deliver


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit("Usage: python -m app.email_test you@example.com")
    to = sys.argv[1]
    if not settings.smtp_host:
        raise SystemExit("SMTP_HOST is empty in backend/.env, so emails are only printed in the log.")

    print(f"Sending a test email to {to} via {settings.smtp_host}:{settings.smtp_port} as {settings.smtp_user} ...")
    try:
        deliver(to, "Arrivo test email", "If you can read this, Arrivo can send invitation emails.")
    except smtplib.SMTPAuthenticationError:
        raise SystemExit("The mail server rejected SMTP_USER / SMTP_PASSWORD. For Gmail, use an App Password.")
    except (smtplib.SMTPException, OSError) as error:
        raise SystemExit(f"Could not send: {error}")
    print("Sent. Check the inbox (and the spam folder).")


if __name__ == "__main__":
    main()
