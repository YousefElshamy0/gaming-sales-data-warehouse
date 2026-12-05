-- =====================================================================
-- 05_analysis.sql
-- Analysis queries: the three business questions, the five OLAP
-- operations, and views for Power BI.
-- All money is USD net sales (before taxes, refunds and fees; not profit).
-- Data is SYNTHETIC: results describe the fictional DIH Goons Games.
-- =====================================================================
USE dih_dw;

-- =====================================================================
-- VIEWS (Power BI can connect to these, or to the star tables directly)
-- =====================================================================

-- Flat, readable version of the star schema
CREATE OR REPLACE VIEW vw_sales_detail AS
SELECT
    f.source_line_id,
    d.full_date, d.month_num, d.month_name, d.quarter_num, d.year_num,
    g.title, g.genre,
    s.name AS storefront, s.platform_category,
    r.country, r.region_group,
    f.quantity, f.unit_list_price, f.gross_sales, f.discount_amount, f.net_sales,
    CASE WHEN f.discount_amount > 0 THEN 'Discounted' ELSE 'Full price' END AS price_type
FROM FactSales f
JOIN DimDate       d ON d.date_key       = f.date_key
JOIN DimGame       g ON g.game_key       = f.game_key
JOIN DimStorefront s ON s.storefront_key = f.storefront_key
JOIN DimRegion     r ON r.region_key     = f.region_key;

-- Monthly totals
CREATE OR REPLACE VIEW vw_monthly_sales AS
SELECT d.year_num, d.month_num, d.month_name,
       SUM(f.quantity)        AS licenses_sold,
       SUM(f.gross_sales)     AS gross_sales,
       SUM(f.discount_amount) AS total_discount,
       SUM(f.net_sales)       AS net_sales
FROM FactSales f
JOIN DimDate d ON d.date_key = f.date_key
GROUP BY d.year_num, d.month_num, d.month_name;

-- Game performance
CREATE OR REPLACE VIEW vw_game_performance AS
SELECT g.title, g.genre,
       SUM(f.quantity)  AS licenses_sold,
       SUM(f.net_sales) AS net_sales,
       ROUND(AVG(f.net_sales / f.quantity), 2) AS avg_net_price_per_license
FROM FactSales f
JOIN DimGame g ON g.game_key = f.game_key
GROUP BY g.title, g.genre;


-- =====================================================================
-- Q1. Which games and genres earn the most revenue?
-- =====================================================================

-- Top 5 games by net sales
SELECT title, genre, licenses_sold, net_sales
FROM vw_game_performance
ORDER BY net_sales DESC
LIMIT 5;

-- Net sales by genre, with share of total
SELECT g.genre,
       SUM(f.quantity)  AS licenses_sold,
       SUM(f.net_sales) AS net_sales,
       ROUND(100 * SUM(f.net_sales) / (SELECT SUM(net_sales) FROM FactSales), 1) AS pct_of_total
FROM FactSales f
JOIN DimGame g ON g.game_key = f.game_key
GROUP BY g.genre
ORDER BY net_sales DESC;


-- =====================================================================
-- Q2. Which storefronts and regions sell the most licenses?
-- =====================================================================

-- Licenses by storefront
SELECT s.name AS storefront, s.platform_category,
       SUM(f.quantity)  AS licenses_sold,
       SUM(f.net_sales) AS net_sales
FROM FactSales f
JOIN DimStorefront s ON s.storefront_key = f.storefront_key
GROUP BY s.name, s.platform_category
ORDER BY licenses_sold DESC;

-- Licenses by region group
SELECT r.region_group,
       SUM(f.quantity)  AS licenses_sold,
       SUM(f.net_sales) AS net_sales
FROM FactSales f
JOIN DimRegion r ON r.region_key = f.region_key
GROUP BY r.region_group
ORDER BY licenses_sold DESC;

-- Top 5 countries by licenses
SELECT r.country, r.region_group, SUM(f.quantity) AS licenses_sold
FROM FactSales f
JOIN DimRegion r ON r.region_key = f.region_key
GROUP BY r.country, r.region_group
ORDER BY licenses_sold DESC
LIMIT 5;


-- =====================================================================
-- Q3. How do monthly sales and discounted sales compare?
-- NOTE: this shows an ASSOCIATION between discounts and sales volume.
--       It does not prove that discounts CAUSE higher sales.
-- =====================================================================
SELECT d.month_num, d.month_name,
       SUM(f.net_sales)                                                 AS total_net_sales,
       SUM(CASE WHEN f.discount_amount > 0 THEN f.net_sales ELSE 0 END)  AS discounted_net_sales,
       SUM(CASE WHEN f.discount_amount = 0 THEN f.net_sales ELSE 0 END)  AS full_price_net_sales,
       ROUND(100 * SUM(CASE WHEN f.discount_amount > 0 THEN f.quantity ELSE 0 END)
                 / SUM(f.quantity), 1)                                  AS pct_licenses_discounted,
       SUM(f.discount_amount)                                           AS total_discount_given
FROM FactSales f
JOIN DimDate d ON d.date_key = f.date_key
GROUP BY d.month_num, d.month_name
ORDER BY d.month_num;


-- =====================================================================
-- OLAP OPERATIONS
-- =====================================================================

-- ROLL-UP: net sales from month up to quarter and year.
-- WITH ROLLUP adds subtotal rows (NULL month = quarter subtotal,
-- NULL quarter = year total).
SELECT d.year_num, d.quarter_num, d.month_num,
       SUM(f.net_sales) AS net_sales
FROM FactSales f
JOIN DimDate d ON d.date_key = f.date_key
GROUP BY d.year_num, d.quarter_num, d.month_num WITH ROLLUP;

-- DRILL-DOWN: go from a month (December 2025) down to its individual days.
SELECT d.full_date, d.day_of_month,
       SUM(f.quantity)  AS licenses_sold,
       SUM(f.net_sales) AS net_sales
FROM FactSales f
JOIN DimDate d ON d.date_key = f.date_key
WHERE d.year_num = 2025 AND d.month_num = 12
GROUP BY d.full_date, d.day_of_month
ORDER BY d.full_date;

-- SLICE: fix ONE dimension value (storefront = PixelPort) and look at the rest.
SELECT d.quarter_num, g.genre,
       SUM(f.quantity)  AS licenses_sold,
       SUM(f.net_sales) AS net_sales
FROM FactSales f
JOIN DimDate       d ON d.date_key       = f.date_key
JOIN DimGame       g ON g.game_key       = f.game_key
JOIN DimStorefront s ON s.storefront_key = f.storefront_key
WHERE s.name = 'PixelPort'
GROUP BY d.quarter_num, g.genre
ORDER BY d.quarter_num, net_sales DESC;

-- DICE: filter on SEVERAL dimensions at once
-- (genre in Action/RPG, region in Europe/Asia Pacific, second half of the year).
SELECT g.genre, r.region_group,
       SUM(f.quantity)  AS licenses_sold,
       SUM(f.net_sales) AS net_sales
FROM FactSales f
JOIN DimGame   g ON g.game_key   = f.game_key
JOIN DimRegion r ON r.region_key = f.region_key
JOIN DimDate   d ON d.date_key   = f.date_key
WHERE g.genre IN ('Action', 'RPG')
  AND r.region_group IN ('Europe', 'Asia Pacific')
  AND d.quarter_num IN (3, 4)
GROUP BY g.genre, r.region_group
ORDER BY g.genre, r.region_group;

-- PIVOT: months as rows, storefronts as columns (net sales).
SELECT d.month_num, d.month_name,
       SUM(CASE WHEN s.name = 'PixelPort'  THEN f.net_sales ELSE 0 END) AS PixelPort,
       SUM(CASE WHEN s.name = 'ConsoleHub' THEN f.net_sales ELSE 0 END) AS ConsoleHub,
       SUM(CASE WHEN s.name = 'PocketPlay' THEN f.net_sales ELSE 0 END) AS PocketPlay,
       SUM(f.net_sales)                                                AS total
FROM FactSales f
JOIN DimDate       d ON d.date_key       = f.date_key
JOIN DimStorefront s ON s.storefront_key = f.storefront_key
GROUP BY d.month_num, d.month_name
ORDER BY d.month_num;
