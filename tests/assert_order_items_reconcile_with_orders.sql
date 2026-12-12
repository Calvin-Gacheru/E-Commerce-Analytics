-- Item-level revenue must add up to the order-level subtotal for every order.
-- Guards against fan-out between fct_order_items and fct_orders.
with items as (
    select order_id, sum(item_price) as items_total
    from {{ ref('fct_order_items') }}
    group by order_id
)
select o.order_id, o.items_subtotal, i.items_total
from {{ ref('fct_orders') }} as o
inner join items as i on o.order_id = i.order_id
where abs(o.items_subtotal - i.items_total) > 0.01
