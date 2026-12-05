# Gaming Company Sales Data Warehouse

A small data warehouse course project. It loads three CSV files for **DIH Goons Games** (a fictional gaming company, with **synthetic data**) into a MySQL star schema. It then answers three business questions with SQL and an interactive dashboard.

**Business questions**
1. Which games and genres earn the most revenue?
2. Which storefronts and regions sell the most licenses?
3. How do monthly sales and discounted sales compare?

For a full walkthrough of the concepts and design, see **[EXPLANATION.md](EXPLANATION.md)**.

![Dashboard](docs/images/dashboard.png)

## Pipeline

```
CSV sources → Staging (raw VARCHAR) → ETL (clean, validate, key lookup) → Star schema → SQL analysis → Dashboard
```

## Just want to look at it? (no install)

- **Dashboard:** open `dashboard/index.html` in any browser. It works offline on Windows, macOS and Linux.
- **Results:** `output/04_checks.txt` (all checks PASS) and `output/05_analysis.txt`.
- **Report and slides:** `docs/Final_Report.pdf` and `docs/Presentation.pdf`.

## Run it on any computer

**Requirements**
- MySQL Server 8.0 or later, including the `mysql` command-line client (built and tested on 9.7)
- Python 3.8 or later (standard library only, no packages to install)

**Two commands**, from the project folder (Windows PowerShell, macOS Terminal or Linux shell; use `python3` on macOS and Linux):

```
python setup.py
python run_pipeline.py
```

1. `setup.py` runs once per computer. It asks for your MySQL root password (used once and never saved), creates the `dih_dw` database and a `dw_user` account with a random password, turns on `local_infile`, and writes `config/mysql_dw.cnf`.
2. `run_pipeline.py` runs every step in order: generate data → staging → schema → ETL → checks → analysis → dashboard. Each step's output is saved in `output/`, and the dashboard is rebuilt in `dashboard/index.html`. It ends with `Quality checks: 6 PASS, 0 FAIL`.

The scripts find `mysql` on their own (PATH, the usual Windows install folders, Homebrew and `/usr/local/mysql` on macOS). If yours is elsewhere, set the `MYSQL_EXE` environment variable to its full path. Windows users can also run `powershell -ExecutionPolicy Bypass -File .\run_pipeline.ps1`.

Running the pipeline again is safe: facts are only inserted for `source_line_id` values that aren't already loaded.

<details>
<summary>Manual setup without setup.py (e.g. MySQL Workbench)</summary>

1. Replace every `CHANGE_ME` in `sql/00_setup.sql` with a password and run the script as root.
2. Copy `config/mysql_dw.example.cnf` to `config/mysql_dw.cnf` and put the same password in it. (`mysql_dw.cnf` is git-ignored.)
3. Run the SQL scripts in order:
   ```
   python generate_data.py
   mysql --defaults-extra-file=config/mysql_dw.cnf --table < sql/01_staging.sql
   mysql --defaults-extra-file=config/mysql_dw.cnf --table < sql/02_schema.sql
   mysql --defaults-extra-file=config/mysql_dw.cnf --table < sql/03_etl.sql
   mysql --defaults-extra-file=config/mysql_dw.cnf --table < sql/04_checks.sql
   mysql --defaults-extra-file=config/mysql_dw.cnf --table < sql/05_analysis.sql
   python dashboard/build_dashboard.py
   ```
   (In PowerShell, `<` is not supported; run these from Command Prompt or use `run_pipeline.py`.)

**Quick restore:** `mysql -u root -p < sql/dih_dw_backup.sql` recreates the finished warehouse in one step. The backup was taken on Windows, where MySQL stores table names in lower case.
</details>

## Folder layout

```
├── README.md / EXPLANATION.md   overview and full explanation
├── setup.py                     one-time database setup (any OS)
├── run_pipeline.py              runs the whole pipeline (any OS); run_pipeline.ps1 = Windows shortcut
├── generate_data.py             creates the synthetic CSVs (fixed seed)
├── config/
│   └── mysql_dw.example.cnf     template for the local MySQL login
├── data/                        source CSV files
├── sql/
│   ├── 00_setup.sql             database, user, local_infile (run as root)
│   ├── 01_staging.sql           staging tables + LOAD DATA
│   ├── 02_schema.sql            star schema (FactSales + 4 dimensions)
│   ├── 03_etl.sql               cleaning, rejects, dimension + fact loads
│   ├── 04_checks.sql            data quality + reconciliation checks
│   ├── 05_analysis.sql          business questions, OLAP queries, views
│   └── dih_dw_backup.sql        full backup of the finished warehouse
├── dashboard/
│   ├── index.html               the dashboard (open in any browser, works offline)
│   ├── build_dashboard.py       rebuilds index.html from the warehouse
│   ├── template.html            dashboard layout and logic
│   └── vendor/                  Chart.js (MIT license), inlined into index.html
├── output/                      saved results of each SQL step
└── docs/
    ├── Final_Report.docx / .pdf     project report
    ├── Presentation.pptx / .pdf     slides with speaker notes
    ├── images/                      diagrams, charts and dashboard screenshots
    ├── schema_diagram.md            star schema (Mermaid ER diagram)
    └── powerbi_guide.md             optional: the same dashboard in Power BI
```

## Scope

The project covers 12 months (2025), 15 games, 3 storefronts, 13 countries and about 10,000 sales lines. It includes completed sales in USD only, with a static game catalog.
Refunds, taxes, storefront fees, costs, player activity and in-game purchases are out of scope.
