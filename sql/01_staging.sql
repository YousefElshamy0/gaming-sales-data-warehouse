-- =====================================================================
-- 01_staging.sql
-- Staging area: raw copies of the three CSV source files.
-- Every column is VARCHAR so the data loads exactly as it is in the file,
-- including the messy values. Cleaning happens later in 03_etl.sql.
--
-- Run from the project folder (paths below are relative to it), e.g.
--   mysql --defaults-extra-file=config/mysql_dw.cnf < sql/01_staging.sql
-- LOAD DATA LOCAL INFILE needs local_infile=ON on the server and
-- local-infile=1 on the client (both handled by 00_setup.sql and the cnf).
-- =====================================================================
USE dih_dw;

DROP TABLE IF EXISTS stg_sales;
CREATE TABLE stg_sales (
    line_id          VARCHAR(20),
    sale_date        VARCHAR(20),
    game_id          VARCHAR(20),
    storefront_id    VARCHAR(20),
    country          VARCHAR(60),
    quantity         VARCHAR(20),
    unit_list_price  VARCHAR(20),
    discount_amount  VARCHAR(20)
);

DROP TABLE IF EXISTS stg_games;
CREATE TABLE stg_games (
    game_id       VARCHAR(20),
    title         VARCHAR(100),
    genre         VARCHAR(40),
    release_date  VARCHAR(20)
);

DROP TABLE IF EXISTS stg_storefronts;
CREATE TABLE stg_storefronts (
    storefront_id      VARCHAR(20),
    name               VARCHAR(60),
    platform_category  VARCHAR(30)
);

-- Load the raw files (skip the header row)
LOAD DATA LOCAL INFILE 'data/sales_transactions.csv'
INTO TABLE stg_sales
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

LOAD DATA LOCAL INFILE 'data/game_catalog.csv'
INTO TABLE stg_games
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

LOAD DATA LOCAL INFILE 'data/storefronts.csv'
INTO TABLE stg_storefronts
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

-- If a CSV was saved with Windows line endings (CRLF), the last column of
-- each row ends with a hidden '\r'. Remove it so the ETL sees clean values.
UPDATE stg_sales       SET discount_amount   = TRIM(TRAILING '\r' FROM discount_amount);
UPDATE stg_games       SET release_date      = TRIM(TRAILING '\r' FROM release_date);
UPDATE stg_storefronts SET platform_category = TRIM(TRAILING '\r' FROM platform_category);

-- Quick look at what was loaded
SELECT 'stg_sales' AS staging_table, COUNT(*) AS row_count FROM stg_sales
UNION ALL SELECT 'stg_games', COUNT(*) FROM stg_games
UNION ALL SELECT 'stg_storefronts', COUNT(*) FROM stg_storefronts;
