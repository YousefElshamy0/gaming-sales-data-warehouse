"""
setup.py
--------
One-time setup on a new computer (Windows, macOS or Linux).

    python setup.py

It asks for your MySQL root (admin) password, then:
  - creates the dih_dw database and the dw_user account (sql/00_setup.sql)
  - gives dw_user a new random password
  - turns on local_infile so CSV files can be loaded
  - writes config/mysql_dw.cnf so the other scripts can log in as dw_user
  - tests the new login

The root password is only used for this one connection and is never saved.
Afterwards run:  python run_pipeline.py
"""

import getpass
import os
import secrets
import string
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from run_pipeline import CNF, ROOT, find_mysql  # noqa: E402


def mysql_as_admin(mysql, user, password, sql_text):
    """Run SQL as the admin user via a temporary option file (deleted afterwards)."""
    fd, opt_path = tempfile.mkstemp(suffix=".cnf")
    try:
        safe_pw = password.replace("\\", "\\\\").replace('"', '\\"')
        with os.fdopen(fd, "w") as f:
            f.write(f"[client]\nuser={user}\npassword=\"{safe_pw}\"\nhost=localhost\n")
        result = subprocess.run([mysql, f"--defaults-extra-file={opt_path}"],
                                input=sql_text.encode("utf-8"),
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        return result.returncode, result.stdout.decode("utf-8", errors="replace")
    finally:
        os.remove(opt_path)


def main():
    print("DIH Goons Games data warehouse - one-time setup\n")
    mysql = find_mysql()
    if not mysql:
        sys.exit("mysql client not found. Install MySQL 8+ (Server + command line client),\n"
                 "or set MYSQL_EXE to the full path of mysql / mysql.exe, then run again.")
    print(f"Using mysql client: {mysql}")

    # Optional: MYSQL_ADMIN_USER / MYSQL_ADMIN_PASSWORD skip the questions (for scripted use)
    admin = os.environ.get("MYSQL_ADMIN_USER") or input("MySQL admin user [root]: ").strip() or "root"
    admin_pw = os.environ.get("MYSQL_ADMIN_PASSWORD")
    if admin_pw is None:
        admin_pw = getpass.getpass(f"Password for MySQL user '{admin}' (typing is hidden): ")

    alphabet = string.ascii_letters + string.digits
    dw_pw = "".join(secrets.choice(alphabet) for _ in range(20))
    setup_sql = (ROOT / "sql" / "00_setup.sql").read_text(encoding="utf-8").replace("CHANGE_ME", dw_pw)

    code, out = mysql_as_admin(mysql, admin, admin_pw, setup_sql)
    if code != 0:
        print(out)
        sys.exit("Setup failed while running sql/00_setup.sql as the admin user.\n"
                 "Check the admin password and that the MySQL server is running.\n"
                 "On Linux, root may only log in with sudo; then run:  sudo mysql < sql/00_setup.sql\n"
                 "(after replacing CHANGE_ME) and create config/mysql_dw.cnf by hand.")
    print("Created database dih_dw and user dw_user, enabled local_infile.")

    template = (ROOT / "config" / "mysql_dw.example.cnf").read_text(encoding="utf-8")
    CNF.write_text(template.replace("CHANGE_ME", dw_pw), encoding="utf-8")
    print(f"Wrote {CNF.relative_to(ROOT)} (local only, not uploaded to GitHub).")

    test = subprocess.run([mysql, f"--defaults-extra-file={CNF}", "-e", "SELECT 'ok' AS dw_user_login"],
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if test.returncode != 0:
        print(test.stdout.decode("utf-8", errors="replace"))
        sys.exit("dw_user could not log in. See the message above.")
    print("dw_user login works.\n\nNext step:  python run_pipeline.py")


if __name__ == "__main__":
    main()
