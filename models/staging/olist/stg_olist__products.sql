with source as (

    select * from {{ source('olist', 'products') }}

),

translations as (

    select
        {{ clean_string('product_category_name') }}         as product_category_name,
        {{ clean_string('product_category_name_english') }} as product_category_name_english
    from {{ source('olist', 'product_category_name_translation') }}

    union all

    -- Two categories are missing from Olist's translation file.
    select product_category_name, product_category_name_english
    from {{ ref('category_translation_overrides') }}

),

renamed as (

    select
        {{ clean_string('s.product_id') }}                          as product_id,
        {{ clean_string('s.product_category_name') }}               as product_category_name_pt,
        coalesce(t.product_category_name_english, 'uncategorized')  as product_category,
        -- Fix Olist's 'lenght' typo in the column names.
        {{ to_int('s.product_name_lenght') }}                       as product_name_length,
        {{ to_int('s.product_description_lenght') }}                as product_description_length,
        {{ to_int('s.product_photos_qty') }}                        as product_photos_qty,
        {{ to_int('s.product_weight_g') }}                          as product_weight_g,
        {{ to_int('s.product_length_cm') }}                         as product_length_cm,
        {{ to_int('s.product_height_cm') }}                         as product_height_cm,
        {{ to_int('s.product_width_cm') }}                          as product_width_cm,
        s._loaded_at

    from source as s
    left join translations as t
        on {{ clean_string('s.product_category_name') }} = t.product_category_name

)

select *
from renamed
where true  -- BigQuery requires WHERE/GROUP BY/HAVING alongside QUALIFY
qualify row_number() over (partition by product_id order by _loaded_at desc) = 1
