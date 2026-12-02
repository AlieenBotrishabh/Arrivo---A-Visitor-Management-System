"""In-app notifications, emails and the activity log.

Notifications and log rows are added to the session; the caller commits.
Emails are sent after the commit, so nobody is emailed about a change that failed.
"""
import html
import json
import logging
import smtplib
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from email.message import EmailMessage
from email.utils import parseaddr

from sqlalchemy.orm import Session

from app.config import settings
from app.models import ActivityLog, Notification, User, Visit

logger = logging.getLogger("arrivo.email")
BREVO_URL = "https://api.brevo.com/v3/smtp/email"


def notify_user(db: Session, user: User, visit: Visit | None, type_: str, message: str) -> None:
    db.add(Notification(user_id=user.id, visit_id=visit.id if visit else None, type=type_, message=message[:255]))


def notify_reception(db: Session, visit: Visit | None, type_: str, message: str) -> None:
    """A notification for all receptionists (user_id is NULL)."""
    db.add(Notification(user_id=None, visit_id=visit.id if visit else None, type=type_, message=message[:255]))


def log_activity(db: Session, user: User | None, visit: Visit | None, action: str, **details) -> None:
    """Audit trail of important actions (check-in, approval, escalation, ...)."""
    db.add(ActivityLog(
        user_id=user.id if user else None,
        visit_id=visit.id if visit else None,
        action=action,
        details=details or None,
    ))


def email_enabled() -> bool:
    return bool(settings.brevo_api_key or settings.smtp_host)


def send_email(to: str | None, subject: str, body: str) -> None:
    """Send an email (Brevo API or SMTP), or print it in the log if neither is set up in .env."""
    if not to:
        return
    if not email_enabled():
        logger.info("EMAIL (not sent - no BREVO_API_KEY or SMTP_HOST set)\n  To: %s\n  Subject: %s\n  %s",
                    to, subject, body.replace("\n", "\n  "))
        return
    # Send in the background so the person who clicked doesn't wait for the mail server.
    _mail_thread.submit(_deliver_safely, to, subject, body)


_mail_thread = ThreadPoolExecutor(max_workers=1, thread_name_prefix="email")


def deliver(to: str, subject: str, body: str) -> None:
    """Send one email now. Raises if it fails (used by `python -m app.email_test`)."""
    if settings.brevo_api_key:
        _deliver_brevo(to, subject, body)
    else:
        _deliver_smtp(to, subject, body)


def _deliver_brevo(to: str, subject: str, body: str) -> None:
    """Send through Brevo's HTTPS API (port 443). Used on hosts that block SMTP, like Render's free plan."""
    name, address = parseaddr(settings.smtp_from)
    payload = {
        "sender": {"name": name or "Arrivo", "email": address},
        "to": [{"email": to}],
        "subject": subject,
        "textContent": body,
        "htmlContent": "<p>" + html.escape(body).replace("\n", "<br>") + "</p>",
    }
    request = urllib.request.Request(
        BREVO_URL,
        data=json.dumps(payload).encode(),
        headers={"api-key": settings.brevo_api_key, "Content-Type": "application/json", "Accept": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(request, timeout=15):
            pass
    except urllib.error.HTTPError as error:
        # Brevo explains the problem in the response, e.g. an unverified sender address.
        detail = error.read().decode(errors="replace")[:300]
        raise OSError(f"Brevo refused the email ({error.code}): {detail}") from None


def _deliver_smtp(to: str, subject: str, body: str) -> None:
    message = EmailMessage()
    message["From"] = settings.smtp_from
    message["To"] = to
    message["Subject"] = subject
    message.set_content(body)

    # Port 465 uses SSL from the start (SMTP_SSL); 587 starts plain and switches to TLS (STARTTLS).
    if settings.smtp_port == 465:
        server = smtplib.SMTP_SSL(settings.smtp_host, settings.smtp_port, timeout=15)
    else:
        server = smtplib.SMTP(settings.smtp_host, settings.smtp_port, timeout=15)
    with server as smtp:
        if settings.smtp_port != 465:
            smtp.starttls()
        if settings.smtp_user:
            smtp.login(settings.smtp_user, settings.smtp_password)
        smtp.send_message(message)


def _deliver_safely(to: str, subject: str, body: str) -> None:
    try:
        deliver(to, subject, body)
        logger.info("Email sent to %s: %s", to, subject)
    except (smtplib.SMTPException, OSError) as error:
        # An email problem must never undo a check-in or an approval.
        logger.error("Could not send email to %s: %s", to, error)
