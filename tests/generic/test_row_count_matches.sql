{#
    Model-level test: the model must have exactly as many rows as another
    model. Catches fan-out (duplicate rows from a bad join) and accidental
    filtering in fact tables.

    Usage:
      data_tests:
        - row_count_matches:
            arguments:
              compare_model: ref('stg_olist__orders')
#}
{% test row_count_matches(model, compare_model) %}

with a as (select count(*) as n from {{ model }}),
     b as (select count(*) as n from {{ compare_model }})
select a.n as model_rows, b.n as compare_rows
from a cross join b
where a.n != b.n

{% endtest %}
