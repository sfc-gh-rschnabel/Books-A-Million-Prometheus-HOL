-- ============================================================
-- 04_data_quality.sql — DATA QUALITY & OBSERVABILITY
-- Store completeness DMF, RI quarantine DMF, alerts
-- Addresses Prometheus Demo Requirements 6.1–6.4
-- ============================================================

USE WAREHOUSE PROMETHEUS_WH;
USE DATABASE PROMETHEUS_BAM_DB;
USE ROLE ACCOUNTADMIN;

-- ============================================================
-- 4.1 Store Completeness Check (Demo Req 6.1)
-- ============================================================
CREATE OR REPLACE TABLE ANALYTICS.DAILY_SALES_LOAD AS
SELECT STR_NBR, TRANS_DT, COUNT(*) AS TRANS_COUNT
FROM RAW_AS400.CSHDET
WHERE TRANS_DT >= 260601
GROUP BY STR_NBR, TRANS_DT;

CREATE OR REPLACE VIEW ANALYTICS.V_STORE_COMPLETENESS AS
SELECT
    s.STORE_NBR, s.STORE_NAME, s.REGION, s.STORE_TYPE,
    COALESCE(d.TRANS_COUNT, 0) AS TODAYS_TRANSACTION_COUNT,
    CASE WHEN d.STR_NBR IS NULL THEN 'MISSING FROM LOAD' ELSE 'PRESENT' END AS LOAD_STATUS
FROM MERCHANDISING.STORES s
LEFT JOIN (
    SELECT STR_NBR, SUM(TRANS_COUNT) AS TRANS_COUNT
    FROM ANALYTICS.DAILY_SALES_LOAD
    WHERE TRANS_DT = (SELECT MAX(TRANS_DT) FROM ANALYTICS.DAILY_SALES_LOAD)
    GROUP BY STR_NBR
) d ON s.STORE_NBR = d.STR_NBR
WHERE s.STORE_STATUS = 'A';

-- Store completeness DMF
USE SCHEMA ANALYTICS;
CREATE OR REPLACE DATA METRIC FUNCTION ANALYTICS.DMF_MISSING_STORES(
    ARG_T TABLE(STR_NBR NUMBER, STORE_STATUS CHAR)
)
RETURNS NUMBER AS
$$
    SELECT COUNT_IF(
        NOT EXISTS (
            SELECT 1 FROM PROMETHEUS_BAM_DB.ANALYTICS.DAILY_SALES_LOAD d
            WHERE d.STR_NBR = ARG_T.STR_NBR
              AND d.TRANS_DT = (SELECT MAX(TRANS_DT) FROM PROMETHEUS_BAM_DB.ANALYTICS.DAILY_SALES_LOAD)
        )
    )
    FROM ARG_T WHERE ARG_T.STORE_STATUS = 'A'
$$;

ALTER TABLE MERCHANDISING.STORES
ADD DATA METRIC FUNCTION ANALYTICS.DMF_MISSING_STORES ON (STORE_NBR, STORE_STATUS);
ALTER TABLE MERCHANDISING.STORES SET DATA_METRIC_SCHEDULE = 'TRIGGER_ON_CHANGES';

-- ============================================================
-- 4.2 Referential Integrity Quarantine (Demo Req 6.2)
-- ============================================================

-- Quarantine view: identifies orphaned transactions
CREATE OR REPLACE VIEW ANALYTICS.V_ORPHAN_TRANSACTIONS AS
SELECT
    c.TRANS_NBR, c.STR_NBR, c.TRANS_DT,
    TRIM(c.ITEM_NBR) AS ITEM_NBR,
    c.SALE_AMT, c.TRANS_TYP,
    'UNKNOWN_SKU' AS QUARANTINE_REASON,
    'ITEM_NBR not found in INVMST' AS QUARANTINE_NOTE,
    CURRENT_TIMESTAMP() AS FLAGGED_AT
FROM RAW_AS400.CSHDET c
LEFT JOIN RAW_AS400.INVMST i ON TRIM(c.ITEM_NBR) = TRIM(i.ITEM_NBR)
WHERE i.ITEM_NBR IS NULL AND c.TRANS_TYP = 'S';

-- Materialized quarantine table (audit trail)
CREATE OR REPLACE TABLE ANALYTICS.QUARANTINE_ORPHAN_TRANSACTIONS AS
SELECT * FROM ANALYTICS.V_ORPHAN_TRANSACTIONS;

-- Clean publication-ready view (only RI-validated records)
CREATE OR REPLACE VIEW ANALYTICS.V_CLEAN_SALES_TRANSACTIONS AS
SELECT
    c.TRANS_NBR, c.STR_NBR, TRIM(c.ITEM_NBR) AS ITEM_NBR,
    c.TRANS_DT, c.TRANS_TM, c.QTY_SOLD, c.SALE_AMT,
    c.COST_AMT, c.TRANS_TYP, c.CASHIER_ID
FROM RAW_AS400.CSHDET c
INNER JOIN RAW_AS400.INVMST i ON TRIM(c.ITEM_NBR) = TRIM(i.ITEM_NBR)
WHERE c.TRANS_TYP = 'S';

-- RI DMF: counts orphaned transactions (attached to CSHDET)
CREATE OR REPLACE DATA METRIC FUNCTION ANALYTICS.DMF_RI_UNKNOWN_SKUS(
    ARG_T TABLE(ITEM_NBR CHAR, TRANS_TYP CHAR)
)
RETURNS NUMBER AS
$$
    SELECT COUNT_IF(
        ARG_T.TRANS_TYP = 'S'
        AND NOT EXISTS (
            SELECT 1
            FROM PROMETHEUS_BAM_DB.RAW_AS400.INVMST i
            WHERE TRIM(i.ITEM_NBR) = TRIM(ARG_T.ITEM_NBR)
        )
    )
    FROM ARG_T
$$;

ALTER TABLE RAW_AS400.CSHDET
ADD DATA METRIC FUNCTION ANALYTICS.DMF_RI_UNKNOWN_SKUS ON (ITEM_NBR, TRANS_TYP);
ALTER TABLE RAW_AS400.CSHDET SET DATA_METRIC_SCHEDULE = 'TRIGGER_ON_CHANGES';

-- ============================================================
-- 4.3 Alerts (Demo Req 6.3)
-- ============================================================
-- NOTE: Requires notification integration first:
-- CREATE NOTIFICATION INTEGRATION BAM_EMAIL_NOTIF TYPE=EMAIL ENABLED=TRUE;

-- Store completeness alert
CREATE OR REPLACE ALERT ANALYTICS.ALERT_MISSING_STORES
    WAREHOUSE = PROMETHEUS_WH
    SCHEDULE = 'USING CRON 0 8 * * * America/Chicago'
    IF (EXISTS (
        SELECT STORE_NBR FROM ANALYTICS.V_STORE_COMPLETENESS
        WHERE LOAD_STATUS = 'MISSING FROM LOAD' LIMIT 1
    ))
    THEN
        CALL SYSTEM$SEND_SNOWFLAKE_NOTIFICATION(
            SNOWFLAKE.NOTIFICATION.TEXT_HTML(
                '<h2>BAM! Data Quality Alert</h2>' ||
                '<p>Store completeness check FAILED for ' || TO_CHAR(CURRENT_DATE(),'MON DD YYYY') || '</p>' ||
                '<p>Missing stores:</p><pre>' || (
                    SELECT LISTAGG(STORE_NAME || ' (#' || STORE_NBR || ')', CHR(10))
                    FROM ANALYTICS.V_STORE_COMPLETENESS
                    WHERE LOAD_STATUS = 'MISSING FROM LOAD'
                ) || '</pre><p>Daily sales model publication is BLOCKED.</p>'
            ),
            SNOWFLAKE.NOTIFICATION.EMAIL_INTEGRATION_CONFIG(
                'BAM_EMAIL_NOTIF',
                'BAM! DQ Alert <noreply@snowflake.com>',
                ARRAY_CONSTRUCT('data-engineering@booksamillion.com')
            )
        );
ALTER ALERT ANALYTICS.ALERT_MISSING_STORES RESUME;

-- RI violation alert
CREATE OR REPLACE ALERT ANALYTICS.ALERT_RI_UNKNOWN_SKUS
    WAREHOUSE = PROMETHEUS_WH
    SCHEDULE  = 'USING CRON 0 8 * * * America/Chicago'
    IF (EXISTS (SELECT TRANS_NBR FROM ANALYTICS.V_ORPHAN_TRANSACTIONS LIMIT 1))
    THEN
        CALL SYSTEM$SEND_SNOWFLAKE_NOTIFICATION(
            SNOWFLAKE.NOTIFICATION.TEXT_HTML(
                '<h2>BAM! Referential Integrity Alert</h2>' ||
                '<p>Date: ' || TO_CHAR(CURRENT_DATE(), 'MON DD YYYY') || '</p>' ||
                '<p>Quarantined rows: ' || (SELECT COUNT(*) FROM ANALYTICS.V_ORPHAN_TRANSACTIONS) ||
                ' | Unknown SKUs: ' || (SELECT COUNT(DISTINCT ITEM_NBR) FROM ANALYTICS.V_ORPHAN_TRANSACTIONS) ||
                ' | Revenue at risk: $' || (SELECT ROUND(SUM(SALE_AMT),2) FROM ANALYTICS.V_ORPHAN_TRANSACTIONS) ||
                '</p><p>Action: verify INVMST is current.</p>'
            ),
            SNOWFLAKE.NOTIFICATION.EMAIL_INTEGRATION_CONFIG(
                'BAM_EMAIL_NOTIF',
                'BAM! DQ Alert <noreply@snowflake.com>',
                ARRAY_CONSTRUCT('data-engineering@booksamillion.com')
            )
        );
ALTER ALERT ANALYTICS.ALERT_RI_UNKNOWN_SKUS RESUME;

-- ============================================================
-- 4.4 RULE OWNERSHIP & OBSERVABILITY (Demo Req 6.4)
-- Who maintains these rules in a 2-3 FTE team? Where does the
-- logic live? Platform feature vs dbt tests vs both.
-- ============================================================

-- ┌─────────────────────────────────────────────────────────────────┐
-- │ RULE OWNERSHIP MODEL FOR 2-3 FTE DATA TEAM                     │
-- ├─────────────────────────────────────────────────────────────────┤
-- │                                                                 │
-- │  PLATFORM-NATIVE (Snowflake DMFs + Alerts):                    │
-- │  • Maintained by: Data Engineer (1 FTE)                        │
-- │  • Logic lives: IN the database as first-class objects         │
-- │  • Versioned via: SQL scripts (this file) in git               │
-- │  • Advantage: runs automatically, no external scheduler        │
-- │  • Use for: completeness, RI checks, freshness, volume         │
-- │                                                                 │
-- │  dbt TESTS (if/when dbt is adopted):                           │
-- │  • Maintained by: Analytics Engineer (1 FTE)                   │
-- │  • Logic lives: YAML/SQL in dbt project                        │
-- │  • Versioned via: dbt project git repo                         │
-- │  • Advantage: runs with model builds, CI/CD integration        │
-- │  • Use for: business logic validation, accepted values, uniq.  │
-- │                                                                 │
-- │  RECOMMENDED: Use BOTH together                                │
-- │  • DMFs = always-on platform guardrails (catch drift 24/7)     │
-- │  • dbt tests = build-time gates (block bad models from deploy) │
-- │  • A 2-FTE team can manage both — they complement, not overlap │
-- │                                                                 │
-- └─────────────────────────────────────────────────────────────────┘

-- ============================================================
-- FRESHNESS MONITOR: How stale is the AS/400 data?
-- ============================================================
CREATE OR REPLACE VIEW ANALYTICS.V_DATA_FRESHNESS AS
SELECT
    'INVMST' AS SOURCE_TABLE,
    MAX(LOAD_TS) AS LAST_LOAD_TS,
    DATEDIFF('hour', MAX(LOAD_TS), CURRENT_TIMESTAMP()) AS HOURS_SINCE_LOAD,
    CASE WHEN DATEDIFF('hour', MAX(LOAD_TS), CURRENT_TIMESTAMP()) > 24
         THEN 'STALE' ELSE 'FRESH' END AS FRESHNESS_STATUS
FROM RAW_AS400.INVMST
UNION ALL
SELECT
    'CSHDET',
    MAX(LOAD_TS),
    DATEDIFF('hour', MAX(LOAD_TS), CURRENT_TIMESTAMP()),
    CASE WHEN DATEDIFF('hour', MAX(LOAD_TS), CURRENT_TIMESTAMP()) > 24
         THEN 'STALE' ELSE 'FRESH' END
FROM RAW_AS400.CSHDET;

-- ============================================================
-- VOLUME MONITOR: Row count anomaly detection
-- Expected: ~3K transactions/day (500K / 165 days)
-- Flag if daily volume drops below 50% or spikes above 200%
-- ============================================================
CREATE OR REPLACE VIEW ANALYTICS.V_VOLUME_MONITOR AS
SELECT
    TRANS_DT,
    COUNT(*) AS DAILY_ROWS,
    AVG(COUNT(*)) OVER (ORDER BY TRANS_DT ROWS BETWEEN 7 PRECEDING AND 1 PRECEDING) AS AVG_7D,
    CASE
        WHEN COUNT(*) < 0.5 * AVG(COUNT(*)) OVER (ORDER BY TRANS_DT ROWS BETWEEN 7 PRECEDING AND 1 PRECEDING)
            THEN 'LOW_VOLUME_ALERT'
        WHEN COUNT(*) > 2.0 * AVG(COUNT(*)) OVER (ORDER BY TRANS_DT ROWS BETWEEN 7 PRECEDING AND 1 PRECEDING)
            THEN 'HIGH_VOLUME_ALERT'
        ELSE 'NORMAL'
    END AS VOLUME_STATUS
FROM RAW_AS400.CSHDET
GROUP BY TRANS_DT
ORDER BY TRANS_DT DESC;

-- ============================================================
-- SCHEMA-CHANGE MONITOR: Detect column additions/removals
-- Uses INFORMATION_SCHEMA to compare expected vs actual columns
-- ============================================================
CREATE OR REPLACE VIEW ANALYTICS.V_SCHEMA_MONITOR AS
SELECT
    TABLE_NAME,
    COUNT(*) AS CURRENT_COLUMN_COUNT,
    CASE TABLE_NAME
        WHEN 'INVMST' THEN 14  -- expected columns (including ONLINE_FLAG)
        WHEN 'CSHDET' THEN 12
        WHEN 'INVBAL' THEN 7
    END AS EXPECTED_COLUMN_COUNT,
    CASE WHEN COUNT(*) != CASE TABLE_NAME
        WHEN 'INVMST' THEN 14 WHEN 'CSHDET' THEN 12 WHEN 'INVBAL' THEN 7 END
        THEN 'SCHEMA_DRIFT_DETECTED'
        ELSE 'OK'
    END AS SCHEMA_STATUS
FROM PROMETHEUS_BAM_DB.INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'RAW_AS400' AND TABLE_NAME IN ('INVMST','CSHDET','INVBAL')
GROUP BY TABLE_NAME;

-- ============================================================
-- PIPELINE-HEALTH DASHBOARD: Unified view of all monitors
-- ============================================================
CREATE OR REPLACE VIEW ANALYTICS.V_PIPELINE_HEALTH AS
SELECT 'FRESHNESS' AS CHECK_TYPE, SOURCE_TABLE AS OBJECT_NAME,
       FRESHNESS_STATUS AS STATUS, HOURS_SINCE_LOAD::VARCHAR AS DETAIL
FROM ANALYTICS.V_DATA_FRESHNESS
UNION ALL
SELECT 'VOLUME', TRANS_DT::VARCHAR, VOLUME_STATUS,
       'Rows: ' || DAILY_ROWS || ' (7d avg: ' || ROUND(AVG_7D,0) || ')'
FROM ANALYTICS.V_VOLUME_MONITOR WHERE TRANS_DT = (SELECT MAX(TRANS_DT) FROM RAW_AS400.CSHDET)
UNION ALL
SELECT 'SCHEMA', TABLE_NAME, SCHEMA_STATUS,
       'Columns: ' || CURRENT_COLUMN_COUNT || ' (expected: ' || EXPECTED_COLUMN_COUNT || ')'
FROM ANALYTICS.V_SCHEMA_MONITOR
UNION ALL
SELECT 'COMPLETENESS', 'STORES', LOAD_STATUS,
       STORE_NBR::VARCHAR || ' - ' || STORE_NAME
FROM ANALYTICS.V_STORE_COMPLETENESS
WHERE LOAD_STATUS = 'MISSING FROM LOAD'
UNION ALL
SELECT 'RI_INTEGRITY', 'CSHDET→INVMST',
       CASE WHEN COUNT(*) > 0 THEN 'QUARANTINE_ACTIVE' ELSE 'CLEAN' END,
       COUNT(*)::VARCHAR || ' orphaned rows'
FROM ANALYTICS.V_ORPHAN_TRANSACTIONS;

-- Run this during demo to show unified health dashboard:
SELECT CHECK_TYPE, OBJECT_NAME, STATUS, DETAIL
FROM ANALYTICS.V_PIPELINE_HEALTH
ORDER BY CASE STATUS WHEN 'STALE' THEN 1 WHEN 'SCHEMA_DRIFT_DETECTED' THEN 1
    WHEN 'LOW_VOLUME_ALERT' THEN 1 WHEN 'QUARANTINE_ACTIVE' THEN 2
    WHEN 'MISSING FROM LOAD' THEN 2 ELSE 9 END;
