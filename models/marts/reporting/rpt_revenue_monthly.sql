/*
    rpt_revenue_monthly: one row per order month. Revenue KPIs for the BI
    Revenue page. Stores sums and counts (not only ratios) so BI tools can
    re-aggregate to quarter/year correctly.
*/
with orders as (

    select * from {{ ref('fct_orders') }}

),

monthly as (

    select
        order_month,
        max(case when is_in_reporting_window then 1 else 0 end) = 1    as is_in_reporting_window,

        count(*)                                                        as orders_placed,
        sum(case when is_valid_order then 1 else 0 end)                 as valid_orders,
        sum(case when is_delivered then 1 else 0 end)                   as delivered_orders,
        sum(case when is_canceled then 1 else 0 end)                    as canceled_orders,
        count(distinct case when is_valid_order then customer_unique_id end)
                                                                        as active_customers,
        sum(case when is_valid_order and is_first_order then 1 else 0 end)
                                                                        as new_customer_orders,
        sum(case when is_valid_order and is_repeat_order then 1 else 0 end)
                                                                        as repeat_customer_orders,

        sum(gmv)                                                        as gmv,
        sum(net_revenue)                                                as net_revenue,
        sum(case when is_valid_order then items_subtotal else 0 end)    as product_revenue,
        sum(case when is_valid_order then freight_total else 0 end)     as freight_revenue,
        sum(case when is_valid_order then item_count else 0 end)        as items_sold,

        sum(case when is_valid_order then paid_credit_card else 0 end)  as paid_credit_card,
        sum(case when is_valid_order then paid_boleto else 0 end)       as paid_boleto,
        sum(case when is_valid_order then paid_voucher else 0 end)      as paid_voucher,
        sum(case when is_valid_order then paid_debit_card else 0 end)   as paid_debit_card,
        sum(case when is_valid_order then paid_other else 0 end)        as paid_other

    from orders
    group by order_month

)

select
    *,
    case when valid_orders > 0 then gmv / valid_orders end              as avg_order_value,
    case when valid_orders > 0 then items_sold * 1.0 / valid_orders end as items_per_order,
    case when orders_placed > 0 then canceled_orders * 1.0 / orders_placed end
                                                                        as cancellation_rate,
    case when gmv > 0 then paid_credit_card / gmv end                   as credit_card_share,
    lag(gmv) over (order by order_month)                                as gmv_prev_month,
    case
        when lag(gmv) over (order by order_month) > 0
        then gmv / lag(gmv) over (order by order_month) - 1
    end                                                                 as gmv_mom_growth,
    sum(gmv) over (
        order by order_month rows between unbounded preceding and current row
    )                                                                   as gmv_cumulative
from monthly
