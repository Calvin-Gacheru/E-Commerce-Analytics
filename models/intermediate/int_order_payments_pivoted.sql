-- One row per order: total paid, split by payment method.
{%- set payment_types = ['credit_card', 'boleto', 'voucher', 'debit_card'] %}

select
    order_id,
    sum(payment_value)                              as payment_total,
    count(*)                                        as payment_count,
    count(distinct payment_type)                    as payment_method_count,
    max(payment_installments)                       as max_installments,
    {%- for pt in payment_types %}
    sum(case when payment_type = '{{ pt }}' then payment_value else 0 end)
                                                    as paid_{{ pt }},
    {%- endfor %}
    sum(case when payment_type not in (
        {%- for pt in payment_types %}'{{ pt }}'{% if not loop.last %}, {% endif %}{% endfor -%}
    ) then payment_value else 0 end)                as paid_other,
    -- Method that covered most of the order value.
    max_by(payment_type, payment_value)             as primary_payment_type
from {{ ref('stg_olist__order_payments') }}
group by order_id
