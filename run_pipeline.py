"""
run_pipeline.py
---------------
Runs the whole data warehouse pipeline in order, on Windows, macOS or Linux:

    1. generate_data.py          -> data/*.csv  (synthetic source files)
    2. sql/01_staging.sql        -> staging tables
    3. sql/02_schema.sql         -> star schema
    4. sql/03_etl.sql            -> clean, validate, load
    5. sql/04_checks.sql         -> data quality checks (PASS / FAIL)
    6. sql/05_analysis.sql       -> business questions, OLAP, views
    7. dashboard/build_dashboard.py -> dashboard/index.html

The output of every SQL step is saved in output/<step>.txt.

Usage (from any folder):
    python run_pipeline.py
First time on a new computer, run  python setup.py  before this.
Only the Python standard library is used.
"""

import glob
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
CNF = ROOT / "config" / "mysql_dw.cnf"
SQL_STEPS = ["01_staging", "02_schema", "03_etl", "04_checks", "05_analysis"]


def find_mysql():
    """Return the path of the mysql command-line client, or None."""
    if os.environ.get("MYSQL_EXE"):
        return os.environ["MYSQL_EXE"]
    found = shutil.which("mysql")
    if found:
        return found
    patterns = [
        r"C:\Program Files\MySQL\MySQL Server *\bin\mysql.exe",
        r"C:\Program Files (x86)\MySQL\MySQL Server *\bin\mysql.exe",
        r"C:\Program Files\MySQL\MySQL Shell *\bin\mysql.exe",
        r"D:\programms setup\MySQL\bin\mysql.exe",
        "/usr/local/mysql/bin/mysql",
        "/opt/homebrew/bin/mysql",
        "/opt/homebrew/opt/mysql/bin/mysql",
        "/usr/local/bin/mysql",
        "/usr/bin/mysql",
    ]
    for pattern in patterns:
        matches = sorted(glob.glob(pattern), reverse=True)  # newest version first
        if matches:
            return matches[0]
    return None


def run_sql_file(mysql, sql_file, extra_args=None):
    """Feed a .sql file to the mysql client and return (exit code, output)."""
    args = [mysql, f"--defaults-extra-file={CNF}", "--table"] + (extra_args or [])
    with open(sql_file, "rb") as f:
        result = subprocess.run(args, stdin=f, cwd=ROOT,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    return result.returncode, result.stdout.decode("utf-8", errors="replace").replace("\r\n", "\n")


def main():
    os.chdir(ROOT)
    mysql = find_mysql()
    if not mysql:
        sys.exit("mysql client not found. Install MySQL 8+ or set the MYSQL_EXE "
                 "environment variable to the full path of mysql / mysql.exe.")
    if not CNF.exists():
        sys.exit("config/mysql_dw.cnf not found. Run  python setup.py  first.")

    print(f"== Using mysql client: {mysql}")
    print("== Step 1: generate synthetic CSV files")
    subprocess.run([sys.executable, str(ROOT / "generate_data.py")], check=True)

    (ROOT / "output").mkdir(exist_ok=True)
    for n, step in enumerate(SQL_STEPS, start=2):
        print(f"== Step {n}: sql/{step}.sql")
        code, out = run_sql_file(mysql, ROOT / "sql" / f"{step}.sql")
        (ROOT / "output" / f"{step}.txt").write_text(out, encoding="utf-8")
        if step in ("01_staging", "03_etl", "04_checks"):
            print(out.rstrip())
        if code != 0:
            print(out)
            sys.exit(f"sql/{step}.sql failed (exit code {code}).")

    print("== Step 7: build the dashboard")
    subprocess.run([sys.executable, str(ROOT / "dashboard" / "build_dashboard.py")], check=True)

    checks = (ROOT / "output" / "04_checks.txt").read_text(encoding="utf-8")
    passed, failed = checks.count("| PASS"), checks.count("| FAIL")
    print()
    print(f"== Done. Quality checks: {passed} PASS, {failed} FAIL")
    print("   Results: output/   Dashboard: dashboard/index.html (open in any browser)")
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    main()
