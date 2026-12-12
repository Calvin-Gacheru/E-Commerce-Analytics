# Dashboard blueprint: Olist Executive Dashboard

Three pages (**Revenue**, **Retention**, **Delivery**) built directly on the dbt mart tables.
The same design works in **Power BI** and **Looker Studio**; formulas for both are below.

---

## 1. Connecting to the marts

| Tool | Fastest route | Live / production route |
|---|---|---|
| **Power BI Desktop** | `python scripts/export_marts.py` then *Get Data > Parquet* (or *Folder* on `data/exports/`) | DuckDB ODBC driver (*Get Data > ODBC*), or build on BigQuery and use the *Google BigQuery* connector |
| **Looker Studio** | Upload the CSV exports to Google Sheets (one sheet per table) and add each as a data source | Run the project on BigQuery (`--target bigquery`, see `docs/bigquery.md`) and use the native *BigQuery* connector |

Tables to import: everything in `core` (facts and dimensions) and `reporting` (pre-aggregated KPIs).

### Power BI model (star schema)

```
                    dim_date (date_day)
                         │ 1
                         │
                         ▼ *
dim_customers ──1───*─ fct_orders ─*───1── dim_sellers
(customer_unique_id)    (order_id)          (seller_id via primary_seller_id)
                         │ 1
             ┌───────────┼─────────────┐
             ▼ *         ▼ *           ▼ 0..1
      fct_order_items  fct_payments  fct_deliveries
             │ *
             ▼ 1
        dim_products
```

| From (many) | To (one) | Columns | Cross-filter |
|---|---|---|---|
| fct_orders | dim_date | order_date → date_day | Single |
| fct_orders | dim_customers | customer_unique_id | Single |
| fct_orders | dim_sellers | primary_seller_id → seller_id | Single |
| fct_order_items | fct_orders | order_id | Single |
| fct_order_items | dim_products | product_id | Single |
| fct_order_items | dim_sellers | seller_id | **Inactive** (use `USERELATIONSHIP` in seller measures) |
| fct_payments | fct_orders | order_id | Single |
| fct_deliveries | fct_orders | order_id | Single (1:1) |
| rpt_revenue_monthly | dim_date | order_month → date_day | Single |
| rpt_delivery_performance_monthly | dim_date | order_month → date_day | Single |
| rpt_cohort_retention | (standalone) | none | none |

Mark `dim_date` as the date table (*Table tools > Mark as date table > date_day*).
Hide all key columns from report view. Set `dim_date[month_start_date]` format to `mmm yyyy`.

---

## 2. Global filters (every page, top row)

| Filter | Field | Default |
|---|---|---|
| Date range (relative + between) | `dim_date[date_day]` | 2017-01-01 to 2018-08-31 |
| Reporting window only | `dim_date[is_in_reporting_window]` | TRUE (page-level filter, can be hidden) |
| Customer region | `dim_customers[customer_region]` | All |
| Customer state | `dim_customers[customer_state]` | All |
| Product category | `dim_products[product_category]` | All |
| Payment method | `fct_orders[primary_payment_type]` | All |

Sync the slicers across all three pages (*View > Sync slicers*).

---

## 3. DAX measures (Power BI)

Create a blank table called `_Measures` and add these. Folder names in brackets.

```DAX
// ───────────── [Revenue] ─────────────
Valid Orders =
CALCULATE ( COUNTROWS ( fct_orders ), fct_orders[is_valid_order] = TRUE () )

GMV =
SUM ( fct_orders[gmv] )

Net Revenue =
SUM ( fct_orders[net_revenue] )

AOV =
DIVIDE ( [GMV], [Valid Orders] )

Product Revenue =
CALCULATE ( SUM ( fct_orders[items_subtotal] ), fct_orders[is_valid_order] = TRUE () )

Freight Revenue =
CALCULATE ( SUM ( fct_orders[freight_total] ), fct_orders[is_valid_order] = TRUE () )

Freight % of GMV =
DIVIDE ( [Freight Revenue], [GMV] )

Items per Order =
DIVIDE (
    CALCULATE ( SUM ( fct_orders[item_count] ), fct_orders[is_valid_order] = TRUE () ),
    [Valid Orders]
)

Cancellation Rate =
DIVIDE (
    CALCULATE ( COUNTROWS ( fct_orders ), fct_orders[is_canceled] = TRUE () ),
    COUNTROWS ( fct_orders )
)

GMV Prev Month =
CALCULATE ( [GMV], DATEADD ( dim_date[date_day], -1, MONTH ) )

GMV MoM % =
DIVIDE ( [GMV] - [GMV Prev Month], [GMV Prev Month] )

GMV Same Period LY =
CALCULATE ( [GMV], SAMEPERIODLASTYEAR ( dim_date[date_day] ) )

GMV YoY % =
DIVIDE ( [GMV] - [GMV Same Period LY], [GMV Same Period LY] )

GMV Running Total =
CALCULATE (
    [GMV],
    FILTER ( ALL ( dim_date ), dim_date[date_day] <= MAX ( dim_date[date_day] ) )
)

Paid Credit Card  = CALCULATE ( SUM ( fct_orders[paid_credit_card] ), fct_orders[is_valid_order] = TRUE () )
Paid Boleto       = CALCULATE ( SUM ( fct_orders[paid_boleto] ),      fct_orders[is_valid_order] = TRUE () )
Paid Voucher      = CALCULATE ( SUM ( fct_orders[paid_voucher] ),     fct_orders[is_valid_order] = TRUE () )
Paid Debit Card   = CALCULATE ( SUM ( fct_orders[paid_debit_card] ),  fct_orders[is_valid_order] = TRUE () )

Payment Amount =
CALCULATE ( SUM ( fct_payments[payment_value] ), fct_payments[is_valid_order] = TRUE () )

Payment Share % =
DIVIDE ( [Payment Amount], CALCULATE ( [Payment Amount], ALL ( fct_payments[payment_type] ) ) )

Avg Installments (Card) =
CALCULATE (
    AVERAGE ( fct_payments[payment_installments] ),
    fct_payments[payment_type] = "credit_card"
)

// ───────────── [Retention] ─────────────
Active Customers =
CALCULATE (
    DISTINCTCOUNT ( fct_orders[customer_unique_id] ),
    fct_orders[is_valid_order] = TRUE ()
)

New Customers =
CALCULATE ( COUNTROWS ( fct_orders ), fct_orders[is_first_order] = TRUE () )

Returning Customer Orders =
CALCULATE ( COUNTROWS ( fct_orders ), fct_orders[is_repeat_order] = TRUE () )

% Orders from Returning Customers =
DIVIDE ( [Returning Customer Orders], [Valid Orders] )

Customers (1+ orders) =
CALCULATE ( COUNTROWS ( dim_customers ), dim_customers[lifetime_orders] >= 1 )

Repeat Customers =
CALCULATE ( COUNTROWS ( dim_customers ), dim_customers[is_repeat_customer] = TRUE () )

Repeat Purchase Rate =
DIVIDE ( [Repeat Customers], [Customers (1+ orders)] )

Avg Lifetime GMV =
CALCULATE ( AVERAGE ( dim_customers[lifetime_gmv] ), dim_customers[lifetime_orders] >= 1 )

// Cohort matrix: use rpt_cohort_retention (standalone table)
Cohort Retention % =
DIVIDE (
    SUM ( rpt_cohort_retention[retained_customers] ),
    SUM ( rpt_cohort_retention[cohort_size] )
)

// ───────────── [Delivery] ─────────────
Delivered Orders =
COUNTROWS ( fct_deliveries )

On-Time Orders =
CALCULATE ( COUNTROWS ( fct_deliveries ), fct_deliveries[is_on_time] = TRUE () )

On-Time Rate =
DIVIDE ( [On-Time Orders], [Delivered Orders] )

Late Rate =
1 - [On-Time Rate]

Avg Lead Time (days) =
AVERAGE ( fct_deliveries[delivery_lead_time_days] )

Median Lead Time (days) =
MEDIAN ( fct_deliveries[delivery_lead_time_days] )

Avg Promised Lead Time (days) =
AVERAGE ( fct_deliveries[promised_lead_time_days] )

Promise Buffer (days) =
[Avg Promised Lead Time (days)] - [Avg Lead Time (days)]

Avg Days Late (late orders) =
CALCULATE ( AVERAGE ( fct_deliveries[days_late] ), fct_deliveries[is_on_time] = FALSE () )

Avg Seller Handling (days)  = AVERAGE ( fct_deliveries[seller_handling_days] )
Avg Carrier Transit (days)  = AVERAGE ( fct_deliveries[carrier_transit_days] )
Avg Approval (days)         = AVERAGE ( fct_deliveries[approval_time_days] )

Avg Review Score =
AVERAGE ( fct_deliveries[review_score] )

Negative Review Rate =
DIVIDE (
    CALCULATE ( COUNTROWS ( fct_deliveries ), fct_deliveries[is_negative_review] = TRUE () ),
    CALCULATE ( COUNTROWS ( fct_deliveries ), NOT ISBLANK ( fct_deliveries[review_score] ) )
)

Avg Freight per Order =
AVERAGE ( fct_deliveries[freight_total] )

Avg Freight Share =
AVERAGE ( fct_deliveries[freight_share_of_order] )
```

**Conditional-format rule for KPI cards** (On-Time Rate): green icon when >= 0.93, amber 0.88-0.93, red < 0.88. Always pair the colour with an arrow icon and the number, never colour alone.

---

## 4. Looker Studio calculated fields

Add these to the data source for each table (*Resource > Manage added data sources > Edit > Add a field*).
Looker Studio aggregates at chart time, so ratios are built from sums.

**Data source: `fct_orders`**

| Field name | Formula |
|---|---|
| Valid Orders | `SUM(CASE WHEN is_valid_order THEN 1 ELSE 0 END)` |
| GMV | `SUM(gmv)` |
| Net Revenue | `SUM(net_revenue)` |
| AOV | `SUM(gmv) / SUM(CASE WHEN is_valid_order THEN 1 ELSE 0 END)` |
| Freight % of GMV | `SUM(CASE WHEN is_valid_order THEN freight_total ELSE 0 END) / SUM(gmv)` |
| Cancellation Rate | `SUM(CASE WHEN is_canceled THEN 1 ELSE 0 END) / COUNT(order_id)` |
| Active Customers | `COUNT_DISTINCT(CASE WHEN is_valid_order THEN customer_unique_id END)` |
| New Customers | `SUM(CASE WHEN is_first_order THEN 1 ELSE 0 END)` |
| % Orders from Returning | `SUM(CASE WHEN is_repeat_order THEN 1 ELSE 0 END) / SUM(CASE WHEN is_valid_order THEN 1 ELSE 0 END)` |
| Order Month | `DATETIME_TRUNC(order_date, MONTH)` (or use `order_month` directly, type *Year Month*) |

**Data source: `fct_deliveries`**

| Field name | Formula |
|---|---|
| Delivered Orders | `COUNT(order_id)` |
| On-Time Rate | `SUM(CASE WHEN is_on_time THEN 1 ELSE 0 END) / COUNT(order_id)` |
| Avg Lead Time (days) | `AVG(delivery_lead_time_days)` |
| Promise Buffer (days) | `AVG(promised_lead_time_days) - AVG(delivery_lead_time_days)` |
| Avg Days Late (late only) | `AVG(CASE WHEN NOT is_on_time THEN days_late END)` |
| Negative Review Rate | `SUM(CASE WHEN is_negative_review THEN 1 ELSE 0 END) / COUNT(review_score)` |
| Lateness Sort | `CASE lateness_bucket WHEN "on time" THEN 1 WHEN "late 1-3 days" THEN 2 WHEN "late 4-7 days" THEN 3 ELSE 4 END` |
| Distance Sort | `CASE distance_band WHEN "0-100 km" THEN 1 WHEN "100-500 km" THEN 2 WHEN "500-1,000 km" THEN 3 WHEN "1,000-2,000 km" THEN 4 WHEN "2,000+ km" THEN 5 ELSE 6 END` |

**Data source: `rpt_cohort_retention`**

| Field name | Formula |
|---|---|
| Retention % | `SUM(retained_customers) / SUM(cohort_size)` |
| Month Label | `CONCAT("M", CAST(months_since_first_order AS TEXT))` |

**Data source: `dim_customers`**

| Field name | Formula |
|---|---|
| Repeat Purchase Rate | `SUM(CASE WHEN is_repeat_customer THEN 1 ELSE 0 END) / SUM(CASE WHEN lifetime_orders >= 1 THEN 1 ELSE 0 END)` |

Blend `fct_orders` with `dim_customers` on `customer_unique_id` and with `dim_products` (via `fct_order_items`) only where a page needs those dimensions. On BigQuery, prefer a custom SQL data source over blends for anything joined.

---

## 5. Page layouts

Canvas: 1280 × 720 (16:9). Layout grid: 12 columns, 16 px gutters.
Every page: title and last-refresh text top-left; the global filter row directly under it; KPI cards; then charts.

### Page 1: Revenue

```
┌────────────────────────────────────────────────────────────────────┐
│ Revenue overview                               Data through Aug 2018│
│ [Date range] [Region] [State] [Category] [Payment method]           │
├──────────┬──────────┬──────────┬──────────┬──────────┬─────────────┤
│   GMV    │ Net Rev. │   AOV    │ Valid    │ Cancel.  │ GMV YoY %   │
│ R$15.7M  │ R$13.2M  │  R$160   │ Orders   │  Rate    │             │
├──────────┴──────────┴──────────┴──────────┴──────────┴─────────────┤
│ Line: GMV and Net Revenue by month (one axis, R$)          (8 cols) │ Bar: Payment share   │
│                                                                     │ by method (4 cols)   │
├─────────────────────────────────────────────────────────────────────┼──────────────────────┤
│ Bar: Top 10 categories by item revenue (6 cols) │ Table: State x GMV, orders, AOV (6 cols)  │
└────────────────────────────────────────────────────────────────────┘
```

| Visual | Fields | Notes |
|---|---|---|
| 6 KPI cards | GMV, Net Revenue, AOV, Valid Orders, Cancellation Rate, GMV YoY % | Card subtitle shows MoM % with arrow icon |
| Line chart | X `dim_date[month_start_date]`; Y `GMV`, `Net Revenue` | Single y-axis. Annotate Nov 2017 (Black Friday). Tooltip: Valid Orders, AOV |
| Horizontal bar | Y `fct_payments[payment_type]`; X `Payment Share %` | Data labels show % and R$. Tooltip: Avg Installments |
| Horizontal bar | Y `dim_products[product_category]` (Top N = 10 by GMV); X `Product Revenue` | Tooltip: Valid Orders, Avg Review Score |
| Table | `dim_customers[customer_state]`, GMV, Valid Orders, AOV, Freight % of GMV | Data bars on GMV |

### Page 2: Retention

```
┌────────────────────────────────────────────────────────────────────┐
│ Customer retention                                                  │
│ [Date range] [Region] [State]                                       │
├───────────┬───────────┬────────────┬──────────────┬───────────────┤
│ Customers │ Repeat    │ Repeat     │ Avg lifetime │ % orders from │
│  95.0k    │ customers │ rate 3.0%  │ GMV R$166    │ returning     │
├───────────┴───────────┴────────────┴──────────────┴───────────────┤
│ Matrix heatmap: cohort_month x months_since_first_order, Retention %│
│                                                         (12 cols)   │
├─────────────────────────────────────┬──────────────────────────────┤
│ Column: New vs returning orders by  │ Bar: customer_segment —       │
│ month (stacked, 2 series) (7 cols)  │ customers and share of GMV    │
│                                     │ (5 cols)                      │
└─────────────────────────────────────┴──────────────────────────────┘
```

| Visual | Fields | Notes |
|---|---|---|
| 5 KPI cards | Customers (1+ orders), Repeat Customers, Repeat Purchase Rate, Avg Lifetime GMV, % Orders from Returning Customers | |
| Matrix (heatmap) | Rows `rpt_cohort_retention[cohort_month]`; Columns `months_since_first_order` (filter 1-12); Values `Cohort Retention %` | Background colour: single-hue sequential scale (light to dark blue), not red-green. Add `cohort_size` as a row-header tooltip. Filter `is_in_reporting_window = TRUE` |
| Stacked column | X `dim_date[month_start_date]`; Y `New Customers`, `Returning Customer Orders` | Two colours only, legend on top |
| Bar | Y `dim_customers[customer_segment]`; X count of customers; tooltip share of GMV | Sort: one-time, repeat (2), loyal (3+) |

### Page 3: Delivery performance

```
┌────────────────────────────────────────────────────────────────────┐
│ Delivery performance                                                │
│ [Date range] [Region] [State] [Distance band] [Seller tier]         │
├──────────┬───────────┬────────────┬───────────┬───────────────────┤
│ On-time  │ Avg lead  │ Promise    │ Avg days  │ Negative review    │
│ rate 93% │ 12.6 days │ buffer 12d │ late 10.6 │ rate               │
├──────────┴───────────┴────────────┴───────────┴───────────────────┤
│ Line: On-Time Rate by month (6 cols) │ Line: Avg Lead Time by month (6 cols) │
├──────────────────────────────────────┼────────────────────────────────────────┤
│ Column: Avg Review by lateness_bucket│ Filled map: customer_state coloured by  │
│ (6 cols)                             │ On-Time Rate (6 cols)                   │
├──────────────────────────────────────┴────────────────────────────────────────┤
│ Table: distance_band x Delivered Orders, Avg Lead Time, On-Time Rate,          │
│ Avg Freight per Order, Avg Review Score (12 cols)                              │
└───────────────────────────────────────────────────────────────────────────────┘
```

| Visual | Fields | Notes |
|---|---|---|
| 5 KPI cards | On-Time Rate, Avg Lead Time, Promise Buffer, Avg Days Late (late orders), Negative Review Rate | |
| Line (x2) | X `dim_date[month_start_date]`; Y `On-Time Rate` / `Avg Lead Time (days)` | Two separate charts, never a dual axis. Add a constant line at the 93% target |
| Column | X `fct_deliveries[lateness_bucket]` (sorted with Lateness Sort); Y `Avg Review Score` | Tooltip: Delivered Orders, Negative Review Rate |
| Filled map | Location `customer_state` (set data category *State or Province*, country Brazil); Colour `On-Time Rate` | Sequential single-hue scale; tooltip: Delivered Orders, Avg Lead Time |
| Table | `distance_band` (sorted), Delivered Orders, Avg Lead Time, On-Time Rate, Avg Freight per Order, Avg Review Score | Shows the distance → speed → satisfaction chain |
| Scatter (optional drill page) | X `Avg Freight Share`; Y `Avg Review Score`; Details `shipping_lane`; Size `Delivered Orders` | Answers "does freight cost drive bad reviews?" (it barely does, r ≈ -0.03) |

---

## 6. Design rules

- One idea per chart, one y-axis per chart. Two measures with different units go in two charts.
- Brand colour for the main series; a second colour only to mark a contrast (e.g. late vs on time).
- Sequential single-hue scales for heatmaps and maps. No red-green scales.
- Every status colour comes with an icon or text label so it reads without colour.
- Show "Data through Aug 2018" on every page; months after that are incomplete.
- Default the date filter to the reporting window so partial months do not distort trends.
