"""
build_dashboard.py
------------------
Builds dashboard/index.html: a single, self-contained HTML file that works
offline in any modern browser (no install, no internet, no MySQL needed to view).

It reads the star schema from the dih_dw warehouse (FactSales joined to its
dimensions), embeds the rows as JSON together with the Chart.js library, and
writes them into dashboard/template.html.

Run automatically by run_pipeline.py, or by hand:
    python dashboard/build_dashboard.py
"""

import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(ROOT))
from run_pipeline import CNF, find_mysql  # noqa: E402


def query(mysql, sql):
    """Run a query as dw_user and return the rows as lists of strings."""
    result = subprocess.run([mysql, f"--defaults-extra-file={CNF}", "--batch", "--skip-column-names", "-e", sql],
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True)
    text = result.stdout.decode("utf-8")
    return [line.split("\t") for line in text.splitlines() if line]


def main():
    mysql = find_mysql()
    if not mysql or not CNF.exists():
        sys.exit("mysql client or config/mysql_dw.cnf not found (run python setup.py first).")

    # Dimensions (keyed by surrogate key, exactly like the warehouse)
    games = {r[0]: [r[1], r[2]] for r in query(mysql, "SELECT game_key, title, genre FROM DimGame")}
    stores = {r[0]: [r[1], r[2]] for r in query(mysql, "SELECT storefront_key, name, platform_category FROM DimStorefront")}
    regions = {r[0]: [r[1], r[2]] for r in query(mysql, "SELECT region_key, country, region_group FROM DimRegion")}

    # Re-number keys 0..n-1 so the embedded fact rows stay small
    g_idx = {k: i for i, k in enumerate(sorted(games, key=int))}
    s_idx = {k: i for i, k in enumerate(sorted(stores, key=int))}
    r_idx = {k: i for i, k in enumerate(sorted(regions, key=int))}

    facts = []
    for r in query(mysql, """
            SELECT d.month_num, d.day_of_month, f.game_key, f.storefront_key, f.region_key,
                   f.quantity, f.gross_sales, f.discount_amount
            FROM FactSales f JOIN DimDate d ON d.date_key = f.date_key
            ORDER BY f.sales_key"""):
        facts.append([int(r[0]), int(r[1]), g_idx[r[2]], s_idx[r[3]], r_idx[r[4]],
                      int(r[5]), float(r[6]), float(r[7])])

    total_net = query(mysql, "SELECT SUM(net_sales) FROM FactSales")[0][0]
    data = {
        "games": [games[k] for k in sorted(games, key=int)],
        "stores": [stores[k] for k in sorted(stores, key=int)],
        "regions": [regions[k] for k in sorted(regions, key=int)],
        "facts": facts,
        "warehouseNetSales": total_net,
        "year": 2025,
    }

    template = (HERE / "template.html").read_text(encoding="utf-8")
    chartjs = (HERE / "vendor" / "chart.umd.js").read_text(encoding="utf-8")
    html = (template
            .replace("/*__CHARTJS__*/", chartjs)
            .replace("/*__DATA__*/", "const DATA = " + json.dumps(data, separators=(",", ":")) + ";"))
    out = HERE / "index.html"
    out.write_text(html, encoding="utf-8")
    print(f"Dashboard written to {out.relative_to(ROOT)} ({len(facts):,} fact rows, "
          f"{out.stat().st_size / 1024:,.0f} KB)")


if __name__ == "__main__":
    main()
