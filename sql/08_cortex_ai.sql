-- ============================================================
-- 08_cortex_ai.sql — CORTEX AI & SNOWFLAKE INTELLIGENCE
-- Customer reviews, AI_SENTIMENT, AI_COMPLETE, SUMMARIZE
-- Semantic View + Cortex Agent (for CoWork)
-- ============================================================

USE WAREHOUSE PROMETHEUS_WH;
USE DATABASE PROMETHEUS_BAM_DB;
USE SCHEMA MERCHANDISING;

-- ============================================================
-- YOMO Customer Reviews (1,000 reviews for AI analysis)
-- ============================================================
CREATE OR REPLACE TABLE MERCHANDISING.CUSTOMER_REVIEWS (
    REVIEW_ID        NUMBER AUTOINCREMENT PRIMARY KEY,
    STORE_NBR        NUMBER(4,0),
    REVIEW_DATE      DATE,
    RATING           NUMBER(1,0),
    REVIEW_TEXT      VARCHAR(2000),
    CHANNEL          VARCHAR(20),
    PRODUCT_CATEGORY VARCHAR(40)
);

COPY INTO MERCHANDISING.CUSTOMER_REVIEWS
FROM @PROMETHEUS_BAM_DB.MERCHANDISING.PROMETHEUS_DATA_STAGE/customer_reviews.csv.gz
FILE_FORMAT = (FORMAT_NAME = PROMETHEUS_BAM_DB.RAW_AS400.CSV_FORMAT)
ON_ERROR = CONTINUE;

-- ============================================================
-- Semantic View (for Cortex Analyst + CoWork)
-- ============================================================
USE ROLE ACCOUNTADMIN;

CREATE OR REPLACE SEMANTIC VIEW PROMETHEUS_BAM_DB.ANALYTICS.PROMETHEUS_RETAIL_INTELLIGENCE

  TABLES (
    daily_sales AS PROMETHEUS_BAM_DB.ANALYTICS.ICB_DAILY_SALES_SUMMARY
      PRIMARY KEY (SALE_DATE, STORE_NBR)
      COMMENT = 'Daily store-level sales aggregation H1 2026',
    stores AS PROMETHEUS_BAM_DB.MERCHANDISING.STORES
      PRIMARY KEY (STORE_NBR)
      COMMENT = 'BAM 260 store master with name city state region and store type',
    transactions AS PROMETHEUS_BAM_DB.RAW_AS400.CSHDET
      PRIMARY KEY (TRANS_NBR)
      COMMENT = 'POS transaction detail 500K rows with item-level sales',
    items AS PROMETHEUS_BAM_DB.MERCHANDISING.ITEM_MASTER
      PRIMARY KEY (ITEM_NBR)
      COMMENT = 'Item master 40K products with names prices genres publishers',
    forecast AS PROMETHEUS_BAM_DB.ANALYTICS.SALES_FORECAST_14D
      PRIMARY KEY (REGION, FORECAST_DATE)
      COMMENT = '14-day sales forecast by region from Cortex ML FORECAST',
    store_pnl AS PROMETHEUS_BAM_DB.ANALYTICS.V_STORE_PNL
      PRIMARY KEY (STORE_NBR)
      COMMENT = 'Store-level P and L with revenue COGS expenses overhead and operating profit',
    shrinkage AS PROMETHEUS_BAM_DB.ANALYTICS.STORE_SHRINKAGE
      PRIMARY KEY (STORE_NBR)
      COMMENT = 'Loss prevention shrinkage analysis by store'
  )

  RELATIONSHIPS (
    sales_to_store AS daily_sales (STORE_NBR) REFERENCES stores,
    txn_to_store AS transactions (STR_NBR) REFERENCES stores (STORE_NBR),
    txn_to_item AS transactions (ITEM_NBR) REFERENCES items,
    pnl_to_store AS store_pnl (STORE_NBR) REFERENCES stores,
    shrinkage_to_store AS shrinkage (STORE_NBR) REFERENCES stores
  )

  FACTS (
    daily_sales.daily_total_sales AS TOTAL_SALES COMMENT = 'Total gross sales USD',
    daily_sales.daily_txn_count AS TRANSACTION_COUNT COMMENT = 'Sale transaction count',
    daily_sales.daily_basket_size AS AVG_BASKET_SIZE COMMENT = 'Avg transaction amount',
    daily_sales.daily_return_amt AS RETURN_AMOUNT COMMENT = 'Total returns USD',
    transactions.sale_amount AS SALE_AMT COMMENT = 'Individual sale amount',
    transactions.quantity AS QTY_SOLD COMMENT = 'Quantity sold per line',
    transactions.cost AS COST_AMT COMMENT = 'Cost per line',
    forecast.forecasted_sales AS FORECASTED_SALES COMMENT = 'ML forecasted daily sales',
    forecast.lower_bound AS LOWER_BOUND COMMENT = 'Forecast lower confidence bound',
    forecast.upper_bound AS UPPER_BOUND COMMENT = 'Forecast upper confidence bound',
    store_pnl.gross_revenue AS GROSS_REVENUE COMMENT = 'Store gross revenue',
    store_pnl.net_revenue AS NET_REVENUE COMMENT = 'Store net revenue after returns',
    store_pnl.cogs AS COGS COMMENT = 'Store cost of goods sold',
    store_pnl.operating_profit AS OPERATING_PROFIT COMMENT = 'Store operating profit after expenses',
    store_pnl.operating_margin_pct AS OPERATING_MARGIN_PCT COMMENT = 'Store operating margin pct',
    store_pnl.revenue_per_sqft AS REVENUE_PER_SQFT COMMENT = 'Revenue per square foot',
    shrinkage.shrinkage_dollars AS SHRINKAGE_DOLLARS COMMENT = 'Dollar value of inventory shrinkage',
    shrinkage.shrinkage_rate_pct AS SHRINKAGE_RATE_PCT COMMENT = 'Shrinkage as pct of revenue'
  )

  DIMENSIONS (
    daily_sales.sale_date AS SALE_DATE COMMENT = 'Date H1 2026 Jan 1 through Jun 14',
    forecast.forecast_date AS FORECAST_DATE COMMENT = 'Future forecast date 14 days after last actual',
    store_pnl.store_type AS PNL_STORE_TYPE WITH SYNONYMS = ('format') COMMENT = 'Store format from P and L',
    shrinkage.lp_risk_flag AS LP_RISK_FLAG WITH SYNONYMS = ('loss prevention risk', 'shrinkage risk', 'LP flag') COMMENT = 'HIGH_RISK ELEVATED or NORMAL',
    daily_sales.ds_region AS REGION WITH SYNONYMS = ('geographic region', 'area') COMMENT = 'Region Southeast Mid-South Midwest East',
    daily_sales.ds_store_type AS STORE_TYPE WITH SYNONYMS = ('store format', 'brand') COMMENT = 'BAM or 2ND_CHARLES or JOE_MUGGS',
    stores.store_name AS STORE_NAME WITH SYNONYMS = ('store', 'location') COMMENT = 'Full store name',
    stores.city AS CITY COMMENT = 'City of store',
    stores.state AS STATE COMMENT = 'Two letter state code',
    items.item_name AS ITEM_DESC WITH SYNONYMS = ('product name', 'book title', 'item', 'product') COMMENT = 'Product or book title',
    items.bisac_raw AS BISAC_CODE COMMENT = 'Raw BISAC genre code',
    items.genre_name AS CASE WHEN BISAC_CODE LIKE 'FIC%' THEN 'Fiction' WHEN BISAC_CODE LIKE 'BIO%' THEN 'Biography' WHEN BISAC_CODE LIKE 'SEL%' THEN 'Self-Help' WHEN BISAC_CODE LIKE 'JUV%' THEN 'Children and Young Adult' WHEN BISAC_CODE LIKE 'REL%' THEN 'Religion and Faithpoint' WHEN BISAC_CODE LIKE 'REF%' THEN 'Reference' WHEN BISAC_CODE LIKE 'ROM%' THEN 'Romance' WHEN BISAC_CODE LIKE 'MYS%' THEN 'Mystery and Thriller' WHEN BISAC_CODE LIKE 'HIS%' THEN 'History' WHEN BISAC_CODE LIKE 'SCI%' THEN 'Science' WHEN BISAC_CODE LIKE 'HOR%' THEN 'Horror' WHEN BISAC_CODE LIKE 'CGN%' THEN 'Comics and Graphic Novels' WHEN BISAC_CODE LIKE 'HUM%' THEN 'Humor' WHEN BISAC_CODE LIKE 'TRV%' THEN 'Travel' ELSE 'Other' END
      WITH SYNONYMS = ('genre', 'category', 'book category', 'department', 'genre name') COMMENT = 'Human readable genre name',
    items.publisher AS PUBLISHER_CD WITH SYNONYMS = ('publisher', 'imprint') COMMENT = 'Publisher name',
    items.price AS RETAIL_PRC COMMENT = 'Retail price USD',
    items.margin AS MARGIN_PCT COMMENT = 'Profit margin pct',
    items.item_status AS ITEM_STAT COMMENT = 'A=Active D=Discontinued S=Seasonal',
    transactions.trans_type AS TRANS_TYP COMMENT = 'S=Sale R=Return V=Void E=Exchange',
    transactions.trans_date_raw AS TRANS_DT COMMENT = 'YYMMDD date number'
  )

  METRICS (
    daily_sales.total_revenue AS SUM(daily_sales.daily_total_sales) WITH SYNONYMS = ('gross sales', 'revenue', 'total sales') COMMENT = 'Total gross revenue',
    daily_sales.net_sales AS SUM(daily_sales.daily_total_sales) - SUM(daily_sales.daily_return_amt) WITH SYNONYMS = ('net revenue') COMMENT = 'Net sales after returns',
    daily_sales.total_transactions AS SUM(daily_sales.daily_txn_count) WITH SYNONYMS = ('transaction count') COMMENT = 'Total transactions',
    daily_sales.average_basket AS AVG(daily_sales.daily_basket_size) WITH SYNONYMS = ('avg basket', 'basket size') COMMENT = 'Avg basket size',
    daily_sales.store_count AS COUNT(DISTINCT daily_sales.STORE_NBR) WITH SYNONYMS = ('number of stores') COMMENT = 'Unique stores reporting',
    transactions.item_revenue AS SUM(transactions.sale_amount) WITH SYNONYMS = ('product sales', 'item sales') COMMENT = 'Revenue from transactions',
    transactions.units_sold AS SUM(transactions.quantity) WITH SYNONYMS = ('quantity sold', 'units', 'volume') COMMENT = 'Total units sold',
    transactions.transaction_count_detail AS COUNT(transactions.TRANS_NBR) WITH SYNONYMS = ('line count') COMMENT = 'Transaction line count',
    transactions.avg_selling_price AS AVG(transactions.sale_amount) WITH SYNONYMS = ('average price') COMMENT = 'Avg selling price',
    transactions.total_cost AS SUM(transactions.cost) COMMENT = 'Total COGS',
    forecast.total_forecasted AS SUM(forecast.forecasted_sales) WITH SYNONYMS = ('predicted sales', 'forecast total') COMMENT = 'Total forecasted sales',
    store_pnl.total_operating_profit AS SUM(store_pnl.operating_profit) WITH SYNONYMS = ('profit', 'profitability', 'operating income') COMMENT = 'Total operating profit across stores',
    store_pnl.avg_operating_margin AS AVG(store_pnl.operating_margin_pct) WITH SYNONYMS = ('margin', 'profit margin') COMMENT = 'Avg operating margin pct',
    shrinkage.total_shrinkage AS SUM(shrinkage.shrinkage_dollars) WITH SYNONYMS = ('total loss', 'inventory loss', 'LP loss') COMMENT = 'Total shrinkage dollars',
    shrinkage.avg_shrinkage_rate AS AVG(shrinkage.shrinkage_rate_pct) WITH SYNONYMS = ('avg loss rate') COMMENT = 'Avg shrinkage rate pct'
  )

  COMMENT = 'BAM Prometheus retail analytics with store names genre names and item-level data'

  AI_SQL_GENERATION 'When asked about top stores always include STORE_NAME. When asked about best sellers or products use transactions and items tables and show ITEM_DESC. When asked about genres use genre_name not BISAC_CODE. Only include TRANS_TYP S unless returns requested. Prefer STORE_NAME over STORE_NBR and genre_name over BISAC_CODE. When asked about forecast or predictions use the forecast table and show REGION and FORECAST_DATE. When asked about profitability or P&L use store_pnl table with OPERATING_PROFIT and OPERATING_MARGIN_PCT. When asked about shrinkage or loss prevention use shrinkage table with LP_RISK_FLAG. When asked which stores are most or least profitable order by OPERATING_PROFIT or OPERATING_MARGIN_PCT.';

-- ============================================================
-- Cortex Agent (available in CoWork)
-- ============================================================
CREATE OR REPLACE AGENT PROMETHEUS_BAM_DB.ANALYTICS.PROMETHEUS_BAM_AGENT
  COMMENT = 'Books-A-Million Prometheus AI Assistant - available in Snowflake CoWork'
  SPEC = $$
{
  "model": "claude-3-5-sonnet",
  "orchestration_instructions": "You are the Books-A-Million (BAM!) Prometheus Data Assistant. You help retail analysts, store managers, district managers, merchandising buyers, and finance teams understand BAM! business performance across 260+ stores in 32 states.\n\nKey context:\n- BAM! operates three store formats: BAM! (full-service bookstores), 2nd & Charles (used books/media), and Joe Muggs (cafe locations)\n- Data covers H1 2026 (January 1 through June 14, 2026)\n- Geographic regions: Southeast, Mid-South, Midwest, East\n- Key data: POS transactions (500K rows), item master (40K products), 260 stores, inventory balances\n- NEW: ML-powered 14-day sales forecast by region (trained with Cortex ML FORECAST)\n- NEW: Store-level P&L with actual GL expense allocation (not top-down)\n- NEW: Loss prevention shrinkage analysis with risk flags (HIGH_RISK, ELEVATED, NORMAL)\n\nResponse guidelines:\n- Always include STORE_NAME when referencing stores\n- Always include ITEM_DESC when referencing products\n- Format currency as USD ($12.3M for millions, $1,234 for thousands)\n- When asked about best sellers, use units_sold as primary metric and item_revenue as secondary\n- Only include TRANS_TYP = S (sales) unless returns specifically requested\n- Use genre_name (Fiction, Biography, etc.) not BISAC codes\n- When asked about forecast or predictions, use the forecast table (14-day horizon)\n- When asked about profitability or P&L, use store_pnl with OPERATING_PROFIT and OPERATING_MARGIN_PCT\n- When asked about shrinkage or loss prevention, use shrinkage table with LP_RISK_FLAG\n- For follow-up questions, use full conversation context to resolve references\n- Be specific and actionable. District managers want numbers they can act on.",
  "tools": [
    {
      "tool_type": "cortex_analyst_tool",
      "tool_spec": {
        "semantic_view": "PROMETHEUS_BAM_DB.ANALYTICS.PROMETHEUS_RETAIL_INTELLIGENCE"
      }
    }
  ]
}
$$;

GRANT USAGE ON AGENT PROMETHEUS_BAM_DB.ANALYTICS.PROMETHEUS_BAM_AGENT TO ROLE SYSADMIN;
GRANT USAGE ON AGENT PROMETHEUS_BAM_DB.ANALYTICS.PROMETHEUS_BAM_AGENT TO ROLE PUBLIC;
