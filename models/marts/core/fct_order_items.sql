/*
    fct_order_items: one row per order line. Use for product, category and
    seller analysis, and for seller-to-customer shipping distance.
*/
with items as (

    select * from {{ ref('stg_olist__order_items') }}

),

orders as (

    select
        order_id,
        customer_unique_id,
        order_date,
        order_month,
        order_status,
        is_valid_order,
        is_delivered,
        is_on_time,
        delivery_lead_time_days,
        review_score,
        purchased_at,
        is_in_reporting_window,
        customer_state,
        customer_zip_code_prefix
    from {{ ref('fct_orders') }}

),

geo as (

    select zip_code_prefix, latitude, longitude
    from {{ ref('stg_olist__geolocation') }}

),

sellers as (

    select seller_id, seller_state, seller_zip_code_prefix
    from {{ ref('stg_olist__sellers') }}

)

select
    i.order_item_id,
    i.order_id,
    i.order_item_number,
    i.product_id,
    i.seller_id,
    o.customer_unique_id,
    o.order_date,
    o.order_month,
    o.purchased_at,
    o.order_status,
    o.is_valid_order,
    o.is_delivered,
    o.is_on_time,
    o.delivery_lead_time_days,
    o.review_score,
    o.is_in_reporting_window,

    i.item_price,
    i.freight_value,
    i.item_price + i.freight_value                              as item_gross_value,
    case when i.item_price > 0 then i.freight_value / i.item_price end
                                                                as freight_to_price_ratio,

    s.seller_state,
    o.customer_state,
    s.seller_state = o.customer_state                           as is_same_state_shipment,
    case
        when sg.latitude is not null and cg.latitude is not null then
            {{ haversine_km('sg.latitude', 'sg.longitude', 'cg.latitude', 'cg.longitude') }}
    end                                                         as shipping_distance_km

from items as i
inner join orders   as o  on i.order_id = o.order_id
left join sellers   as s  on i.seller_id = s.seller_id
left join geo       as sg on s.seller_zip_code_prefix = sg.zip_code_prefix
left join geo       as cg on o.customer_zip_code_prefix = cg.zip_code_prefix
