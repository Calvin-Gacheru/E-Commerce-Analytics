-- Sanity bound on a headline KPI. Olist's repeat purchase rate is ~3%.
-- Anything outside 1-10% almost certainly means customer identity broke
-- (e.g. someone counted customer_id instead of customer_unique_id).
with r as (
    select avg(case when is_repeat_customer then 1.0 else 0.0 end) as repeat_rate
    from {{ ref('dim_customers') }}
    where lifetime_orders > 0
)
select repeat_rate from r
where repeat_rate not between 0.01 and 0.10
