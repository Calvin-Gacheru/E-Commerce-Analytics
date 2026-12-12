/*
    rpt_delivery_performance_monthly: one row per (order month, customer state).
    Delivered orders only. Keeps numerators and denominators so any
    roll-up (national, regional, quarterly) is mathematically correct.
*/
select
    order_month,
    customer_state,
    customer_region,
    max(case when is_in_reporting_window then 1 else 0 end) = 1     as is_in_reporting_window,

    count(*)                                                        as delivered_orders,
    sum(case when is_on_time then 1 else 0 end)                     as on_time_orders,
    sum(case when not is_on_time then 1 else 0 end)                 as late_orders,
    sum(delivery_lead_time_days)                                    as sum_lead_time_days,
    sum(promised_lead_time_days)                                    as sum_promised_lead_time_days,
    sum(days_late)                                                  as sum_days_late,
    sum(freight_total)                                              as freight_total,
    sum(items_subtotal)                                             as items_subtotal,
    sum(case when review_score is not null then 1 else 0 end)       as reviewed_orders,
    sum(review_score)                                               as sum_review_score,
    sum(case when is_negative_review then 1 else 0 end)             as negative_reviews,

    -- Convenience ratios (correct at this grain only; re-derive from sums in BI).
    avg(delivery_lead_time_days)                                    as avg_lead_time_days,
    avg(case when is_on_time then 1.0 else 0.0 end)                 as on_time_rate,
    avg(review_score)                                               as avg_review_score
from {{ ref('fct_deliveries') }}
group by order_month, customer_state, customer_region
