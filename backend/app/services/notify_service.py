"""In-app notifications, emails and the activity log.

Notifications and log rows are added to the session; the caller commits.
Emails are sent after the commit, so nobody is emailed about a change that failed.
"""
import logging
import smtplib
from concurrent.futures import ThreadPoolExecutor
from email.message import EmailMessage

from sqlalchemy.orm import Session

from app.config import settings
from app.models import ActivityLog, Notification, User, Visit

logger = logging.getLogger("arrivo.email")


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


def send_email(to: str | None, subject: str, body: str) -> None:
    """Send an email over SMTP, or print it in the log if SMTP isn't set up in .env."""
    if not to:
        return
    if not settings.smtp_host:
        logger.info("EMAIL (not sent - no SMTP_HOST set)\n  To: %s\n  Subject: %s\n  %s", to, subject,
                    body.replace("\n", "\n  "))
        return
    # Send in the background so the person who clicked doesn't wait for the mail server.
    _mail_thread.submit(_deliver_safely, to, subject, body)


_mail_thread = ThreadPoolExecutor(max_workers=1, thread_name_prefix="email")


def deliver(to: str, subject: str, body: str) -> None:
    """Send one email over SMTP now. Raises if it fails (used by `python -m app.email_test`)."""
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
    except (smtplib.SMTPException, OSError):
        # An email problem must never undo a check-in or an approval.
        logger.exception("Could not send email to %s", to)
