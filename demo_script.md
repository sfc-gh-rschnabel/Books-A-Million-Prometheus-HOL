# Prometheus Demo Script — Facilitator Talking Points

## Before the Demo

- Ensure all objects are deployed (run scripts 01–14 in order)
- Open the Streamlit app in a separate tab
- Open CoWork with the PROMETHEUS_BAM_AGENT ready
- Have `06_time_travel_clone_iceberg.sql` open for the live schema drift demo

---

## Step 1: Environment Setup (~2 min)

**Key point:** Three dedicated warehouses — isolate BI from ETL from admin. No contention.

**Talk track:** "BAM! runs 350+ concurrent BI users during morning reporting. We isolate those onto a multi-cluster warehouse that auto-scales from 1 to 4 clusters — no queuing, no warehouse contention with your overnight ETL jobs."

---

## Step 2: AS/400 Data Loading (~5 min)

**Key point:** AS/400 data types land perfectly — packed decimal, YYMMDD dates, trailing-space CHAR.

**Talk track:** "Your MMS runs on AS/400 and exports packed decimals, 6-digit YYMMDD dates, and EBCDIC CHAR fields with trailing spaces. Snowflake handles all three natively. Show the side-by-side query — raw landing on the left, clean staged on the right. No data loss on ingest, proper typing on the analytics layer."

**Live demo:** Run the "DATA TYPE FIDELITY DEMO" queries at the bottom of script 02.

---

## Step 3: BI Concurrency (~3 min)

**Key point:** Multi-cluster warehouse + resource monitor = performance + cost control.

**Talk track:** "PROMETHEUS_BI_WH scales up to 4 clusters automatically when your 350 Power BI users hit it at 8 AM. Resource monitor hard-caps at 100 credits — you'll never get a surprise bill. And we set a 5-minute query timeout so runaway queries don't burn budget."

---

## Step 4: Data Quality & Observability (~7 min)

**Key point:** Platform-native quality rules — no separate tool needed. 2-FTE friendly.

**Talk track:** "You asked about data quality for a small team. Here's the answer: DMFs run inside Snowflake, fire on data changes, and the alerts email your team when something breaks. No Airflow, no separate DQ tool. A 2-person data team can maintain these alongside dbt tests."

**Live demo:** Query `V_PIPELINE_HEALTH` to show the unified dashboard (freshness, volume, schema, completeness, RI).

**Key moment:** Show the RI quarantine pattern — "This transaction references a SKU that doesn't exist in your item master. Instead of dropping it, we quarantine it. When the item master catches up, it auto-resolves."

---

## Step 5: Security (~5 min)

**Key point:** Row Access Policy + Column Masking = zero application code changes.

**Talk track:** "Switch roles. As BAM_STORE_FINANCE, you only see store-level GL entries. As BAM_DATA_ADMIN, you see everything. Same table, same query, different results. No views-per-role, no application logic. And SSNs are masked automatically — even DBAs can't see them unless they're in the right role."

**Live demo:** `USE ROLE BAM_STORE_FINANCE; SELECT COUNT(*) FROM GL_TRANSACTIONS;` vs `USE ROLE BAM_DATA_ADMIN;`

---

## Step 6: Time Travel, Cloning & Iceberg (~7 min)

**Key point:** Zero-copy clone + Time Travel + open format (Iceberg) = agility + portability.

**Talk track (clone):** "Zero-copy clone — instant dev environment, no storage cost. Your dev team gets a full copy of prod to test against, created in under a second."

**Talk track (Iceberg):** "This table is stored as Parquet with Iceberg metadata. Spark, Trino, Flink can all read it directly. No vendor lock-in."

**Live demo (schema drift):** "Now watch this — I'm going to simulate what happens when the AS/400 team renames a column without telling you..." Run steps 6a–6e live. Show the break, then the recovery.

---

## Step 7: Cost Governance (~3 min)

**Key point:** Auto-suspend + ACCOUNT_USAGE visibility = no surprise bills.

**Talk track:** "Every warehouse auto-suspends when idle. ACCOUNT_USAGE gives you credit-level visibility into who's spending what. And the resource monitor we set up earlier is the hard safety net."

---

## Step 8: Cortex AI (~7 min)

**Key point:** AI_SENTIMENT, AI_COMPLETE, Semantic View, Agent — all in SQL, no separate platform.

**Talk track:** "No separate AI vendor. AI_SENTIMENT scores every YOMO review in a single SQL column. The Semantic View lets anyone ask questions in English. And the Agent is available in CoWork right now — let me show you."

**Live demo:** Open CoWork, ask "What are the top 5 stores by revenue?" → follow up with "What were the best sellers at those stores?"

---

## Step 9: Streamlit Dashboard (~3 min)

**Key point:** 10-tab operational app deployed inside Snowflake — no infrastructure to manage.

**Talk track:** "This is a full ops dashboard — KPIs, forecasts, P&L, loss prevention — running inside Snowflake. No servers, no Docker, no cloud hosting. Your analysts can build and deploy these themselves."

---

## Step 10: ML Forecasting (~5 min)

**Key point:** `SNOWFLAKE.ML.FORECAST` — no separate ML platform, no Python notebooks.

**Talk track:** "BAM! wants demand forecasting without buying a separate ML platform. Here it is — one SQL statement trains a model on your daily sales, generates a 14-day forecast. Show the forecast tab in Streamlit — actuals on the left, forecast on the right with confidence bands."

---

## Step 11: Inventory Optimization (~3 min)

**Key point:** Demand-driven replenishment addresses the 18% discrepancy.

**Talk track:** "Your inventory discrepancy is 18%. This view uses actual demand velocity to flag stockout risk 7 days ahead. The replenishment priority view tells your buyers exactly what to order, ranked by revenue at risk."

---

## Step 12: Store P&L (~5 min)

**Key point:** Fixes the top-down payroll allocation problem.

**Talk track:** "You told us store-level profitability is distorted because payroll is allocated top-down. This P&L uses actual GL data per cost center. Look — stores that appeared unprofitable under flat allocation are actually your best performers when you use real expenses."

---

## Step 13: Loss Prevention (~3 min)

**Key point:** Phase 2 LP analytics — shrinkage detection, risk flags.

**Talk track:** "Phase 2 on your roadmap is LP analytics. This is the foundation — shrinkage by store, flagged by risk level. HIGH_RISK stores get recommended for physical audit. All queryable through the Agent in CoWork."

---

## Closing (~2 min)

"Everything you've seen today — forecasting, inventory optimization, P&L, loss prevention, AI assistants, data quality, security — runs on one platform. No separate ML vendor, no separate DQ tool, no separate AI platform. And your 2-3 person data team can maintain all of it."

---

## Q&A Prep

| Likely Question | Answer |
|----------------|--------|
| "What about Fivetran/CDC?" | Supported via partner integration. Not shown today but fully compatible. |
| "Can we use dbt?" | Yes — dbt tests complement the DMFs shown. Use both together. |
| "What about PrivateLink?" | Covered in the HOL HTML as a walkthrough. AWS PrivateLink is GA. |
| "How much will this cost?" | Show the resource monitor (100 credits) and auto-suspend config. |
| "Can other tools read the Iceberg tables?" | Yes — demonstrated with the Snowflake-managed Iceberg table. |
