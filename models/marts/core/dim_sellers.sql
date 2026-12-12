-- dim_sellers: one row per seller with location and lifetime performance.
with sellers as (

    select * from {{ ref('stg_olist__sellers') }}

),

performance as (

    select
        seller_id,
        min(purchased_at)                                   as first_sale_at,
        max(purchased_at)                                   as last_sale_at,
        count(distinct order_id)                            as lifetime_orders,
        count(*)                                            as lifetime_items_sold,
        sum(item_price)                                     as lifetime_item_revenue,
        avg(review_score)                                   as avg_review_score,
        avg(case when is_on_time then 1.0 when is_on_time = false then 0.0 end)
                                                            as on_time_delivery_rate
    from {{ ref('fct_order_items') }}
    where is_valid_order
    group by seller_id

)

select
    s.seller_id,
    s.seller_zip_code_prefix,
    s.seller_city,
    s.seller_state,
    st.state_name                                           as seller_state_name,
    st.region                                               as seller_region,
    g.latitude                                              as seller_latitude,
    g.longitude                                             as seller_longitude,
    p.first_sale_at,
    p.last_sale_at,
    coalesce(p.lifetime_orders, 0)                          as lifetime_orders,
    coalesce(p.lifetime_items_sold, 0)                      as lifetime_items_sold,
    coalesce(p.lifetime_item_revenue, 0)                    as lifetime_item_revenue,
    p.avg_review_score,
    p.on_time_delivery_rate,
    case
        when coalesce(p.lifetime_item_revenue, 0) >= 50000 then 'A: 50k+ BRL'
        when coalesce(p.lifetime_item_revenue, 0) >= 10000 then 'B: 10k-50k BRL'
        when coalesce(p.lifetime_item_revenue, 0) >= 1000  then 'C: 1k-10k BRL'
        when coalesce(p.lifetime_item_revenue, 0) > 0      then 'D: under 1k BRL'
        else 'E: no sales'
    end                                                     as seller_tier
from sellers as s
left join performance as p                      on s.seller_id = p.seller_id
left join {{ ref('brazil_states') }} as st      on s.seller_state = st.state_code
left join {{ ref('stg_olist__geolocation') }} as g
    on s.seller_zip_code_prefix = g.zip_code_prefix
