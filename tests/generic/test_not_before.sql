{#
    Chronology check: the tested timestamp must not be earlier than another
    column on the same row (e.g. delivered_at >= purchased_at).
    Rows where either side is NULL are ignored.

    Usage:
      - name: delivered_to_customer_at
        data_tests:
          - not_before:
              arguments:
                other_column: purchased_at
#}
{% test not_before(model, column_name, other_column) %}

select {{ column_name }}, {{ other_column }}
from {{ model }}
where {{ column_name }} is not null
  and {{ other_column }} is not null
  and {{ column_name }} < {{ other_column }}

{% endtest %}
