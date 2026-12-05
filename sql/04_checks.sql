-- =====================================================================
-- 04_checks.sql
-- Data quality checks run after the ETL. Each query has an expected
-- result in its comment; the "status" column says PASS or FAIL.
-- =====================================================================
USE dih_dw;

-- ---------------------------------------------------------------------
-- 1. Row counts through the pipeline
--    Every staging row must end up either in FactSales or in etl_rejects.
-- ---------------------------------------------------------------------
SELECT
    (SELECT COUNT(*) FROM stg_sales)   AS staging_rows,
    (SELECT COUNT(*) FROM FactSales)   AS loaded_rows,
    (SELECT COUNT(*) FROM etl_rejects) AS rejected_rows,
    CASE WHEN (SELECT COUNT(*) FROM stg_sales)
            = (SELECT COUNT(*) FROM FactSales) + (SELECT COUNT(*) FROM etl_rejects)
         THEN 'PASS' ELSE 'FAIL' END   AS status;

-- Rejected rows by reason
SELECT reject_reason, COUNT(*) AS row_count
FROM etl_rejects
GROUP BY reject_reason
ORDER BY row_count DESC;

-- ---------------------------------------------------------------------
-- 2. No duplicate source lines in the fact table (expected: 0)
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS duplicate_lines,
       CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS status
FROM (SELECT source_line_id FROM FactSales
      GROUP BY source_line_id HAVING COUNT(*) > 1) d;

-- ---------------------------------------------------------------------
-- 3. No missing or orphan foreign keys (expected: 0)
--    (The FK constraints already prevent this; the query proves it.)
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS orphan_or_null_keys,
       CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS status
FROM FactSales f
LEFT JOIN DimDate       d ON d.date_key       = f.date_key
LEFT JOIN DimGame       g ON g.game_key       = f.game_key
LEFT JOIN DimStorefront s ON s.storefront_key = f.storefront_key
LEFT JOIN DimRegion     r ON r.region_key     = f.region_key
WHERE d.date_key IS NULL OR g.game_key IS NULL
   OR s.storefront_key IS NULL OR r.region_key IS NULL;

-- ---------------------------------------------------------------------
-- 4. Valid amounts (expected: 0 bad rows)
--    quantity > 0, no negative money, net <= gross,
--    gross = quantity * price, net = gross - discount
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS bad_amount_rows,
       CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS status
FROM FactSales
WHERE quantity <= 0
   OR unit_list_price <= 0
   OR discount_amount < 0
   OR net_sales < 0
   OR net_sales > gross_sales
   OR gross_sales <> quantity * unit_list_price
   OR net_sales   <> gross_sales - discount_amount;

-- ---------------------------------------------------------------------
-- 5. No sale before the game's release date (expected: 0)
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS sales_before_release,
       CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS status
FROM FactSales f
JOIN DimDate d ON d.date_key = f.date_key
JOIN DimGame g ON g.game_key = f.game_key
WHERE d.full_date < g.release_date;

-- ---------------------------------------------------------------------
-- 6. Reconciliation: totals in the warehouse must equal totals computed
--    directly from the valid staging rows.
-- ---------------------------------------------------------------------
SELECT
    src.licenses        AS staging_licenses,
    dw.licenses         AS warehouse_licenses,
    src.net_sales       AS staging_net_sales,
    dw.net_sales        AS warehouse_net_sales,
    CASE WHEN src.licenses = dw.licenses AND src.net_sales = dw.net_sales
         THEN 'PASS' ELSE 'FAIL' END AS status
FROM
    (SELECT SUM(c_quantity) AS licenses,
            SUM(c_quantity * c_price - c_discount) AS net_sales
     FROM stg_sales_clean WHERE reject_reason IS NULL) src,
    (SELECT SUM(quantity) AS licenses, SUM(net_sales) AS net_sales
     FROM FactSales) dw;

-- ---------------------------------------------------------------------
-- 7. Dimension sizes (expected: 365 days, 15 games, 3 storefronts, 13 countries)
-- ---------------------------------------------------------------------
SELECT 'DimDate' AS dimension, COUNT(*) AS row_count FROM DimDate
UNION ALL SELECT 'DimGame', COUNT(*) FROM DimGame
UNION ALL SELECT 'DimStorefront', COUNT(*) FROM DimStorefront
UNION ALL SELECT 'DimRegion', COUNT(*) FROM DimRegion;

-- Cleaned text values (should show one spelling per genre / category)
SELECT DISTINCT genre FROM DimGame ORDER BY genre;
SELECT DISTINCT platform_category FROM DimStorefront ORDER BY platform_category;
