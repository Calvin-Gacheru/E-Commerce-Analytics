with source as (

    select * from {{ source('olist', 'order_items') }}

),

renamed as (

    select
        {{ clean_string('order_id') }}                          as order_id,
        {{ to_int('order_item_id') }}                           as order_item_number,
        {{ clean_string('order_id') }} || '-' || {{ clean_string('order_item_id') }}
                                                                as order_item_id,
        {{ clean_string('product_id') }}                        as product_id,
        {{ clean_string('seller_id') }}                         as seller_id,
        {{ to_timestamp('shipping_limit_date') }}               as shipping_limit_at,
        {{ to_numeric('price') }}                               as item_price,
        {{ to_numeric('freight_value') }}                       as freight_value,
        _loaded_at

    from source

)

select *
from renamed
where true  -- BigQuery requires WHERE/GROUP BY/HAVING alongside QUALIFY
qualify row_number() over (
    partition by order_id, order_item_number order by _loaded_at desc
) = 1
