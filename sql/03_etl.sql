-- =====================================================================
-- 03_etl.sql
-- Extract-Transform-Load from the staging tables into the star schema.
--
-- Steps
--   1. Load DimGame        (clean text, parse dates)
--   2. Load DimStorefront  (clean text)
--   3. Load DimRegion      (country -> region group reference list)
--   4. Clean the sales lines into stg_sales_clean and give every bad row
--      a reject reason (duplicates, unknown IDs, bad numbers)
--   5. Write bad rows to etl_rejects
--   6. Load good rows into FactSales, looking up the surrogate keys
--
-- The script is RE-RUNNABLE: dimensions and facts are inserted only when
-- their business key / source_line_id is not already in the warehouse,
-- so running it twice does not double the data.
-- =====================================================================
USE dih_dw;

-- ---------------------------------------------------------------------
-- 1. DimGame
--    TRIM removes extra spaces; genre casing is standardised
--    ("rpg" -> "RPG", " ACTION" -> "Action"); both date formats are parsed.
-- ---------------------------------------------------------------------
INSERT INTO DimGame (game_id, title, genre, release_date)
SELECT
    UPPER(TRIM(g.game_id)),
    TRIM(g.title),
    CASE
        WHEN UPPER(TRIM(g.genre)) = 'RPG' THEN 'RPG'
        ELSE CONCAT(UPPER(LEFT(TRIM(g.genre), 1)), LOWER(SUBSTRING(TRIM(g.genre), 2)))
    END,
    CASE
        WHEN TRIM(g.release_date) LIKE '__/__/____' THEN STR_TO_DATE(TRIM(g.release_date), '%d/%m/%Y')
        ELSE STR_TO_DATE(TRIM(g.release_date), '%Y-%m-%d')
    END
FROM stg_games g
WHERE NOT EXISTS (SELECT 1 FROM DimGame d WHERE d.game_id = UPPER(TRIM(g.game_id)));

-- ---------------------------------------------------------------------
-- 2. DimStorefront  ("mobile " -> "Mobile", "PC" stays "PC")
-- ---------------------------------------------------------------------
INSERT INTO DimStorefront (storefront_id, name, platform_category)
SELECT
    UPPER(TRIM(s.storefront_id)),
    TRIM(s.name),
    CASE
        WHEN UPPER(TRIM(s.platform_category)) = 'PC' THEN 'PC'
        ELSE CONCAT(UPPER(LEFT(TRIM(s.platform_category), 1)),
                    LOWER(SUBSTRING(TRIM(s.platform_category), 2)))
    END
FROM stg_storefronts s
WHERE NOT EXISTS (SELECT 1 FROM DimStorefront d
                  WHERE d.storefront_id = UPPER(TRIM(s.storefront_id)));

-- ---------------------------------------------------------------------
-- 3. DimRegion
--    The sales file only has a country, so the wider region group comes
--    from this small reference list (part of the ETL business rules).
-- ---------------------------------------------------------------------
INSERT INTO DimRegion (country, region_group)
SELECT r.country, r.region_group
FROM (
    SELECT 'United States' AS country, 'North America' AS region_group
    UNION ALL SELECT 'Canada',         'North America'
    UNION ALL SELECT 'Mexico',         'Latin America'
    UNION ALL SELECT 'Brazil',         'Latin America'
    UNION ALL SELECT 'United Kingdom', 'Europe'
    UNION ALL SELECT 'Germany',        'Europe'
    UNION ALL SELECT 'France',         'Europe'
    UNION ALL SELECT 'Japan',          'Asia Pacific'
    UNION ALL SELECT 'South Korea',    'Asia Pacific'
    UNION ALL SELECT 'India',          'Asia Pacific'
    UNION ALL SELECT 'Australia',      'Asia Pacific'
    UNION ALL SELECT 'Egypt',          'Middle East & Africa'
    UNION ALL SELECT 'Saudi Arabia',   'Middle East & Africa'
) r
WHERE NOT EXISTS (SELECT 1 FROM DimRegion d WHERE d.country = r.country);

-- ---------------------------------------------------------------------
-- 4. Clean the sales lines
--    - TRIM / UPPER on IDs and country
--    - parse both date formats (YYYY-MM-DD and DD/MM/YYYY)
--    - convert text numbers to INT / DECIMAL
--    - number repeated line_ids (row_num > 1 means a duplicate)
--    - look up the surrogate keys (NULL means "not found")
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS stg_sales_clean;
CREATE TABLE stg_sales_clean AS
SELECT
    p.*,
    dd.date_key,
    dg.game_key,
    ds.storefront_key,
    dr.region_key,
    CASE
        WHEN p.row_num > 1               THEN 'Duplicate line_id'
        WHEN p.c_sale_date IS NULL
          OR dd.date_key IS NULL         THEN 'Invalid or out-of-range date'
        WHEN dg.game_key IS NULL         THEN 'Unknown game_id'
        WHEN ds.storefront_key IS NULL   THEN 'Unknown storefront_id'
        WHEN dr.region_key IS NULL       THEN 'Unknown country'
        WHEN p.c_quantity <= 0           THEN 'Quantity must be > 0'
        WHEN p.c_price <= 0              THEN 'Price must be > 0'
        WHEN p.c_discount < 0
          OR p.c_discount > p.c_quantity * p.c_price THEN 'Invalid discount'
        ELSE NULL                        -- NULL = valid row
    END AS reject_reason
FROM (
    -- parsed: every staging row with cleaned, typed columns
    SELECT
        s.*,
        TRIM(s.line_id)                       AS c_line_id,
        CASE
            WHEN TRIM(s.sale_date) LIKE '__/__/____' THEN STR_TO_DATE(TRIM(s.sale_date), '%d/%m/%Y')
            ELSE STR_TO_DATE(TRIM(s.sale_date), '%Y-%m-%d')
        END                                   AS c_sale_date,
        UPPER(TRIM(s.game_id))                AS c_game_id,
        UPPER(TRIM(s.storefront_id))          AS c_storefront_id,
        UPPER(TRIM(s.country))                AS c_country,
        CAST(TRIM(s.quantity) AS SIGNED)      AS c_quantity,
        CAST(TRIM(s.unit_list_price) AS DECIMAL(10,2)) AS c_price,
        CAST(TRIM(s.discount_amount) AS DECIMAL(12,2)) AS c_discount,
        ROW_NUMBER() OVER (PARTITION BY TRIM(s.line_id)) AS row_num
    FROM stg_sales s
) p
LEFT JOIN DimDate       dd ON dd.full_date      = p.c_sale_date
LEFT JOIN DimGame       dg ON dg.game_id        = p.c_game_id
LEFT JOIN DimStorefront ds ON ds.storefront_id  = p.c_storefront_id
LEFT JOIN DimRegion     dr ON UPPER(dr.country) = p.c_country;

-- ---------------------------------------------------------------------
-- 5. Rejected rows (this table is a log of the latest run only)
-- ---------------------------------------------------------------------
TRUNCATE TABLE etl_rejects;

INSERT INTO etl_rejects (line_id, sale_date, game_id, storefront_id, country,
                         quantity, unit_list_price, discount_amount, reject_reason)
SELECT line_id, sale_date, game_id, storefront_id, country,
       quantity, unit_list_price, discount_amount, reject_reason
FROM stg_sales_clean
WHERE reject_reason IS NOT NULL;

-- ---------------------------------------------------------------------
-- 6. FactSales: only valid rows, and only lines not loaded before
-- ---------------------------------------------------------------------
INSERT INTO FactSales (source_line_id, date_key, game_key, storefront_key, region_key,
                       quantity, unit_list_price, gross_sales, discount_amount, net_sales)
SELECT
    c.c_line_id,
    c.date_key,
    c.game_key,
    c.storefront_key,
    c.region_key,
    c.c_quantity,
    c.c_price,
    c.c_quantity * c.c_price                  AS gross_sales,
    c.c_discount,
    c.c_quantity * c.c_price - c.c_discount   AS net_sales
FROM stg_sales_clean c
WHERE c.reject_reason IS NULL
  AND NOT EXISTS (SELECT 1 FROM FactSales f WHERE f.source_line_id = c.c_line_id);

-- Summary of this run
SELECT 'Staging rows'  AS step, COUNT(*) AS row_count FROM stg_sales
UNION ALL SELECT 'Rejected rows', COUNT(*) FROM etl_rejects
UNION ALL SELECT 'Rows in FactSales', COUNT(*) FROM FactSales;

SELECT reject_reason, COUNT(*) AS row_count
FROM etl_rejects
GROUP BY reject_reason
ORDER BY row_count DESC;
