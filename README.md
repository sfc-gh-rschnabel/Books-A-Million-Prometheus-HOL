# Books-A-Million Prometheus HOL

**Prometheus Cloud Data Platform** — Unified Retail Intelligence for Books-A-Million

A complete Hands-on Lab for Books-A-Million (BAM!), demonstrating how Snowflake unifies AS/400 MMS (merchandising), POS transactions, inventory, and financial data into a single AI-powered retail operations platform.

## The Story

Books-A-Million operates 260+ stores in 32 states across three formats (BAM!, 2nd & Charles, Joe Muggs), manages 40,000+ SKUs through an AS/400 MMS system, and serves 350+ concurrent BI users every morning. In this HOL, participants build a unified data platform with:

- **AS/400 data type fidelity** — packed decimals, YYMMDD dates, and EBCDIC CHAR fields land perfectly and transform cleanly
- **ML-powered sales forecasting** using `SNOWFLAKE.ML.FORECAST` — no separate ML platform
- **Demand-driven inventory optimization** — addressing the 18% discrepancy with 7-day stockout prediction
- **Store-level P&L** — fixing the top-down payroll allocation problem with actual GL data
- **Loss prevention analytics** — shrinkage detection with risk flags for physical audit
- **Natural language queries** via a fully-configured Prometheus Agent in Snowflake CoWork
- **Referential integrity quarantine** — orphaned POS transactions quarantined (not dropped) until item master catches up
- **Schema drift recovery** — live demo of column rename at source, downstream breakage, and Time Travel recovery

The central narrative: BAM!'s 2-3 person data team needs a governed BI platform today and an AI/ML platform tomorrow — without buying separate tools for each capability.

## Quick Start (14 steps)

1. Run `sql/01_setup.sql` as ACCOUNTADMIN
2. Upload CSV files from `data/` to stages, then run `sql/02_data_loading.sql`
3. Run `sql/03_bi_performance.sql`
4. Run `sql/04_data_quality.sql`
5. Run `sql/05_security.sql`
6. Run `sql/06_time_travel_clone_iceberg.sql`
7. Run `sql/07_cost_governance.sql`
8. Run `sql/08_cortex_ai.sql`
9. Run `sql/09_streamlit.sql` (upload `app/streamlit_app.py` first)
10. Run `sql/11_ml_forecasting.sql` (~60s model training)
11. Run `sql/12_inventory_optimization.sql`
12. Run `sql/13_store_pnl.sql`
13. Run `sql/14_loss_prevention.sql`
14. Run `sql/10_cleanup.sql` (after demo only)

Open `docs/Prometheus_BAM_Snowflake_Demo.html` in a browser for the full HOL participant guide.

## File Structure

```
Books-A-Million-Prometheus-HOL/
├── README.md
├── demo_script.md                     # Facilitator talking points
├── DATASET_SUMMARY.md                 # Column-level data dictionary
├── environment.yml                    # Python dependencies for Streamlit in Snowflake
├── Prometheus_BAM_Demo.ipynb          # Full demo as Snowflake Workspace notebook
├── app/
│   └── streamlit_app.py               # 10-tab Streamlit in Snowflake app
├── data/
│   ├── stores.csv                     # 260 BAM! stores across 32 states
│   ├── invmst.csv                     # 40,000 items (AS/400 format)
│   ├── cshdet.csv                     # 500,000 POS transactions
│   ├── invbal.csv                     # 260,000 inventory balances
│   ├── gl_transactions.csv            # 200,000 GL entries
│   ├── employees.csv                  # 5,000 employees (PII for masking demo)
│   └── customer_reviews.csv           # 1,000 YOMO loyalty reviews
├── docs/
│   └── Prometheus_BAM_Snowflake_Demo.html  # Self-contained HTML HOL guide
└── sql/
    ├── 01_setup.sql                   # ACCOUNTADMIN, ~2 min
    ├── 02_data_loading.sql            # Data type fidelity + COPY INTO, ~5 min
    ├── 03_bi_performance.sql          # Multi-cluster WH + resource monitor, ~3 min
    ├── 04_data_quality.sql            # DMFs, RI quarantine, observability, ~5 min
    ├── 05_security.sql                # RBAC, RLS, column masking, ~5 min
    ├── 06_time_travel_clone_iceberg.sql  # Clone, Iceberg, schema drift, ~5 min
    ├── 07_cost_governance.sql         # Auto-suspend, ACCOUNT_USAGE, ~2 min
    ├── 08_cortex_ai.sql               # Semantic View + Agent, ~5 min
    ├── 09_streamlit.sql               # 10-tab dashboard deploy, ~3 min
    ├── 10_cleanup.sql                 # DROP all objects (run after demo)
    ├── 11_ml_forecasting.sql          # SNOWFLAKE.ML.FORECAST, ~2 min
    ├── 12_inventory_optimization.sql  # Stockout risk + replenishment, ~2 min
    ├── 13_store_pnl.sql              # Store P&L with actual GL allocation, ~2 min
    └── 14_loss_prevention.sql         # Shrinkage detection + LP flags, ~2 min
```

## Data Period

All synthetic data covers **January 1, 2026 – June 14, 2026**.

## Snowflake Architecture

```
PROMETHEUS_BAM_DB
├── RAW_AS400 schema       (Bronze) — AS/400 MMS tables with original data types
├── MERCHANDISING schema   (Silver) — Cleaned items, stores, reviews
├── FINANCE schema         (Silver) — GL transactions (for RLS + P&L)
├── SECURITY_DEMO schema            — Employee PII (for masking demo)
└── ANALYTICS schema       (Gold)   — Views, forecast, P&L, LP, Semantic View, Agent
```

## Streamlit App Tabs

1. **Overview** — System health, data freshness, top-line KPIs
2. **Executive KPIs** — Revenue, transactions, baskets, monthly trend
3. **Store Explorer** — Filter by region/state/type, compare stores
4. **Sales Forecast** — ML 14-day forecast with confidence bands
5. **Inventory Health** — Demand-based stockout risk assessment
6. **Store P&L** — Operating profit by store, actual vs top-down allocation
7. **Customer Sentiment** — AI_SENTIMENT on YOMO loyalty reviews
8. **Data Quality** — Pipeline health dashboard (freshness, volume, schema, RI)
9. **Loss Prevention** — Shrinkage KPIs, high-risk store ranking
10. **AI Assistant** — Cortex Analyst chat with full conversation context

## Key Demo Moments

1. **Data Type Fidelity (Step 2)** — Side-by-side RAW vs STAGED showing packed decimal, YYMMDD, and trailing-space CHAR handling.
2. **RI Quarantine (Step 4)** — Orphaned transactions quarantined, not dropped. Auto-resolves when item master catches up.
3. **Role Switch (Step 5)** — Switch to BAM_STORE_FINANCE: only store GL visible. Switch to BAM_DATA_ADMIN: everything visible.
4. **Schema Drift Recovery (Step 6)** — Rename column live, show breakage, recover with Time Travel in seconds.
5. **CoWork Agent (Step 8)** — "What are the top 5 stores by revenue?" → "What were the best sellers at those stores?" (follow-up with context)
6. **No Separate ML Platform (Step 10)** — One SQL statement trains a forecast model. Show the 14-day prediction in Streamlit.
7. **The P&L Fix (Step 12)** — Stores that looked unprofitable under flat allocation are actually top performers with real expenses.

## Contact

Built by: Renee Schnabel, Snowflake Solution Engineering
