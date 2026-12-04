"""Settings read from backend/.env (see .env.example)."""
from pathlib import Path

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict
from sqlalchemy.engine import URL, make_url

BACKEND_DIR = Path(__file__).resolve().parent.parent


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=BACKEND_DIR / ".env", extra="ignore")

    # MySQL. Hosting services usually give one DATABASE_URL (mysql://user:pass@host:port/name);
    # if it's set it wins over the DB_* values below.
    database_url_env: str = Field(default="", validation_alias="DATABASE_URL")
    db_ssl: bool = False  # true for cloud databases that need an encrypted connection (e.g. TiDB Cloud)
    db_host: str = "127.0.0.1"
    db_port: int = 3306
    db_name: str = "arrivo"
    db_user: str = "arrivo"
    db_password: str = ""
    test_db_name: str = "arrivo_test"

    # Sign-in tokens (JWT)
    jwt_secret: str = ""
    jwt_expire_hours: int = 12

    cookie_secure: bool = False  # set true when the site is served over https
    # HTTPS (SSL). The host (e.g. Render) provides the certificate; with FORCE_HTTPS=true any plain
    # http request is redirected to https and browsers are told to always use https (HSTS).
    force_https: bool = False

    # Demo accounts created by `python -m app.seed`
    demo_mode: bool = True  # list the demo accounts on the login screen
    demo_password: str = ""

    # First administrator for a real (non-demo) install, created by `python -m app.seed`
    admin_name: str = "Administrator"
    admin_email: str = ""
    admin_password: str = ""

    # Escalation job (design PDF, section 4.4)
    scheduler_enabled: bool = True
    escalation_interval_seconds: int = 30

    # Email. With no SMTP host, emails are printed in the backend log instead.
    web_url: str = "http://localhost:5173"  # used for links in emails
    smtp_host: str = ""
    smtp_port: int = 587
    smtp_user: str = ""
    smtp_password: str = ""
    smtp_from: str = "Arrivo <no-reply@arrivo.local>"  # sender name and address (SMTP and Brevo)
    # Brevo email API (https, port 443). When set, it's used instead of SMTP - needed on hosts
    # that block SMTP ports, such as Render's free plan.
    brevo_api_key: str = ""

    def database_url(self, name: str | None = None) -> URL:
        if self.database_url_env:
            url = make_url(self.database_url_env.replace("mysql://", "mysql+pymysql://", 1))
            # Options after "?" in a provider's URL (e.g. ssl-mode) aren't PyMySQL options; use DB_SSL instead.
            return url.set(database=name or url.database, query={"charset": "utf8mb4"})
        return URL.create(
            "mysql+pymysql",
            username=self.db_user,
            password=self.db_password,
            host=self.db_host,
            port=self.db_port,
            database=name or self.db_name,
            query={"charset": "utf8mb4"},
        )


settings = Settings()
