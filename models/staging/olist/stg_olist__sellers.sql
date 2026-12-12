with source as (

    select * from {{ source('olist', 'sellers') }}

),

renamed as (

    select
        {{ clean_string('seller_id') }}                         as seller_id,
        lpad({{ clean_string('seller_zip_code_prefix') }}, 5, '0')
                                                                as seller_zip_code_prefix,
        lower({{ clean_string('seller_city') }})                as seller_city,
        upper({{ clean_string('seller_state') }})               as seller_state,
        _loaded_at

    from source

)

select *
from renamed
where true  -- BigQuery requires WHERE/GROUP BY/HAVING alongside QUALIFY
qualify row_number() over (partition by seller_id order by _loaded_at desc) = 1
