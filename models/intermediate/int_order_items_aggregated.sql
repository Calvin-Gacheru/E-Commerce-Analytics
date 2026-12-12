-- One row per order: what was bought, from how many sellers, and its value.
select
    order_id,
    count(*)                                    as item_count,
    count(distinct product_id)                  as distinct_product_count,
    count(distinct seller_id)                   as seller_count,
    -- The seller of item 1 is treated as the order's primary seller.
    min(case when order_item_number = 1 then seller_id end)
                                                as primary_seller_id,
    sum(item_price)                             as items_subtotal,
    sum(freight_value)                          as freight_total,
    sum(item_price + freight_value)             as order_gross_value
from {{ ref('stg_olist__order_items') }}
group by order_id
