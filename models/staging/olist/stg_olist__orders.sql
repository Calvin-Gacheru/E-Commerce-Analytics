with source as (

    select * from {{ source('olist', 'orders') }}

),

renamed as (

    select
        {{ clean_string('order_id') }}                          as order_id,
        {{ clean_string('customer_id') }}                       as customer_id,
        lower({{ clean_string('order_status') }})               as order_status,

        {{ to_timestamp('order_purchase_timestamp') }}          as purchased_at,
        {{ to_timestamp('order_approved_at') }}                 as approved_at,
        {{ to_timestamp('order_delivered_carrier_date') }}      as delivered_to_carrier_at,
        {{ to_timestamp('order_delivered_customer_date') }}     as delivered_to_customer_at,
        -- Olist stores the promised date at midnight; it is a date, not a moment.
        cast({{ to_timestamp('order_estimated_delivery_date') }} as date)
                                                                as estimated_delivery_date,
        _loaded_at

    from source

),

deduplicated as (

    -- Defensive: keep one row per order_id if a reload ever duplicates data.
    select *
    from renamed
    where true  -- BigQuery requires WHERE/GROUP BY/HAVING alongside QUALIFY
    qualify row_number() over (partition by order_id order by _loaded_at desc) = 1

)

select * from deduplicated
