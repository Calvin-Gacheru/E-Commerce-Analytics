-- Ad-hoc analysis (compiled by dbt, not materialized): seller scorecard.
-- Run with:  dbt compile --profiles-dir . -s seller_scorecard
-- then paste target/compiled/.../seller_scorecard.sql into DuckDB.
select
    seller_tier,
    count(*)                                  as sellers,
    sum(lifetime_item_revenue)                as item_revenue,
    avg(on_time_delivery_rate)                as avg_on_time_rate,
    avg(avg_review_score)                     as avg_review_score
from {{ ref('dim_sellers') }}
group by seller_tier
order by seller_tier
