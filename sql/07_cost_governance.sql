-- ============================================================
-- 07_cost_governance.sql — COST GOVERNANCE & OPERATIONS
-- Auto-suspend tuning, ACCOUNT_USAGE queries (run live in demo)
-- Addresses Prometheus Demo Requirements 9.1–9.4
-- ============================================================

USE ROLE ACCOUNTADMIN;

-- Auto-suspend optimization
ALTER WAREHOUSE PROMETHEUS_ETL_WH SET AUTO_SUSPEND = 180, AUTO_RESUME = TRUE;
ALTER WAREHOUSE PROMETHEUS_BI_WH SET AUTO_SUSPEND = 60, AUTO_RESUME = TRUE;

-- The following queries are run LIVE during the demo to show cost visibility:
-- (They query ACCOUNT_USAGE which requires data to accumulate)

-- Credits by warehouse (last 30 days)
-- SELECT WAREHOUSE_NAME, SUM(CREDITS_USED) AS TOTAL_CREDITS
-- FROM SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
-- WHERE START_TIME >= DATEADD('day',-30,CURRENT_TIMESTAMP())
-- GROUP BY 1 ORDER BY 2 DESC;

-- Most expensive queries yesterday
-- SELECT USER_NAME, WAREHOUSE_NAME, LEFT(QUERY_TEXT,100),
--        ROUND(TOTAL_ELAPSED_TIME/1000,1) AS SECONDS
-- FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
-- WHERE START_TIME >= DATEADD('day',-1,CURRENT_TIMESTAMP())
-- ORDER BY TOTAL_ELAPSED_TIME DESC LIMIT 20;
