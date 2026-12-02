"""Check a DATABASE_URL before putting it in Render (or another host).

Run from the backend folder:
    python -m app.db_check

It asks for the URL without showing it, connects the same way the app does (with DB_SSL),
and tells you what's wrong. The password is never printed.
"""
import getpass
import ssl
from urllib.parse import unquote

import pymysql
from sqlalchemy.engine import make_url

SPECIAL = "@:/?#%"


def main() -> None:
    raw = getpass.getpass("Paste DATABASE_URL (hidden): ").strip().strip('"').strip("'")
    if not raw.startswith("mysql://"):
        raise SystemExit("It should start with mysql://  e.g. mysql://USER:PASSWORD@HOST:4000/arrivo")
    if "?" in raw:
        print("Note: remove everything after the database name ('?...'); Arrivo adds TLS itself.")
        raw = raw.split("?", 1)[0]

    url = make_url(raw.replace("mysql://", "mysql+pymysql://", 1))
    password = url.password or ""
    print(f"User:     {url.username}")
    print(f"Host:     {url.host}:{url.port}")
    print(f"Database: {url.database}")
    print(f"Password: {len(password)} characters")

    problems = []
    if not password:
        problems.append("No password found. Format: mysql://USER:PASSWORD@HOST:4000/arrivo")
    if "<" in password or ">" in password or password.upper() in ("PASSWORD", "YOUR_PASSWORD"):
        problems.append("The password looks like a placeholder; put TiDB's real password there.")
    if password != password.strip():
        problems.append("The password starts or ends with a space.")
    if url.port != 4000:
        problems.append("TiDB Cloud uses port 4000.")
    if not url.database:
        problems.append("Add the database name at the end: .../arrivo")
    for problem in problems:
        print("Problem:", problem)

    try:
        connection = pymysql.connect(host=url.host, port=url.port or 4000, user=url.username,
                                     password=password, database=url.database,
                                     ssl=ssl.create_default_context(), connect_timeout=15)
    except pymysql.MySQLError as error:
        code = error.args[0] if error.args else None
        print(f"\nCould not connect: {error.args[-1] if error.args else error}")
        if code == 1045:
            print("-> TiDB rejected the password. In TiDB Cloud: Connect > Reset password, copy the new one,")
            print("   put it in the URL (encode any of " + SPECIAL + " as %40 %3A %2F %3F %23 %25) and try again.")
        elif code == 1049:
            print("-> The database doesn't exist. In TiDB's SQL Editor run:  CREATE DATABASE arrivo;")
        raise SystemExit(1)

    with connection:
        version = connection.server_version
    print(f"\nConnected to {url.host} ({version}). This DATABASE_URL works - copy the same text into Render.")
    if any(c in unquote(password) for c in SPECIAL) and "%" not in raw.split("@")[0]:
        print("(Your password has special characters; keep them encoded exactly as you typed here.)")


if __name__ == "__main__":
    main()
