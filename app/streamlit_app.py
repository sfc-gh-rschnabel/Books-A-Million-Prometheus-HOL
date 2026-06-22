import streamlit as st
import pandas as pd
import json
from snowflake.snowpark.context import get_active_session

BAM_RED = "#8B0000"
SF_BLUE = "#29B5E8"
SF_DARK = "#1565C0"

st.set_page_config(page_title="Prometheus Ops Dashboard — BAM!", page_icon="📚", layout="wide")

# Custom CSS with BAM! branding
st.markdown("""<style>
  .main-header{background:linear-gradient(135deg,#8B0000 0%,#1a1a2e 100%);padding:20px 24px;border-radius:12px;margin-bottom:20px;color:white}
  .kpi-card{background:white;border:1px solid #e2e8f0;border-radius:12px;padding:20px;text-align:center;border-left:4px solid #29B5E8}
  .kpi-value{font-size:2rem;font-weight:700;color:#1565C0}
  .kpi-label{font-size:.85rem;color:#64748b;margin-top:4px}
  .kpi-delta-pos{color:#16a34a;font-size:.8rem}.kpi-delta-neg{color:#dc2626;font-size:.8rem}
  .section-header{font-size:1.1rem;font-weight:700;color:#1e293b;margin:16px 0 8px;padding-bottom:8px;border-bottom:2px solid #29B5E8}
  div[data-testid="stMetric"]{background:white;border:1px solid #e2e8f0;border-radius:10px;padding:12px;border-left:3px solid #29B5E8}
  .stTabs [data-baseweb="tab-list"]{overflow-x:auto;overflow-y:hidden;white-space:nowrap;scrollbar-width:thin;scrollbar-color:#29B5E8 #f1f5f9;-webkit-overflow-scrolling:touch;padding-bottom:2px}
  .stTabs [data-baseweb="tab-list"]::-webkit-scrollbar{height:4px}
  .stTabs [data-baseweb="tab-list"]::-webkit-scrollbar-track{background:#f1f5f9;border-radius:4px}
  .stTabs [data-baseweb="tab-list"]::-webkit-scrollbar-thumb{background:#29B5E8;border-radius:4px}
  .stTabs [data-baseweb="tab"]{white-space:nowrap;flex-shrink:0}
</style>""", unsafe_allow_html=True)

# Header
st.markdown("""<div class="main-header">
  <h1 style="margin:0;font-size:1.75rem;">📚 Prometheus Operations Dashboard</h1>
  <p style="margin:4px 0 0;opacity:.85;">Books-A-Million | Cloud Data Platform | H1 2026</p>
</div>""", unsafe_allow_html=True)

session = get_active_session()

# === DATA LOADING FUNCTIONS ===
@st.cache_data(ttl=600)
def load_daily_sales():
    return session.sql("""
        SELECT SALE_DATE, REGION, STORE_TYPE, STATE,
               STORES_REPORTING, TRANSACTION_COUNT,
               GROSS_SALES, RETURN_AMOUNT, NET_SALES, AVG_BASKET
        FROM PROMETHEUS_BAM_DB.ANALYTICS.V_STREAMLIT_DAILY_SALES
        WHERE SALE_DATE >= '2026-01-01' ORDER BY SALE_DATE
    """).to_pandas()

@st.cache_data(ttl=600)
def load_store_rankings():
    return session.sql("""
        SELECT s.STORE_NBR, s.STORE_NAME, s.REGION, s.STORE_TYPE, s.STATE,
               SUM(CASE WHEN c.TRANS_TYP='S' THEN c.SALE_AMT ELSE 0 END) AS TOTAL_SALES,
               COUNT(CASE WHEN c.TRANS_TYP='S' THEN 1 END) AS TRANSACTIONS,
               ROUND(AVG(CASE WHEN c.TRANS_TYP='S' THEN c.SALE_AMT END),2) AS AVG_BASKET
        FROM PROMETHEUS_BAM_DB.RAW_AS400.CSHDET c
        JOIN PROMETHEUS_BAM_DB.MERCHANDISING.STORES s ON c.STR_NBR = s.STORE_NBR
        GROUP BY 1,2,3,4,5 ORDER BY TOTAL_SALES DESC
    """).to_pandas()

@st.cache_data(ttl=600)
def load_quality():
    return session.sql("""
        SELECT LOAD_STATUS, COUNT(*) AS CNT
        FROM PROMETHEUS_BAM_DB.ANALYTICS.V_STORE_COMPLETENESS
        GROUP BY LOAD_STATUS
    """).to_pandas()

@st.cache_data(ttl=600)
def load_inventory():
    return session.sql("""
        SELECT STR_NBR, ITEM_NBR, QTY_OH, QTY_ALLOC, QTY_TRANSIT,
               QTY_OH - QTY_ALLOC AS AVAILABLE
        FROM PROMETHEUS_BAM_DB.RAW_AS400.INVBAL
        LIMIT 5000
    """).to_pandas()

@st.cache_data(ttl=600)
def load_sentiment():
    return session.sql("""
        SELECT STORE_NBR, REVIEW_DATE, RATING, REVIEW_TEXT, CHANNEL, PRODUCT_CATEGORY
        FROM PROMETHEUS_BAM_DB.MERCHANDISING.CUSTOMER_REVIEWS
    """).to_pandas()

@st.cache_data(ttl=600)
def load_orphans():
    return session.sql("""
        SELECT COUNT(*) AS ORPHAN_COUNT,
               COUNT(DISTINCT ITEM_NBR) AS UNKNOWN_SKUS,
               SUM(SALE_AMT) AS IMPACT_DOLLARS
        FROM PROMETHEUS_BAM_DB.ANALYTICS.V_ORPHAN_TRANSACTIONS
    """).to_pandas()

@st.cache_data(ttl=600)
def load_forecast():
    return session.sql("""
        SELECT * FROM PROMETHEUS_BAM_DB.ANALYTICS.V_FORECAST_WITH_ACTUALS
        ORDER BY REGION, DATE_VAL
    """).to_pandas()

@st.cache_data(ttl=600)
def load_store_pnl():
    return session.sql("""
        SELECT STORE_NBR, STORE_NAME, REGION, STORE_TYPE, STATE,
               GROSS_REVENUE, NET_REVENUE, COGS, GROSS_PROFIT, GROSS_MARGIN_PCT,
               DIRECT_EXPENSES, PAYROLL, ALLOCATED_OVERHEAD,
               OPERATING_PROFIT, OPERATING_MARGIN_PCT, REVENUE_PER_SQFT
        FROM PROMETHEUS_BAM_DB.ANALYTICS.V_STORE_PNL
        WHERE NET_REVENUE > 0
        ORDER BY OPERATING_PROFIT DESC
    """).to_pandas()

@st.cache_data(ttl=600)
def load_lp_summary():
    return session.sql("""
        SELECT * FROM PROMETHEUS_BAM_DB.ANALYTICS.V_LP_SUMMARY
    """).to_pandas()

@st.cache_data(ttl=600)
def load_lp_stores():
    return session.sql("""
        SELECT STORE_NBR, STORE_NAME, REGION, STORE_TYPE,
               SHRINKAGE_UNITS, SHRINKAGE_DOLLARS, SHRINKAGE_RATE_PCT,
               LP_RISK_FLAG, SHRINKAGE_RANK
        FROM PROMETHEUS_BAM_DB.ANALYTICS.V_LP_SHRINKAGE_DASHBOARD
        ORDER BY SHRINKAGE_RANK
        LIMIT 50
    """).to_pandas()

@st.cache_data(ttl=600)
def load_stockout_risk():
    return session.sql("""
        SELECT RISK_LEVEL, SKU_STORE_COMBOS, TOTAL_REVENUE_AT_RISK, AVG_DAYS_OF_SUPPLY
        FROM PROMETHEUS_BAM_DB.ANALYTICS.V_INVENTORY_HEALTH_SUMMARY
    """).to_pandas()

# Load data
df_daily = load_daily_sales()
df_stores = load_store_rankings()
df_quality = load_quality()
df_inventory = load_inventory()
df_reviews = load_sentiment()
df_orphans = load_orphans()
df_forecast = load_forecast()
df_pnl = load_store_pnl()
df_lp_summary = load_lp_summary()
df_lp_stores = load_lp_stores()
df_stockout = load_stockout_risk()

# === TABS ===
tab1, tab2, tab3, tab4, tab5, tab6, tab7, tab8, tab9, tab10 = st.tabs([
    "📊 Overview", "📈 Executive KPIs", "🏪 Store Explorer",
    "🔮 Sales Forecast", "📦 Inventory Health", "💰 Store P&L",
    "💬 Customer Sentiment", "✅ Data Quality",
    "🔒 Loss Prevention", "🤖 AI Assistant"
])

# --- TAB 1: Overview ---
with tab1:
    # KPI cards row
    c1, c2, c3, c4 = st.columns(4)
    total_sales = df_daily['GROSS_SALES'].sum()
    total_txn = df_daily['TRANSACTION_COUNT'].sum()
    avg_basket = df_daily['AVG_BASKET'].mean()
    present = df_quality[df_quality['LOAD_STATUS'] == 'PRESENT']['CNT'].sum() if not df_quality.empty else 0
    total_stores_q = df_quality['CNT'].sum() if not df_quality.empty else 1
    q_pct = int(present / total_stores_q * 100) if total_stores_q > 0 else 0

    c1.metric("YTD Gross Sales", f"${total_sales/1e6:.1f}M")
    c2.metric("Total Transactions", f"{total_txn/1e6:.2f}M")
    c3.metric("Avg Basket Size", f"${avg_basket:.2f}")
    c4.metric("Store Completeness", f"{q_pct}%")

    st.markdown("<br>", unsafe_allow_html=True)
    col_l, col_r = st.columns([2, 1])
    with col_l:
        st.subheader("Daily Net Sales Trend — H1 2026")
        trend = df_daily.groupby('SALE_DATE')['NET_SALES'].sum().reset_index()
        trend.columns = ['Date', 'Net Sales']
        st.line_chart(trend.set_index('Date'), height=300)
    with col_r:
        st.subheader("Sales by Region")
        reg = df_daily.groupby('REGION')['GROSS_SALES'].sum().reset_index().sort_values('GROSS_SALES', ascending=False)
        reg.columns = ['Region', 'Gross Sales']
        st.bar_chart(reg.set_index('Region'), height=300)

# --- TAB 2: Executive KPIs ---
with tab2:
    st.markdown('<div class="section-header">Executive Summary — H1 2026</div>', unsafe_allow_html=True)

    # Top line metrics
    net_sales = df_daily['NET_SALES'].sum()
    returns = df_daily['RETURN_AMOUNT'].sum()
    return_rate = (returns / total_sales * 100) if total_sales > 0 else 0

    c1, c2, c3, c4 = st.columns(4)
    c1.metric("Net Revenue", f"${net_sales/1e6:.1f}M")
    c2.metric("Gross Revenue", f"${total_sales/1e6:.1f}M")
    c3.metric("Returns", f"${returns/1e6:.2f}M")
    c4.metric("Return Rate", f"{return_rate:.1f}%")

    st.markdown('<div class="section-header">Monthly Performance</div>', unsafe_allow_html=True)
    monthly = df_daily.copy()
    monthly['MONTH'] = pd.to_datetime(monthly['SALE_DATE']).dt.to_period('M').astype(str)
    monthly_agg = monthly.groupby('MONTH').agg({'GROSS_SALES': 'sum', 'NET_SALES': 'sum', 'TRANSACTION_COUNT': 'sum'}).reset_index()
    monthly_agg.columns = ['Month', 'Gross Sales', 'Net Sales', 'Transactions']
    st.dataframe(monthly_agg.reset_index(drop=True), use_container_width=True)

    st.markdown('<div class="section-header">Top 5 Stores by Revenue</div>', unsafe_allow_html=True)
    top5 = df_stores.head(5)[['STORE_NAME', 'REGION', 'STORE_TYPE', 'TOTAL_SALES', 'TRANSACTIONS']].copy()
    top5['TOTAL_SALES'] = top5['TOTAL_SALES'].apply(lambda x: f"${x:,.0f}")
    top5['TRANSACTIONS'] = top5['TRANSACTIONS'].apply(lambda x: f"{x:,}")
    st.dataframe(top5.reset_index(drop=True), use_container_width=True)

    st.markdown('<div class="section-header">Bottom 5 Stores by Revenue</div>', unsafe_allow_html=True)
    bot5 = df_stores.tail(5)[['STORE_NAME', 'REGION', 'STORE_TYPE', 'TOTAL_SALES', 'TRANSACTIONS']].copy()
    bot5['TOTAL_SALES'] = bot5['TOTAL_SALES'].apply(lambda x: f"${x:,.0f}")
    bot5['TRANSACTIONS'] = bot5['TRANSACTIONS'].apply(lambda x: f"{x:,}")
    st.dataframe(bot5.reset_index(drop=True), use_container_width=True)

# --- TAB 3: Store Explorer ---
with tab3:
    st.markdown('<div class="section-header">Store Explorer</div>', unsafe_allow_html=True)

    col_f1, col_f2 = st.columns(2)
    regions = ['All'] + sorted(df_stores['REGION'].unique().tolist())
    types = ['All'] + sorted(df_stores['STORE_TYPE'].unique().tolist())
    sel_region = col_f1.selectbox("Region", regions, key="se_region")
    sel_type = col_f2.selectbox("Store Type", types, key="se_type")

    filtered = df_stores.copy()
    if sel_region != 'All':
        filtered = filtered[filtered['REGION'] == sel_region]
    if sel_type != 'All':
        filtered = filtered[filtered['STORE_TYPE'] == sel_type]

    st.metric("Stores Matching Filter", f"{len(filtered)}")

    display = filtered[['STORE_NAME', 'REGION', 'STORE_TYPE', 'STATE', 'TOTAL_SALES', 'TRANSACTIONS', 'AVG_BASKET']].copy()
    display['TOTAL_SALES'] = display['TOTAL_SALES'].apply(lambda x: f"${x:,.0f}")
    display['AVG_BASKET'] = display['AVG_BASKET'].apply(lambda x: f"${x:.2f}")
    st.dataframe(display.head(50).reset_index(drop=True), use_container_width=True)

# --- TAB 4: Sales Forecast ---
with tab4:
    st.markdown('<div class="section-header">Cortex ML Sales Forecast — 14-Day Outlook</div>', unsafe_allow_html=True)
    st.markdown("Trained with `SNOWFLAKE.ML.FORECAST` — no separate ML platform required.")

    if not df_forecast.empty:
        # KPIs
        actuals = df_forecast[df_forecast['DATA_TYPE'] == 'ACTUAL']
        forecasts = df_forecast[df_forecast['DATA_TYPE'] == 'FORECAST']
        c1, c2, c3 = st.columns(3)
        c1.metric("Historical Days", f"{actuals['DATE_VAL'].nunique()}")
        c2.metric("Forecast Horizon", "14 days")
        c3.metric("Forecasted Revenue (14d)", f"${forecasts['SALES'].sum()/1e6:.2f}M")

        # Chart: select region
        region_opts = ['All'] + sorted(df_forecast['REGION'].dropna().unique().tolist())
        sel_fc_region = st.selectbox("Region", region_opts, key="fc_region")

        chart_data = df_forecast.copy()
        if sel_fc_region != 'All':
            chart_data = chart_data[chart_data['REGION'] == sel_fc_region]

        # Pivot for charting
        chart_agg = chart_data.groupby(['DATE_VAL', 'DATA_TYPE'])['SALES'].sum().reset_index()
        chart_pivot = chart_agg.pivot(index='DATE_VAL', columns='DATA_TYPE', values='SALES').reset_index()
        chart_pivot.columns.name = None
        chart_pivot = chart_pivot.rename(columns={'DATE_VAL': 'Date'})
        st.line_chart(chart_pivot.set_index('Date'), height=350)

        # Forecast table
        st.markdown('<div class="section-header">14-Day Forecast Detail</div>', unsafe_allow_html=True)
        fc_display = forecasts.groupby(['REGION', 'DATE_VAL']).agg(
            {'SALES': 'sum', 'LOWER_BOUND': 'sum', 'UPPER_BOUND': 'sum'}).reset_index()
        fc_display.columns = ['Region', 'Date', 'Forecast', 'Lower Bound', 'Upper Bound']
        fc_display['Forecast'] = fc_display['Forecast'].apply(lambda x: f"${x:,.0f}")
        fc_display['Lower Bound'] = fc_display['Lower Bound'].apply(lambda x: f"${x:,.0f}")
        fc_display['Upper Bound'] = fc_display['Upper Bound'].apply(lambda x: f"${x:,.0f}")
        st.dataframe(fc_display.reset_index(drop=True), use_container_width=True)
    else:
        st.info("Forecast data not yet generated. Run sql/11_ml_forecasting.sql first.")

# --- TAB 5: Inventory Health ---
with tab5:
    st.markdown('<div class="section-header">Inventory Health Overview</div>', unsafe_allow_html=True)

    total_items = len(df_inventory)
    out_of_stock = len(df_inventory[df_inventory['QTY_OH'] == 0])
    low_stock = len(df_inventory[(df_inventory['QTY_OH'] > 0) & (df_inventory['QTY_OH'] < 10)])
    healthy = total_items - out_of_stock - low_stock

    c1, c2, c3, c4 = st.columns(4)
    c1.metric("Total SKU-Store Combos", f"{total_items:,}")
    c2.metric("Out of Stock", f"{out_of_stock:,}", delta=f"-{out_of_stock/total_items*100:.1f}%")
    c3.metric("Low Stock (<10)", f"{low_stock:,}")
    c4.metric("Healthy Stock", f"{healthy:,}")

    # Demand-driven stockout risk (from script 12)
    if not df_stockout.empty:
        st.markdown('<div class="section-header">Demand-Based Risk Assessment (7-Day Outlook)</div>', unsafe_allow_html=True)
        risk_display = df_stockout.copy()
        risk_display['TOTAL_REVENUE_AT_RISK'] = risk_display['TOTAL_REVENUE_AT_RISK'].apply(
            lambda x: f"${x:,.0f}" if pd.notna(x) else "$0")
        risk_display['AVG_DAYS_OF_SUPPLY'] = risk_display['AVG_DAYS_OF_SUPPLY'].apply(
            lambda x: f"{x:.1f}" if pd.notna(x) else "N/A")
        risk_display.columns = ['Risk Level', 'SKU-Store Combos', 'Revenue at Risk', 'Avg Days Supply']
        st.dataframe(risk_display.reset_index(drop=True), use_container_width=True)

    st.markdown('<div class="section-header">Out-of-Stock Items (Sample)</div>', unsafe_allow_html=True)
    oos = df_inventory[df_inventory['QTY_OH'] == 0].head(20)
    st.dataframe(oos.reset_index(drop=True), use_container_width=True)

# --- TAB 6: Store P&L ---
with tab6:
    st.markdown('<div class="section-header">Store-Level P&L — Actual vs Top-Down Allocation</div>', unsafe_allow_html=True)
    st.markdown("Using actual GL expense data per cost center instead of flat per-store allocation.")

    if not df_pnl.empty:
        # KPIs
        total_op_profit = df_pnl['OPERATING_PROFIT'].sum()
        avg_margin = df_pnl['OPERATING_MARGIN_PCT'].mean()
        profitable = len(df_pnl[df_pnl['OPERATING_PROFIT'] > 0])
        unprofitable = len(df_pnl[df_pnl['OPERATING_PROFIT'] <= 0])

        c1, c2, c3, c4 = st.columns(4)
        c1.metric("Total Operating Profit", f"${total_op_profit/1e6:.1f}M")
        c2.metric("Avg Operating Margin", f"{avg_margin:.1f}%")
        c3.metric("Profitable Stores", f"{profitable}")
        c4.metric("Unprofitable Stores", f"{unprofitable}", delta=f"-{unprofitable}")

        # Filter
        pnl_regions = ['All'] + sorted(df_pnl['REGION'].unique().tolist())
        sel_pnl_region = st.selectbox("Filter by Region", pnl_regions, key="pnl_region")
        pnl_filtered = df_pnl.copy()
        if sel_pnl_region != 'All':
            pnl_filtered = pnl_filtered[pnl_filtered['REGION'] == sel_pnl_region]

        st.markdown('<div class="section-header">Top 10 Most Profitable Stores</div>', unsafe_allow_html=True)
        top_pnl = pnl_filtered.head(10)[['STORE_NAME', 'REGION', 'STORE_TYPE', 'NET_REVENUE',
                                          'GROSS_MARGIN_PCT', 'OPERATING_PROFIT', 'OPERATING_MARGIN_PCT',
                                          'REVENUE_PER_SQFT']].copy()
        top_pnl['NET_REVENUE'] = top_pnl['NET_REVENUE'].apply(lambda x: f"${x:,.0f}")
        top_pnl['OPERATING_PROFIT'] = top_pnl['OPERATING_PROFIT'].apply(lambda x: f"${x:,.0f}")
        top_pnl['REVENUE_PER_SQFT'] = top_pnl['REVENUE_PER_SQFT'].apply(lambda x: f"${x:.2f}")
        st.dataframe(top_pnl.reset_index(drop=True), use_container_width=True)

        st.markdown('<div class="section-header">Bottom 10 (Least Profitable)</div>', unsafe_allow_html=True)
        bot_pnl = pnl_filtered.tail(10)[['STORE_NAME', 'REGION', 'STORE_TYPE', 'NET_REVENUE',
                                          'GROSS_MARGIN_PCT', 'OPERATING_PROFIT', 'OPERATING_MARGIN_PCT',
                                          'REVENUE_PER_SQFT']].copy()
        bot_pnl['NET_REVENUE'] = bot_pnl['NET_REVENUE'].apply(lambda x: f"${x:,.0f}")
        bot_pnl['OPERATING_PROFIT'] = bot_pnl['OPERATING_PROFIT'].apply(lambda x: f"${x:,.0f}")
        bot_pnl['REVENUE_PER_SQFT'] = bot_pnl['REVENUE_PER_SQFT'].apply(lambda x: f"${x:.2f}")
        st.dataframe(bot_pnl.reset_index(drop=True), use_container_width=True)

        # Margin distribution
        st.markdown('<div class="section-header">Operating Margin Distribution</div>', unsafe_allow_html=True)
        margin_hist = pnl_filtered[['STORE_NAME', 'OPERATING_MARGIN_PCT']].copy()
        margin_hist.columns = ['Store', 'Operating Margin %']
        st.bar_chart(margin_hist.set_index('Store').head(30), height=300)
    else:
        st.info("P&L data not yet generated. Run sql/13_store_pnl.sql first.")

# --- TAB 7: Customer Sentiment ---
with tab7:
    st.markdown('<div class="section-header">YOMO Loyalty Customer Sentiment</div>', unsafe_allow_html=True)

    total_reviews = len(df_reviews)
    avg_rating = df_reviews['RATING'].mean()

    c1, c2, c3 = st.columns(3)
    c1.metric("Total Reviews", f"{total_reviews:,}")
    c2.metric("Average Rating", f"{avg_rating:.1f} / 5")
    c3.metric("Channels", df_reviews['CHANNEL'].nunique())

    st.markdown('<div class="section-header">Rating Distribution</div>', unsafe_allow_html=True)
    rating_dist = df_reviews['RATING'].value_counts().sort_index().reset_index()
    rating_dist.columns = ['Rating', 'Count']
    st.bar_chart(rating_dist.set_index('Rating'), height=250)

    st.markdown('<div class="section-header">Reviews by Category</div>', unsafe_allow_html=True)
    cat_avg = df_reviews.groupby('PRODUCT_CATEGORY')['RATING'].agg(['mean', 'count']).reset_index()
    cat_avg.columns = ['Category', 'Avg Rating', 'Review Count']
    cat_avg = cat_avg.sort_values('Avg Rating', ascending=False)
    st.dataframe(cat_avg.reset_index(drop=True), use_container_width=True)

    st.markdown('<div class="section-header">Recent Reviews</div>', unsafe_allow_html=True)
    recent = df_reviews.sort_values('REVIEW_DATE', ascending=False).head(10)[['REVIEW_DATE', 'RATING', 'PRODUCT_CATEGORY', 'CHANNEL', 'REVIEW_TEXT']]
    st.dataframe(recent.reset_index(drop=True), use_container_width=True)

# --- TAB 8: Data Quality Monitor ---
with tab8:
    st.markdown('<div class="section-header">Data Quality Monitor</div>', unsafe_allow_html=True)

    c1, c2, c3 = st.columns(3)
    c1.metric("Store Completeness", f"{q_pct}%", delta="PASS" if q_pct >= 95 else "INVESTIGATE")

    orphan_count = df_orphans['ORPHAN_COUNT'].iloc[0] if not df_orphans.empty else 0
    unknown_skus = df_orphans['UNKNOWN_SKUS'].iloc[0] if not df_orphans.empty else 0
    impact = df_orphans['IMPACT_DOLLARS'].iloc[0] if not df_orphans.empty else 0

    c2.metric("Orphaned Transactions", f"{int(orphan_count):,}")
    c3.metric("Unknown SKUs", f"{int(unknown_skus):,}")

    st.markdown('<div class="section-header">Store Load Status</div>', unsafe_allow_html=True)
    st.dataframe(df_quality.reset_index(drop=True), use_container_width=True)

    st.markdown('<div class="section-header">Referential Integrity Impact</div>', unsafe_allow_html=True)
    st.markdown(f"""
- **Quarantined rows**: {int(orphan_count):,} transactions reference SKUs not in item master
- **Financial impact**: ${float(impact):,.2f} in sales attributed to unknown items
- **Unique unknown SKUs**: {int(unknown_skus):,} distinct item numbers need investigation
- **Action**: These rows are quarantined (not dropped) — they will auto-resolve when item master catches up
    """)

# --- TAB 9: Loss Prevention ---
with tab9:
    st.markdown('<div class="section-header">Loss Prevention Analytics — Shrinkage Detection</div>', unsafe_allow_html=True)
    st.markdown("Phase 2 LP data domain: identifying high-shrinkage stores for physical audit.")

    if not df_lp_summary.empty:
        row = df_lp_summary.iloc[0]
        c1, c2, c3, c4 = st.columns(4)
        c1.metric("Total Shrinkage", f"${row.get('TOTAL_SHRINKAGE_DOLLARS', 0)/1e6:.2f}M")
        c2.metric("Avg Shrinkage Rate", f"{row.get('AVG_SHRINKAGE_RATE', 0):.2f}%")
        c3.metric("High-Risk Stores", f"{int(row.get('HIGH_RISK_STORES', 0))}")
        c4.metric("Elevated Stores", f"{int(row.get('ELEVATED_STORES', 0))}")
    else:
        st.info("LP data not yet generated. Run sql/14_loss_prevention.sql first.")

    if not df_lp_stores.empty:
        st.markdown('<div class="section-header">Stores Ranked by Shrinkage Rate</div>', unsafe_allow_html=True)

        # Color-code risk
        lp_display = df_lp_stores[['SHRINKAGE_RANK', 'STORE_NAME', 'REGION', 'STORE_TYPE',
                                    'SHRINKAGE_DOLLARS', 'SHRINKAGE_RATE_PCT', 'LP_RISK_FLAG']].copy()
        lp_display['SHRINKAGE_DOLLARS'] = lp_display['SHRINKAGE_DOLLARS'].apply(lambda x: f"${x:,.0f}")
        lp_display['SHRINKAGE_RATE_PCT'] = lp_display['SHRINKAGE_RATE_PCT'].apply(lambda x: f"{x:.2f}%")
        lp_display.columns = ['Rank', 'Store', 'Region', 'Type', 'Shrinkage $', 'Rate %', 'Risk']
        st.dataframe(lp_display.reset_index(drop=True), use_container_width=True)

        # Risk distribution
        st.markdown('<div class="section-header">Risk Distribution</div>', unsafe_allow_html=True)
        risk_dist = df_lp_stores['LP_RISK_FLAG'].value_counts().reset_index()
        risk_dist.columns = ['Risk Level', 'Store Count']
        st.bar_chart(risk_dist.set_index('Risk Level'), height=250)

# --- TAB 10: AI Assistant ---
with tab10:
    st.markdown("""<div style="background:linear-gradient(135deg,#1565C0,#0d47a1);border-radius:12px;padding:20px 24px;margin-bottom:20px;color:white;">
      <h3 style="margin:0 0 6px;">🤖 Prometheus AI Assistant</h3>
      <p style="margin:0;opacity:.85;font-size:.9rem;">Ask natural language questions about BAM!'s retail data. Powered by Cortex Analyst + the PROMETHEUS_RETAIL_INTELLIGENCE Semantic View. Supports follow-up questions with full conversation context.</p>
    </div>""", unsafe_allow_html=True)

    # Initialize conversation state
    if "analyst_messages" not in st.session_state:
        st.session_state.analyst_messages = []  # Full API message history for context
    if "analyst_display" not in st.session_state:
        st.session_state.analyst_display = []   # Display entries for rendering

    # Display conversation history
    for entry in st.session_state.analyst_display:
        st.markdown(f"""<div style="background:#f1f5f9;border-radius:8px;padding:12px 16px;margin:8px 0;border-left:3px solid #94a3b8;">
          <strong style="color:#475569;">You:</strong> {entry['question']}
        </div>""", unsafe_allow_html=True)
        if entry.get('answer'):
            st.markdown(f"""<div style="background:#eff6ff;border-radius:8px;padding:12px 16px;margin:8px 0;border-left:3px solid #29B5E8;">
              <strong style="color:#1565C0;">Analyst:</strong> {entry['answer']}
            </div>""", unsafe_allow_html=True)
        if entry.get('sql'):
            with st.expander("View Generated SQL", expanded=False):
                st.code(entry['sql'], language="sql")
        if entry.get('result_df') is not None:
            st.dataframe(entry['result_df'], use_container_width=True)
        st.markdown("")

    # Callback to handle submission on Enter
    def handle_analyst_submit():
        user_question = st.session_state.get("analyst_input", "").strip()
        if not user_question:
            return

        # Build message history for context (enables follow-up questions)
        api_messages = []
        for prev in st.session_state.analyst_messages:
            api_messages.append(prev)
        api_messages.append({
            "role": "user",
            "content": [{"type": "text", "text": user_question}]
        })

        try:
            import _snowflake
            resp = _snowflake.send_snow_api_request(
                "POST",
                "/api/v2/cortex/analyst/message",
                {},
                {},
                {
                    "messages": api_messages,
                    "semantic_view": "PROMETHEUS_BAM_DB.ANALYTICS.PROMETHEUS_RETAIL_INTELLIGENCE"
                },
                {},
                30000
            )
            resp_json = json.loads(resp.get("content", "{}"))

            analyst_msg = ""
            sql_query = ""
            suggestions_list = []

            if "message" in resp_json:
                msg_content = resp_json["message"].get("content", [])
                for block in msg_content:
                    if block.get("type") == "text":
                        analyst_msg += block.get("text", "")
                    elif block.get("type") == "sql":
                        sql_query = block.get("statement", "")
                    elif block.get("type") == "suggestions":
                        suggestions_list = block.get("suggestions", [])

            # Execute SQL if present
            result_df = None
            if sql_query:
                try:
                    result_df = session.sql(sql_query).to_pandas().reset_index(drop=True)
                except Exception as e:
                    analyst_msg += f"\n\n*(Query execution note: {e})*"

            if not analyst_msg and not sql_query:
                analyst_msg = "I could not generate an answer. Try rephrasing or ask a different question about BAM! sales, stores, products, or inventory."

            # Save to API message history (for follow-up context)
            st.session_state.analyst_messages.append({
                "role": "user",
                "content": [{"type": "text", "text": user_question}]
            })
            response_content = []
            if analyst_msg:
                response_content.append({"type": "text", "text": analyst_msg})
            if sql_query:
                response_content.append({"type": "sql", "statement": sql_query})
            st.session_state.analyst_messages.append({
                "role": "analyst",
                "content": response_content
            })

            # Save display entry
            st.session_state.analyst_display.append({
                "question": user_question,
                "answer": analyst_msg,
                "sql": sql_query,
                "result_df": result_df,
                "suggestions": suggestions_list
            })

        except Exception as e:
            st.session_state.analyst_display.append({
                "question": user_question,
                "answer": f"Error: {str(e)}",
                "sql": "",
                "result_df": None,
                "suggestions": []
            })

        # Clear input
        st.session_state.analyst_input = ""

    # Text input with on_change callback (Enter triggers submission)
    st.text_input(
        "Ask about BAM! sales, products, stores, or trends:",
        key="analyst_input",
        on_change=handle_analyst_submit,
        placeholder="e.g., What are the top 5 stores by revenue? → then: What were the best sellers at those stores?"
    )

    # Clear conversation button
    col_clear, col_spacer = st.columns([1, 4])
    with col_clear:
        if st.button("Clear Conversation"):
            st.session_state.analyst_messages = []
            st.session_state.analyst_display = []
            st.experimental_rerun()

    # Suggested questions (clickable concept)
    st.markdown("---")
    st.markdown("**Try these questions** (copy and paste, or type your own):")
    suggestions = [
        "What are the top 5 stores by revenue?",
        "What were the best sellers at those top 5 stores?",
        "Which genre (BISAC code) generates the most revenue?",
        "Show me monthly sales trend by store type",
        "Which region has the highest average basket size?",
        "What are total sales for 2nd & Charles stores vs BAM! stores?",
        "Top 10 products by units sold in the Southeast region",
        "Compare Q1 vs Q2 2026 net sales"
    ]
    for s in suggestions:
        st.markdown(f"- `{s}`")

# Footer
st.markdown("""<div style="background:#8B0000;color:white;padding:10px 20px;border-radius:8px;margin-top:24px;text-align:center;font-size:.85rem;">
  Prometheus Cloud Data Platform | Books-A-Million + Snowflake | Data refreshes every 10 min
</div>""", unsafe_allow_html=True)
