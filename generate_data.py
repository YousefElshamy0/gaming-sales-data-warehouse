"""
generate_data.py
----------------
Creates the three SYNTHETIC source CSV files for the DIH Goons Games
sales data warehouse project. DIH Goons Games is a fictional company and
every row produced here is made up for teaching purposes.

Output (in the data/ folder):
    sales_transactions.csv  - one row per sales line (~10,000 + a few duplicates)
    game_catalog.csv        - 15 games
    storefronts.csv         - 3 storefronts

A small number of "dirty" records (about 1-2%) are added on purpose so
the ETL has something to clean or reject:
    - mixed date formats (YYYY-MM-DD and DD/MM/YYYY)
    - extra spaces and inconsistent casing in text fields
    - exact duplicate line_id rows
    - unknown game_id / storefront_id values
    - quantity <= 0 and negative prices

Only the Python standard library is used. A fixed random seed makes the
output identical every time the script runs.
"""

import csv
import random
from datetime import date, timedelta
from pathlib import Path

random.seed(42)

DATA_DIR = Path(__file__).parent / "data"
DATA_DIR.mkdir(exist_ok=True)

NUM_LINES = 10_000
YEAR_START = date(2025, 1, 1)
YEAR_END = date(2025, 12, 31)

# ---------------------------------------------------------------------------
# 1. Game catalog (game_id, title, genre, release_date, list price, popularity)
#    Price and popularity are only used to generate sales; they are not
#    written to the catalog file (price is carried on each sales line).
# ---------------------------------------------------------------------------
GAMES = [
    # id,    title,                    genre,      release,          price, weight
    ("G01", "Shadow Raiders",          "Action",   date(2023, 3, 14), 59.99, 10),
    ("G02", "Neon Drift",              "Racing",   date(2024, 6, 2),  39.99, 6),
    ("G03", "Kingdoms of Ash",         "RPG",      date(2022, 11, 20), 49.99, 9),
    ("G04", "Pixel Farmstead",         "Simulation", date(2024, 2, 9), 19.99, 7),
    ("G05", "Goal Rush 25",            "Sports",   date(2024, 9, 15), 69.99, 8),
    ("G06", "Starfall Tactics",        "Strategy", date(2023, 8, 30), 29.99, 4),
    ("G07", "Last Signal",             "Action",   date(2025, 4, 18), 59.99, 9),
    ("G08", "Crystal Quest Origins",   "RPG",      date(2021, 5, 5),  24.99, 5),
    ("G09", "Turbo Kart Party",        "Racing",   date(2023, 12, 1), 29.99, 6),
    ("G10", "City Architect",          "Simulation", date(2022, 4, 22), 34.99, 4),
    ("G11", "Hoops Legends",           "Sports",   date(2025, 9, 5),  59.99, 7),
    ("G12", "Empire Lines",            "Strategy", date(2024, 1, 25), 44.99, 3),
    ("G13", "Dungeon Dive",            "RPG",      date(2025, 7, 10), 39.99, 6),
    ("G14", "Blade Storm X",           "Action",   date(2024, 10, 31), 49.99, 7),
    ("G15", "Tiny Town Tales",         "Simulation", date(2025, 2, 14), 14.99, 3),
]

# ---------------------------------------------------------------------------
# 2. Storefronts (fictional names)
# ---------------------------------------------------------------------------
STOREFRONTS = [
    # id,    name,          platform category, weight
    ("S1", "PixelPort",   "PC",      50),
    ("S2", "ConsoleHub",  "Console", 35),
    ("S3", "PocketPlay",  "Mobile",  15),
]

# ---------------------------------------------------------------------------
# 3. Countries where sales happen (the region group is added later by the ETL)
# ---------------------------------------------------------------------------
COUNTRIES = [
    ("United States", 25), ("Canada", 6), ("Mexico", 4), ("Brazil", 6),
    ("United Kingdom", 9), ("Germany", 10), ("France", 7),
    ("Japan", 10), ("South Korea", 5), ("India", 6),
    ("Egypt", 4), ("Saudi Arabia", 4), ("Australia", 4),
]

# Seasonality: busier around the summer sale and the holidays
MONTH_WEIGHTS = {1: 7, 2: 6, 3: 7, 4: 7, 5: 7, 6: 9, 7: 11,
                 8: 8, 9: 8, 10: 8, 11: 12, 12: 14}


def weighted_choice(items, weights):
    return random.choices(items, weights=weights, k=1)[0]


def random_sale_date(release):
    """Pick a 2025 date (seasonal) that is on or after the game's release."""
    first_day = max(YEAR_START, release)
    while True:
        month = weighted_choice(list(MONTH_WEIGHTS), list(MONTH_WEIGHTS.values()))
        day = random.randint(1, 28 if month == 2 else 30 if month in (4, 6, 9, 11) else 31)
        d = date(2025, month, day)
        if d >= first_day:
            return d


def make_sales_lines():
    game_weights = [g[5] for g in GAMES]
    store_weights = [s[3] for s in STOREFRONTS]
    country_names = [c[0] for c in COUNTRIES]
    country_weights = [c[1] for c in COUNTRIES]

    rows = []
    for i in range(1, NUM_LINES + 1):
        game = weighted_choice(GAMES, game_weights)
        store = weighted_choice(STOREFRONTS, store_weights)
        sale_date = random_sale_date(game[3])

        # Most lines are a single license; some are gifts / multi-buys
        quantity = random.choices([1, 2, 3, 4, 5], weights=[80, 12, 4, 2, 2])[0]
        price = game[4]
        # Mobile store sells the same games 40% cheaper
        if store[2] == "Mobile":
            price = round(price * 0.6, 2)

        # About 30% of lines have a discount (bigger discounts in sale months)
        discount_amount = 0.00
        if random.random() < 0.30:
            if sale_date.month in (6, 7, 11, 12):
                pct = random.choice([0.25, 0.33, 0.50])
            else:
                pct = random.choice([0.10, 0.15, 0.25])
            discount_amount = round(quantity * price * pct, 2)

        rows.append({
            "line_id": f"L{i:05d}",
            "sale_date": sale_date.isoformat(),
            "game_id": game[0],
            "storefront_id": store[0],
            "country": weighted_choice(country_names, country_weights),
            "quantity": quantity,
            "unit_list_price": f"{price:.2f}",
            "discount_amount": f"{discount_amount:.2f}",
        })
    return rows


def add_dirty_records(rows):
    """Introduce a small, known amount of messy data (~1-2%)."""
    # (a) 100 dates written as DD/MM/YYYY instead of YYYY-MM-DD  -> cleanable
    for r in random.sample(rows, 100):
        y, m, d = r["sale_date"].split("-")
        r["sale_date"] = f"{d}/{m}/{y}"

    # (b) 80 countries with extra spaces / odd casing             -> cleanable
    for r in random.sample(rows, 80):
        r["country"] = random.choice([" " + r["country"], r["country"].upper() + " ",
                                      r["country"].lower()])

    # Pick distinct rows for the "bad" cases so counts stay predictable
    bad = random.sample(rows, 40)
    # (c) 15 unknown game IDs                                     -> rejected
    for r in bad[0:15]:
        r["game_id"] = "G99"
    # (d) 10 unknown storefront IDs                               -> rejected
    for r in bad[15:25]:
        r["storefront_id"] = "S9"
    # (e) 10 lines with quantity 0 or negative                    -> rejected
    for r in bad[25:35]:
        r["quantity"] = random.choice([0, -1, -2])
    # (f) 5 lines with a negative price                           -> rejected
    for r in bad[35:40]:
        r["unit_list_price"] = "-" + r["unit_list_price"]

    # (g) 20 exact duplicate rows appended at the end             -> rejected
    duplicates = [dict(r) for r in random.sample(rows, 20)]
    return rows + duplicates


def write_csv(path, fieldnames, rows):
    with open(path, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames, lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def main():
    # Game catalog, with a few messy text values on purpose
    catalog = []
    for g in GAMES:
        catalog.append({
            "game_id": g[0],
            "title": g[1],
            "genre": g[2],
            "release_date": g[3].isoformat(),
        })
    catalog[2]["genre"] = "rpg"                 # lower case
    catalog[6]["genre"] = " ACTION"             # leading space + upper case
    catalog[9]["title"] = "City Architect  "    # trailing spaces
    catalog[12]["release_date"] = "10/07/2025"  # DD/MM/YYYY format

    storefronts = [{"storefront_id": s[0], "name": s[1], "platform_category": s[2]}
                   for s in STOREFRONTS]
    storefronts[2]["platform_category"] = "mobile "  # casing + space

    sales = add_dirty_records(make_sales_lines())

    write_csv(DATA_DIR / "game_catalog.csv",
              ["game_id", "title", "genre", "release_date"], catalog)
    write_csv(DATA_DIR / "storefronts.csv",
              ["storefront_id", "name", "platform_category"], storefronts)
    write_csv(DATA_DIR / "sales_transactions.csv",
              ["line_id", "sale_date", "game_id", "storefront_id", "country",
               "quantity", "unit_list_price", "discount_amount"], sales)

    print("SYNTHETIC data for fictional company DIH Goons Games written to", DATA_DIR)
    print(f"  game_catalog.csv       {len(catalog):>6} rows")
    print(f"  storefronts.csv        {len(storefronts):>6} rows")
    print(f"  sales_transactions.csv {len(sales):>6} rows "
          f"({NUM_LINES} lines + 20 duplicates)")


if __name__ == "__main__":
    main()
