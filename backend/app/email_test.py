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

    if settings.brevo_api_key:
        via = f"the Brevo API, from {settings.smtp_from}"
    elif settings.smtp_host:
        via = f"{settings.smtp_host}:{settings.smtp_port} as {settings.smtp_user}"
    else:
        raise SystemExit("Neither BREVO_API_KEY nor SMTP_HOST is set in backend/.env, "
                         "so emails are only printed in the log.")

    print(f"Sending a test email to {to} via {via} ...")
    try:
        deliver(to, "Arrivo test email", "If you can read this, Arrivo can send invitation emails.")
    except smtplib.SMTPAuthenticationError:
        raise SystemExit("The mail server rejected SMTP_USER / SMTP_PASSWORD. For Gmail, use an App Password.")
    except (smtplib.SMTPException, OSError) as error:
        raise SystemExit(f"Could not send: {error}")
    print("Sent. Check the inbox (and the spam folder).")


if __name__ == "__main__":
    main()
