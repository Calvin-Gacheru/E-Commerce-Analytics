-- Known source issue: a handful of orders are marked 'delivered' with no
-- delivery timestamp. They are excluded from delivery KPIs (is_delivered =
-- false). Warn so the count stays visible; error if it ever grows past 50.
{{ config(severity='error', warn_if='>0', error_if='>50') }}

select order_id, order_status, delivered_to_customer_at
from {{ ref('stg_olist__orders') }}
where order_status = 'delivered'
  and delivered_to_customer_at is null
