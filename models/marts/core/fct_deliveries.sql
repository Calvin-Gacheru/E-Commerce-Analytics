/*
    fct_deliveries: one row per DELIVERED order, enriched with the shipping
    lane (primary seller state -> customer state), distance and freight.
    This is the table behind the delivery-performance dashboard page.
*/
with delivered as (

    select *
    from {{ ref('fct_orders') }}
    where is_delivered

),

lane as (

    -- Distance from the order's primary seller (item 1) to the customer.
    select order_id, shipping_distance_km, seller_state
    from {{ ref('fct_order_items') }}
    where order_item_number = 1

)

select
    d.order_id,
    d.customer_unique_id,
    d.primary_seller_id                                         as seller_id,
    d.order_date,
    d.order_month,
    d.customer_state,
    st.region                                                   as customer_region,
    l.seller_state,
    l.seller_state || ' > ' || d.customer_state                 as shipping_lane,
    l.seller_state = d.customer_state                           as is_same_state_shipment,
    l.shipping_distance_km,
    case
        when l.shipping_distance_km is null  then 'unknown'
        when l.shipping_distance_km <  100   then '0-100 km'
        when l.shipping_distance_km <  500   then '100-500 km'
        when l.shipping_distance_km < 1000   then '500-1,000 km'
        when l.shipping_distance_km < 2000   then '1,000-2,000 km'
        else '2,000+ km'
    end                                                         as distance_band,

    d.purchased_at,
    d.approved_at,
    d.delivered_to_carrier_at,
    d.delivered_to_customer_at,
    d.estimated_delivery_date,

    d.delivery_lead_time_days,
    d.approval_time_days,
    d.seller_handling_days,
    d.carrier_transit_days,
    d.promised_lead_time_days,
    d.is_on_time,
    d.days_late,
    case
        when d.is_on_time       then 'on time'
        when d.days_late <= 3   then 'late 1-3 days'
        when d.days_late <= 7   then 'late 4-7 days'
        else 'late 8+ days'
    end                                                         as lateness_bucket,

    d.item_count,
    d.items_subtotal,
    d.freight_total,
    d.freight_share_of_order,
    d.review_score,
    d.review_score <= 2                                         as is_negative_review,
    d.is_in_reporting_window

from delivered as d
left join lane as l                     on d.order_id = l.order_id
left join {{ ref('brazil_states') }} as st on d.customer_state = st.state_code
