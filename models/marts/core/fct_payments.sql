-- fct_payments: one row per payment instrument used on an order.
select
    p.payment_id,
    p.order_id,
    o.customer_unique_id,
    o.order_date,
    o.order_month,
    o.is_valid_order,
    o.is_in_reporting_window,
    p.payment_sequential,
    p.payment_type,
    p.payment_installments,
    p.payment_installments > 1                                  as is_installment_payment,
    p.payment_value,
    p.payment_value / p.payment_installments                    as installment_value
from {{ ref('stg_olist__order_payments') }} as p
inner join {{ ref('fct_orders') }} as o
    on p.order_id = o.order_id
