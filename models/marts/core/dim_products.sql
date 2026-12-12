-- dim_products: one row per product with category and shipping size.
select
    product_id,
    product_category,
    product_category_name_pt,
    product_name_length,
    product_description_length,
    product_photos_qty,
    product_weight_g,
    product_length_cm,
    product_height_cm,
    product_width_cm,
    product_length_cm * product_height_cm * product_width_cm   as product_volume_cm3,
    case
        when product_weight_g is null then 'unknown'
        when product_weight_g <  500  then 'light (<0.5kg)'
        when product_weight_g < 2000  then 'medium (0.5-2kg)'
        when product_weight_g < 10000 then 'heavy (2-10kg)'
        else 'bulky (10kg+)'
    end                                                         as weight_band
from {{ ref('stg_olist__products') }}
