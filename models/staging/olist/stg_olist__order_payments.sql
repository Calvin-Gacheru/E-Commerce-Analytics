with source as (

    select * from {{ source('olist', 'order_payments') }}

),

renamed as (

    select
        {{ clean_string('order_id') }}                          as order_id,
        {{ to_int('payment_sequential') }}                      as payment_sequential,
        {{ clean_string('order_id') }} || '-' || {{ clean_string('payment_sequential') }}
                                                                as payment_id,
        lower({{ clean_string('payment_type') }})               as payment_type,
        -- A handful of credit-card rows have 0 installments; a payment is
        -- always at least one installment.
        greatest({{ to_int('payment_installments') }}, 1)       as payment_installments,
        {{ to_numeric('payment_value') }}                       as payment_value,
        _loaded_at

    from source

)

select *
from renamed
where true  -- BigQuery requires WHERE/GROUP BY/HAVING alongside QUALIFY
qualify row_number() over (
    partition by order_id, payment_sequential order by _loaded_at desc
) = 1
