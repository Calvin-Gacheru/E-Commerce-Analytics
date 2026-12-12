/*
    fct_orders: one row per order. The central fact table.

    Holds order value (GMV, net revenue), payments, delivery performance and
    customer satisfaction, so most dashboard questions need only this table
    plus dimensions. Metric definitions live in models/docs.md.
*/
with orders as (

    select * from {{ ref('stg_olist__orders') }}

),

customers as (

    select * from {{ ref('stg_olist__customers') }}

),

items as (

    select * from {{ ref('int_order_items_aggregated') }}

),

payments as (

    select * from {{ ref('int_order_payments_pivoted') }}

),

reviews as (

    select * from {{ ref('int_order_reviews_latest') }}

),

sequence as (

    select * from {{ ref('int_customer_order_sequence') }}

),

joined as (

    select
        -- keys
        o.order_id,
        o.customer_id,
        c.customer_unique_id,
        i.primary_seller_id,
        -- ship-to address of THIS order (Olist stores an address per order)
        c.customer_zip_code_prefix,
        c.customer_city,
        c.customer_state,
        cast(o.purchased_at as date)                                as order_date,
        cast({{ dbt.date_trunc('month', 'o.purchased_at') }} as date)
                                                                    as order_month,

        -- status
        o.order_status,
        o.order_status not in {{ invalid_statuses_sql() }}          as is_valid_order,
        o.order_status = 'delivered'
            and o.delivered_to_customer_at is not null              as is_delivered,
        o.order_status = 'canceled'                                 as is_canceled,

        -- customer journey
        s.customer_order_number,
        coalesce(s.customer_order_number = 1, false)                as is_first_order,
        coalesce(s.customer_order_number > 1, false)                as is_repeat_order,
        cast({{ dbt.date_trunc('month', 's.customer_first_order_at') }} as date)
                                                                    as customer_cohort_month,

        -- basket
        coalesce(i.item_count, 0)                                   as item_count,
        coalesce(i.seller_count, 0)                                 as seller_count,
        coalesce(i.items_subtotal, 0)                               as items_subtotal,
        coalesce(i.freight_total, 0)                                as freight_total,
        coalesce(i.order_gross_value, 0)                            as order_gross_value,

        -- payments
        coalesce(p.payment_total, 0)                                as payment_total,
        coalesce(p.payment_count, 0)                                as payment_count,
        p.primary_payment_type,
        coalesce(p.max_installments, 0)                             as max_installments,
        coalesce(p.paid_credit_card, 0)                             as paid_credit_card,
        coalesce(p.paid_boleto, 0)                                  as paid_boleto,
        coalesce(p.paid_voucher, 0)                                 as paid_voucher,
        coalesce(p.paid_debit_card, 0)                              as paid_debit_card,
        coalesce(p.paid_other, 0)                                   as paid_other,

        -- timestamps
        o.purchased_at,
        o.approved_at,
        o.delivered_to_carrier_at,
        o.delivered_to_customer_at,
        o.estimated_delivery_date,

        -- satisfaction
        r.review_score,
        r.has_comment                                               as review_has_comment

    from orders as o
    inner join customers as c on o.customer_id = c.customer_id
    left join items      as i on o.order_id = i.order_id
    left join payments   as p on o.order_id = p.order_id
    left join reviews    as r on o.order_id = r.order_id
    left join sequence   as s on o.order_id = s.order_id

),

final as (

    select
        *,

        -- REVENUE ---------------------------------------------------------
        -- GMV: items + freight billed on orders that were not canceled/unavailable.
        case when is_valid_order then order_gross_value else 0 end  as gmv,
        -- Net revenue: merchandise value of delivered orders only
        -- (no freight pass-through, no undelivered or canceled orders).
        case when is_delivered then items_subtotal else 0 end       as net_revenue,
        -- Only meaningful when the order has items (canceled orders often have none).
        item_count > 0
            and abs(payment_total - order_gross_value)
                > {{ var('payment_reconciliation_tolerance_brl') }} as has_payment_mismatch,

        -- DELIVERY --------------------------------------------------------
        case when is_delivered then
            {{ days_between('purchased_at', 'delivered_to_customer_at') }}
        end                                                         as delivery_lead_time_days,
        case when is_delivered and approved_at is not null then
            {{ days_between('purchased_at', 'approved_at') }}
        end                                                         as approval_time_days,
        case when is_delivered and delivered_to_carrier_at >= approved_at then
            {{ days_between('approved_at', 'delivered_to_carrier_at') }}
        end                                                         as seller_handling_days,
        case when is_delivered and delivered_to_customer_at >= delivered_to_carrier_at then
            {{ days_between('delivered_to_carrier_at', 'delivered_to_customer_at') }}
        end                                                         as carrier_transit_days,
        case when is_delivered then
            {{ dbt.datediff('cast(purchased_at as date)', 'estimated_delivery_date', 'day') }}
        end                                                         as promised_lead_time_days,
        case when is_delivered then
            cast(delivered_to_customer_at as date) <= estimated_delivery_date
        end                                                         as is_on_time,
        case when is_delivered then
            greatest(
                {{ dbt.datediff('estimated_delivery_date', 'cast(delivered_to_customer_at as date)', 'day') }},
                0
            )
        end                                                         as days_late,
        case when order_gross_value > 0
            then freight_total / order_gross_value
        end                                                         as freight_share_of_order,

        -- REPORTING -------------------------------------------------------
        order_date between cast('{{ var("reporting_window_start") }}' as date)
                       and cast('{{ var("reporting_window_end") }}' as date)
                                                                    as is_in_reporting_window

    from joined

)

select * from final
