# Running the project on BigQuery

The project runs on DuckDB by default. Every model is written to compile on
BigQuery as well, so moving to the cloud is a configuration change, not a
rewrite.

## Steps

```bash
# 1. Install the adapter and authenticate
pip install dbt-bigquery google-cloud-bigquery
gcloud auth application-default login
export GCP_PROJECT=your-project-id
export BQ_LOCATION=US            # or EU, africa-south1, etc.

# 2. Load the raw CSVs into dataset `raw` (all STRING + _loaded_at)
python scripts/load_raw_bigquery.py --raw-dir data/raw

# 3. Build and test
dbt build --target bigquery --profiles-dir .

# 4. (optional) docs
dbt docs generate --target bigquery --profiles-dir .
```

The `bigquery` target is already defined in `profiles.yml`. Models land in
datasets `seeds`, `staging`, `core` and `reporting` in your project (see
`macros/generate_schema_name.sql`).

## What already handles the differences

| Concern | DuckDB | BigQuery | Where it is handled |
|---|---|---|---|
| Date spine | `generate_series` | `generate_date_array` | `macros/date_series.sql` (adapter dispatch) |
| ISO day of week | `extract(isodow ...)` | `extract(dayofweek ...)` re-based | `iso_day_of_week` in `macros/olist_helpers.sql` |
| Date differences | `date_diff` | `timestamp_diff` / `date_diff` | dbt built-in `dbt.datediff` |
| Truncation | `date_trunc('month', x)` | `date_trunc(x, month)` | dbt built-in `dbt.date_trunc` |
| Types | `varchar`, `double` | `string`, `float64` | `dbt.type_string()`, `dbt.type_float()` etc. |
| `QUALIFY` | allowed alone | needs WHERE/GROUP BY/HAVING | every QUALIFY has `where true` |
| Radians in haversine | `radians()` exists | no `RADIANS()` | constant `0.0174532925...` in `haversine_km` |
| Median | `median()` | `approx_quantiles` | avoided in models (geolocation uses AVG) |
| Arg-max | `max_by` | `max_by` | both support it |
| Seed column types | `string` alias | `string` | `dbt_project.yml` |

## Production recommendations on BigQuery

- **Partition and cluster the big facts.** Add to `fct_orders`, `fct_order_items` and `fct_deliveries`:

  ```sql
  {{ config(
      partition_by={'field': 'order_date', 'data_type': 'date', 'granularity': 'month'},
      cluster_by=['customer_state', 'order_status']
  ) }}
  ```

- **Incremental facts.** With daily loads, switch `fct_orders` to
  `materialized='incremental'`, `unique_key='order_id'`,
  `incremental_strategy='merge'`, and filter staging on
  `purchased_at >= (select max(purchased_at) - interval 30 day from {{ this }})`
  to catch late status changes.
- **Separate environments.** Use a `dev` dataset per developer and a `prod`
  target run by CI (GitHub Actions or dbt Cloud) on merge to `main`.
- **Cost control.** Set `maximum_bytes_billed` in the profile and keep
  staging as views; only marts are tables.
- **Looker Studio.** Connect the `reporting` dataset with the native
  BigQuery connector; use the formulas in `bi/dashboard_blueprint.md`.
