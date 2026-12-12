/*
    Puts each person's valid orders in sequence (1st, 2nd, 3rd...).
    Customer identity = customer_unique_id, because Olist gives every order a
    new customer_id. Canceled and unavailable orders are not purchases, so they
    get no sequence number.
*/
with orders as (

    select
        o.order_id,
        o.purchased_at,
        o.order_status,
        c.customer_unique_id
    from {{ ref('stg_olist__orders') }} as o
    inner join {{ ref('stg_olist__customers') }} as c
        on o.customer_id = c.customer_id

)

select
    order_id,
    customer_unique_id,
    purchased_at,
    row_number() over (
        partition by customer_unique_id order by purchased_at, order_id
    )                                                   as customer_order_number,
    min(purchased_at) over (partition by customer_unique_id)
                                                        as customer_first_order_at
from orders
where order_status not in {{ invalid_statuses_sql() }}
