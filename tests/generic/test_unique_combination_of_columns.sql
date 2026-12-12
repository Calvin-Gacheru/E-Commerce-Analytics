{#
    Asserts that a set of columns forms a unique key (the model's grain).
    Written in-project so the repo needs no external packages; behaves like
    dbt_utils.unique_combination_of_columns.

    Usage (model level):
      data_tests:
        - unique_combination_of_columns:
            arguments:
              combination_of_columns: [order_id, order_item_number]
#}
{% test unique_combination_of_columns(model, combination_of_columns) %}

select
    {{ combination_of_columns | join(', ') }},
    count(*) as n_rows
from {{ model }}
group by {{ combination_of_columns | join(', ') }}
having count(*) > 1

{% endtest %}
