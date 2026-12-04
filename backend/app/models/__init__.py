"""All tables (one file per table). Importing this registers them with Base.metadata."""
from app.models.activity_log import ActivityLog
from app.models.escalation import Escalation
from app.models.host_action import HostAction
from app.models.notification import Notification
from app.models.password_reset import PasswordReset
from app.models.setting import Setting
from app.models.stored_file import StoredFile
from app.models.user import User
from app.models.visit import Visit
from app.models.visit_verification import VisitVerification
from app.models.visitor import Visitor

__all__ = ["ActivityLog", "Escalation", "HostAction", "Notification", "PasswordReset", "Setting", "StoredFile", "User",
           "Visit", "VisitVerification", "Visitor"]
