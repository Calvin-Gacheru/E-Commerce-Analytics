{% docs __overview__ %}
# Olist Analytics: dbt project

End-to-end analytics engineering project on the **Brazilian E-Commerce Public
Dataset by Olist** (~100k orders, Sep 2016 to Oct 2018).

**Layers**

| Layer | Schema | Materialization | Purpose |
|---|---|---|---|
| raw | `raw` | tables (loaded by `scripts/load_raw.py`) | Source CSVs, all text |
| staging | `staging` | views | Rename, cast, clean, dedupe; 1:1 with sources |
| intermediate | (ephemeral) | CTEs | Reusable order-level rollups |
| core marts | `core` | tables | Star schema: facts and dimensions |
| reporting marts | `reporting` | tables | KPI tables wired to BI dashboards |

Start with `fct_orders`: it is the centre of the star schema.
{% enddocs %}

{% docs fct_orders %}
One row per order. The central fact table of the star schema.

Joins to `dim_customers` (customer_unique_id), `dim_sellers`
(primary_seller_id) and `dim_date` (order_date). Carries revenue, payment,
delivery and review measures so most dashboard questions need only this
table plus dimensions.
{% enddocs %}

{% docs valid_order %}
**Valid order**: an order whose status is NOT in the project variable
`invalid_order_statuses` (default: `canceled`, `unavailable`). Only valid
orders count toward GMV, AOV, customer counts and retention.
{% enddocs %}

{% docs gmv %}
**GMV (Gross Merchandise Value)**: item price + freight billed to the
customer, summed over **valid orders** (status not canceled/unavailable),
in BRL. Includes orders still in transit.
`GMV = SUM(item_price + freight_value) WHERE is_valid_order`
{% enddocs %}

{% docs net_revenue %}
**Net revenue**: merchandise value (item price, **excluding freight**) of
orders that were actually **delivered**. Removes canceled, unavailable and
undelivered orders and the freight pass-through.
`Net revenue = SUM(item_price) WHERE is_delivered`
Olist's commission (take rate) is not in the dataset, so this is seller-side
merchandise revenue, not Olist's own income.
{% enddocs %}

{% docs aov %}
**AOV (Average Order Value)**: `GMV / count of valid orders`, in BRL.
{% enddocs %}

{% docs repeat_customer %}
**Repeat customer**: a person (customer_unique_id) with **2 or more valid
orders**. **Repeat purchase rate** = repeat customers / customers with at
least 1 valid order.
{% enddocs %}

{% docs cohort_retention %}
**Cohort retention rate**: share of a cohort (people whose first valid order
was in `cohort_month`) who placed at least one valid order exactly
`months_since_first_order` calendar months later. Month 0 = 100% by
definition.
{% enddocs %}

{% docs delivery_lead_time %}
**Delivery lead time (days)**: fractional days from `purchased_at` to
`delivered_to_customer_at`, delivered orders only.
{% enddocs %}

{% docs on_time %}
**On time**: delivered on or before the promised date
(`date(delivered_to_customer_at) <= estimated_delivery_date`). NULL for
orders not delivered. **On-time rate** = on-time orders / delivered orders.
{% enddocs %}

{% docs reporting_window %}
True when the date falls between the project variables
`reporting_window_start` and `reporting_window_end` (default 2017-01-01 to
2018-08-31). Olist data is very thin before and after this window; filter on
this flag for trend charts.
{% enddocs %}
