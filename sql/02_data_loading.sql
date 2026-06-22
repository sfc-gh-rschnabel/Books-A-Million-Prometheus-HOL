-- ============================================================
-- 02_data_loading.sql — AS/400 DATA FIDELITY & SCHEMA EVOLUTION
-- Creates raw AS/400-style tables + loads seed data from CSV files
-- Demonstrates: packed decimal, YYMMDD dates, EBCDIC trailing spaces,
--               tables without timestamps, schema drift
-- ============================================================
-- PREREQUISITE: Upload CSV files from ../data/ to @PROMETHEUS_DATA_STAGE
--   PUT file://.../data/invmst.csv @PROMETHEUS_BAM_DB.RAW_AS400.PROMETHEUS_DATA_STAGE;
--   PUT file://.../data/cshdet.csv @PROMETHEUS_BAM_DB.RAW_AS400.PROMETHEUS_DATA_STAGE;
--   PUT file://.../data/invbal.csv @PROMETHEUS_BAM_DB.RAW_AS400.PROMETHEUS_DATA_STAGE;
--   PUT file://.../data/stores.csv @PROMETHEUS_BAM_DB.RAW_AS400.PROMETHEUS_DATA_STAGE;
--   PUT file://.../data/customer_reviews.csv @PROMETHEUS_BAM_DB.MERCHANDISING.PROMETHEUS_DATA_STAGE;
--   PUT file://.../data/gl_transactions.csv @PROMETHEUS_BAM_DB.FINANCE.PROMETHEUS_DATA_STAGE;
--   PUT file://.../data/employees.csv @PROMETHEUS_BAM_DB.SECURITY_DEMO.PROMETHEUS_DATA_STAGE;
-- ============================================================

USE WAREHOUSE PROMETHEUS_WH;
USE DATABASE PROMETHEUS_BAM_DB;
USE SCHEMA RAW_AS400;

-- CSV file format
CREATE OR REPLACE FILE FORMAT PROMETHEUS_BAM_DB.RAW_AS400.CSV_FORMAT
    TYPE = CSV
    FIELD_OPTIONALLY_ENCLOSED_BY = '"'
    SKIP_HEADER = 1
    NULL_IF = ('','NULL')
    EMPTY_FIELD_AS_NULL = TRUE;

-- ============================================================
-- Named stages for seed data
-- ============================================================
CREATE OR REPLACE STAGE PROMETHEUS_BAM_DB.RAW_AS400.PROMETHEUS_DATA_STAGE
    FILE_FORMAT = PROMETHEUS_BAM_DB.RAW_AS400.CSV_FORMAT;
CREATE OR REPLACE STAGE PROMETHEUS_BAM_DB.MERCHANDISING.PROMETHEUS_DATA_STAGE
    FILE_FORMAT = PROMETHEUS_BAM_DB.RAW_AS400.CSV_FORMAT;
CREATE OR REPLACE STAGE PROMETHEUS_BAM_DB.FINANCE.PROMETHEUS_DATA_STAGE
    FILE_FORMAT = PROMETHEUS_BAM_DB.RAW_AS400.CSV_FORMAT;
CREATE OR REPLACE STAGE PROMETHEUS_BAM_DB.SECURITY_DEMO.PROMETHEUS_DATA_STAGE
    FILE_FORMAT = PROMETHEUS_BAM_DB.RAW_AS400.CSV_FORMAT;

-- ============================================================
-- Upload CSV files to stages (run from SnowSQL or Snowsight)
-- Adjust the file:// paths to match your local directory
-- ============================================================
PUT file:///Users/rschnabel/bob/books-a-million/demo/data/invmst.csv
    @PROMETHEUS_BAM_DB.RAW_AS400.PROMETHEUS_DATA_STAGE AUTO_COMPRESS=TRUE OVERWRITE=TRUE;
PUT file:///Users/rschnabel/bob/books-a-million/demo/data/cshdet.csv
    @PROMETHEUS_BAM_DB.RAW_AS400.PROMETHEUS_DATA_STAGE AUTO_COMPRESS=TRUE OVERWRITE=TRUE;
PUT file:///Users/rschnabel/bob/books-a-million/demo/data/invbal.csv
    @PROMETHEUS_BAM_DB.RAW_AS400.PROMETHEUS_DATA_STAGE AUTO_COMPRESS=TRUE OVERWRITE=TRUE;
PUT file:///Users/rschnabel/bob/books-a-million/demo/data/stores.csv
    @PROMETHEUS_BAM_DB.MERCHANDISING.PROMETHEUS_DATA_STAGE AUTO_COMPRESS=TRUE OVERWRITE=TRUE;
PUT file:///Users/rschnabel/bob/books-a-million/demo/data/customer_reviews.csv
    @PROMETHEUS_BAM_DB.MERCHANDISING.PROMETHEUS_DATA_STAGE AUTO_COMPRESS=TRUE OVERWRITE=TRUE;
PUT file:///Users/rschnabel/bob/books-a-million/demo/data/gl_transactions.csv
    @PROMETHEUS_BAM_DB.FINANCE.PROMETHEUS_DATA_STAGE AUTO_COMPRESS=TRUE OVERWRITE=TRUE;
PUT file:///Users/rschnabel/bob/books-a-million/demo/data/employees.csv
    @PROMETHEUS_BAM_DB.SECURITY_DEMO.PROMETHEUS_DATA_STAGE AUTO_COMPRESS=TRUE OVERWRITE=TRUE;

-- ============================================================
-- RAW AS/400 TABLES (authentic data types)
-- ============================================================
CREATE OR REPLACE TABLE RAW_AS400.INVMST (
    ITEM_NBR     CHAR(15),
    ITEM_DESC    CHAR(40),
    VENDOR_NBR   CHAR(8),
    DEPT_NBR     NUMBER(3,0),
    CLASS_NBR    NUMBER(3,0),
    RETAIL_PRC   NUMBER(9,2),     -- Packed decimal (AS/400)
    COST_PRC     NUMBER(7,2),     -- Packed decimal (AS/400)
    ITEM_STAT    CHAR(1),         -- A=Active D=Discontinued S=Seasonal
    LAST_RECV_DT NUMBER(6,0),     -- YYMMDD (AS/400 format)
    ON_ORD_QTY   NUMBER(7,0),
    BISAC_CODE   CHAR(9),
    PUBLISHER_CD CHAR(10),
    LOAD_TS      TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    ONLINE_FLAG  CHAR(1)
);

CREATE OR REPLACE TABLE RAW_AS400.CSHDET (
    TRANS_NBR    NUMBER(10,0),
    STR_NBR      NUMBER(4,0),
    TRANS_DT     NUMBER(6,0),     -- YYMMDD
    TRANS_TM     NUMBER(6,0),     -- HHMMSS
    ITEM_NBR     CHAR(15),
    QTY_SOLD     NUMBER(5,0),
    SALE_AMT     NUMBER(9,2),
    COST_AMT     NUMBER(7,2),
    TRANS_TYP    CHAR(2),         -- S=Sale R=Return V=Void E=Exchange
    REGISTER_NBR NUMBER(3,0),
    CASHIER_ID   CHAR(6),
    LOAD_TS      TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE RAW_AS400.INVBAL (
    STR_NBR      NUMBER(4,0),
    ITEM_NBR     CHAR(15),
    QTY_OH       NUMBER(7,0),
    QTY_ALLOC    NUMBER(7,0),
    QTY_TRANSIT  NUMBER(5,0),
    LAST_RECV_DT NUMBER(6,0),
    LAST_SALE_DT NUMBER(6,0),
    PRIMARY KEY (STR_NBR, ITEM_NBR)
    -- NOTE: No LAST_UPDATE column = full-table sync required
);

-- ============================================================
-- STORES MASTER (260 BAM! stores across 32 states)
-- ============================================================
USE SCHEMA MERCHANDISING;

CREATE OR REPLACE TABLE MERCHANDISING.STORES (
    STORE_NBR   NUMBER(4,0) PRIMARY KEY,
    STORE_NAME  VARCHAR(60),
    CITY        VARCHAR(30),
    STATE       CHAR(2),
    REGION      VARCHAR(20),
    STORE_TYPE  VARCHAR(20),
    STORE_STATUS CHAR(1),
    OPEN_DT     DATE,
    SQ_FT       NUMBER(6,0)
);

-- ============================================================
-- LOAD DATA FROM CSV (COPY INTO from named stages)
-- ============================================================
USE SCHEMA RAW_AS400;

COPY INTO RAW_AS400.INVMST
FROM @PROMETHEUS_BAM_DB.RAW_AS400.PROMETHEUS_DATA_STAGE/invmst.csv.gz
FILE_FORMAT = (FORMAT_NAME = PROMETHEUS_BAM_DB.RAW_AS400.CSV_FORMAT)
ON_ERROR = CONTINUE;

COPY INTO RAW_AS400.CSHDET
FROM @PROMETHEUS_BAM_DB.RAW_AS400.PROMETHEUS_DATA_STAGE/cshdet.csv.gz
FILE_FORMAT = (FORMAT_NAME = PROMETHEUS_BAM_DB.RAW_AS400.CSV_FORMAT)
ON_ERROR = CONTINUE;

COPY INTO RAW_AS400.INVBAL
FROM @PROMETHEUS_BAM_DB.RAW_AS400.PROMETHEUS_DATA_STAGE/invbal.csv.gz
FILE_FORMAT = (FORMAT_NAME = PROMETHEUS_BAM_DB.RAW_AS400.CSV_FORMAT)
ON_ERROR = CONTINUE;

COPY INTO MERCHANDISING.STORES
FROM @PROMETHEUS_BAM_DB.MERCHANDISING.PROMETHEUS_DATA_STAGE/stores.csv.gz
FILE_FORMAT = (FORMAT_NAME = PROMETHEUS_BAM_DB.RAW_AS400.CSV_FORMAT)
ON_ERROR = CONTINUE;

-- ============================================================
-- Schema drift demo (add ONLINE_FLAG after initial load)
-- NOTE: ONLINE_FLAG is already in the CSV since we exported from the current state.
-- This ALTER + UPDATE simulates the schema evolution demo sequence.
-- ============================================================
-- (Already included in CREATE TABLE above for CSV compatibility.
--  During live demo, you can DROP and re-CREATE without ONLINE_FLAG first,
--  then ALTER TABLE to show schema evolution.)

-- ============================================================
-- Cleaned ITEM_MASTER ETL (ALL items for RI integrity)
-- ============================================================
CREATE OR REPLACE TABLE MERCHANDISING.ITEM_MASTER AS
SELECT
    TRIM(i.ITEM_NBR) AS ITEM_NBR,
    TRIM(i.ITEM_DESC) AS ITEM_DESC,
    i.DEPT_NBR, i.CLASS_NBR, i.RETAIL_PRC, i.COST_PRC,
    ROUND((i.RETAIL_PRC - i.COST_PRC)/NULLIF(i.RETAIL_PRC,0)*100,2) AS MARGIN_PCT,
    i.ITEM_STAT, i.BISAC_CODE,
    TRIM(i.PUBLISHER_CD) AS PUBLISHER_CD,
    TRY_TO_DATE('20'||LPAD(i.LAST_RECV_DT::VARCHAR,6,'0'),'YYYYMMDD') AS LAST_RECV_DATE,
    i.ONLINE_FLAG,
    CURRENT_TIMESTAMP() AS ETL_TS
FROM RAW_AS400.INVMST i;

-- Verify row counts
SELECT 'INVMST' AS TBL, COUNT(*) AS ROWS FROM RAW_AS400.INVMST UNION ALL
SELECT 'CSHDET', COUNT(*) FROM RAW_AS400.CSHDET UNION ALL
SELECT 'INVBAL', COUNT(*) FROM RAW_AS400.INVBAL UNION ALL
SELECT 'STORES', COUNT(*) FROM MERCHANDISING.STORES UNION ALL
SELECT 'ITEM_MASTER', COUNT(*) FROM MERCHANDISING.ITEM_MASTER;

-- ============================================================
-- DATA TYPE FIDELITY DEMO: RAW vs STAGED side-by-side
-- Shows how AS/400 data types land and what staging handles
-- ============================================================

-- Raw AS/400 landing (exactly as it arrives from the source):
SELECT
    ITEM_NBR,                           -- CHAR(15) with trailing spaces
    ITEM_DESC,                          -- CHAR(40) with trailing spaces
    RETAIL_PRC,                         -- Packed decimal NUMBER(9,2)
    COST_PRC,                           -- Packed decimal NUMBER(7,2)
    LAST_RECV_DT,                       -- YYMMDD as NUMBER(6,0)
    PUBLISHER_CD,                       -- CHAR(10) with trailing spaces
    LENGTH(ITEM_NBR) AS ITEM_NBR_LEN,   -- Shows the 15-char padded length
    LENGTH(PUBLISHER_CD) AS PUB_LEN     -- Shows the 10-char padded length
FROM RAW_AS400.INVMST
LIMIT 5;

-- Staging layer transforms (clean, typed, ready for analytics):
SELECT
    i.ITEM_NBR AS RAW_ITEM_NBR,
    m.ITEM_NBR AS STAGED_ITEM_NBR,         -- TRIM removes trailing spaces
    i.ITEM_DESC AS RAW_DESC,
    m.ITEM_DESC AS STAGED_DESC,            -- TRIM for clean display
    i.LAST_RECV_DT AS RAW_DATE_YYMMDD,    -- 260115 (numeric)
    m.LAST_RECV_DATE AS STAGED_DATE,       -- 2026-01-15 (proper DATE)
    i.RETAIL_PRC AS RAW_PACKED_DEC,        -- NUMBER(9,2) from packed decimal
    m.MARGIN_PCT AS DERIVED_MARGIN         -- Computed from packed decimal fields
FROM RAW_AS400.INVMST i
JOIN MERCHANDISING.ITEM_MASTER m ON TRIM(i.ITEM_NBR) = m.ITEM_NBR
LIMIT 5;

-- Key points for BAM!:
-- 1. RAW layer preserves AS/400 types exactly (no data loss on ingest)
-- 2. CHAR fields keep trailing spaces (LENGTH shows the padding)
-- 3. YYMMDD dates land as NUMBER — no implicit conversion that could corrupt
-- 4. Packed decimals map directly to NUMBER(p,s) with full precision
-- 5. Staging layer: TRIM, TRY_TO_DATE, computed columns — clean for analytics
-- 6. This two-layer pattern handles 100% of BAM!'s AS/400 MMS data types
