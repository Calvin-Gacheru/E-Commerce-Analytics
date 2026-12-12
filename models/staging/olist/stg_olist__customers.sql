with source as (

    select * from {{ source('olist', 'customers') }}

),

renamed as (

    select
        {{ clean_string('customer_id') }}                       as customer_id,
        {{ clean_string('customer_unique_id') }}                as customer_unique_id,
        -- Zip prefixes are identifiers, not numbers: keep leading zeros.
        lpad({{ clean_string('customer_zip_code_prefix') }}, 5, '0')
                                                                as customer_zip_code_prefix,
        lower({{ clean_string('customer_city') }})              as customer_city,
        upper({{ clean_string('customer_state') }})             as customer_state,
        _loaded_at

    from source

)

select *
from renamed
where true  -- BigQuery requires WHERE/GROUP BY/HAVING alongside QUALIFY
qualify row_number() over (partition by customer_id order by _loaded_at desc) = 1
