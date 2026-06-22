-- ============================================================
-- 01_setup.sql — PROMETHEUS DEMO SETUP
-- Books-A-Million | Cloud Data Platform Evaluation
-- Creates database, warehouses, and schemas
-- ============================================================

USE ROLE ACCOUNTADMIN;

CREATE OR REPLACE WAREHOUSE PROMETHEUS_WH
  WAREHOUSE_SIZE = 'X-SMALL'
  AUTO_SUSPEND = 120
  AUTO_RESUME = TRUE
  COMMENT = 'BAM! Prometheus Demo Warehouse';

CREATE OR REPLACE WAREHOUSE PROMETHEUS_BI_WH
  WAREHOUSE_SIZE = 'SMALL'
  MAX_CLUSTER_COUNT = 4
  MIN_CLUSTER_COUNT = 1
  SCALING_POLICY = 'ECONOMY'
  AUTO_SUSPEND = 60
  AUTO_RESUME = TRUE
  COMMENT = 'BAM! BI Query Warehouse - Multi-cluster for 350+ users';

CREATE OR REPLACE WAREHOUSE PROMETHEUS_ETL_WH
  WAREHOUSE_SIZE = 'X-SMALL'
  AUTO_SUSPEND = 120
  AUTO_RESUME = TRUE
  COMMENT = 'BAM! ETL/Transformation Warehouse';

USE WAREHOUSE PROMETHEUS_WH;

CREATE OR REPLACE DATABASE PROMETHEUS_BAM_DB
  COMMENT = 'Books-A-Million Prometheus Cloud Data Platform';

CREATE OR REPLACE SCHEMA PROMETHEUS_BAM_DB.RAW_AS400
  COMMENT = 'AS/400 MMS landing zone - raw data with original AS/400 data types';
CREATE OR REPLACE SCHEMA PROMETHEUS_BAM_DB.MERCHANDISING
  COMMENT = 'Cleaned merchandising data - items, stores, sales, inventory';
CREATE OR REPLACE SCHEMA PROMETHEUS_BAM_DB.FINANCE
  COMMENT = 'General ledger and financial data (for RLS demo)';
CREATE OR REPLACE SCHEMA PROMETHEUS_BAM_DB.SECURITY_DEMO
  COMMENT = 'Employee and PII data for security policy demonstrations';
CREATE OR REPLACE SCHEMA PROMETHEUS_BAM_DB.ANALYTICS
  COMMENT = 'Views, Dynamic Tables, Iceberg, and AI-enriched analytical objects';

-- Verify
SHOW DATABASES LIKE 'PROMETHEUS_BAM_DB';
SHOW WAREHOUSES LIKE 'PROMETHEUS%';
SHOW SCHEMAS IN DATABASE PROMETHEUS_BAM_DB;
