# Dataset Summary — Books-A-Million Prometheus HOL

All synthetic data covers **January 1, 2026 – June 14, 2026** (H1 2026).

---

## RAW_AS400.INVMST — Item Master (40,000 rows)

| Column | Type | Description |
|--------|------|-------------|
| ITEM_NBR | CHAR(15) | Item number (AS/400 padded, trailing spaces) |
| ITEM_DESC | CHAR(40) | Item description (trailing spaces) |
| VENDOR_NBR | CHAR(8) | Vendor number |
| DEPT_NBR | NUMBER(3,0) | Department (1–12) |
| CLASS_NBR | NUMBER(3,0) | Classification (1–99) |
| RETAIL_PRC | NUMBER(9,2) | Retail price — packed decimal |
| COST_PRC | NUMBER(7,2) | Cost price — packed decimal |
| ITEM_STAT | CHAR(1) | A=Active, D=Discontinued, S=Seasonal |
| LAST_RECV_DT | NUMBER(6,0) | Last received date — YYMMDD numeric |
| ON_ORD_QTY | NUMBER(7,0) | Quantity on order |
| BISAC_CODE | CHAR(9) | BISAC genre code (FIC000000, BIO000000, etc.) |
| PUBLISHER_CD | CHAR(10) | Publisher code (trailing spaces) |
| LOAD_TS | TIMESTAMP_NTZ | Load timestamp |
| ONLINE_FLAG | CHAR(1) | Y/N — added via schema evolution demo |

---

## RAW_AS400.CSHDET — POS Cash Detail (500,000 rows)

| Column | Type | Description |
|--------|------|-------------|
| TRANS_NBR | NUMBER(10,0) | Transaction number |
| STR_NBR | NUMBER(4,0) | Store number (1–260) |
| TRANS_DT | NUMBER(6,0) | Transaction date — YYMMDD numeric |
| TRANS_TM | NUMBER(6,0) | Transaction time — HHMMSS |
| ITEM_NBR | CHAR(15) | Item sold (FK to INVMST) |
| QTY_SOLD | NUMBER(5,0) | Quantity sold |
| SALE_AMT | NUMBER(9,2) | Sale amount USD |
| COST_AMT | NUMBER(7,2) | Cost amount USD |
| TRANS_TYP | CHAR(2) | S=Sale, R=Return, V=Void, E=Exchange |
| REGISTER_NBR | NUMBER(3,0) | POS register (1–8) |
| CASHIER_ID | CHAR(6) | Cashier employee ID |
| LOAD_TS | TIMESTAMP_NTZ | Load timestamp |

---

## RAW_AS400.INVBAL — Inventory Balance (260,000 rows)

| Column | Type | Description |
|--------|------|-------------|
| STR_NBR | NUMBER(4,0) | Store number (PK part 1) |
| ITEM_NBR | CHAR(15) | Item number (PK part 2) |
| QTY_OH | NUMBER(7,0) | Quantity on hand |
| QTY_ALLOC | NUMBER(7,0) | Quantity allocated |
| QTY_TRANSIT | NUMBER(5,0) | Quantity in transit |
| LAST_RECV_DT | NUMBER(6,0) | Last received — YYMMDD |
| LAST_SALE_DT | NUMBER(6,0) | Last sold — YYMMDD |

**Note:** No LAST_UPDATE column — requires full-table sync pattern.

---

## MERCHANDISING.STORES — Store Master (260 rows)

| Column | Type | Description |
|--------|------|-------------|
| STORE_NBR | NUMBER(4,0) | Store number (PK) |
| STORE_NAME | VARCHAR(60) | Full store name (BAM!, 2nd & Charles, Joe Muggs) |
| CITY | VARCHAR(30) | City |
| STATE | CHAR(2) | State code (32 states) |
| REGION | VARCHAR(20) | Southeast, Mid-South, Midwest, East |
| STORE_TYPE | VARCHAR(20) | BAM!, 2ND_CHARLES, JOE_MUGGS |
| STORE_STATUS | CHAR(1) | A=Active |
| OPEN_DT | DATE | Store opening date |
| SQ_FT | NUMBER(6,0) | Square footage (4,000–30,000) |

---

## MERCHANDISING.ITEM_MASTER — Cleaned Items (40,000 rows)

| Column | Type | Description |
|--------|------|-------------|
| ITEM_NBR | VARCHAR | Trimmed item number |
| ITEM_DESC | VARCHAR | Trimmed description |
| DEPT_NBR | NUMBER(3,0) | Department |
| CLASS_NBR | NUMBER(3,0) | Classification |
| RETAIL_PRC | NUMBER(9,2) | Retail price |
| COST_PRC | NUMBER(7,2) | Cost price |
| MARGIN_PCT | NUMBER(38,2) | Computed: (retail-cost)/retail*100 |
| ITEM_STAT | CHAR(1) | Status |
| BISAC_CODE | CHAR(9) | Genre code |
| PUBLISHER_CD | VARCHAR | Trimmed publisher |
| LAST_RECV_DATE | DATE | Converted from YYMMDD to DATE |
| ONLINE_FLAG | CHAR(1) | Online availability |
| ETL_TS | TIMESTAMP_NTZ | ETL timestamp |

---

## MERCHANDISING.CUSTOMER_REVIEWS — YOMO Loyalty Reviews (1,000 rows)

| Column | Type | Description |
|--------|------|-------------|
| REVIEW_ID | NUMBER | Auto-increment PK |
| STORE_NBR | NUMBER(4,0) | Store reviewed |
| REVIEW_DATE | DATE | Review date |
| RATING | NUMBER(1,0) | 1–5 stars |
| REVIEW_TEXT | VARCHAR(2000) | Free-text review |
| CHANNEL | VARCHAR(20) | IN_STORE, ONLINE, APP |
| PRODUCT_CATEGORY | VARCHAR(40) | Fiction, Nonfiction, Children's, etc. |

---

## FINANCE.GL_TRANSACTIONS — General Ledger (200,000 rows)

| Column | Type | Description |
|--------|------|-------------|
| TRANS_ID | NUMBER | Auto-increment PK |
| TRANS_DATE | DATE | Transaction date |
| FISCAL_PERIOD | VARCHAR(7) | 2026-01 through 2026-06 |
| COST_CENTER | NUMBER(4,0) | 1001–1260=Store, 2001–2050=Corporate, 3001–3020=LP |
| DEPT_CODE | VARCHAR(10) | MERCH, STORE_OPS, MARKETING, HR, FINANCE, LP, IT |
| ACCOUNT_CODE | VARCHAR(10) | GL account (4100–7100) |
| DESCRIPTION | VARCHAR(200) | Transaction description |
| AMOUNT | NUMBER(12,2) | Amount (positive=expense, negative=credit) |
| POSTED_BY | VARCHAR(50) | Username |
| CREATED_AT | TIMESTAMP_NTZ | Created timestamp |

---

## SECURITY_DEMO.EMPLOYEES — Employee PII (5,000 rows)

| Column | Type | Description |
|--------|------|-------------|
| EMP_ID | NUMBER | Auto-increment PK |
| FIRST_NAME | VARCHAR(30) | First name |
| LAST_NAME | VARCHAR(30) | Last name |
| SSN | CHAR(11) | Social Security Number (masked by policy) |
| DATE_OF_BIRTH | DATE | DOB (masked by policy) |
| EMAIL | VARCHAR(100) | Company email |
| SALARY | NUMBER(10,2) | Annual salary (NULL for hourly, masked by policy) |
| HOURLY_RATE | NUMBER(8,2) | Hourly rate (NULL for salaried) |
| DEPT | VARCHAR(30) | Department |
| STORE_NBR | NUMBER(4,0) | Assigned store |
| JOB_TITLE | VARCHAR(50) | Job title |
| HIRE_DATE | DATE | Hire date |

---

## ANALYTICS.SALES_FORECAST_14D — ML Forecast Output (56 rows)

| Column | Type | Description |
|--------|------|-------------|
| REGION | VARCHAR | Forecast series (4 regions) |
| FORECAST_DATE | DATE | Predicted date (Jun 15–28, 2026) |
| FORECASTED_SALES | FLOAT | Predicted daily sales USD |
| LOWER_BOUND | FLOAT | 95% confidence lower bound |
| UPPER_BOUND | FLOAT | 95% confidence upper bound |

---

## ANALYTICS.STORE_SHRINKAGE — LP Shrinkage (260 rows)

| Column | Type | Description |
|--------|------|-------------|
| STORE_NBR | NUMBER(4,0) | Store |
| STORE_NAME | VARCHAR(60) | Store name |
| REGION | VARCHAR(20) | Region |
| STORE_TYPE | VARCHAR(20) | Format |
| TOTAL_SKUS | NUMBER | Distinct SKUs at store |
| TOTAL_QTY_ON_HAND | NUMBER | Total inventory units |
| SHRINKAGE_UNITS | NUMBER | Estimated lost units |
| SHRINKAGE_DOLLARS | NUMBER(38,2) | Dollar value of loss |
| SHRINKAGE_RATE_PCT | NUMBER(38,2) | Loss as % of revenue |
| LP_RISK_FLAG | VARCHAR(9) | HIGH_RISK, ELEVATED, NORMAL |
