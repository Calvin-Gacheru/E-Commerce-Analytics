/*
    Raw reviews have two quirks:
      1. The same review_id can be attached to several orders (one survey
         covering several orders), so review_id alone is NOT a key.
      2. An order can have more than one review (customer answered twice).
    Grain here: one row per (review_id, order_id). The "latest review per
    order" decision is made in int_order_reviews_latest.
*/
with source as (

    select * from {{ source('olist', 'order_reviews') }}

),

renamed as (

    select
        {{ clean_string('review_id') }}                         as review_id,
        {{ clean_string('order_id') }}                          as order_id,
        {{ clean_string('review_id') }} || '-' || {{ clean_string('order_id') }}
                                                                as review_order_key,
        {{ to_int('review_score') }}                            as review_score,
        {{ clean_string('review_comment_title') }}              as review_comment_title,
        {{ clean_string('review_comment_message') }}            as review_comment_message,
        {{ clean_string('review_comment_message') }} is not null
                                                                as has_comment,
        {{ to_timestamp('review_creation_date') }}              as review_created_at,
        {{ to_timestamp('review_answer_timestamp') }}           as review_answered_at,
        _loaded_at

    from source

)

select *
from renamed
where true  -- BigQuery requires WHERE/GROUP BY/HAVING alongside QUALIFY
qualify row_number() over (
    partition by review_id, order_id order by review_answered_at desc, _loaded_at desc
) = 1
