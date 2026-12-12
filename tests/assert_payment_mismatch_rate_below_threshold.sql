-- Business rule: payments should match items + freight for at least 99% of
-- orders that have items. A few mismatches are normal (interest on
-- installments, vouchers); a jump above 1% means a broken load or join.
with stats as (
    select
        sum(case when has_payment_mismatch then 1 else 0 end) * 1.0
            / count(*) as mismatch_rate
    from {{ ref('fct_orders') }}
    where item_count > 0
)
select mismatch_rate
from stats
where mismatch_rate > 0.01
