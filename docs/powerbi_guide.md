# Power BI Dashboard – Build Guide (optional)

> The project's main dashboard is `dashboard/index.html`, which opens offline in any browser and needs no setup. This guide is an optional extra for rebuilding the same dashboard in Power BI Desktop, which runs on Windows only.

You build this dashboard by hand in **Power BI Desktop**. It takes about 30–45 minutes. Run the pipeline first so the `dih_dw` database has data.

## 1. Connect to MySQL

1. Install **MySQL Connector/NET** if Power BI asks for it (Power BI needs it to talk to MySQL).
2. In Power BI Desktop, select **Home → Get data → More… → MySQL database**.
3. Server: `localhost`, Database: `dih_dw`. Select **OK**.
4. Choose **Database** credentials and sign in with the project account (`dw_user` and the password in `config/mysql_dw.cnf`).
5. In the Navigator, tick these five tables: `FactSales`, `DimDate`, `DimGame`, `DimStorefront` and `DimRegion`. Select **Load** (Import mode).

## 2. Check the relationships (Model view)

Power BI usually detects these on its own. If it doesn't, drag each one yourself:

| From (many side) | To (one side) |
|---|---|
| FactSales[date_key] | DimDate[date_key] |
| FactSales[game_key] | DimGame[game_key] |
| FactSales[storefront_key] | DimStorefront[storefront_key] |
| FactSales[region_key] | DimRegion[region_key] |

All relationships are **one-to-many** with a **single** cross-filter direction. This is the star schema.

Then tidy the model:
- Hide the key columns in report view (right-click → *Hide in report view*).
- Sort `DimDate[month_name]` by `DimDate[month_num]` (*Column tools → Sort by column*).
- Set `DimRegion[country]` to the **Country** data category so the map works.

## 3. Create the DAX measures

Select the `FactSales` table and choose **New measure** for each one:

```DAX
Net Sales = SUM ( FactSales[net_sales] )

Gross Sales = SUM ( FactSales[gross_sales] )

Licenses Sold = SUM ( FactSales[quantity] )

Total Discount = SUM ( FactSales[discount_amount] )

Discount % = DIVIDE ( [Total Discount], [Gross Sales] )

Discounted Net Sales =
CALCULATE ( [Net Sales], FactSales[discount_amount] > 0 )
```

Format `Net Sales`, `Gross Sales`, `Total Discount` and `Discounted Net Sales` as **Currency ($)**, and `Discount %` as **Percentage**.

## 4. Build the dashboard page

Name the page **"Sales Overview – DIH Goons Games (synthetic data)"**.

| Visual | Fields |
|---|---|
| 4 × **Card** (top row) | Net Sales · Licenses Sold · Discount % · Gross Sales |
| **Line chart** – monthly trend | X-axis: DimDate[month_name] · Y-axis: Net Sales and Discounted Net Sales |
| **Bar chart** – top games | Y-axis: DimGame[title] · X-axis: Net Sales (sort descending) |
| **Donut or bar chart** – genres | Legend/axis: DimGame[genre] · Values: Net Sales |
| **Clustered column** – storefronts | X-axis: DimStorefront[name] · Y-axis: Licenses Sold |
| **Map or bar chart** – regions | Location: DimRegion[country] (or axis: region_group) · Size/value: Licenses Sold |
| 3 × **Slicer** | DimDate[month_name] · DimGame[genre] · DimStorefront[name] |

Optional: add a **Matrix** with Rows = month_name, Columns = storefront name and Values = Net Sales. This is the same pivot as in `05_analysis.sql`.

## 5. Finish

- Add a small text box: *"Synthetic data for a fictional company. Net sales are before taxes, refunds and fees (not profit). Discount comparisons show association, not causation."*
- Select a slicer value and confirm that every visual filters.
- Check that the **Net Sales** card total matches `warehouse_net_sales` from `output/04_checks.txt`.
- Save the file as `DIH_Goons_Sales.pbix` in the project folder and take a screenshot for the report.
