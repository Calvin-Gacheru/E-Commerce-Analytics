-- One row per order: the customer's most recent review answer.
select
    order_id,
    review_id,
    review_score,
    has_comment,
    review_created_at,
    review_answered_at
from {{ ref('stg_olist__order_reviews') }}
where true  -- BigQuery requires WHERE/GROUP BY/HAVING alongside QUALIFY
qualify row_number() over (
    partition by order_id
    order by review_answered_at desc, review_created_at desc, review_id
) = 1
