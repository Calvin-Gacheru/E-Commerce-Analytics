# Olist E-Commerce Analytics: dbt + DuckDB

An end-to-end analytics engineering project on the
[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)
(~100k orders, ~R$ 16M GMV, Sep 2016 to Oct 2018). Raw CSVs become a tested,
documented star schema and KPI marts, which feed a three-page executive dashboard.

**Stack:** DuckDB (local warehouse) · dbt Core (transformation, tests, docs) ·
Python (ingestion, export) · Jupyter (walkthrough) · Power BI / Looker Studio (BI).
Every model is written to run unchanged on **BigQuery** (see [`docs/bigquery.md`](docs/bigquery.md)).

---

## Headline results

| Area | KPI | Value |
|---|---|---|
| Revenue | GMV (valid orders) | **R$ 15.74M** |
| Revenue | Net revenue (delivered, excl. freight) | **R$ 13.22M** |
| Revenue | Average order value | **R$ 160** |
| Revenue | Credit card share of amount paid | **78.5%** (67% paid in installments) |
| Retention | Repeat purchase rate | **3.0%** |
| Retention | Avg month-1 cohort retention | **< 0.5%** |
| Delivery | On-time delivery rate | **93%** |
| Delivery | Avg lead time vs avg promise | **12.6 days vs 24.4 days** |
| Delivery | Avg review: on time vs 8+ days late | **4.29 vs 1.70** |

**The story in three lines:** Olist grew GMV about 8x in 2017 but almost never
brings a customer back. Deliveries usually beat a heavily padded promise,
yet the 7% that arrive late drive most of the bad reviews. Slow delivery
hurts satisfaction (r = -0.33) far more than freight cost does (r = -0.09).

Full analysis with charts: [`notebooks/olist_analytics_walkthrough.ipynb`](notebooks/olist_analytics_walkthrough.ipynb)
(committed with outputs, so it renders on GitHub without running anything).

---

## Architecture

```mermaid
flowchart LR
    A[9 Olist CSVs<br/>data/raw] -->|scripts/load_raw.py<br/>all text + _loaded_at| B[(DuckDB<br/>schema raw)]
    S[seeds<br/>brazil_states<br/>category overrides] --> C
    B --> C[staging<br/>8 views<br/>clean · cast · dedupe]
    C --> I[intermediate<br/>4 ephemeral models<br/>order-level rollups]
    I --> D[core marts<br/>4 facts · 4 dims<br/>star schema]
    C --> D
    D --> E[reporting marts<br/>revenue · cohorts · delivery]
    D --> F[Power BI /<br/>Looker Studio]
    E --> F
    D -.->|export_marts.py| G[Parquet / CSV]
    G -.-> F
```

| Layer | Location | Materialization | Responsibility |
|---|---|---|---|
| **raw** | `raw.*` | tables (Python loader) | Source CSVs landed as text, untouched, with a load timestamp |
| **staging** | `staging.stg_olist__*` | views | 1:1 with sources: rename, cast types, clean strings, fix typos, deduplicate |
| **intermediate** | `models/intermediate/` | ephemeral (CTEs) | Reusable business logic: items, payments and reviews rolled up per order; customer order sequence |
| **core marts** | `core.fct_*`, `core.dim_*` | tables | Kimball star schema; one row per business entity or event |
| **reporting marts** | `reporting.rpt_*` | tables | Pre-aggregated KPI tables shaped for dashboards, storing numerators and denominators |

---

## Quick start

**Requirements:** Python 3.10+, about 1 GB free disk. No database server needed.

```bash
# 1. Get the data (Kaggle CLI), or unzip the Kaggle download into data/raw/
bash scripts/get_data.sh

# 2. Everything else: venv, install, load, dbt build + tests, docs, exports
./setup.sh

# 3. Explore
source .venv/bin/activate
dbt docs serve --profiles-dir .                       # docs site + lineage graph
jupyter lab notebooks/olist_analytics_walkthrough.ipynb
```

Manual equivalent:

```bash
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
python scripts/load_raw.py                   # CSV -> warehouse/olist.duckdb (raw)
dbt build --profiles-dir .                   # seeds + models + 179 tests
dbt docs generate --profiles-dir .
python scripts/export_marts.py               # -> data/exports/*.parquet, *.csv
```

On Windows without bash, run the manual steps in PowerShell
(`.venv\Scripts\activate` instead of `source`).

A full build takes about 15 seconds on a laptop.

---

## Project structure

```
E-Commerce-Analytics/
├── README.md
├── setup.sh                         # one-command setup + full pipeline
├── requirements.txt
├── dbt_project.yml                  # layers, materializations, business-rule vars
├── profiles.yml                     # dev (DuckDB) and bigquery targets
├── data/
│   └── raw/                         # put the 9 Kaggle CSVs here
├── scripts/
│   ├── get_data.sh                  # Kaggle download
│   ├── load_raw.py                  # CSV -> DuckDB raw schema
│   ├── load_raw_bigquery.py         # CSV -> BigQuery raw dataset
│   └── export_marts.py              # marts -> Parquet/CSV for BI
├── seeds/
│   ├── brazil_states.csv            # state -> name, IBGE region
│   ├── category_translation_overrides.csv
│   └── _seeds.yml
├── macros/
│   ├── generate_schema_name.sql     # clean schema names (core, reporting)
│   ├── olist_helpers.sql            # casting, day maths, haversine, status list
│   └── date_series.sql              # adapter-dispatched date spine
├── models/
│   ├── docs.md                      # metric definitions (doc blocks)
│   ├── staging/olist/
│   │   ├── _olist__sources.yml
│   │   ├── _olist__models.yml
│   │   └── stg_olist__{orders,customers,order_items,order_payments,
│   │                   order_reviews,products,sellers,geolocation}.sql
│   ├── intermediate/
│   │   ├── _intermediate__models.yml
│   │   ├── int_order_items_aggregated.sql
│   │   ├── int_order_payments_pivoted.sql
│   │   ├── int_order_reviews_latest.sql
│   │   └── int_customer_order_sequence.sql
│   └── marts/
│       ├── exposures.yml            # dashboard registered in the lineage graph
│       ├── core/
│       │   ├── _core__models.yml
│       │   ├── fct_orders.sql  fct_order_items.sql
│       │   ├── fct_payments.sql  fct_deliveries.sql
│       │   └── dim_customers.sql  dim_sellers.sql  dim_products.sql  dim_date.sql
│       └── reporting/
│           ├── _reporting__models.yml
│           ├── rpt_revenue_monthly.sql
│           ├── rpt_cohort_retention.sql
│           └── rpt_delivery_performance_monthly.sql
├── tests/
│   ├── generic/                     # reusable custom tests
│   │   ├── test_non_negative.sql
│   │   ├── test_not_before.sql
│   │   ├── test_value_between.sql
│   │   ├── test_unique_combination_of_columns.sql
│   │   └── test_row_count_matches.sql
│   └── assert_*.sql                 # 6 singular business-rule tests
├── analyses/
│   └── seller_scorecard.sql
├── bi/
│   └── dashboard_blueprint.md       # pages, visuals, DAX, Looker Studio fields
├── docs/
│   └── bigquery.md                  # moving the project to BigQuery
└── notebooks/
    └── olist_analytics_walkthrough.ipynb
```

---

## Data model

```mermaid
erDiagram
    dim_customers ||--o{ fct_orders : "customer_unique_id"
    dim_sellers   ||--o{ fct_orders : "primary_seller_id"
    dim_date      ||--o{ fct_orders : "order_date"
    fct_orders    ||--o{ fct_order_items : "order_id"
    fct_orders    ||--o{ fct_payments : "order_id"
    fct_orders    ||--o| fct_deliveries : "order_id"
    dim_products  ||--o{ fct_order_items : "product_id"
    dim_sellers   ||--o{ fct_order_items : "seller_id"
```

| Model | Grain | Rows | Purpose |
|---|---|---:|---|
| `fct_orders` | order | 99,441 | Central fact: value, payments, delivery timings, review, customer sequence |
| `fct_order_items` | order line | 112,650 | Product, category and seller analysis; seller-to-customer distance |
| `fct_payments` | payment instrument | 103,886 | Payment mix and installments |
| `fct_deliveries` | delivered order | 96,470 | Lead-time breakdown, lateness, shipping lane and distance band |
| `dim_customers` | **person** (`customer_unique_id`) | 96,096 | Location, cohort, lifetime value, segment |
| `dim_sellers` | seller | 3,095 | Location, lifetime sales, on-time rate, revenue tier |
| `dim_products` | product | 32,951 | English category, size and weight band |
| `dim_date` | day | 852 | Calendar attributes and reporting-window flag |
| `rpt_revenue_monthly` | month | 25 | Revenue page |
| `rpt_cohort_retention` | cohort × month offset | 268 | Retention heatmap |
| `rpt_delivery_performance_monthly` | month × customer state | 556 | Delivery page |

### Key modelling decisions

1. **Customer identity = `customer_unique_id`.** Olist issues a new `customer_id`
   for every order. Counting `customer_id` would show a repeat rate of exactly
   0%. `dim_customers` is keyed on the person; `fct_orders` keeps both keys.
2. **One definition of a valid order.** `invalid_order_statuses` in
   `dbt_project.yml` (canceled, unavailable) drives GMV, AOV, customer counts
   and retention everywhere through one macro.
3. **Ship-to address comes from the order, not the customer's latest address**,
   so delivery distance and state performance reflect where each parcel went.
4. **Reviews are deduplicated in two steps.** Staging keeps the (review_id,
   order_id) grain because one survey can cover several orders.
   `int_order_reviews_latest` then keeps the most recent answer per order.
5. **Reporting marts store sums and counts, not just ratios**, so Power BI and
   Looker Studio can roll months up to quarters, or states to regions,
   without averaging averages.
6. **Reporting window flag.** Data before Jan 2017 and after Aug 2018 is too
   thin for trends, so every mart carries `is_in_reporting_window`. Cohort
   grids stop at the window end so the last cohorts don't show a fake drop to 0%.
7. **No external packages.** Custom generic tests replace `dbt_utils`, so
   `dbt deps` is never needed and the project builds offline.

---

## KPI definitions

Defined once in [`models/docs.md`](models/docs.md) and shown on every column in the dbt docs site.

| KPI | Definition | Source |
|---|---|---|
| **GMV** | Σ (item price + freight) on valid orders | `fct_orders.gmv` |
| **Net revenue** | Σ item price on **delivered** orders (excludes freight, canceled and undelivered orders) | `fct_orders.net_revenue` |
| **AOV** | GMV ÷ valid orders | `rpt_revenue_monthly.avg_order_value` |
| **Payment mix** | Amount paid by method ÷ total paid | `fct_payments`, `rpt_revenue_monthly.paid_*` |
| **Cancellation rate** | canceled orders ÷ orders placed | `rpt_revenue_monthly` |
| **Repeat purchase rate** | people with ≥ 2 valid orders ÷ people with ≥ 1 | `dim_customers.is_repeat_customer` |
| **Cohort retention (month N)** | share of a first-purchase cohort ordering again exactly N months later | `rpt_cohort_retention.retention_rate` |
| **Customer lifetime value** | Σ GMV per person over the dataset | `dim_customers.lifetime_gmv` |
| **Delivery lead time** | purchase → delivery, fractional days | `fct_deliveries.delivery_lead_time_days` |
| **On-time rate** | delivered on/before promised date ÷ delivered orders | `fct_deliveries.is_on_time` |
| **Promise buffer** | avg promised lead time − avg actual lead time | dashboard measure |
| **Freight share** | freight ÷ (items + freight) per order | `fct_orders.freight_share_of_order` |

Olist's commission is not in the dataset, so "net revenue" here means
merchandise revenue on the seller side, not Olist's own income.

---

## Testing strategy

`dbt build` runs **179 tests**. A failure stops every model downstream of it.

| Kind | Count | Examples |
|---|---:|---|
| `not_null` | 80 | keys, measures, required attributes |
| `unique` | 23 | primary keys on every staging model, fact and dimension |
| `relationships` | 17 | items → orders, items → products/sellers, facts → dims, states → seed |
| `accepted_values` | 11 | order status, payment type, review score 1-5, buckets and segments |
| Custom generic | 42 | `non_negative` (22), `value_between` (11), `unique_combination_of_columns` (5, grain), `not_before` (3, chronology), `row_count_matches` (1, fan-out guard) |
| Singular business rules | 6 | GMV identical across core and reporting marts; items reconcile to order subtotal; payment mismatch < 1% of orders; cohort month 0 = 100%; repeat rate within a plausible 1-10%; delivered orders have a delivery date |

Source tables also carry key tests (included in the counts above).

**Severity is used deliberately.** Two tests are set to `warn` because they
document known defects in the source data rather than bugs in this project:

| Source issue | Rows | Handling |
|---|---:|---|
| Carrier handover timestamp before purchase | 166 | `not_before` warn; excluded from seller handling time |
| Status `delivered` with no delivery date | 8 | singular test warns above 0 and **errors above 50** |

Other source issues the staging layer fixes: duplicate review IDs (814),
re-reviewed orders (547), 2 untranslated categories (seeded), zero-installment
card payments, the `lenght` column typo, and about 1M geolocation rows
collapsed to one in-Brazil centroid per zip.

---

## BI layer

[`bi/dashboard_blueprint.md`](bi/dashboard_blueprint.md) covers:

- the Power BI star-schema relationships and date table setup
- about 50 **DAX measures** (revenue, retention, delivery) and matching **Looker Studio calculated fields**
- three page layouts (Revenue, Retention, Delivery) with every visual's fields, sort order, tooltips and filters
- connection options: Parquet/CSV export (fastest), DuckDB ODBC, or BigQuery (production)

`marts/exposures.yml` registers the dashboard in dbt, so it appears in the
lineage graph and `dbt ls --select +exposure:olist_executive_dashboard`
lists every model it depends on.

---

## Running on BigQuery

```bash
pip install dbt-bigquery google-cloud-bigquery
gcloud auth application-default login && export GCP_PROJECT=your-project
python scripts/load_raw_bigquery.py
dbt build --target bigquery --profiles-dir .
```

Warehouse-specific SQL (date spines, day of week, QUALIFY rules, type names)
goes through cross-database macros or adapter dispatch. See
[`docs/bigquery.md`](docs/bigquery.md) for the full compatibility table and
production advice (partitioning, clustering, incremental facts, CI).

---

## Useful commands

```bash
dbt build --profiles-dir .                          # everything
dbt build --profiles-dir . -s staging               # one layer
dbt build --profiles-dir . -s +fct_deliveries       # a model and its parents
dbt test  --profiles-dir . -s fct_orders            # tests for one model
dbt ls    --profiles-dir . -s +exposure:olist_executive_dashboard
dbt docs generate --profiles-dir . && dbt docs serve --profiles-dir .
```

---

## Possible extensions

- Incremental `fct_orders` with a merge strategy and a 30-day lookback for status changes
- Snapshot (SCD2) of order status to track lifecycle history
- dbt Semantic Layer / MetricFlow definitions for GMV, AOV and on-time rate
- CI with GitHub Actions: `dbt build --select state:modified+` on every pull request
- RFM segmentation and BG/NBD lifetime-value model on top of `dim_customers`

---

## Data and licence

Data: Olist, *Brazilian E-Commerce Public Dataset by Olist*, Kaggle,
licensed **CC BY-NC-SA 4.0**. Raw data is not committed to this repository;
download it with `scripts/get_data.sh`.
