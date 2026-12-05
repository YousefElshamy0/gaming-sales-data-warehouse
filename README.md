# Gaming Company Sales Data Warehouse

A small data warehouse course project. It loads three CSV files for **DIH Goons Games** (a fictional gaming company, with **synthetic data**) into a MySQL star schema. It then answers three business questions with SQL and a Power BI dashboard.

**Business questions**
1. Which games and genres earn the most revenue?
2. Which storefronts and regions sell the most licenses?
3. How do monthly sales and discounted sales compare?

## Pipeline

```
CSV sources  →  Staging (raw VARCHAR)  →  ETL (clean, validate, key lookup)  →  Star schema  →  SQL analysis / Power BI
```

## Folder layout

```
Datawarehouse Project/
├── README.md
├── generate_data.py         creates the synthetic CSVs (fixed seed)
├── run_pipeline.ps1         runs every step in order
├── EXPLANATION.md           full walkthrough of the project and its concepts
├── config/
│   └── mysql_dw.example.cnf template for the local MySQL login (copy to mysql_dw.cnf)
├── data/                    generated CSV files
├── sql/
│   ├── 00_setup.sql         one-time: database, user, local_infile (run as root)
│   ├── 01_staging.sql       staging tables + LOAD DATA
│   ├── 02_schema.sql        star schema (FactSales + 4 dimensions)
│   ├── 03_etl.sql           cleaning, rejects, dimension + fact loads
│   ├── 04_checks.sql        data quality + reconciliation checks
│   ├── 05_analysis.sql      business questions, OLAP queries, views
│   └── dih_dw_backup.sql    full backup of the finished warehouse (one-step restore)
├── output/                  saved results of each SQL step
└── docs/
    ├── Final_Report.docx / .pdf     project report
    ├── Presentation.pptx / .pdf     presentation slides (speaker notes included)
    ├── images/                      star schema, pipeline and result charts
    ├── schema_diagram.md            star schema (Mermaid ER diagram)
    └── powerbi_guide.md             how to build the dashboard
```

**Quick restore:** instead of running the pipeline, `mysql -u root -p < sql\dih_dw_backup.sql` recreates the finished `dih_dw` warehouse with all its tables and views. (The backup was taken on Windows, where MySQL stores table names in lower case.)

## Requirements

- MySQL Server 8 or later (built and tested on 9.7) with the `mysql` command-line client
- Python 3.10+ (standard library only, no packages to install)
- Power BI Desktop and MySQL Connector/NET (dashboard only)

## How to run

1. **One-time setup (as MySQL root):**
   - Copy `config/mysql_dw.example.cnf` to `config/mysql_dw.cnf` and replace `CHANGE_ME` with a password you choose. The real `mysql_dw.cnf` is git-ignored.
   - In `sql/00_setup.sql`, replace `CHANGE_ME` (both lines) with the same password. Then open the script in MySQL Workbench and run it. It creates the `dih_dw` database, the `dw_user` account and turns on `local_infile`.
2. **Run the pipeline** from the project folder in PowerShell:
   ```powershell
   .\run_pipeline.ps1
   ```
   This runs the steps in this order: generate data → staging → schema → ETL → checks → analysis. Each step's output is saved in `output/`.

   The script finds `mysql.exe` and a working Python 3 on its own. If it can't, set them first, e.g.
   `$env:PYTHON_EXE = "C:\path\to\python.exe"` and `$env:MYSQL_EXE = "C:\path\to\mysql.exe"`.

   To run the steps by hand instead (Command Prompt, from the project folder):
   ```bat
   python generate_data.py
   mysql --defaults-extra-file=config/mysql_dw.cnf --table < sql\01_staging.sql
   mysql --defaults-extra-file=config/mysql_dw.cnf --table < sql\02_schema.sql
   mysql --defaults-extra-file=config/mysql_dw.cnf --table < sql\03_etl.sql
   mysql --defaults-extra-file=config/mysql_dw.cnf --table < sql\04_checks.sql
   mysql --defaults-extra-file=config/mysql_dw.cnf --table < sql\05_analysis.sql
   ```
   The scripts can also be opened and run in MySQL Workbench. For `01_staging.sql`, add
   `OPT_LOCAL_INFILE=1` under the connection's *Advanced → Others*, and change the file
   paths in the script to full paths.
3. **Check:** every check in `output/04_checks.txt` should say `PASS`.
4. **Dashboard:** follow `docs/powerbi_guide.md`.

Running `03_etl.sql` again does not duplicate data. Facts are only inserted for `source_line_id` values that aren't already loaded.

## Scope

The project covers 12 months (2025), 15 games, 3 storefronts, 13 countries and about 10,000 sales lines. It includes completed sales in USD only, with a static game catalog.
Refunds, taxes, storefront fees, costs, player activity and in-game purchases are out of scope.
