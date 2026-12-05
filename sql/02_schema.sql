-- =====================================================================
-- 02_schema.sql
-- The data warehouse: a star schema with one fact table and four
-- dimension tables.
--
-- GRAIN of FactSales: one row per completed transaction line
--   (one game, one storefront, one region/country, one date).
--   A line can contain several licenses (quantity >= 1).
--
-- Dimensions use SURROGATE keys (AUTO_INCREMENT integers). The original
-- source IDs are kept as BUSINESS keys. DimDate uses a smart key YYYYMMDD.
--
-- Running this script drops and recreates the warehouse tables.
-- =====================================================================
USE dih_dw;

DROP TABLE IF EXISTS FactSales;
DROP TABLE IF EXISTS DimDate;
DROP TABLE IF EXISTS DimGame;
DROP TABLE IF EXISTS DimStorefront;
DROP TABLE IF EXISTS DimRegion;
DROP TABLE IF EXISTS etl_rejects;

-- ---------------------------------------------------------------------
-- DimDate: one row per calendar day of 2025
-- ---------------------------------------------------------------------
CREATE TABLE DimDate (
    date_key     INT          PRIMARY KEY,      -- e.g. 20250315
    full_date    DATE         NOT NULL UNIQUE,
    day_of_month TINYINT      NOT NULL,
    month_num    TINYINT      NOT NULL,
    month_name   VARCHAR(10)  NOT NULL,
    quarter_num  TINYINT      NOT NULL,
    year_num     SMALLINT     NOT NULL
);

-- Fill every day of the 12-month period with a recursive CTE
INSERT INTO DimDate (date_key, full_date, day_of_month, month_num, month_name, quarter_num, year_num)
WITH RECURSIVE days AS (
    SELECT DATE('2025-01-01') AS d
    UNION ALL
    SELECT d + INTERVAL 1 DAY FROM days WHERE d < '2025-12-31'
)
SELECT CAST(DATE_FORMAT(d, '%Y%m%d') AS UNSIGNED),
       d, DAY(d), MONTH(d), MONTHNAME(d), QUARTER(d), YEAR(d)
FROM days;

-- ---------------------------------------------------------------------
-- DimGame
-- ---------------------------------------------------------------------
CREATE TABLE DimGame (
    game_key      INT AUTO_INCREMENT PRIMARY KEY,
    game_id       VARCHAR(10)  NOT NULL UNIQUE,   -- business key from the catalog
    title         VARCHAR(100) NOT NULL,
    genre         VARCHAR(30)  NOT NULL,
    release_date  DATE         NOT NULL
);

-- ---------------------------------------------------------------------
-- DimStorefront
-- ---------------------------------------------------------------------
CREATE TABLE DimStorefront (
    storefront_key     INT AUTO_INCREMENT PRIMARY KEY,
    storefront_id      VARCHAR(10) NOT NULL UNIQUE,  -- business key
    name               VARCHAR(60) NOT NULL,
    platform_category  VARCHAR(20) NOT NULL
);

-- ---------------------------------------------------------------------
-- DimRegion: country plus a wider regional grouping
-- ---------------------------------------------------------------------
CREATE TABLE DimRegion (
    region_key    INT AUTO_INCREMENT PRIMARY KEY,
    country       VARCHAR(60) NOT NULL UNIQUE,
    region_group  VARCHAR(40) NOT NULL
);

-- ---------------------------------------------------------------------
-- FactSales
-- Measures:
--   gross_sales = quantity * unit_list_price
--   net_sales   = gross_sales - discount_amount
-- NOTE: net sales are BEFORE taxes, refunds and storefront fees.
--       They are revenue, NOT profit.
-- ---------------------------------------------------------------------
CREATE TABLE FactSales (
    sales_key        INT AUTO_INCREMENT PRIMARY KEY,
    source_line_id   VARCHAR(20)   NOT NULL UNIQUE,   -- traceability + stops duplicate loads
    date_key         INT           NOT NULL,
    game_key         INT           NOT NULL,
    storefront_key   INT           NOT NULL,
    region_key       INT           NOT NULL,
    quantity         INT           NOT NULL,
    unit_list_price  DECIMAL(10,2) NOT NULL,
    gross_sales      DECIMAL(12,2) NOT NULL,
    discount_amount  DECIMAL(12,2) NOT NULL,
    net_sales        DECIMAL(12,2) NOT NULL,
    CONSTRAINT fk_fact_date       FOREIGN KEY (date_key)       REFERENCES DimDate(date_key),
    CONSTRAINT fk_fact_game       FOREIGN KEY (game_key)       REFERENCES DimGame(game_key),
    CONSTRAINT fk_fact_storefront FOREIGN KEY (storefront_key) REFERENCES DimStorefront(storefront_key),
    CONSTRAINT fk_fact_region     FOREIGN KEY (region_key)     REFERENCES DimRegion(region_key)
);

-- ---------------------------------------------------------------------
-- etl_rejects: source rows that failed validation in the last ETL run
-- ---------------------------------------------------------------------
CREATE TABLE etl_rejects (
    reject_id      INT AUTO_INCREMENT PRIMARY KEY,
    line_id        VARCHAR(20),
    sale_date      VARCHAR(20),
    game_id        VARCHAR(20),
    storefront_id  VARCHAR(20),
    country        VARCHAR(60),
    quantity       VARCHAR(20),
    unit_list_price VARCHAR(20),
    discount_amount VARCHAR(20),
    reject_reason  VARCHAR(60) NOT NULL,
    rejected_at    DATETIME DEFAULT CURRENT_TIMESTAMP
);
