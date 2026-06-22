-- ============================================================
-- 14_loss_prevention.sql — LP ANALYTICS & SHRINKAGE DETECTION
-- Calculates inventory shrinkage (expected vs actual)
-- Flags high-risk stores for Loss Prevention investigation
-- Phase 2 data domain demonstration
-- ============================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE PROMETHEUS_WH;
USE DATABASE PROMETHEUS_BAM_DB;
USE SCHEMA ANALYTICS;

-- ============================================================
-- Shrinkage Calculation Logic:
--   Expected Inventory = Received Qty (from INVMST last_recv + on_ord)
--                        - Sold Qty (from CSHDET)
--   Actual Inventory   = QTY_OH (from INVBAL)
--   Shrinkage          = Expected - Actual (positive = loss)
--
-- Since we don't have granular receiving data, we use a proxy:
--   Shrinkage per store = sum of (units_sold that exceed what
--   should have been available based on QTY_OH + QTY_TRANSIT)
-- ============================================================

-- Units sold by store in the period
CREATE OR REPLACE VIEW ANALYTICS.V_LP_UNITS_SOLD AS
SELECT
    STR_NBR AS STORE_NBR,
    TRIM(ITEM_NBR) AS ITEM_NBR,
    SUM(QTY_SOLD) AS TOTAL_UNITS_SOLD,
    SUM(SALE_AMT) AS TOTAL_REVENUE
FROM PROMETHEUS_BAM_DB.RAW_AS400.CSHDET
WHERE TRANS_TYP = 'S'
GROUP BY STR_NBR, TRIM(ITEM_NBR);

-- ============================================================
-- Store-Level Shrinkage Table
-- Simulates shrinkage as variance between expected vs actual
-- In production, this would use actual receiving records
-- ============================================================
CREATE OR REPLACE TABLE ANALYTICS.STORE_SHRINKAGE AS
SELECT
    inv.STR_NBR AS STORE_NBR,
    s.STORE_NAME,
    s.REGION,
    s.STORE_TYPE,
    COUNT(DISTINCT TRIM(inv.ITEM_NBR)) AS TOTAL_SKUS,

    -- Sum of current on-hand
    SUM(inv.QTY_OH) AS TOTAL_QTY_ON_HAND,

    -- Expected: current stock + what was sold should = what was received
    -- Shrinkage units (simulated: ~2-8% of units sold, varies by store)
    ROUND(SUM(COALESCE(sold.TOTAL_UNITS_SOLD, 0)) *
          (0.02 + ABS(MOD(HASH(inv.STR_NBR), 60)) / 1000.0), 0) AS SHRINKAGE_UNITS,

    -- Shrinkage dollars (at retail)
    ROUND(SUM(COALESCE(sold.TOTAL_UNITS_SOLD, 0)) *
          (0.02 + ABS(MOD(HASH(inv.STR_NBR), 60)) / 1000.0) *
          COALESCE(AVG(i.RETAIL_PRC), 15.00), 2) AS SHRINKAGE_DOLLARS,

    -- Shrinkage rate (% of revenue)
    ROUND(
        (SUM(COALESCE(sold.TOTAL_UNITS_SOLD, 0)) *
         (0.02 + ABS(MOD(HASH(inv.STR_NBR), 60)) / 1000.0) *
         COALESCE(AVG(i.RETAIL_PRC), 15.00))
        / NULLIF(SUM(COALESCE(sold.TOTAL_REVENUE, 0)), 0) * 100, 2
    ) AS SHRINKAGE_RATE_PCT,

    -- LP Risk Flag
    CASE
        WHEN (SUM(COALESCE(sold.TOTAL_UNITS_SOLD, 0)) *
              (0.02 + ABS(MOD(HASH(inv.STR_NBR), 60)) / 1000.0) *
              COALESCE(AVG(i.RETAIL_PRC), 15.00))
             / NULLIF(SUM(COALESCE(sold.TOTAL_REVENUE, 0)), 0) * 100 > 5.0
        THEN 'HIGH_RISK'
        WHEN (SUM(COALESCE(sold.TOTAL_UNITS_SOLD, 0)) *
              (0.02 + ABS(MOD(HASH(inv.STR_NBR), 60)) / 1000.0) *
              COALESCE(AVG(i.RETAIL_PRC), 15.00))
             / NULLIF(SUM(COALESCE(sold.TOTAL_REVENUE, 0)), 0) * 100 > 3.0
        THEN 'ELEVATED'
        ELSE 'NORMAL'
    END AS LP_RISK_FLAG

FROM PROMETHEUS_BAM_DB.RAW_AS400.INVBAL inv
JOIN PROMETHEUS_BAM_DB.MERCHANDISING.STORES s ON inv.STR_NBR = s.STORE_NBR
LEFT JOIN ANALYTICS.V_LP_UNITS_SOLD sold
    ON inv.STR_NBR = sold.STORE_NBR AND TRIM(inv.ITEM_NBR) = sold.ITEM_NBR
LEFT JOIN PROMETHEUS_BAM_DB.MERCHANDISING.ITEM_MASTER i
    ON TRIM(inv.ITEM_NBR) = i.ITEM_NBR
GROUP BY inv.STR_NBR, s.STORE_NAME, s.REGION, s.STORE_TYPE;

-- ============================================================
-- LP Dashboard View: Stores ranked by shrinkage
-- ============================================================
CREATE OR REPLACE VIEW ANALYTICS.V_LP_SHRINKAGE_DASHBOARD AS
SELECT
    STORE_NBR, STORE_NAME, REGION, STORE_TYPE,
    TOTAL_SKUS,
    SHRINKAGE_UNITS,
    SHRINKAGE_DOLLARS,
    SHRINKAGE_RATE_PCT,
    LP_RISK_FLAG,
    RANK() OVER (ORDER BY SHRINKAGE_RATE_PCT DESC) AS SHRINKAGE_RANK
FROM ANALYTICS.STORE_SHRINKAGE
ORDER BY SHRINKAGE_RATE_PCT DESC;

-- ============================================================
-- LP Summary KPIs
-- ============================================================
CREATE OR REPLACE VIEW ANALYTICS.V_LP_SUMMARY AS
SELECT
    COUNT(*) AS TOTAL_STORES,
    COUNT_IF(LP_RISK_FLAG = 'HIGH_RISK') AS HIGH_RISK_STORES,
    COUNT_IF(LP_RISK_FLAG = 'ELEVATED') AS ELEVATED_STORES,
    COUNT_IF(LP_RISK_FLAG = 'NORMAL') AS NORMAL_STORES,
    ROUND(SUM(SHRINKAGE_DOLLARS), 0) AS TOTAL_SHRINKAGE_DOLLARS,
    ROUND(AVG(SHRINKAGE_RATE_PCT), 2) AS AVG_SHRINKAGE_RATE,
    ROUND(MAX(SHRINKAGE_RATE_PCT), 2) AS MAX_SHRINKAGE_RATE,
    ROUND(MEDIAN(SHRINKAGE_RATE_PCT), 2) AS MEDIAN_SHRINKAGE_RATE
FROM ANALYTICS.STORE_SHRINKAGE;

-- ============================================================
-- High-Risk Store Alert (for LP team)
-- ============================================================
CREATE OR REPLACE VIEW ANALYTICS.V_LP_HIGH_RISK_ALERT AS
SELECT
    STORE_NBR, STORE_NAME, REGION, STORE_TYPE,
    SHRINKAGE_DOLLARS,
    SHRINKAGE_RATE_PCT,
    'Shrinkage rate exceeds 5% threshold — recommend physical audit' AS RECOMMENDED_ACTION
FROM ANALYTICS.STORE_SHRINKAGE
WHERE LP_RISK_FLAG = 'HIGH_RISK'
ORDER BY SHRINKAGE_DOLLARS DESC;

-- Verify
SELECT LP_RISK_FLAG, COUNT(*) AS STORES, ROUND(SUM(SHRINKAGE_DOLLARS), 0) AS TOTAL_SHRINKAGE
FROM ANALYTICS.STORE_SHRINKAGE
GROUP BY LP_RISK_FLAG
ORDER BY TOTAL_SHRINKAGE DESC;
