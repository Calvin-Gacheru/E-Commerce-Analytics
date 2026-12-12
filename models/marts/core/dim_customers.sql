/*
    dim_customers: one row per PERSON (customer_unique_id), not per
    customer_id. Location comes from the person's most recent order.
    Lifetime metrics count valid orders only.
*/
with customer_orders as (

    select
        c.customer_unique_id,
        c.customer_zip_code_prefix,
        c.customer_city,
        c.customer_state,
        o.purchased_at
    from {{ ref('stg_olist__customers') }} as c
    inner join {{ ref('stg_olist__orders') }} as o
        on c.customer_id = o.customer_id

),

latest_location as (

    select
        customer_unique_id,
        customer_zip_code_prefix,
        customer_city,
        customer_state
    from customer_orders
    where true  -- BigQuery requires WHERE/GROUP BY/HAVING alongside QUALIFY
    qualify row_number() over (
        partition by customer_unique_id order by purchased_at desc
    ) = 1

),

lifetime as (

    select
        customer_unique_id,
        min(purchased_at)                                   as first_order_at,
        max(purchased_at)                                   as last_order_at,
        count(*)                                            as lifetime_orders,
        sum(gmv)                                            as lifetime_gmv,
        sum(net_revenue)                                    as lifetime_net_revenue,
        avg(review_score)                                   as avg_review_score
    from {{ ref('fct_orders') }}
    where is_valid_order
    group by customer_unique_id

),

states as (

    select * from {{ ref('brazil_states') }}

),

geo as (

    select * from {{ ref('stg_olist__geolocation') }}

)

select
    l.customer_unique_id,
    l.customer_zip_code_prefix,
    l.customer_city,
    l.customer_state,
    s.state_name                                                as customer_state_name,
    s.region                                                    as customer_region,
    g.latitude                                                  as customer_latitude,
    g.longitude                                                 as customer_longitude,

    lt.first_order_at,
    lt.last_order_at,
    cast({{ dbt.date_trunc('month', 'lt.first_order_at') }} as date)
                                                                as cohort_month,
    coalesce(lt.lifetime_orders, 0)                             as lifetime_orders,
    coalesce(lt.lifetime_gmv, 0)                                as lifetime_gmv,
    coalesce(lt.lifetime_net_revenue, 0)                        as lifetime_net_revenue,
    lt.avg_review_score,
    case when lt.lifetime_orders > 0
        then lt.lifetime_gmv / lt.lifetime_orders
    end                                                         as avg_order_value,
    coalesce(lt.lifetime_orders, 0) >= 2                        as is_repeat_customer,
    case
        when lt.lifetime_orders > 1
        then {{ dbt.datediff('lt.first_order_at', 'lt.last_order_at', 'day') }}
    end                                                         as customer_lifespan_days,
    case
        when lt.lifetime_orders is null then 'no valid orders'
        when lt.lifetime_orders = 1     then 'one-time'
        when lt.lifetime_orders = 2     then 'repeat (2)'
        else 'loyal (3+)'
    end                                                         as customer_segment

from latest_location as l
left join lifetime as lt on l.customer_unique_id = lt.customer_unique_id
left join states   as s  on l.customer_state = s.state_code
left join geo      as g  on l.customer_zip_code_prefix = g.zip_code_prefix
