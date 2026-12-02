"""One-time setup: create the MySQL databases and the 'arrivo' user, then the tables and demo data.

Run from the backend folder:
    python -m app.setup_db

You'll be asked for a MySQL admin account (usually root). That password is only used
for this setup; it isn't saved. The app then signs in as DB_USER / DB_PASSWORD from .env.
Safe to run again: it keeps existing data.
"""
import getpass
import re

import pymysql

from app import seed
from app.config import settings


def main() -> None:
    if not settings.db_password:
        raise SystemExit("Set DB_PASSWORD in backend/.env first (copy .env.example to .env).")
    databases = (settings.db_name, settings.test_db_name)
    for name in databases:
        if not re.fullmatch(r"\w+", name):
            raise SystemExit(f"Database names may only use letters, digits and _: {name!r}")

    admin_user = input("MySQL admin user [root]: ").strip() or "root"
    admin_password = getpass.getpass(f"Password for MySQL user '{admin_user}': ")
    try:
        connection = pymysql.connect(host=settings.db_host, port=settings.db_port,
                                     user=admin_user, password=admin_password, autocommit=True)
    except pymysql.MySQLError as error:
        raise SystemExit(f"Could not sign in to MySQL as '{admin_user}': {error.args[-1]}")

    with connection, connection.cursor() as cursor:
        for name in databases:
            cursor.execute(f"CREATE DATABASE IF NOT EXISTS `{name}` "
                           "CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci")
        # The app connects over TCP; MySQL may see the client as 'localhost' or '127.0.0.1'.
        for host in ("localhost", "127.0.0.1"):
            cursor.execute("CREATE USER IF NOT EXISTS %s@%s IDENTIFIED BY %s",
                           (settings.db_user, host, settings.db_password))
            cursor.execute("ALTER USER %s@%s IDENTIFIED BY %s", (settings.db_user, host, settings.db_password))
            for name in databases:
                cursor.execute(f"GRANT ALL PRIVILEGES ON `{name}`.* TO %s@%s", (settings.db_user, host))
    print(f"Databases {', '.join(databases)} and MySQL user '{settings.db_user}' are ready.")

    seed.main([])


if __name__ == "__main__":
    main()
