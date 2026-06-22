-- ============================================================
-- 06_time_travel_clone_iceberg.sql — TIME TRAVEL, CLONING, OPEN FORMATS
-- Zero-copy clone, Iceberg table, portability
-- Addresses Prometheus Demo Requirements 5.3, 8.1–8.4
-- ============================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE PROMETHEUS_WH;
USE DATABASE PROMETHEUS_BAM_DB;

-- Zero-copy clone for dev environment
CREATE OR REPLACE DATABASE PROMETHEUS_DEV_DB CLONE PROMETHEUS_BAM_DB;

-- ============================================================
-- Standard table (used by Semantic View, forecast, etc.)
-- ============================================================
USE SCHEMA ANALYTICS;

CREATE OR REPLACE TABLE ANALYTICS.ICB_DAILY_SALES_SUMMARY AS
SELECT
    TO_DATE('20'||LPAD(c.TRANS_DT::VARCHAR,6,'0'),'YYYYMMDD') AS SALE_DATE,
    c.STR_NBR AS STORE_NBR, s.REGION, s.STORE_TYPE,
    SUM(CASE WHEN c.TRANS_TYP='S' THEN c.SALE_AMT ELSE 0 END) AS TOTAL_SALES,
    COUNT(CASE WHEN c.TRANS_TYP='S' THEN 1 END) AS TRANSACTION_COUNT,
    ROUND(AVG(CASE WHEN c.TRANS_TYP='S' THEN c.SALE_AMT END),2) AS AVG_BASKET_SIZE,
    SUM(CASE WHEN c.TRANS_TYP='R' THEN c.SALE_AMT ELSE 0 END) AS RETURN_AMOUNT
FROM RAW_AS400.CSHDET c
JOIN MERCHANDISING.STORES s ON c.STR_NBR = s.STORE_NBR
WHERE TRY_TO_DATE('20'||LPAD(c.TRANS_DT::VARCHAR,6,'0'),'YYYYMMDD') IS NOT NULL
GROUP BY 1,2,3,4;

-- ============================================================
-- Apache Iceberg Table (Snowflake-managed, open Parquet format)
-- Demonstrates: data portability, open table format, no vendor lock-in
-- Data stored as Parquet with Iceberg metadata — readable by Spark,
-- Trino, Flink, Dremio, or any Iceberg-compatible engine.
-- ============================================================
CREATE OR REPLACE ICEBERG TABLE ANALYTICS.ICB_DAILY_SALES_OPEN_FORMAT
    CATALOG = 'SNOWFLAKE'
AS
SELECT
    SALE_DATE,
    STORE_NBR,
    REGION,
    STORE_TYPE,
    TOTAL_SALES,
    TRANSACTION_COUNT,
    AVG_BASKET_SIZE,
    RETURN_AMOUNT
FROM ANALYTICS.ICB_DAILY_SALES_SUMMARY;

-- Verify: Iceberg metadata
SHOW ICEBERG TABLES LIKE 'ICB_DAILY_SALES_OPEN_FORMAT' IN SCHEMA ANALYTICS;

-- Key demo talking points:
-- 1. CATALOG = 'SNOWFLAKE' means Snowflake manages the Iceberg catalog
-- 2. Data is stored as Parquet files (open format, not proprietary)
-- 3. Any Iceberg-compatible engine (Spark, Trino, Flink) can read this data
-- 4. No data duplication — same data, open format
-- 5. Full Snowflake query performance + governance on top of open format
-- 6. Can also point to EXTERNAL VOLUME for S3/Azure/GCS (shown in HOL walkthrough)

-- ============================================================
-- SCHEMA DRIFT RECOVERY DEMO
-- Simulates: AS/400 team renames a column at source mid-cycle.
-- Shows: what breaks, how to detect it, how Time Travel recovers.
-- ============================================================

-- 6a. Record the current state (note the timestamp for recovery)
SET TS_BEFORE_DRIFT = CURRENT_TIMESTAMP();

-- 6b. Simulate the schema drift: AS/400 team renames BISAC_CODE → CATEGORY_CD
--     (This is what would happen after a re-extract from the source system)
ALTER TABLE RAW_AS400.INVMST RENAME COLUMN BISAC_CODE TO CATEGORY_CD;

-- 6c. Observe the impact: downstream objects that reference BISAC_CODE now FAIL
--     The ITEM_MASTER ETL will error because it expects BISAC_CODE:
--     (Run this to show the failure)
-- CREATE OR REPLACE TABLE MERCHANDISING.ITEM_MASTER_TEST AS
-- SELECT TRIM(ITEM_NBR) AS ITEM_NBR, BISAC_CODE  -- ERROR: invalid identifier 'BISAC_CODE'
-- FROM RAW_AS400.INVMST LIMIT 5;

-- 6d. Detect the change: compare current schema to what it was before
SELECT * FROM TABLE(INFORMATION_SCHEMA.TABLE_HISTORY(
    TABLE_NAME => 'INVMST', SCHEMA_NAME => 'RAW_AS400'
)) ORDER BY CHANGED_ON DESC LIMIT 5;

-- Also check what columns exist now vs before:
DESCRIBE TABLE RAW_AS400.INVMST;
-- Notice: BISAC_CODE is gone, CATEGORY_CD is present

-- 6e. RECOVERY OPTION 1: Time Travel — restore the column name
--     Undo the rename by reverting the table to its state before the ALTER
CREATE OR REPLACE TABLE RAW_AS400.INVMST AS
SELECT * FROM RAW_AS400.INVMST BEFORE (TIMESTAMP => $TS_BEFORE_DRIFT);

-- Verify: BISAC_CODE is back
DESCRIBE TABLE RAW_AS400.INVMST;

-- 6f. RECOVERY OPTION 2: If Time Travel window expired, use the CLONE
--     The dev clone was taken before the drift, so it still has BISAC_CODE
-- CREATE OR REPLACE TABLE RAW_AS400.INVMST AS
-- SELECT * FROM PROMETHEUS_DEV_DB.RAW_AS400.INVMST;

-- 6g. FORWARD-COMPATIBLE FIX: If the source really did rename, adapt downstream
--     Show how to handle the drift going forward with a view that normalizes:
CREATE OR REPLACE VIEW RAW_AS400.V_INVMST_COMPAT AS
SELECT *,
    -- Handle both old and new column name gracefully
    COALESCE(
        TRY_CAST(BISAC_CODE AS VARCHAR),
        TRY_CAST(NULL AS VARCHAR)
    ) AS BISAC_CODE_NORMALIZED
FROM RAW_AS400.INVMST;

-- 6h. Demo talking points for schema drift:
-- - Snowflake detects schema changes immediately (no silent data loss)
-- - Time Travel lets you recover to ANY point within the retention window (up to 90 days)
-- - Zero-copy clones serve as instant "backup snapshots" at zero storage cost
-- - Views can normalize column names to shield downstream consumers
-- - In production: use Streams + Tasks to detect schema changes and alert
